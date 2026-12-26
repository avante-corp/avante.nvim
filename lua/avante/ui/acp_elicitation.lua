local Utils = require("avante.utils")

---Collects the answer to an ACP form elicitation (`elicitation/create`, form mode)
---with `vim.ui.select` and `vim.ui.input`, one field at a time.
---@class avante.ui.ACPElicitation
local M = {}

---@class avante.ui.ACPElicitation.Choice
---@field value? string|boolean
---@field label string

---@alias avante.ui.ACPElicitation.Value string|number|boolean|string[]
---@alias avante.ui.ACPElicitation.Done fun(value: avante.ui.ACPElicitation.Value|nil, cancelled: boolean)

local ANSWER = "Answer"
local DECLINE = "Decline"
local SKIP = "(skip)"
local DONE = "(done)"
local YES = "Yes"
local NO = "No"

---@param options avante.acp.ElicitationOption[]|nil
---@return avante.ui.ACPElicitation.Choice[]|nil
local function titled(options)
  if type(options) ~= "table" then return nil end
  ---@type avante.ui.ACPElicitation.Choice[]
  local choices = {}
  for _, option in ipairs(options) do
    table.insert(choices, { value = option.const, label = option.title or option.const })
  end
  return choices
end

---@param values string[]|nil
---@return avante.ui.ACPElicitation.Choice[]|nil
local function untitled(values)
  if type(values) ~= "table" then return nil end
  ---@type avante.ui.ACPElicitation.Choice[]
  local choices = {}
  for _, value in ipairs(values) do
    table.insert(choices, { value = value, label = value })
  end
  return choices
end

---@param property avante.acp.ElicitationProperty
---@return avante.ui.ACPElicitation.Choice[]|nil
local function single_choices(property) return titled(property.oneOf) or untitled(property.enum) end

---@param property avante.acp.ElicitationProperty
---@return avante.ui.ACPElicitation.Choice[]|nil
local function multi_choices(property)
  local items = type(property.items) == "table" and property.items or {}
  return titled(items.anyOf) or untitled(items.enum)
end

---@param property avante.acp.ElicitationProperty|nil
---@return boolean
function M.is_supported(property)
  if type(property) ~= "table" then return false end
  local kind = property.type
  if kind == "string" or kind == "number" or kind == "integer" or kind == "boolean" then return true end
  return kind == "array" and multi_choices(property) ~= nil
end

---@param name string
---@param property avante.acp.ElicitationProperty
---@return string
local function field_prompt(name, property)
  local prompt = property.title or name
  if property.description then prompt = prompt .. " (" .. property.description .. ")" end
  return prompt
end

---@param property avante.acp.ElicitationProperty
---@param text string
---@return string|number|nil value
---@return string|nil problem
local function parse_text(property, text)
  if property.type == "string" then
    if property.minLength and #text < property.minLength then
      return nil, ("must be at least %d characters"):format(property.minLength)
    end
    if property.maxLength and #text > property.maxLength then
      return nil, ("must be at most %d characters"):format(property.maxLength)
    end
    return text, nil
  end
  local number = tonumber(text)
  if not number then return nil, "must be a number" end
  if property.type == "integer" and number ~= math.floor(number) then return nil, "must be a whole number" end
  if property.minimum and number < property.minimum then
    return nil, ("must be at least %s"):format(property.minimum)
  end
  if property.maximum and number > property.maximum then
    return nil, ("must be at most %s"):format(property.maximum)
  end
  return number, nil
end

---@param prompt string
---@param property avante.acp.ElicitationProperty
---@param required boolean
---@param done avante.ui.ACPElicitation.Done
local function ask_text(prompt, property, required, done)
  local default = property.default ~= nil and tostring(property.default) or nil
  vim.ui.input(
    { prompt = prompt .. ": ", default = default },
    ---@param text string|nil
    function(text)
      if text == nil then
        done(nil, true)
      elseif text == "" and not required then
        done(nil, false)
      else
        local value, problem = parse_text(property, text)
        if problem then
          Utils.warn(prompt .. " " .. problem)
          ask_text(prompt, property, required, done)
        else
          done(value, false)
        end
      end
    end
  )
end

---@param prompt string
---@param choices avante.ui.ACPElicitation.Choice[]
---@param required boolean
---@param done avante.ui.ACPElicitation.Done
local function ask_choice(prompt, choices, required, done)
  local items = vim.list_extend({}, choices)
  if not required then table.insert(items, { label = SKIP }) end
  vim.ui.select(
    items,
    { prompt = prompt, format_item = function(item) return item.label end },
    ---@param item avante.ui.ACPElicitation.Choice|nil
    function(item)
      if item == nil then
        done(nil, true)
      else
        done(item.value, false)
      end
    end
  )
end

---@param prompt string
---@param property avante.acp.ElicitationProperty
---@param required boolean
---@param done avante.ui.ACPElicitation.Done
local function ask_multi(prompt, property, required, done)
  local remaining = vim.list_extend({}, multi_choices(property) or {})
  ---@type string[]
  local picked = {}
  local min_items = property.minItems or (required and 1 or 0)
  local function step()
    if #remaining == 0 or (property.maxItems and #picked >= property.maxItems) then
      done(picked, false)
      return
    end
    local items = vim.list_extend({}, remaining)
    if #picked >= min_items then table.insert(items, { label = DONE }) end
    vim.ui.select(
      items,
      { prompt = prompt, format_item = function(item) return item.label end },
      ---@param item avante.ui.ACPElicitation.Choice|nil
      function(item)
        if item == nil then
          done(nil, true)
        elseif item.value == nil then
          done(#picked > 0 and picked or nil, false)
        else
          local value = tostring(item.value)
          table.insert(picked, value)
          remaining = vim.tbl_filter(
            ---@param choice avante.ui.ACPElicitation.Choice
            ---@return boolean
            function(choice) return choice.value ~= value end,
            remaining
          )
          step()
        end
      end
    )
  end
  step()
end

---@param name string
---@param property avante.acp.ElicitationProperty
---@param required boolean
---@param done avante.ui.ACPElicitation.Done
local function ask_field(name, property, required, done)
  local prompt = field_prompt(name, property)
  if property.type == "boolean" then
    ask_choice(prompt, { { value = true, label = YES }, { value = false, label = NO } }, required, done)
  elseif property.type == "array" then
    ask_multi(prompt, property, required, done)
  else
    local choices = property.type == "string" and single_choices(property) or nil
    if choices then
      ask_choice(prompt, choices, required, done)
    else
      ask_text(prompt, property, required, done)
    end
  end
end

---Asks the user to answer, decline or dismiss a form elicitation.
---Dismissing any prompt cancels the whole elicitation.
---@param request avante.acp.ElicitationRequest
---@param callback fun(response: avante.acp.ElicitationResponse)
function M.ask(request, callback)
  local schema = type(request.requestedSchema) == "table" and request.requestedSchema or {}
  ---@type table<string, avante.acp.ElicitationProperty>
  local properties = type(schema.properties) == "table" and schema.properties or {}
  ---@type table<string, boolean>
  local required = {}
  for _, name in ipairs(schema.required or {}) do
    required[name] = true
  end
  ---@type string[]
  local names = vim.tbl_keys(properties)
  table.sort(names)
  for _, name in ipairs(names) do
    if not M.is_supported(properties[name]) then
      Utils.warn(("ACP agent asked for a form field avante cannot show (%s); declining"):format(name))
      callback({ action = "decline" })
      return
    end
  end

  ---@type table<string, avante.ui.ACPElicitation.Value>
  local content = {}
  local index = 0
  local function next_field()
    index = index + 1
    local name = names[index]
    if not name then
      callback({ action = "accept", content = content })
      return
    end
    ask_field(name, properties[name], required[name] == true, function(value, cancelled)
      if cancelled then
        callback({ action = "cancel" })
        return
      end
      if value ~= nil then content[name] = value end
      next_field()
    end)
  end

  vim.ui.select(
    { ANSWER, DECLINE },
    { prompt = request.message },
    ---@param choice string|nil
    function(choice)
      if choice == ANSWER then
        next_field()
      elseif choice == DECLINE then
        callback({ action = "decline" })
      else
        callback({ action = "cancel" })
      end
    end
  )
end

return M
