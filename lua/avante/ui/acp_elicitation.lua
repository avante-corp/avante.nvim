local Utils = require("avante.utils")

---Collects the answer to an ACP form elicitation (`elicitation/create`, form mode)
---with `vim.ui.select` and `vim.ui.input`, one field at a time.
---@class avante.ui.ACPElicitation
local M = {}

local ANSWER = "Answer"
local DECLINE = "Decline"
local SKIP = "(skip)"
local DONE = "(done)"
local YES = "Yes"
local NO = "No"

---@param options table[]|nil
---@return {value: string, label: string}[]|nil
local function titled(options)
  if type(options) ~= "table" then return nil end
  return vim.tbl_map(
    function(option) return { value = option.const, label = option.title or option.const } end,
    options
  )
end

---@param values string[]|nil
---@return {value: string, label: string}[]|nil
local function untitled(values)
  if type(values) ~= "table" then return nil end
  return vim.tbl_map(function(value) return { value = value, label = value } end, values)
end

---@param property table
---@return {value: string, label: string}[]|nil
local function single_choices(property) return titled(property.oneOf) or untitled(property.enum) end

---@param property table
---@return {value: string, label: string}[]|nil
local function multi_choices(property)
  local items = type(property.items) == "table" and property.items or {}
  return titled(items.anyOf) or untitled(items.enum)
end

---@param property table
---@return boolean
function M.is_supported(property)
  if type(property) ~= "table" then return false end
  local kind = property.type
  if kind == "string" or kind == "number" or kind == "integer" or kind == "boolean" then return true end
  return kind == "array" and multi_choices(property) ~= nil
end

---@param name string
---@param property table
---@return string
local function field_prompt(name, property)
  local prompt = property.title or name
  if property.description then prompt = prompt .. " (" .. property.description .. ")" end
  return prompt
end

---@param property table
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
    return text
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
  return number
end

---@param prompt string
---@param property table
---@param required boolean
---@param done fun(value: any, cancelled: boolean)
local function ask_text(prompt, property, required, done)
  local default = property.default ~= nil and tostring(property.default) or nil
  vim.ui.input({ prompt = prompt .. ": ", default = default }, function(text)
    if text == nil then return done(nil, true) end
    if text == "" and not required then return done(nil, false) end
    local value, problem = parse_text(property, text)
    if problem then
      Utils.warn(prompt .. " " .. problem)
      return ask_text(prompt, property, required, done)
    end
    done(value, false)
  end)
end

---@param prompt string
---@param choices {value: any, label: string}[]
---@param required boolean
---@param done fun(value: any, cancelled: boolean)
local function ask_choice(prompt, choices, required, done)
  local items = vim.list_extend({}, choices)
  if not required then table.insert(items, { label = SKIP }) end
  vim.ui.select(items, { prompt = prompt, format_item = function(item) return item.label end }, function(item)
    if item == nil then return done(nil, true) end
    done(item.value, false)
  end)
end

---@param prompt string
---@param property table
---@param required boolean
---@param done fun(value: any, cancelled: boolean)
local function ask_multi(prompt, property, required, done)
  local remaining = vim.list_extend({}, multi_choices(property))
  local picked = {}
  local min_items = property.minItems or (required and 1 or 0)
  local function step()
    if #remaining == 0 or (property.maxItems and #picked >= property.maxItems) then return done(picked, false) end
    local items = vim.list_extend({}, remaining)
    if #picked >= min_items then table.insert(items, { label = DONE }) end
    vim.ui.select(items, { prompt = prompt, format_item = function(item) return item.label end }, function(item)
      if item == nil then return done(nil, true) end
      if item.value == nil then return done(#picked > 0 and picked or nil, false) end
      table.insert(picked, item.value)
      remaining = vim.tbl_filter(function(choice) return choice.value ~= item.value end, remaining)
      step()
    end)
  end
  step()
end

---@param name string
---@param property table
---@param required boolean
---@param done fun(value: any, cancelled: boolean)
local function ask_field(name, property, required, done)
  local prompt = field_prompt(name, property)
  if property.type == "boolean" then
    return ask_choice(prompt, { { value = true, label = YES }, { value = false, label = NO } }, required, done)
  end
  if property.type == "array" then return ask_multi(prompt, property, required, done) end
  local choices = property.type == "string" and single_choices(property)
  if choices then return ask_choice(prompt, choices, required, done) end
  ask_text(prompt, property, required, done)
end

---Asks the user to answer, decline or dismiss a form elicitation.
---Dismissing any prompt cancels the whole elicitation.
---@param request avante.acp.ElicitationRequest
---@param callback fun(response: avante.acp.ElicitationResponse)
function M.ask(request, callback)
  local schema = type(request.requestedSchema) == "table" and request.requestedSchema or {}
  local properties = type(schema.properties) == "table" and schema.properties or {}
  local required = {}
  for _, name in ipairs(schema.required or {}) do
    required[name] = true
  end
  local names = vim.tbl_keys(properties)
  table.sort(names)
  for _, name in ipairs(names) do
    if not M.is_supported(properties[name]) then
      Utils.warn(("ACP agent asked for a form field avante cannot show (%s); declining"):format(name))
      return callback({ action = "decline" })
    end
  end

  local content = {}
  local index = 0
  local function next_field()
    index = index + 1
    local name = names[index]
    if not name then return callback({ action = "accept", content = content }) end
    ask_field(name, properties[name], required[name] == true, function(value, cancelled)
      if cancelled then return callback({ action = "cancel" }) end
      if value ~= nil then content[name] = value end
      next_field()
    end)
  end

  vim.ui.select({ ANSWER, DECLINE }, { prompt = request.message }, function(choice)
    if choice == ANSWER then
      next_field()
    elseif choice == DECLINE then
      callback({ action = "decline" })
    else
      callback({ action = "cancel" })
    end
  end)
end

return M
