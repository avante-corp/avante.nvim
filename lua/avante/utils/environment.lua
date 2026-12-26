local Utils = require("avante.utils")

---@class avante.utils.environment
local M = {}

---@private
---@type table<string, string>
M.cache = {}

---Parse environment variable using optional cmd: feature with an override fallback
---@param key_name string
---@param override? string
---@return string | nil
function M.parse(key_name, override)
  if key_name == nil then error("Requires key_name") end

  local cache_key = type(key_name) == "table" and table.concat(key_name, "__") or key_name

  if M.cache[cache_key] ~= nil then return M.cache[cache_key] end

  local cmd = type(key_name) == "table" and key_name or key_name:match("^cmd:(.*)")

  local value = nil

  if cmd ~= nil then
    if override ~= nil and override ~= "" then
      value = os.getenv(override)
      if value ~= nil then
        M.cache[cache_key] = value
        return value
      end
    end

    if type(cmd) == "table" then cmd = table.concat(cmd, " ") end

    Utils.debug("running command:", cmd)
    local exit_codes = { 0 }

    local result = Utils.shell_run(cmd)
    local code = result.code
    local stdout = result.stdout and vim.split(result.stdout, "\n") or {}

    if vim.tbl_contains(exit_codes, code) then
      value = stdout[1]
    else
      Utils.error(
        "failed to get key: (error code" .. code .. ")\n" .. result.stdout,
        { once = true, title = "Avante" }
      )
    end
  else
    value = os.getenv(key_name)
  end

  if value ~= nil then M.cache[cache_key] = value end

  return value
end

---Run a command given as an argv list and return the first line of its stdout.
---Unlike `parse`, the arguments are passed directly to the process, without a
---shell: globbing, `~` and `$VAR` are not expanded, so no quoting is needed.
---@param argv string[]
---@param override? string Environment variable that overrides the command
---@return string | nil
function M.parse_cmd(argv, override)
  if type(argv) ~= "table" or #argv == 0 then return nil end

  local cache_key = table.concat(argv, "\0")
  if M.cache[cache_key] ~= nil then return M.cache[cache_key] end

  if override ~= nil and override ~= "" then
    local override_value = os.getenv(override)
    if override_value ~= nil then
      M.cache[cache_key] = override_value
      return override_value
    end
  end

  Utils.debug("running command:", table.concat(argv, " "))

  local ok, result = pcall(vim.system, argv, { text = true })
  if not ok then
    Utils.debug("failed to run command:", tostring(result))
    return nil
  end

  local ok_wait, completed = pcall(function() return result:wait() end)
  if not ok_wait or completed == nil then
    Utils.debug("failed to run command:", tostring(completed))
    return nil
  end

  if completed.code ~= 0 then
    Utils.debug("failed to get key: (error code " .. tostring(completed.code) .. ")\n" .. (completed.stdout or ""))
    return nil
  end

  local stdout = completed.stdout or ""
  ---@type string|nil
  local value = vim.trim(vim.split(stdout, "\n", { plain = true })[1] or "")
  if value == "" then value = nil end

  if value ~= nil then M.cache[cache_key] = value end

  return value
end

return M
