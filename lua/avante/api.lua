---@mod avante-api Avante API
---
---@brief [[
---A collection of functions to build your own avante experience.
---@brief ]]
local Config = require("avante.config")
local Utils = require("avante.utils")
local api = vim.api

---@class avante.ApiToggle
---@operator call(): boolean
---@field debug ToggleBind.wrap
---@field hint ToggleBind.wrap

---@class avante.Api
---@field toggle avante.ApiToggle
local M = {}

local function is_generating()
  local sidebar = require("avante").get(false)
  if not sidebar or not sidebar.is_generating then return false, sidebar end
  Utils.warn("Cannot switch chats during generation")
  return true, sidebar
end

---@param provider_name avante.ProviderName the provider to switch to
---@param save_choice? boolean Persist the provider as the startup choice
function M.switch_provider(provider_name, save_choice)
  require("avante.providers").refresh(provider_name)
  if save_choice then
    local provider = Config.acp_providers[provider_name] or require("avante.providers")[provider_name]
    Config.save_last_model(provider.model, provider_name, true)
  end
end

---Whether the current provider uses ACP.
---@return boolean
function M.is_acp_provider() return (Config.acp_providers or {})[Config.provider] ~= nil end

---@param path string
---@return string
local function to_windows_path(path)
  local winpath = path:gsub("/", "\\")

  if winpath:match("^%a:") then winpath = winpath:sub(1, 2):upper() .. winpath:sub(3) end

  winpath = winpath:gsub("\\$", "")

  return winpath
end

---Command to install the necessary rust libraries
---Defaults to download the libraries but passing `source=true` will force a local build via cargo
---Blocking as it waits for cargo to finish
---@param opts? {source?: boolean, version?: string}
---@return vim.SystemCompleted
function M.build(opts)
  opts = opts or { source = true }
  local version = opts.version or require("avante.version")
  local dirname = Utils.trim(string.sub(debug.getinfo(1).source, 2, #"/init.lua" * -1), { suffix = "/" })
  local git_root = vim.fs.find(".git", { path = dirname, upward = true })[1]
  local build_directory = git_root and vim.fn.fnamemodify(git_root, ":h") or (dirname .. "/../../")

  if opts.source and vim.fn.executable("cargo") == 0 then
    error("Building avante.nvim requires cargo to be installed.", 2)
  end

  ---@type string[]
  local cmd
  local os_name = Utils.get_os_name()

  if vim.tbl_contains({ "linux", "darwin" }, os_name) then
    cmd = opts.source == true and {
      "sh",
      "-c",
      string.format("make -C %s", build_directory),
    } or {
      "bash",
      string.format("%s/build.sh", build_directory),
      version,
    }
  elseif os_name == "windows" then
    build_directory = to_windows_path(build_directory)
    cmd = {
      "powershell",
      "-ExecutionPolicy",
      "Bypass",
      "-File",
      string.format("%s\\Build.ps1", build_directory),
      "-ReleaseVersion",
      version,
      "-BuildFromSource",
      string.format("%s", opts.source == true and "true" or "false"),
    }
  else
    error("Unsupported operating system: " .. os_name, 2)
  end

  local cmd_str = table.concat(cmd, " ")
  Utils.info("Starting command " .. cmd_str)
  local ok, job_or_err = pcall(vim.system, cmd, { text = true }, function(obj)
    if obj.code == 0 then
      local output = obj.stdout

      Utils.debug({ "build succeeded:", output })
    else
      Utils.error({ "build failed (stderr):", obj.stderr })
    end
  end)
  if not ok then Utils.error("Failed to run the build command: " .. cmd_str .. "\n" .. job_or_err, { once = true }) end

  return job_or_err:wait()
end

---@class AskOptions
---@field question? string optional questions
---@field win? table<string, any> windows options similar to |nvim_open_win()|
---@field ask? boolean
---@field floating? boolean whether to open a floating input to enter the question
---@field new_chat? boolean whether to open a new chat
---@field without_selection? boolean whether to open a new chat without selection
---@field sidebar_pre_render? fun(sidebar: avante.Sidebar)
---@field sidebar_post_render? fun(sidebar: avante.Sidebar)
---@field project_root? string optional project root
---@field show_logo? boolean whether to show the logo

---Full view makes avante look like your typical terminal harness
---@param opts? AskOptions
function M.full_view_ask(opts)
  M.ask(vim.tbl_extend("force", {
    show_logo = true,
    sidebar_post_render = function(sidebar)
      sidebar:toggle_code_window()
      -- vim.wo[sidebar.containers.result.winid].number = true
      -- vim.wo[sidebar.containers.result.winid].relativenumber = true
    end,
  }, opts or {}))
end

M.zen_mode = M.full_view_ask

---@param opts? AskOptions | string
---@return boolean
function M.ask(opts)
  opts = opts or {}
  if type(opts) == "string" then
    Utils.warn("passing 'ask' as string is deprecated, do {question = '...'} instead", { once = true })
    opts = { question = opts }
  end

  local has_question = opts.question ~= nil and opts.question ~= ""
  local new_chat = opts.new_chat == true
  local function chat_switch_is_blocked()
    local sidebar = require("avante").get(false)
    return sidebar ~= nil and not sidebar:can_open(opts)
  end

  if chat_switch_is_blocked() then return false end

  if Utils.is_sidebar_buffer(0) and not has_question and not new_chat then
    require("avante").close_sidebar()
    return false
  end

  opts = vim.tbl_extend("force", { selection = Utils.get_visual_selection_and_range() }, opts)

  ---@param input? string
  ---@return boolean
  local function ask(input)
    if chat_switch_is_blocked() then return false end
    Config.ask_opts = opts
    if input == nil or input == "" then
      input = opts.question --[[@as string?]]
    end
    local sidebar = require("avante").get()
    if sidebar and sidebar:is_open() and sidebar.code.bufnr ~= vim.api.nvim_get_current_buf() then
      sidebar:close({ goto_code_win = false })
    end
    if require("avante").open_sidebar(opts) == false then return false end
    sidebar = require("avante").get()
    if new_chat and sidebar:new_chat() == false then return false end
    if opts.without_selection then
      sidebar.code.selection = nil
      sidebar.file_selector:reset()
      if sidebar.containers.selected_files then sidebar.containers.selected_files:unmount() end
    end
    if input == nil or input == "" then return true end
    vim.api.nvim_exec_autocmds("User", { pattern = "AvanteInputSubmitted", data = { request = input } })
    return true
  end

  if opts.floating == true or (Config.windows.ask.floating == true and not has_question and opts.floating == nil) then
    local PromptInput = require("avante.ui.prompt_input")
    local prompt_input = PromptInput:new({
      submit_callback = function(input) ask(input) end,
      close_on_submit = true,
      win_opts = {
        border = Config.windows.ask.border,
        title = { { "Avante Ask", "FloatTitle" } },
      },
      start_insert = Config.windows.ask.start_insert,
      default_value = opts.question,
    })
    prompt_input:open()
    return true
  end

  return ask()
end

---@param request? string
---@param line1? integer
---@param line2? integer
function M.edit(request, line1, line2)
  local _, selection = require("avante").get()
  if not selection then require("avante")._init(vim.api.nvim_get_current_tabpage()) end
  _, selection = require("avante").get()
  if not selection then return end
  selection:create_editing_input(request, line1, line2)
  if request ~= nil and request ~= "" then
    vim.api.nvim_exec_autocmds("User", { pattern = "AvanteEditSubmitted", data = { request = request } })
  end
end

---@return avante.Suggestion | nil
function M.get_suggestion()
  local _, _, suggestion = require("avante").get()
  return suggestion
end

---@param opts? AskOptions
---@return false?
function M.refresh(opts)
  opts = opts or {}
  local sidebar = require("avante").get()
  if not sidebar then return end
  if not sidebar:is_open() then return end
  local curbuf = vim.api.nvim_get_current_buf()

  local focused = sidebar.containers.result.bufnr == curbuf or sidebar.containers.input.bufnr == curbuf
  if focused or not sidebar:is_open() then return end
  local listed = vim.api.nvim_get_option_value("buflisted", { buf = curbuf })

  if Utils.is_sidebar_buffer(curbuf) or not listed then return end
  if sidebar.is_generating then
    Utils.warn("Cannot switch chats during generation")
    return false
  end

  local curwin = vim.api.nvim_get_current_win()

  -- refreshing recreates every container, so the focused panel and whatever the
  -- user has typed but not submitted yet have to be carried over by hand
  local draft = sidebar:get_input_value()
  local focus_on = sidebar:focused_container_name()

  sidebar:close()
  sidebar.code.winid = curwin
  sidebar.code.bufnr = curbuf
  sidebar:render(opts)

  if draft ~= nil and draft ~= "" then sidebar:set_input_value(draft) end
  local focus_container = focus_on and sidebar.containers[focus_on] or nil
  if focus_container and Utils.is_valid_container(focus_container, true) then
    api.nvim_set_current_win(focus_container.winid)
  end
end

---@param opts? AskOptions
function M.focus(opts)
  opts = opts or {}
  local sidebar = require("avante").get()
  if not sidebar then return end

  local curbuf = vim.api.nvim_get_current_buf()
  local curwin = vim.api.nvim_get_current_win()

  if sidebar:is_open() then
    if curbuf == sidebar.containers.input.bufnr then
      if sidebar.code.winid and sidebar.code.winid ~= curwin then vim.api.nvim_set_current_win(sidebar.code.winid) end
    elseif curbuf == sidebar.containers.result.bufnr then
      if sidebar.code.winid and sidebar.code.winid ~= curwin then vim.api.nvim_set_current_win(sidebar.code.winid) end
    else
      if sidebar.containers.input.winid and sidebar.containers.input.winid ~= curwin then
        vim.api.nvim_set_current_win(sidebar.containers.input.winid)
      end
    end
  else
    if sidebar.code.winid then vim.api.nvim_set_current_win(sidebar.code.winid) end
    ---@cast opts SidebarOpenOptions
    sidebar:open(opts)
    if sidebar.containers.input.winid then vim.api.nvim_set_current_win(sidebar.containers.input.winid) end
  end
end

---Select a model from current provider (default) or all providers
---@param all? boolean
---Saves the choice to stdpath("state")
function M.select_model(all) require("avante.model_selector").open(all) end

function M.select_acp_model() require("avante.acp_config_selector").open_model() end

function M.select_acp_mode() require("avante.acp_config_selector").open_mode() end

---List the current ACP agent's sessions for this project, including ones started outside avante
---(e.g. in the agent's CLI), and resume the selected one in the sidebar
---@param session_id? avante.acp.SessionId
function M.select_acp_session(session_id) require("avante.acp_session_selector").open(session_id) end

function M.select_history(session_id)
  local generating, sidebar = is_generating()
  if generating then return end
  local is_acp = M.is_acp_provider()
  if is_acp and (not session_id or session_id == "") then
    M.select_acp_session(session_id)
    return
  end
  local buf = vim.api.nvim_get_current_buf()
  if Utils.is_sidebar_buffer(buf) and sidebar and sidebar.code.bufnr then buf = sidebar.code.bufnr end
  require("avante.history_selector").open(buf, function(filename)
    if is_generating() then return end
    vim.api.nvim_buf_call(buf, function()
      -- Switch the latest history before opening the sidebar, otherwise
      -- Sidebar:open() preconnects the ACP agent with the previous chat's
      -- session id instead of the selected one.
      local HistoryStorage = require("avante.history.storage")
      HistoryStorage.save_latest_filename(buf, filename)
      local Avante = require("avante")
      local was_open = Avante.is_sidebar_open()
      if not was_open then Avante.open_sidebar({}) end
      local sidebar = Avante.get()
      if was_open then
        sidebar:stop_acp_client()
        sidebar:switch_to_history_and_reconnect(filename)
      end
      vim.schedule(function() sidebar:focus_input() end)
    end)
  end, session_id, is_acp and function() M.select_acp_session(session_id) end or nil)
end

function M.add_buffer_files()
  local sidebar = require("avante").get()
  if not sidebar then
    require("avante.api").ask()
    sidebar = require("avante").get()
  end
  if not sidebar:is_open() then sidebar:open({}) end
  sidebar.file_selector:add_buffer_files()
end

function M.add_selected_file(filepath)
  local rel_path = Utils.uniform_path(filepath)

  local sidebar = require("avante").get()
  if not sidebar then
    require("avante.api").ask()
    sidebar = require("avante").get()
  end
  if not sidebar:is_open() then sidebar:open({}) end
  sidebar.file_selector:add_selected_file(rel_path)
end

function M.remove_selected_file(filepath)
  ---@diagnostic disable-next-line: undefined-field
  local stat = vim.uv.fs_stat(filepath)
  ---@type string[]
  local files
  if stat and stat.type == "directory" then
    files = Utils.scan_directory({ directory = filepath, add_dirs = true })
  else
    files = { filepath }
  end

  local sidebar = require("avante").get()
  if not sidebar then
    require("avante.api").ask()
    sidebar = require("avante").get()
  end
  if not sidebar:is_open() then sidebar:open({}) end

  for _, file in ipairs(files) do
    local rel_path = Utils.uniform_path(file)
    sidebar.file_selector:remove_selected_file(rel_path)
  end
end

function M.stop() require("avante.llm").cancel_inflight_request() end

---@export M
return setmetatable(M, {
  ---@param t table<string, ApiCaller>
  ---@param k string
  ---@return ApiCaller?
  __index = function(t, k)
    local module = require("avante")
    ---@class AvailableApi: ApiCaller
    ---@field api? boolean
    local has = module[k]
    if type(has) ~= "table" or not has.api then
      Utils.warn(k .. " is not a valid avante's API method", { once = true })
      return
    end
    t[k] = has
    return t[k]
  end,
}) --[[@as avante.Api]]
