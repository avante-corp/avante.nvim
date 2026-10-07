---@mod avante-sidebar Sidebar
---@brief [[
--- The 'sidebar' is made of several containers, each with its own 'Avante*' filetype that you can use to customize its behavior, e.g. "AvanteInput", "AvanteResult"...
---
--- Keymaps
---
--- Default keymaps are installed when `behaviour.auto_set_keymaps` is enabled.
--- If a mapping already exists, Avante leaves it to the user to configure.
---
--- Sidebar
---
---                                             *avante-sidebar-keymaps*
--- `A`             Apply all
--- `a`             Apply cursor
--- `r`             Retry user request
--- `e`             Edit user request
--- `<Tab>`         Switch windows
--- `<S-Tab>`       Reverse switch windows
--- `i`             Focus input
--- `d`             Remove file
--- `@`             Add file
--- `q`             Close sidebar
--- `<leader>aa`    Show sidebar
--- `<leader>at`    Toggle sidebar visibility
--- `<leader>ar`    Refresh sidebar
--- `<leader>af`    Switch sidebar focus
--- `]p`            Next prompt
--- `[p`            Previous prompt
---
--- Suggestion~
---
---                                          *avante-suggestion-keymaps*
--- `<leader>a?`    Select model
--- `<leader>an`    New ask
--- `<leader>ae`    Edit selected blocks
--- `<leader>aS`    Stop current AI request
--- `<leader>ah`    Select between chat histories
--- `<M-l>`         Accept suggestion
--- `<M-]>`         Next suggestion
--- `<M-[>`         Previous suggestion
--- `<C-]>`         Dismiss suggestion
--- `<leader>ad`    Toggle debug mode
--- `<leader>as`    Toggle suggestion display
--- `<leader>aR`    Toggle repository map
---
--- Files~
---
---                                               *avante-file-keymaps*
--- `<leader>ac`    Add current buffer to selected files
--- `<leader>aB`    Add all buffer files to selected files
---
--- Diff~
---
---                                               *avante-diff-keymaps*
--- `co`            Choose ours
--- `ct`            Choose theirs
--- `ca`            Choose all theirs
--- `cb`            Choose both
--- `cc`            Choose cursor
--- `]x`            Move to next conflict
--- `[x`            Move to previous conflict
---
--- Confirm~
---
---                                            *avante-confirm-keymaps*
--- `<C-w>f`        Focus confirm window
--- `c`             Confirm code
--- `r`             Confirm response
--- `i`             Confirm input
---@brief ]]
local api = vim.api
local fn = vim.fn

local Split = require("nui.split")
local event = require("nui.utils.autocmd").event

local Providers = require("avante.providers")
local Api = require("avante.api")
local HistoryStorage = require("avante.history.storage")
local Config = require("avante.config")
local Llm = require("avante.llm")
local Utils = require("avante.utils")
local PromptLogger = require("avante.utils.promptLogger")
local Highlights = require("avante.highlights")
local FileSelector = require("avante.file_selector")
local History = require("avante.history")
local Render = require("avante.history.render")
local Line = require("avante.ui.line")
local LRUCache = require("avante.utils.lru_cache")

local function setup_prompt_logger(input)
  if not Utils.is_valid_container(input) then return end
  local is_acp = Api.is_acp_provider()
  if not is_acp then PromptLogger.init() end
  local history_keymaps = {
    [-1] = Config.prompt_logger.next_prompt,
    [1] = Config.prompt_logger.prev_prompt,
  }
  for delta, keymaps in pairs(history_keymaps) do
    for mode, key in pairs({ n = keymaps.normal, i = keymaps.insert }) do
      if key then
        if not is_acp then
          input:map(mode, key, PromptLogger.on_log_retrieve(delta))
        elseif input._prompt_logger_enabled then
          -- Only remove history mappings previously installed on this input.
          pcall(input.unmap, input, mode, key)
        end
      end
    end
  end
  input._prompt_logger_enabled = not is_acp
end

local RESULT_BUF_NAME = "AVANTE_RESULT"
local VIEW_BUFFER_UPDATED_PATTERN = "AvanteViewBufferUpdated"
local CODEBLOCK_KEYBINDING_NAMESPACE = api.nvim_create_namespace("AVANTE_CODEBLOCK_KEYBINDING")
local TOOL_MESSAGE_KEYBINDING_NAMESPACE = api.nvim_create_namespace("AVANTE_TOOL_MESSAGE_KEYBINDING")
local USER_REQUEST_BLOCK_KEYBINDING_NAMESPACE = api.nvim_create_namespace("AVANTE_USER_REQUEST_BLOCK_KEYBINDING")
local SELECTED_FILES_HINT_NAMESPACE = api.nvim_create_namespace("AVANTE_SELECTED_FILES_HINT")
local SELECTED_FILES_ICON_NAMESPACE = api.nvim_create_namespace("AVANTE_SELECTED_FILES_ICON")
local INPUT_HINT_NAMESPACE = api.nvim_create_namespace("AVANTE_INPUT_HINT")
local STATE_NAMESPACE = api.nvim_create_namespace("AVANTE_STATE")
local RESULT_BUF_HL_NAMESPACE = api.nvim_create_namespace("AVANTE_RESULT_BUF_HL")

local PRIORITY = (vim.hl or vim.highlight).priorities.user

local RESP_SEPARATOR = "-------"

---This is a list of known sidebar containers or sub-windows. They are listed in
---the order they appear in the sidebar, from top to bottom.
---@type avante.SidebarContainerName[]
local SIDEBAR_CONTAINERS = {
  "result",
  "selected_code",
  "selected_files",
  "todos",
  "input",
}

---@class avante.Sidebar
--- This is avante's main view, a vertical column of several windows, most of the time:
--- 1. the result
--- 2. selected code
--- 3. user input
---@field id integer
---@field augroup integer
---@field code avante.CodeState
---@field containers table<avante.SidebarContainerName, NuiSplit | nil>
---@field file_selector FileSelector
---@field chat_history avante.ChatHistory | nil
---@field chat_history_project_root string | nil Project owning the loaded history; keeps async saves in that project after buffer or cwd changes
---@field current_state avante.GenerateState | nil
---@field state_timer table | nil
---@field state_spinner_chars string[]
---@field thinking_spinner_chars string[]
---@field state_spinner_idx integer
---@field state_extmark_id integer | nil
---@field scroll boolean
---@field input_hint_window integer | nil
---@field old_result_lines avante.ui.Line[]
---@field token_count integer | nil
---@field acp_client avante.acp.ACPClient | nil
---@field acp_client_generation integer Bumped whenever the ACP client is dropped, so a connection still in flight is discarded
---@field pending_acp_import avante.PendingAcpImport | nil
---@field post_render? fun(sidebar: avante.Sidebar)
---@field permission_handler fun(id: string) | nil
---@field permission_cancel_handler fun() | nil
---@field acp_last_auto_nav? number
---@field permission_button_options ({ id: string, icon: string|nil, name: string }[]) | nil
---@field expanded_message_uuids table<string, boolean>
---@field container_geometry table<string, { height: integer, width: integer }> geometry avante built at render time
---@field last_focused_container? string sidebar panel that last held focus
---@field input_draft? string unsent user input kept across a layout rebuild
---@field tool_message_positions table<string, [integer, integer]>
---@field skip_line_count integer | nil
---@field current_tool_use_extmark_id integer | nil
---@field private win_size_store table<integer, {width: integer, height: integer}>
---@field is_in_full_view boolean
local Sidebar = {}
Sidebar.__index = Sidebar

---@class avante.PendingAcpImport
---@field session_id string
---@field filename string The chat the session is imported into
---@field created boolean Whether the chat was created for this import
---@field resume_trigger 'automatic'|'manual' Whether the import was restored from saved metadata or selected by the user
---@field previous_filename? string Chat to return to if a newly created chat's session can't be loaded
---@field timestamp? string Last activity time reported by session/list

---@param acp_client avante.acp.ACPClient | nil
---@param provider avante.ProviderName
---@return avante.acp.ConfigOption[]
local function get_acp_config_options(acp_client, provider)
  local acp_provider = Config.acp_providers[provider]
  if not acp_provider or not acp_client or not acp_client.config_options then return {} end
  if not acp_client.config or acp_client.config.command ~= acp_provider.command then return {} end
  if not vim.deep_equal(acp_client.config.args, acp_provider.args) then return {} end
  return acp_client.config_options
end

---@param sidebar avante.Sidebar
---@param message avante.HistoryMessage
---@param timestamp? string
local function set_user_message_metadata(sidebar, message, timestamp)
  if not message.is_user_submission then return end
  message.provider = Config.provider
  if timestamp then message.timestamp = timestamp end
  if Api.is_acp_provider() then
    for _, opt in ipairs(get_acp_config_options(sidebar.acp_client, Config.provider)) do
      local current_value = opt.currentValue
      if opt.category == "model" and type(current_value) == "string" then message.model = current_value end
      if opt.category == "mode" and type(current_value) == "string" then message.mode = current_value end
    end
  else
    message.model = Config.get_provider_config(Config.provider).model
  end
end

---@class avante.CodeState
---@field winid integer
---@field bufnr integer
---@field selection avante.SelectionResult | nil
---@field old_winhl string | nil
---@field win_width integer | nil

---@param id integer the tabpage id retrieved from api.nvim_get_current_tabpage()
---@return avante.Sidebar
function Sidebar:new(id)
  return setmetatable({
    id = id,
    code = { bufnr = 0, winid = 0, selection = nil, old_winhl = nil },
    winids = {
      result_container = 0,
      todos_container = 0,
      selected_files_container = 0,
      selected_code_container = 0,
      input_container = 0,
    },
    containers = {},
    file_selector = FileSelector:new(id),
    is_generating = false,
    acp_client_generation = 0,
    pending_acp_import = nil,
    chat_history = nil,
    chat_history_project_root = nil,
    current_state = nil,
    state_timer = nil,
    state_spinner_chars = Config.windows.spinner.generating,
    thinking_spinner_chars = Config.windows.spinner.thinking,
    state_spinner_idx = 1,
    state_extmark_id = nil,
    scroll = true,
    input_hint_window = nil,
    old_result_lines = {},
    token_count = nil,
    -- Cache-related fields
    _cached_history_lines = nil,
    _history_cache_invalidated = true,
    post_render = nil,
    tool_message_positions = {},
    expanded_message_uuids = {},
    container_geometry = {},
    current_tool_use_extmark_id = nil,
    win_width_store = {},
    is_in_full_view = false,
  }, Sidebar)
end

function Sidebar.place_sign_at_first_line(bufnr)
  local group = "avante_input_prompt_group"

  fn.sign_unplace(group, { buffer = bufnr })
  fn.sign_place(0, group, "AvanteInputPromptSign", bufnr, { lnum = 1 })
end

function Sidebar:delete_autocmds()
  if self.augroup then api.nvim_del_augroup_by_id(self.augroup) end
  self.augroup = nil
end

function Sidebar:delete_containers()
  for _, container in pairs(self.containers) do
    container:unmount()
  end
  self.containers = {}
end

function Sidebar:reset()
  -- clean up event handlers
  if self.augroup then
    api.nvim_del_augroup_by_id(self.augroup)
    self.augroup = nil
  end

  -- clean up keymaps
  self:unbind_apply_key()
  self:unbind_sidebar_keys()

  -- clean up file selector events
  if self.file_selector then self.file_selector:off("update") end

  self:delete_containers()

  self.code = { bufnr = 0, winid = 0, selection = nil }
  self.scroll = true
  self.old_result_lines = {}
  self.token_count = nil
  self.tool_message_positions = {}
  self.expanded_message_uuids = {}
  self.current_tool_use_extmark_id = nil
  self.win_size_store = {}
  self.is_in_full_view = false
end

---@class SidebarOpenOptions: AskOptions
---@field selection? avante.SelectionResult

---@param opts? AskOptions
---@return boolean
function Sidebar:can_open(opts)
  if not self.is_generating then return true end
  opts = opts or {}
  local bufnr = api.nvim_get_current_buf()
  if Utils.is_sidebar_buffer(bufnr) then bufnr = self.code.bufnr end
  if
    opts.new_chat
    or bufnr ~= self.code.bufnr
    or (opts.project_root and opts.project_root ~= self.chat_history_project_root)
  then
    Utils.warn("Cannot switch chats during generation")
    return false
  end
  return true
end

---@param opts? SidebarOpenOptions
---@return avante.Sidebar | false
function Sidebar:open(opts)
  opts = opts or {}
  if not self:can_open(opts) then return false end
  self.show_logo = opts.show_logo
  local in_visual_mode = Utils.in_visual_mode() and self:in_code_win()
  if not self:is_open() then
    self:reset()
    self:initialize()
    if opts.selection then self.code.selection = opts.selection end
    self:render(opts)
    self:focus()
  else
    if in_visual_mode or opts.selection then
      self:close()
      self:reset()
      self:initialize()
      if opts.selection then self.code.selection = opts.selection end
      self:render(opts)
      Providers.check()
      return self
    end
    self:focus()
  end

  Providers.check()

  if not vim.g.avante_login or vim.g.avante_login == false then
    api.nvim_exec_autocmds("User", { pattern = Providers.env.REQUEST_LOGIN_PATTERN })
    vim.g.avante_login = true
  end

  if Api.is_acp_provider() and not opts.new_chat and (not opts.question or opts.question == "") then
    self:resume_pending_acp_import()
    self:handle_submit("")
  end

  return self
end

function Sidebar:setup_colors()
  self:set_code_winhl()
  vim.api.nvim_create_autocmd("WinNew", {
    group = self.augroup,
    callback = function(env)
      if Utils.is_floating_window(env.id) then
        Utils.debug("WinNew ignore floating window")
        return
      end
      for _, winid in ipairs(vim.api.nvim_tabpage_list_wins(self.id)) do
        if not vim.api.nvim_win_is_valid(winid) or self:is_sidebar_winid(winid) then goto continue end
        local winhl = vim.wo[winid].winhl
        if
          winhl:find("WinSeparator:" .. Highlights.AVANTE_SIDEBAR_WIN_SEPARATOR)
          and not (vim.api.nvim_win_is_valid(self.code.winid) and Utils.should_hidden_border(self.code.winid, winid))
        then
          vim.wo[winid].winhl = self.code.old_winhl or ""
        end
        ::continue::
      end
      self:set_code_winhl()
    end,
  })
end

function Sidebar:set_code_winhl()
  if not self.code.winid or not api.nvim_win_is_valid(self.code.winid) then return end
  if not Utils.is_valid_container(self.containers.result, true) then return end

  if Utils.should_hidden_border(self.code.winid, self.containers.result.winid) then
    local old_winhl = vim.wo[self.code.winid].winhl
    if self.code.old_winhl == nil then
      self.code.old_winhl = old_winhl
    else
      old_winhl = self.code.old_winhl
    end
    local pieces = vim.split(old_winhl or "", ",")
    local new_pieces = {}
    for _, piece in ipairs(pieces) do
      if not piece:find("WinSeparator:") and piece ~= "" then table.insert(new_pieces, piece) end
    end
    table.insert(new_pieces, "WinSeparator:" .. Highlights.AVANTE_SIDEBAR_WIN_SEPARATOR)
    local new_winhl = table.concat(new_pieces, ",")
    vim.wo[self.code.winid].winhl = new_winhl
  end
end

function Sidebar:recover_code_winhl()
  if self.code.old_winhl ~= nil then
    if self.code.winid and api.nvim_win_is_valid(self.code.winid) then
      vim.wo[self.code.winid].winhl = self.code.old_winhl
    end
    self.code.old_winhl = nil
  end
end

---@class SidebarCloseOptions
---@field goto_code_win? boolean

---@param opts? SidebarCloseOptions
function Sidebar:close(opts)
  opts = vim.tbl_extend("force", { goto_code_win = true }, opts or {})

  -- If sidebar was maximized make it normal size so that other windows
  -- will not be left minimized.
  if self.is_in_full_view then self:toggle_code_window() end

  self:delete_autocmds()
  self:delete_containers()

  self.old_result_lines = {}
  if opts.goto_code_win and self.code and self.code.winid and api.nvim_win_is_valid(self.code.winid) then
    fn.win_gotoid(self.code.winid)
  end

  self:recover_code_winhl()
  self:close_input_hint()
end

function Sidebar:shutdown()
  Llm.cancel_inflight_request()
  self:close()
  vim.cmd("noautocmd stopinsert")
end

---@return boolean
function Sidebar:focus()
  if self:is_open() then
    fn.win_gotoid(self.containers.result.winid)
    return true
  end
  return false
end

function Sidebar:focus_input()
  if Utils.is_valid_container(self.containers.input, true) then
    api.nvim_set_current_win(self.containers.input.winid)
    self:show_input_hint()
  end
end

---Checks if sidebar is visible/open
---@return boolean
function Sidebar:is_open() return Utils.is_valid_container(self.containers.result, true) end

function Sidebar:in_code_win() return self.code.winid == api.nvim_get_current_win() end

---@param opts AskOptions
---@return boolean
function Sidebar:toggle(opts)
  local in_visual_mode = Utils.in_visual_mode() and self:in_code_win()
  if self:is_open() and not in_visual_mode then
    self:close()
    return false
  else
    ---@cast opts SidebarOpenOptions
    return self:open(opts) ~= false
  end
end

---@class AvanteReplacementResult
---@field content string
---@field current_filepath? string
---@field is_searching boolean
---@field is_replacing boolean
---@field is_thinking boolean
---@field waiting_for_breakline boolean
---@field last_search_tag_start_line integer
---@field last_replace_tag_start_line integer
---@field last_think_tag_start_line integer
---@field last_think_tag_end_line integer

---@param result_content string
---@param prev_filepath string
---@return AvanteReplacementResult
local function transform_result_content(result_content, prev_filepath)
  local transformed_lines = {}

  local result_lines = vim.split(result_content, "\n")

  local is_searching = false
  local is_replacing = false
  local is_thinking = false
  local last_search_tag_start_line = 0
  local last_replace_tag_start_line = 0
  local last_think_tag_start_line = 0
  local last_think_tag_end_line = 0

  local search_start = 0

  ---@type string?
  local current_filepath

  local waiting_for_breakline = false
  local i = 1
  while true do
    if i > #result_lines then break end
    local line_content = result_lines[i]
    local matched_filepath =
      line_content:match("<[Ff][Ii][Ll][Ee][Pp][Aa][Tt][Hh]>(.+)</[Ff][Ii][Ll][Ee][Pp][Aa][Tt][Hh]>")
    if matched_filepath then
      if i > 1 then
        local prev_line = result_lines[i - 1]
        if prev_line and prev_line:match("^%s*```%w+$") then
          transformed_lines = vim.list_slice(transformed_lines, 1, #transformed_lines - 1)
        end
      end
      current_filepath = matched_filepath
      table.insert(transformed_lines, string.format("Filepath: %s", matched_filepath))
      goto continue
    end
    if line_content:match("^%s*<[Ss][Ee][Aa][Rr][Cc][Hh]>") then
      is_searching = true

      if not line_content:match("^%s*<[Ss][Ee][Aa][Rr][Cc][Hh]>%s*$") then
        local search_start_line = line_content:match("<[Ss][Ee][Aa][Rr][Cc][Hh]>(.+)$")
        line_content = "<SEARCH>"
        result_lines[i] = line_content
        if search_start_line and search_start_line ~= "" then table.insert(result_lines, i + 1, search_start_line) end
      end
      line_content = "<SEARCH>"

      local prev_line = result_lines[i - 1]
      if
        prev_line
        and prev_filepath
        and not prev_line:match("Filepath:.+")
        and not prev_line:match("<[Ff][Ii][Ll][Ee][Pp][Aa][Tt][Hh]>.+</[Ff][Ii][Ll][Ee][Pp][Aa][Tt][Hh]>")
      then
        table.insert(transformed_lines, string.format("Filepath: %s", prev_filepath))
      end
      local next_line = result_lines[i + 1]
      if next_line and next_line:match("^%s*```%w+$") then i = i + 1 end
      search_start = i + 1
      last_search_tag_start_line = i
    elseif line_content:match("</[Ss][Ee][Aa][Rr][Cc][Hh]>%s*$") then
      if is_replacing then
        result_lines[i] = line_content:gsub("</[Ss][Ee][Aa][Rr][Cc][Hh]>", "</REPLACE>")
        goto continue_without_increment
      end

      -- Handle case where </SEARCH> is a suffix
      if not line_content:match("^%s*</[Ss][Ee][Aa][Rr][Cc][Hh]>%s*$") then
        local search_end_line = line_content:match("^(.+)</[Ss][Ee][Aa][Rr][Cc][Hh]>")
        line_content = "</SEARCH>"
        result_lines[i] = line_content
        if search_end_line and search_end_line ~= "" then
          table.insert(result_lines, i, search_end_line)
          goto continue_without_increment
        end
      end

      is_searching = false

      local search_end = i

      local prev_line = result_lines[i - 1]
      if prev_line and prev_line:match("^%s*```$") then search_end = i - 1 end

      local match_filetype = nil
      local filepath = current_filepath or prev_filepath or ""

      if filepath == "" then goto continue end

      local file_content_lines = Utils.read_file_from_buf_or_disk(filepath) or {}
      local file_type = Utils.get_filetype(filepath)
      local search_lines = vim.list_slice(result_lines, search_start, search_end - 1)
      local start_line, end_line = Utils.fuzzy_match(file_content_lines, search_lines)

      if start_line ~= nil and end_line ~= nil then
        match_filetype = file_type
      else
        start_line = 0
        end_line = 0
      end

      -- when the filetype isn't detected, fallback to matching based on filepath.
      -- can happen if the llm tries to edit or create a file outside of it's context.
      if not match_filetype then
        local snippet_file_path = current_filepath or prev_filepath
        match_filetype = Utils.get_filetype(snippet_file_path)
      end

      local search_start_tag_idx_in_transformed_lines = 0
      for j = 1, #transformed_lines do
        if transformed_lines[j] == "<SEARCH>" then
          search_start_tag_idx_in_transformed_lines = j
          break
        end
      end
      if search_start_tag_idx_in_transformed_lines > 0 then
        transformed_lines = vim.list_slice(transformed_lines, 1, search_start_tag_idx_in_transformed_lines - 1)
      end
      waiting_for_breakline = true
      vim.list_extend(transformed_lines, {
        string.format("Replace lines: %d-%d", start_line, end_line),
        string.format("```%s", match_filetype),
      })
      goto continue
    elseif line_content:match("^%s*<[Rr][Ee][Pp][Ll][Aa][Cc][Ee]>") then
      is_replacing = true
      if not line_content:match("^%s*<[Rr][Ee][Pp][Ll][Aa][Cc][Ee]>%s*$") then
        local replace_first_line = line_content:match("<[Rr][Ee][Pp][Ll][Aa][Cc][Ee]>(.+)$")
        line_content = "<REPLACE>"
        result_lines[i] = line_content
        if replace_first_line and replace_first_line ~= "" then
          table.insert(result_lines, i + 1, replace_first_line)
        end
      end
      local next_line = result_lines[i + 1]
      if next_line and next_line:match("^%s*```%w+$") then i = i + 1 end
      last_replace_tag_start_line = i
      goto continue
    elseif line_content:match("</[Rr][Ee][Pp][Ll][Aa][Cc][Ee]>%s*$") then
      -- Handle case where </REPLACE> is a suffix
      if not line_content:match("^%s*</[Rr][Ee][Pp][Ll][Aa][Cc][Ee]>%s*$") then
        local replace_end_line = line_content:match("^(.+)</[Rr][Ee][Pp][Ll][Aa][Cc][Ee]>")
        line_content = "</REPLACE>"
        result_lines[i] = line_content
        if replace_end_line and replace_end_line ~= "" then
          table.insert(result_lines, i, replace_end_line)
          goto continue_without_increment
        end
      end
      is_replacing = false
      local prev_line = result_lines[i - 1]
      if not (prev_line and prev_line:match("^%s*```$")) then table.insert(transformed_lines, "```") end
      local next_line = result_lines[i + 1]
      if next_line and next_line:match("^%s*```%s*$") then i = i + 1 end
      goto continue
    elseif line_content == "<think>" then
      is_thinking = true
      last_think_tag_start_line = i
      last_think_tag_end_line = 0
    elseif line_content == "</think>" then
      is_thinking = false
      last_think_tag_end_line = i
    elseif line_content:match("^%s*```%s*$") then
      local prev_line = result_lines[i - 1]
      if prev_line and prev_line:match("^%s*```$") then goto continue end
    end
    waiting_for_breakline = false
    table.insert(transformed_lines, line_content)
    ::continue::
    i = i + 1
    ::continue_without_increment::
  end

  return {
    current_filepath = current_filepath,
    content = table.concat(transformed_lines, "\n"),
    waiting_for_breakline = waiting_for_breakline,
    is_searching = is_searching,
    is_replacing = is_replacing,
    is_thinking = is_thinking,
    last_search_tag_start_line = last_search_tag_start_line,
    last_replace_tag_start_line = last_replace_tag_start_line,
    last_think_tag_start_line = last_think_tag_start_line,
    last_think_tag_end_line = last_think_tag_end_line,
  }
end

---@param replacement AvanteReplacementResult
---@return string
local function generate_display_content(replacement)
  if replacement.is_searching then
    return table.concat(
      vim.list_slice(vim.split(replacement.content, "\n"), 1, replacement.last_search_tag_start_line - 1),
      "\n"
    )
  end
  if replacement.last_think_tag_start_line > 0 then
    local lines = vim.split(replacement.content, "\n")
    local last_think_tag_end_line = replacement.last_think_tag_end_line
    if last_think_tag_end_line == 0 then last_think_tag_end_line = #lines + 1 end
    local thinking_content_lines =
      vim.list_slice(lines, replacement.last_think_tag_start_line + 2, last_think_tag_end_line - 1)
    local formatted_thinking_content_lines = Utils.iter(thinking_content_lines)
      :map(function(line)
        if Utils.trim_spaces(line) == "" then return line end
        return string.format("  > %s", line)
      end)
      :totable()
    local result_lines = vim.list_extend(
      vim.list_slice(lines, 1, replacement.last_search_tag_start_line),
      { Utils.icon("🤔 ") .. "Thought content:" }
    )
    result_lines = vim.list_extend(result_lines, formatted_thinking_content_lines)
    result_lines = vim.list_extend(result_lines, vim.list_slice(lines, last_think_tag_end_line + 1))
    return table.concat(result_lines, "\n")
  end
  return replacement.content
end

---@class AvanteCodeSnippet
---@field range integer[]
---@field content string
---@field lang string
---@field explanation string
---@field start_line_in_response_buf integer
---@field end_line_in_response_buf integer
---@field filepath string

---@param source string|integer
---@return TSNode[]
local function tree_sitter_markdown_parse_code_blocks(source)
  local query = require("vim.treesitter.query")
  ---@type vim.treesitter.LanguageTree?
  local parser
  if type(source) == "string" then
    parser = vim.treesitter.get_string_parser(source, "markdown")
  else
    parser = vim.treesitter.get_parser(source, "markdown")
  end
  if parser == nil then
    Utils.warn("Failed to get markdown parser")
    return {}
  end
  local tree = parser:parse()[1]
  local root = tree:root()
  local code_block_query = query.parse(
    "markdown",
    [[ (fenced_code_block
      (info_string
        (language) @language)?
      (block_continuation) @code_start
      (fenced_code_block_delimiter) @code_end) ]]
  )
  local nodes = {}
  for _, node in code_block_query:iter_captures(root, source) do
    table.insert(nodes, node)
  end
  return nodes
end

---@param response_content string
---@return table<string, AvanteCodeSnippet[]>
local function extract_code_snippets_map(response_content)
  ---@type AvanteCodeSnippet[]
  local snippets = {}
  local lines = vim.split(response_content, "\n")

  -- use tree-sitter-markdown to parse all code blocks in response_content
  local lang = "text"
  ---@type integer?, integer?
  local start_line, end_line
  ---@type integer?, integer?
  local start_line_in_response_buf, end_line_in_response_buf
  local explanation_start_line = 0
  for _, node in ipairs(tree_sitter_markdown_parse_code_blocks(response_content)) do
    if node:type() == "language" then
      lang = vim.treesitter.get_node_text(node, response_content)
    elseif node:type() == "block_continuation" and node:start() > 1 then
      start_line_in_response_buf = node:start()
      local number_line = lines[start_line_in_response_buf - 1]

      local _, start_line_str, end_line_str =
        number_line:match("^%s*(%d*)[%.%)%s]*[Aa]?n?d?%s*[Rr]eplace%s+[Ll]ines:?%s*(%d+)%-(%d+)")
      if start_line_str ~= nil and end_line_str ~= nil then
        start_line = tonumber(start_line_str)
        end_line = tonumber(end_line_str)
      else
        _, start_line_str = number_line:match("^%s*(%d*)[%.%)%s]*[Aa]?n?d?%s*[Rr]eplace%s+[Ll]ine:?%s*(%d+)")
        if start_line_str ~= nil then
          start_line = tonumber(start_line_str)
          end_line = tonumber(start_line_str)
        else
          start_line_str = number_line:match("[Aa]fter%s+[Ll]ine:?%s*(%d+)")
          if start_line_str ~= nil then
            start_line = tonumber(start_line_str) + 1
            end_line = tonumber(start_line_str) + 1
          end
        end
      end
    elseif
      node:type() == "fenced_code_block_delimiter"
      and start_line_in_response_buf ~= nil
      and node:start() >= start_line_in_response_buf
    then
      end_line_in_response_buf, _ = node:start()
      if start_line ~= nil and end_line ~= nil then
        local filepath = lines[start_line_in_response_buf - 2]
        if filepath:match("^[Ff]ilepath:") then filepath = filepath:match("^[Ff]ilepath:%s*(.+)") end
        local content =
          table.concat(vim.list_slice(lines, start_line_in_response_buf + 1, end_line_in_response_buf), "\n")
        local explanation = ""
        if start_line_in_response_buf > explanation_start_line + 2 then
          explanation =
            table.concat(vim.list_slice(lines, explanation_start_line, start_line_in_response_buf - 3), "\n")
        end
        local snippet = {
          range = { start_line, end_line },
          content = content,
          lang = lang,
          explanation = explanation,
          start_line_in_response_buf = start_line_in_response_buf,
          end_line_in_response_buf = end_line_in_response_buf + 1,
          filepath = filepath,
        }
        table.insert(snippets, snippet)
      end
      lang = "text"
      explanation_start_line = end_line_in_response_buf + 2
    end
  end

  ---@type table<string, AvanteCodeSnippet[]>
  local snippets_map = {}
  for _, snippet in ipairs(snippets) do
    if snippet.filepath == "" then goto continue end
    snippets_map[snippet.filepath] = snippets_map[snippet.filepath] or {}
    table.insert(snippets_map[snippet.filepath], snippet)
    ::continue::
  end

  return snippets_map
end

---@param bufnr integer
---@param snippets AvanteCodeSnippet[]
local function insert_conflict_contents(bufnr, snippets)
  -- sort snippets by start_line
  table.sort(snippets, function(a, b) return a.range[1] < b.range[1] end)

  local lines = Utils.get_buf_lines(0, -1, bufnr)

  local offset = 0

  for _, snippet in ipairs(snippets) do
    local start_line, end_line = snippet.range[1], snippet.range[2]

    local first_line_content = lines[start_line]
    local old_first_line_indentation = ""

    if first_line_content then old_first_line_indentation = Utils.get_indentation(first_line_content) end

    local result = {}
    table.insert(result, "<<<<<<< HEAD")
    for i = start_line, end_line do
      table.insert(result, lines[i])
    end
    table.insert(result, "=======")

    ---@type string[]
    local snippet_lines = vim.split(snippet.content, "\n")

    if #snippet_lines > 0 then
      local new_first_line_indentation = Utils.get_indentation(snippet_lines[1])
      if #old_first_line_indentation > #new_first_line_indentation then
        local line_indentation = old_first_line_indentation:sub(#new_first_line_indentation + 1)
        ---@type string[]
        local indented_lines = Utils.iter(snippet_lines)
          :map(
            ---@param line string
            ---@return string
            function(line) return line_indentation .. line end
          )
          :totable()
        snippet_lines = indented_lines
      end
    end

    vim.list_extend(result, snippet_lines)

    table.insert(result, ">>>>>>> Snippet")

    api.nvim_buf_set_lines(bufnr, offset + start_line - 1, offset + end_line, false, result)
    offset = offset + #snippet_lines + 3
  end
end

---@param codeblocks AvanteCodeblock[]
---@return AvanteCodeblock?
local function is_cursor_in_codeblock(codeblocks)
  local cursor_line, _ = Utils.get_cursor_pos()

  for _, block in ipairs(codeblocks) do
    if cursor_line >= block.start_line and cursor_line <= block.end_line then return block end
  end

  return nil
end

---@class AvanteRespUserRequestBlock
---@field start_line number 1-indexed
---@field end_line number 1-indexed
---@field content string

---@param position? integer
---@return AvanteRespUserRequestBlock | nil
function Sidebar:get_current_user_request_block(position)
  local current_resp_content, current_resp_start_line = self:get_content_between_separators(position)
  if current_resp_content == nil then return nil end
  if current_resp_content == "" then return nil end
  local lines = vim.split(current_resp_content, "\n")
  local start_line = nil
  local end_line = nil
  local content_lines = {}
  for i = 1, #lines do
    local line = lines[i]
    local m = line:match("^>%s+(.+)$")
    if m then
      if start_line == nil then start_line = i end
      table.insert(content_lines, m)
      end_line = i
    elseif start_line ~= nil then
      break
    end
  end
  if start_line == nil then return nil end
  content_lines = vim.list_slice(content_lines, 1, #content_lines - 1)
  local content = table.concat(content_lines, "\n")
  return {
    start_line = current_resp_start_line + start_line - 1,
    end_line = current_resp_start_line + end_line - 1,
    content = content,
  }
end

function Sidebar:is_cursor_in_user_request_block()
  if not Utils.is_valid_container(self.containers.result, true) then return false end
  local block = self:get_current_user_request_block()
  if block == nil then return false end
  local cursor_line = api.nvim_win_get_cursor(self.containers.result.winid)[1]
  return cursor_line >= block.start_line and cursor_line <= block.end_line
end

function Sidebar:get_current_tool_use_message_uuid()
  if not Utils.is_valid_container(self.containers.result, true) then return nil end
  local skip_line_count = self.skip_line_count or 0
  local cursor_line = api.nvim_win_get_cursor(self.containers.result.winid)[1]
  for message_uuid, positions in pairs(self.tool_message_positions) do
    if skip_line_count + positions[1] + 1 <= cursor_line and cursor_line <= skip_line_count + positions[2] then
      return message_uuid, positions
    end
  end
end

---@class AvanteCodeblock
---@field start_line integer 1-indexed
---@field end_line integer 1-indexed
---@field lang string

---@param buf integer
---@return AvanteCodeblock[]
local function parse_codeblocks(buf)
  local codeblocks = {}
  local lines = Utils.get_buf_lines(0, -1, buf)
  ---@type string?, integer?, boolean?
  local lang, start_line, valid
  for _, node in ipairs(tree_sitter_markdown_parse_code_blocks(buf)) do
    if node:type() == "language" then
      lang = vim.treesitter.get_node_text(node, buf)
    elseif node:type() == "block_continuation" then
      start_line, _ = node:start()
    elseif node:type() == "fenced_code_block_delimiter" and start_line ~= nil and node:start() >= start_line then
      local end_line, _ = node:start()
      valid = lines[start_line - 1]:match("^%s*(%d*)[%.%)%s]*[Aa]?n?d?%s*[Rr]eplace%s+[Ll]ines:?%s*(%d+)%-(%d+)")
        ~= nil
      if valid then table.insert(codeblocks, { start_line = start_line, end_line = end_line + 1, lang = lang }) end
    end
  end

  return codeblocks
end

---@param original_lines string[]
---@param snippet AvanteCodeSnippet
---@return AvanteCodeSnippet[]
local function minimize_snippet(original_lines, snippet)
  local start_line = snippet.range[1]
  local end_line = snippet.range[2]
  local original_snippet_lines = vim.list_slice(original_lines, start_line, end_line)
  local original_snippet_content = table.concat(original_snippet_lines, "\n")
  local snippet_content = snippet.content
  local snippet_lines = vim.split(snippet_content, "\n")
  local patch = vim.text.diff(
    original_snippet_content,
    snippet_content,
    ---@diagnostic disable-next-line: missing-fields
    { algorithm = "histogram", result_type = "indices", ctxlen = vim.o.scrolloff }
  ) --[=[@as integer[][]]=]
  ---@type AvanteCodeSnippet[]
  local new_snippets = {}
  for _, hunk in ipairs(patch) do
    local start_a, count_a, start_b, count_b = unpack(hunk)
    ---@type AvanteCodeSnippet
    local new_snippet = {
      range = {
        count_a > 0 and start_line + start_a - 1 or start_line + start_a,
        start_line + start_a + math.max(count_a, 1) - 2,
      },
      content = table.concat(vim.list_slice(snippet_lines, start_b, start_b + count_b - 1), "\n"),
      lang = snippet.lang,
      explanation = snippet.explanation,
      start_line_in_response_buf = snippet.start_line_in_response_buf,
      end_line_in_response_buf = snippet.end_line_in_response_buf,
      filepath = snippet.filepath,
    }
    table.insert(new_snippets, new_snippet)
  end
  return new_snippets
end

---@param filepath string
---@param snippets AvanteCodeSnippet[]
---@return table<string, AvanteCodeSnippet[]>
function Sidebar:minimize_snippets(filepath, snippets)
  local original_lines = {}

  local original_lines_ = Utils.read_file_from_buf_or_disk(filepath)
  if original_lines_ then original_lines = original_lines_ end

  local results = {}

  for _, snippet in ipairs(snippets) do
    local new_snippets = minimize_snippet(original_lines, snippet)
    if new_snippets then
      for _, new_snippet in ipairs(new_snippets) do
        table.insert(results, new_snippet)
      end
    end
  end

  return results
end

function Sidebar:retry_user_request()
  local block = self:get_current_user_request_block()
  if not block then return end
  self:handle_submit(block.content)
end

function Sidebar:handle_expand_message(message_uuid, expanded)
  Utils.debug("handle_expand_message", message_uuid, expanded)
  self.expanded_message_uuids[message_uuid] = expanded
  self._history_cache_invalidated = true
  local old_scroll = self.scroll
  self.scroll = false
  self:update_content("")
  self.scroll = old_scroll
  vim.defer_fn(function()
    local cursor_line = api.nvim_win_get_cursor(self.containers.result.winid)[1]
    local positions = self.tool_message_positions[message_uuid]
    if positions then
      local skip_line_count = self.skip_line_count or 0
      if cursor_line > positions[2] + skip_line_count then
        api.nvim_win_set_cursor(self.containers.result.winid, { positions[2] + skip_line_count, 0 })
      end
    end
  end, 100)
end

---@private
function Sidebar:edit_user_request()
  local block = self:get_current_user_request_block()
  if not block then return end

  if Utils.is_valid_container(self.containers.input) then
    local lines = vim.split(block.content, "\n")
    api.nvim_buf_set_lines(self.containers.input.bufnr, 0, -1, false, lines)
    api.nvim_set_current_win(self.containers.input.winid)
    api.nvim_win_set_cursor(self.containers.input.winid, { 1, #lines > 0 and #lines[1] or 0 })
  end
end

---@param current_cursor boolean
---@private
function Sidebar:apply(current_cursor)
  local response, response_start_line = self:get_content_between_separators()
  local all_snippets_map = extract_code_snippets_map(response)
  ---@type table<string, AvanteCodeSnippet[]>
  local selected_snippets_map = {}
  if current_cursor then
    if self.containers.result and self.containers.result.winid then
      local cursor_line = Utils.get_cursor_pos(self.containers.result.winid)
      for filepath, snippets in pairs(all_snippets_map) do
        for _, snippet in ipairs(snippets) do
          if
            cursor_line >= snippet.start_line_in_response_buf + response_start_line - 1
            and cursor_line <= snippet.end_line_in_response_buf + response_start_line - 1
          then
            selected_snippets_map[filepath] = { snippet }
            break
          end
        end
      end
    end
  else
    selected_snippets_map = all_snippets_map
  end

  vim.defer_fn(function()
    local Diff = require("avante.diff")
    api.nvim_set_current_win(self.code.winid)
    for filepath, snippets in pairs(selected_snippets_map) do
      if Config.behaviour.minimize_diff then snippets = self:minimize_snippets(filepath, snippets) end
      local bufnr = Utils.open_buffer(filepath)
      vim.fn.mkdir(vim.fs.dirname(vim.fs.abspath(filepath)), "p")
      insert_conflict_contents(bufnr, snippets)
      local function process(winid)
        api.nvim_set_current_win(winid)
        vim.cmd("noautocmd stopinsert")
        Diff.add_visited_buffer(bufnr)
        Diff.process(bufnr)
        api.nvim_win_set_cursor(winid, { 1, 0 })
        vim.defer_fn(function()
          Diff.find_next(Config.windows.ask.focus_on_apply)
          vim.cmd("normal! zz")
        end, 100)
      end
      local winid = Utils.get_winid(bufnr)
      if winid then
        process(winid)
      else
        api.nvim_create_autocmd("BufWinEnter", {
          group = self.augroup,
          buffer = bufnr,
          once = true,
          callback = function()
            local winid_ = Utils.get_winid(bufnr)
            if winid_ then process(winid_) end
          end,
        })
      end
    end
  end, 10)
end

local buf_options = {
  modifiable = false,
  swapfile = false,
  buftype = "nofile",
}

local base_win_options = {
  winfixbuf = true,
  spell = false,
  signcolumn = "no",
  number = false,
  relativenumber = false,
  winfixwidth = true,
  list = false,
  linebreak = true,
  breakindent = true,
  wrap = false,
  fillchars = "eob: ",
  winhighlight = "CursorLine:Normal,CursorColumn:Normal,WinSeparator:"
    .. Highlights.AVANTE_SIDEBAR_WIN_SEPARATOR
    .. ",Normal:"
    .. Highlights.AVANTE_SIDEBAR_NORMAL,
  winbar = "",
  statusline = vim.o.laststatus == 0 and " " or "",
}

---Sets 'winbar' for any sidebar container
---If `windows.sidebar_header.include_model` is set, the bar will show the currently selected model
---@param header_text string Leftmost default string
---@param opts table?
---When include_model is set, in ACP mode, model will be rendered as "provider | mode | model"
---@param winid integer
---@param bufnr integer
---@param hl string
---@param reverse_hl string
function Sidebar:render_header(winid, bufnr, header_text, hl, reverse_hl, opts)
  opts = vim.tbl_extend("force", { include_model = false }, opts or {})
  if not Config.windows.sidebar_header.enabled then return end
  if not bufnr or not api.nvim_buf_is_valid(bufnr) then return end

  ---@param text string
  ---@param highlight string
  ---@return string
  local function format_segment(text, highlight) return "%#" .. highlight .. "#" .. text end

  ---@type string?
  local model_name = nil
  if opts.include_model and Config.windows.sidebar_header.include_model then
    if Api.is_acp_provider() then
      local parts = { Config.provider }
      for _, category in ipairs({ "mode", "model" }) do
        for _, opt in ipairs(get_acp_config_options(self.acp_client, Config.provider)) do
          if opt.category == category then table.insert(parts, opt.currentValue) end
        end
      end
      model_name = table.concat(parts, " | ")
    else
      model_name = Config.provider .. " | " .. (Config.providers[Config.provider].model or "")
    end
  end

  if Config.windows.sidebar_header.rounded then
    if header_text ~= "" then
      header_text = format_segment(Utils.icon("", "『"), reverse_hl)
        .. format_segment(header_text, hl)
        .. format_segment(Utils.icon("", "』"), reverse_hl)
    end

    if model_name and model_name ~= "" then
      header_text = header_text
        .. (header_text ~= "" and " " or "")
        .. format_segment(Utils.icon("", "『"), reverse_hl)
        .. format_segment(model_name, hl)
        .. format_segment(Utils.icon("", "』"), reverse_hl)
    end
  else
    if header_text ~= "" then header_text = format_segment(" " .. header_text .. " ", hl) end
    if model_name and model_name ~= "" then
      header_text = header_text .. format_segment(" " .. model_name .. " ", hl)
    end
  end

  ---@type string
  local winbar_text
  if Config.windows.sidebar_header.align == "left" then
    winbar_text = header_text .. "%=" .. format_segment("", Highlights.AVANTE_SIDEBAR_WIN_HORIZONTAL_SEPARATOR)
  elseif Config.windows.sidebar_header.align == "center" then
    winbar_text = format_segment("%=", Highlights.AVANTE_SIDEBAR_WIN_HORIZONTAL_SEPARATOR)
      .. header_text
      .. format_segment("%=", Highlights.AVANTE_SIDEBAR_WIN_HORIZONTAL_SEPARATOR)
  elseif Config.windows.sidebar_header.align == "right" then
    winbar_text = format_segment("%=", Highlights.AVANTE_SIDEBAR_WIN_HORIZONTAL_SEPARATOR) .. header_text
  end

  api.nvim_set_option_value("winbar", winbar_text, { win = winid })
end

---@see render_header
function Sidebar:render_result_header()
  if not Utils.is_valid_container(self.containers.result) then return end
  self:render_header(
    self.containers.result.winid,
    self.containers.result.bufnr,
    "",
    Highlights.TITLE,
    Highlights.REVERSED_TITLE,
    { include_model = Config.windows.sidebar_header.include_model }
  )
end

---@param ask? boolean
function Sidebar:render_input(ask)
  if ask == nil then ask = true end
  if not Utils.is_valid_container(self.containers.input) then return end

  local header_text = string.format(
    "%s%s (" .. Config.mappings.sidebar.switch_windows .. ": switch focus)",
    Utils.icon("󱜸 "),
    ask and "Ask" or "Chat with"
  )

  if self.code.selection ~= nil then
    header_text = string.format(
      "%s%s (%d:%d) (%s: switch focus)",
      Utils.icon("󱜸 "),
      ask and "Ask" or "Chat with",
      self.code.selection.range.start.lnum,
      self.code.selection.range.finish.lnum,
      Config.mappings.sidebar.switch_windows
    )
  end

  self:render_header(
    self.containers.input.winid,
    self.containers.input.bufnr,
    header_text,
    Highlights.THIRD_TITLE,
    Highlights.REVERSED_THIRD_TITLE
  )
end

---@private
function Sidebar:render_selected_code()
  if not self.code.selection then return end
  if not Utils.is_valid_container(self.containers.selected_code) then return end

  local count = Utils.count_lines(self.code.selection.content)
  local max_shown = api.nvim_win_get_height(self.containers.selected_code.winid)
  if Config.windows.sidebar_header.enabled then max_shown = max_shown - 1 end

  local header_text = Utils.icon(" ") .. "Selected Code"
  if max_shown < count then header_text = string.format("%s (%d/%d lines)", header_text, max_shown, count) end

  self:render_header(
    self.containers.selected_code.winid,
    self.containers.selected_code.bufnr,
    header_text,
    Highlights.SUBTITLE,
    Highlights.REVERSED_SUBTITLE
  )
end

---@private
function Sidebar:bind_apply_key()
  if self.containers.result then
    vim.keymap.set(
      "n",
      Config.mappings.sidebar.apply_cursor,
      function() self:apply(true) end,
      { buffer = self.containers.result.bufnr, noremap = true, silent = true }
    )
  end
end

---@private
function Sidebar:unbind_apply_key()
  if self.containers.result then
    pcall(vim.keymap.del, "n", Config.mappings.sidebar.apply_cursor, { buffer = self.containers.result.bufnr })
  end
end

---@private
function Sidebar:bind_retry_user_request_key()
  if self.containers.result then
    vim.keymap.set(
      "n",
      Config.mappings.sidebar.retry_user_request,
      function() self:retry_user_request() end,
      { buffer = self.containers.result.bufnr, noremap = true, silent = true }
    )
  end
end

---@private
function Sidebar:unbind_retry_user_request_key()
  if self.containers.result then
    pcall(vim.keymap.del, "n", Config.mappings.sidebar.retry_user_request, { buffer = self.containers.result.bufnr })
  end
end

function Sidebar:bind_expand_tool_use_key(message_uuid)
  if self.containers.result then
    local expanded = self.expanded_message_uuids[message_uuid]
    vim.keymap.set(
      "n",
      Config.mappings.sidebar.expand_tool_use,
      function() self:handle_expand_message(message_uuid, not expanded) end,
      { buffer = self.containers.result.bufnr, noremap = true, silent = true }
    )
  end
end

function Sidebar:unbind_expand_tool_use_key()
  if self.containers.result then
    pcall(vim.keymap.del, "n", Config.mappings.sidebar.expand_tool_use, { buffer = self.containers.result.bufnr })
  end
end

function Sidebar:bind_edit_user_request_key()
  if self.containers.result then
    vim.keymap.set(
      "n",
      Config.mappings.sidebar.edit_user_request,
      function() self:edit_user_request() end,
      { buffer = self.containers.result.bufnr, noremap = true, silent = true }
    )
  end
end

function Sidebar:unbind_edit_user_request_key()
  if self.containers.result then
    pcall(vim.keymap.del, "n", Config.mappings.sidebar.edit_user_request, { buffer = self.containers.result.bufnr })
  end
end

function Sidebar:render_tool_use_control_buttons()
  -- may run from a scheduled callback after the sidebar was closed
  if not Utils.is_valid_container(self.containers.result, true) then return end

  local function show_current_tool_use_control_buttons()
    if self.current_tool_use_extmark_id then
      api.nvim_buf_del_extmark(
        self.containers.result.bufnr,
        TOOL_MESSAGE_KEYBINDING_NAMESPACE,
        self.current_tool_use_extmark_id
      )
    end

    local message_uuid, positions = self:get_current_tool_use_message_uuid()
    if not message_uuid then return end

    local expanded = self.expanded_message_uuids[message_uuid]
    local skip_line_count = self.skip_line_count or 0

    self.current_tool_use_extmark_id = api.nvim_buf_set_extmark(
      self.containers.result.bufnr,
      TOOL_MESSAGE_KEYBINDING_NAMESPACE,
      skip_line_count + positions[1] + 2,
      -1,
      {
        virt_text = {
          {
            string.format(" [%s: %s] ", Config.mappings.sidebar.expand_tool_use, expanded and "Collapse" or "Expand"),
            "AvanteInlineHint",
          },
        },
        virt_text_pos = "right_align",
        hl_group = "AvanteInlineHint",
        priority = PRIORITY,
      }
    )
  end
  local current_tool_use_message_uuid = self:get_current_tool_use_message_uuid()
  if current_tool_use_message_uuid then
    show_current_tool_use_control_buttons()
    self:bind_expand_tool_use_key(current_tool_use_message_uuid)
  else
    api.nvim_buf_clear_namespace(self.containers.result.bufnr, TOOL_MESSAGE_KEYBINDING_NAMESPACE, 0, -1)
    self:unbind_expand_tool_use_key()
  end
end

---@param codeblocks AvanteCodeblock[]
function Sidebar:bind_sidebar_keys(codeblocks)
  ---@param direction "next" | "prev"
  local function jump_to_codeblock(direction)
    local cursor_line = api.nvim_win_get_cursor(self.containers.result.winid)[1]
    ---@type AvanteCodeblock?
    local target_block

    if direction == "next" then
      for _, block in ipairs(codeblocks) do
        if block.start_line > cursor_line then
          target_block = block
          break
        end
      end
      if not target_block and #codeblocks > 0 then target_block = codeblocks[1] end
    elseif direction == "prev" then
      for i = #codeblocks, 1, -1 do
        if codeblocks[i].end_line < cursor_line then
          target_block = codeblocks[i]
          break
        end
      end
      if not target_block and #codeblocks > 0 then target_block = codeblocks[#codeblocks] end
    end

    if target_block then
      api.nvim_win_set_cursor(self.containers.result.winid, { target_block.start_line, 0 })
      vim.cmd("normal! zz")
    else
      Utils.error("No codeblock found")
    end
  end

  ---@param direction "next" | "prev"
  local function jump_to_prompt(direction)
    local current_request_block = self:get_current_user_request_block()
    local current_line = Utils.get_cursor_pos(self.containers.result.winid)
    if not current_request_block then
      Utils.error("No prompt found")
      return
    end
    if
      (current_request_block.start_line > current_line and direction == "next")
      or (current_request_block.end_line < current_line and direction == "prev")
    then
      api.nvim_win_set_cursor(self.containers.result.winid, { current_request_block.start_line, 0 })
      return
    end
    local start_search_line = current_line
    local result_lines = Utils.get_buf_lines(0, -1, self.containers.result.bufnr)
    local end_search_line = direction == "next" and #result_lines or 1
    local step = direction == "next" and 1 or -1
    ---@type integer|nil
    local query_pos
    for i = start_search_line, end_search_line, step do
      local result_line = result_lines[i]
      if result_line == RESP_SEPARATOR then
        query_pos = direction == "next" and i + 1 or i - 1
        break
      end
    end
    if not query_pos then
      Utils.error("No other prompt found " .. (direction == "next" and "below" or "above"))
      return
    end
    current_request_block = self:get_current_user_request_block(query_pos)
    if not current_request_block then
      Utils.error("No prompt found")
      return
    end
    api.nvim_win_set_cursor(self.containers.result.winid, { current_request_block.start_line, 0 })
  end

  vim.keymap.set(
    "n",
    Config.mappings.sidebar.apply_all,
    function() self:apply(false) end,
    { buffer = self.containers.result.bufnr, noremap = true, silent = true }
  )
  vim.keymap.set(
    "n",
    Config.mappings.jump.next,
    function() jump_to_codeblock("next") end,
    { buffer = self.containers.result.bufnr, noremap = true, silent = true }
  )
  vim.keymap.set(
    "n",
    Config.mappings.jump.prev,
    function() jump_to_codeblock("prev") end,
    { buffer = self.containers.result.bufnr, noremap = true, silent = true }
  )
  vim.keymap.set(
    "n",
    Config.mappings.sidebar.next_prompt,
    function() jump_to_prompt("next") end,
    { buffer = self.containers.result.bufnr, noremap = true, silent = true }
  )
  vim.keymap.set(
    "n",
    Config.mappings.sidebar.prev_prompt,
    function() jump_to_prompt("prev") end,
    { buffer = self.containers.result.bufnr, noremap = true, silent = true }
  )
end

function Sidebar:unbind_sidebar_keys()
  if Utils.is_valid_container(self.containers.result) then
    pcall(vim.keymap.del, "n", Config.mappings.sidebar.apply_all, { buffer = self.containers.result.bufnr })
    pcall(vim.keymap.del, "n", Config.mappings.jump.next, { buffer = self.containers.result.bufnr })
    pcall(vim.keymap.del, "n", Config.mappings.jump.prev, { buffer = self.containers.result.bufnr })
  end
end

---@param opts AskOptions
function Sidebar:on_mount(opts)
  self:setup_window_navigation(self.containers.result)

  -- Add keymap to add current buffer while sidebar is open
  if Config.behaviour.auto_set_keymaps and Config.mappings.files and Config.mappings.files.add_current then
    vim.keymap.set("n", Config.mappings.files.add_current, function()
      if self:is_open() and self.file_selector:add_current_buffer() then
        vim.notify("Added current buffer to file selector", vim.log.levels.DEBUG, { title = "Avante" })
      else
        vim.notify("Failed to add current buffer", vim.log.levels.WARN, { title = "Avante" })
      end
    end, {
      desc = "avante: add current buffer to file selector",
      noremap = true,
      silent = true,
    })
  end

  api.nvim_set_option_value("wrap", Config.windows.wrap, { win = self.containers.result.winid })

  local current_apply_extmark_id = nil

  ---@param block AvanteCodeblock
  local function show_apply_button(block)
    if current_apply_extmark_id then
      api.nvim_buf_del_extmark(self.containers.result.bufnr, CODEBLOCK_KEYBINDING_NAMESPACE, current_apply_extmark_id)
    end

    current_apply_extmark_id = api.nvim_buf_set_extmark(
      self.containers.result.bufnr,
      CODEBLOCK_KEYBINDING_NAMESPACE,
      block.start_line - 1,
      -1,
      {
        virt_text = {
          {
            string.format(
              " [<%s>: apply this, <%s>: apply all] ",
              Config.mappings.sidebar.apply_cursor,
              Config.mappings.sidebar.apply_all
            ),
            "AvanteInlineHint",
          },
        },
        virt_text_pos = "right_align",
        hl_group = "AvanteInlineHint",
        priority = PRIORITY,
      }
    )
  end

  local current_user_request_block_extmark_id = nil

  local function show_user_request_block_control_buttons()
    if current_user_request_block_extmark_id then
      api.nvim_buf_del_extmark(
        self.containers.result.bufnr,
        USER_REQUEST_BLOCK_KEYBINDING_NAMESPACE,
        current_user_request_block_extmark_id
      )
    end

    local block = self:get_current_user_request_block()
    if not block then return end

    current_user_request_block_extmark_id = api.nvim_buf_set_extmark(
      self.containers.result.bufnr,
      USER_REQUEST_BLOCK_KEYBINDING_NAMESPACE,
      block.start_line - 1,
      -1,
      {
        virt_text = {
          {
            string.format(
              " [<%s>: retry, <%s>: edit] ",
              Config.mappings.sidebar.retry_user_request,
              Config.mappings.sidebar.edit_user_request
            ),
            "AvanteInlineHint",
          },
        },
        virt_text_pos = "right_align",
        hl_group = "AvanteInlineHint",
        priority = PRIORITY,
      }
    )
  end

  ---@type AvanteCodeblock[]
  local codeblocks = {}

  api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
    group = self.augroup,
    buffer = self.containers.result.bufnr,
    callback = function(ev)
      self:render_tool_use_control_buttons()

      local in_codeblock = is_cursor_in_codeblock(codeblocks)

      if in_codeblock then
        show_apply_button(in_codeblock)
        self:bind_apply_key()
      else
        api.nvim_buf_clear_namespace(ev.buf, CODEBLOCK_KEYBINDING_NAMESPACE, 0, -1)
        self:unbind_apply_key()
      end

      local in_user_request_block = self:is_cursor_in_user_request_block()
      if in_user_request_block then
        show_user_request_block_control_buttons()
        self:bind_retry_user_request_key()
        self:bind_edit_user_request_key()
      else
        api.nvim_buf_clear_namespace(ev.buf, USER_REQUEST_BLOCK_KEYBINDING_NAMESPACE, 0, -1)
        self:unbind_retry_user_request_key()
        self:unbind_edit_user_request_key()
      end
    end,
  })

  if self.code.bufnr and api.nvim_buf_is_valid(self.code.bufnr) then
    api.nvim_create_autocmd({ "BufEnter", "BufWritePost" }, {
      group = self.augroup,
      buffer = self.containers.result.bufnr,
      callback = function(ev)
        codeblocks = parse_codeblocks(ev.buf)
        self:bind_sidebar_keys(codeblocks)
      end,
    })

    api.nvim_create_autocmd("User", {
      group = self.augroup,
      pattern = VIEW_BUFFER_UPDATED_PATTERN,
      callback = function()
        if not Utils.is_valid_container(self.containers.result) then return end
        codeblocks = parse_codeblocks(self.containers.result.bufnr)
        self:bind_sidebar_keys(codeblocks)
      end,
    })
  end

  api.nvim_create_autocmd("BufLeave", {
    group = self.augroup,
    buffer = self.containers.result.bufnr,
    callback = function() self:unbind_sidebar_keys() end,
  })

  self:render_result_header()
  self:render_input(opts.ask)
  self:render_selected_code()

  if self.containers.selected_code ~= nil then
    local selected_code_buf = self.containers.selected_code.bufnr
    if selected_code_buf ~= nil then
      if self.code.selection ~= nil then
        Utils.unlock_buf(selected_code_buf)
        local lines = vim.split(self.code.selection.content, "\n")
        api.nvim_buf_set_lines(selected_code_buf, 0, -1, false, lines)
        Utils.lock_buf(selected_code_buf)
      end
      if self.code.bufnr and api.nvim_buf_is_valid(self.code.bufnr) then
        local ts_ok, ts_highlighter = pcall(require, "vim.treesitter.highlighter")
        if ts_ok and ts_highlighter.active[self.code.bufnr] then
          -- Treesitter highlighting is active in the code buffer, activate it
          -- it in code selection buffer as well.
          local filetype = vim.bo[self.code.bufnr].filetype
          local lang = vim.treesitter.language.get_lang(filetype or "")
          if lang and lang ~= "" then vim.treesitter.start(selected_code_buf, lang) end
        end
        -- Try the old syntax highlighting
        local syntax = api.nvim_get_option_value("syntax", { buf = self.code.bufnr })
        if syntax and syntax ~= "" then api.nvim_set_option_value("syntax", syntax, { buf = selected_code_buf }) end
      end
    end
  end

  api.nvim_create_autocmd("BufEnter", {
    group = self.augroup,
    buffer = self.containers.result.bufnr,
    callback = function()
      if Config.behaviour.auto_focus_sidebar then
        self:focus()
        if Utils.is_valid_container(self.containers.input, true) then
          api.nvim_set_current_win(self.containers.input.winid)
          vim.defer_fn(function()
            if
              Config.windows.ask.start_insert
              and Utils.is_valid_container(self.containers.input, true)
              and api.nvim_get_current_win() == self.containers.input.winid
            then
              vim.cmd("noautocmd startinsert!")
            end
          end, 300)
        end
      end
      return true
    end,
  })

  for _, container in pairs(self.containers) do
    if container.mount and container.bufnr and api.nvim_buf_is_valid(container.bufnr) then
      Utils.mark_as_sidebar_buffer(container.bufnr)
    end
  end
end

--- Given a desired container name, returns the window ID of the first valid container
--- situated above it in the sidebar's order.
---@param container_name string The name of the container to start searching from.
---@return integer|nil The window ID of the previous valid container, or nil.
function Sidebar:get_split_candidate(container_name)
  local start_index = 0
  for i, name in ipairs(SIDEBAR_CONTAINERS) do
    if name == container_name then
      start_index = i
      break
    end
  end

  if start_index > 1 then
    for i = start_index - 1, 1, -1 do
      local container = self.containers[SIDEBAR_CONTAINERS[i]]
      if container and Utils.is_valid_container(container, true) then return container.winid end
    end
  end
  return nil
end

---Cycles focus over sidebar components.
---@param direction "next" | "previous"
function Sidebar:switch_window_focus(direction)
  local current_winid = vim.api.nvim_get_current_win()
  local current_index = nil
  local ordered_winids = {}

  for _, name in ipairs(SIDEBAR_CONTAINERS) do
    local container = self.containers[name]
    if container and container.winid then
      table.insert(ordered_winids, container.winid)
      if container.winid == current_winid then current_index = #ordered_winids end
    end
  end

  if current_index and #ordered_winids > 1 then
    ---@type integer
    local next_index
    if direction == "next" then
      next_index = (current_index % #ordered_winids) + 1
    elseif direction == "previous" then
      next_index = current_index - 1
      if next_index < 1 then next_index = #ordered_winids end
    else
      error("Invalid 'direction' parameter: " .. direction)
    end

    vim.api.nvim_set_current_win(ordered_winids[next_index])
  end
end

---Sets up focus switching shortcuts for a sidebar component
---@param container NuiSplit
function Sidebar:setup_window_navigation(container)
  local buf = api.nvim_win_get_buf(container.winid)
  vim.keymap.set(
    { "n", "i" },
    "<Plug>(AvanteSidebarSwitchWindow)",
    function() self:switch_window_focus("next") end,
    { buffer = buf, noremap = true, silent = true, nowait = true }
  )
  vim.keymap.set(
    { "n", "i" },
    "<Plug>(AvanteSidebarReverseSwitchWindow)",
    function() self:switch_window_focus("previous") end,
    { buffer = buf, noremap = true, silent = true, nowait = true }
  )
  Utils.safe_keymap_set(
    { "n", "i" },
    Config.mappings.sidebar.switch_windows,
    "<Plug>(AvanteSidebarSwitchWindow)",
    { buffer = buf, noremap = true, silent = true, nowait = true }
  )
  Utils.safe_keymap_set(
    { "n", "i" },
    Config.mappings.sidebar.reverse_switch_windows,
    "<Plug>(AvanteSidebarReverseSwitchWindow)",
    { buffer = buf, noremap = true, silent = true, nowait = true }
  )
end

---Closes extra windows that are showing a sidebar container's buffer.
---
---Another plugin's VimResized handler can rebalance splits while our containers are
---open (`tabdo wincmd =` in LazyVim, FastFold, tmux/kitty pane resizes), which may
---leave a second window bound to the same container buffer: a duplicated "Ask" panel
---or a second copy of the conversation. Only surplus windows are closed; buffers are
---left alone so focus and any unsent draft survive.
---@private
function Sidebar:close_duplicate_container_windows()
  for _, name in ipairs(SIDEBAR_CONTAINERS) do
    local container = self.containers[name]
    if container and container.bufnr and api.nvim_buf_is_valid(container.bufnr) then
      -- keep the window holding focus when there is one, otherwise the cursor jumps
      local curwin = api.nvim_get_current_win()
      local keep = nil
      if api.nvim_win_is_valid(curwin) and api.nvim_win_get_buf(curwin) == container.bufnr then
        keep = curwin
      elseif container.winid ~= nil and api.nvim_win_is_valid(container.winid) then
        keep = container.winid
      end
      for _, win in ipairs(api.nvim_list_wins()) do
        if api.nvim_win_get_buf(win) == container.bufnr and win ~= keep then
          if keep == nil then
            keep = win
          else
            pcall(api.nvim_win_close, win, true)
          end
        end
      end
      container.winid = keep
    end
  end
end

---Records the geometry avante just built, so a later resize can restore exactly this
---instead of re-deriving sizes that nvim may have clamped differently when mounting.
---@private
function Sidebar:record_container_geometry()
  self.container_geometry = {}
  for _, name in ipairs(SIDEBAR_CONTAINERS) do
    local container = self.containers[name]
    if Utils.is_valid_container(container, true) then
      self.container_geometry[name] = {
        height = api.nvim_win_get_height(container.winid),
        width = api.nvim_win_get_width(container.winid),
      }
    end
  end
end

---Which sidebar panel, if any, currently holds focus. Compares buffers rather than
---window ids because a rebalance may hand focus to a duplicate of a panel.
---@private
---@return string | nil container name
function Sidebar:focused_container_name()
  local curwin = api.nvim_get_current_win()
  if not api.nvim_win_is_valid(curwin) then return self.last_focused_container end
  local curbuf = api.nvim_win_get_buf(curwin)
  for _, name in ipairs(SIDEBAR_CONTAINERS) do
    local container = self.containers[name]
    if container and container.bufnr == curbuf then
      self.last_focused_container = name
      return name
    end
  end
  return nil
end

---@param name string container name
---@return { height: integer, width: integer } | nil
function Sidebar:get_container_geometry(name) return self.container_geometry and self.container_geometry[name] or nil end

---Whether the sidebar still differs from the geometry avante built.
---@private
---@return boolean
function Sidebar:layout_is_broken()
  if not self:is_open() then return false end

  for _, name in ipairs(SIDEBAR_CONTAINERS) do
    local container = self.containers[name]
    if container and container.bufnr and api.nvim_buf_is_valid(container.bufnr) then
      for _, win in ipairs(api.nvim_list_wins()) do
        if api.nvim_win_get_buf(win) == container.bufnr and win ~= container.winid then return true end
      end
    end
  end

  if self.is_in_full_view then return false end

  -- a one line difference is nvim rounding the layout, not a broken sidebar
  local vertical = self:get_layout() == "vertical"
  for _, name in ipairs(SIDEBAR_CONTAINERS) do
    local container, want = self.containers[name], self:get_container_geometry(name)
    if want and Utils.is_valid_container(container, true) then
      local height, width = api.nvim_win_get_height(container.winid), api.nvim_win_get_width(container.winid)
      if vertical then
        if name ~= "result" and math.abs(height - want.height) > 1 then return true end
      elseif math.abs(width - want.width) > 1 then
        return true
      end
    end
  end

  return false
end

---Re-asserts the container geometry that nvim redistributed during a resize. Cheap,
---in-place and non-destructive, so it is attempted before considering a rebuild.
---@private
function Sidebar:restore_container_layout()
  if not self:is_open() or self.is_in_full_view then return end

  local vertical = self:get_layout() == "vertical"

  -- size the small panels first so the result container absorbs the remainder
  for i = #SIDEBAR_CONTAINERS, 1, -1 do
    local name = SIDEBAR_CONTAINERS[i]
    if name ~= "result" then
      local container, want = self.containers[name], self:get_container_geometry(name)
      if want and Utils.is_valid_container(container, true) then
        if vertical then
          pcall(api.nvim_win_set_height, container.winid, want.height)
        else
          pcall(api.nvim_win_set_width, container.winid, want.width)
        end
      end
    end
  end
end

---Rebuilds the sidebar in place: rebalancing can leave the container column nested,
---after which nvim silently ignores nvim_win_set_height() for the panels, so closing
---and re-rendering is the only way back to the configured geometry. Focus and any
---draft the user is still typing are preserved, and overlapping requests coalesce.
---@private
---@param restore_focus_to? string panel to hand focus back to even if nvim already moved it
function Sidebar:rebuild_layout(restore_focus_to)
  if not self:is_open() or self._rebuilding then return end
  self._rebuilding = true

  -- mirror the input verbatim, including an empty box, so a later rebuild cannot
  -- resurrect a draft the user has since deleted
  self.input_draft = self:get_input_value() or ""

  local focus_on = restore_focus_to or self:focused_container_name()

  -- the sidebar splits itself against the code window; when that is gone (closed,
  -- or replaced by another plugin) fall back to any non-sidebar window
  local code_win = self.code.winid
  if not api.nvim_win_is_valid(code_win) then
    code_win = nil
    for _, win in ipairs(api.nvim_tabpage_list_wins(self.id)) do
      if api.nvim_win_is_valid(win) and not self:is_sidebar_winid(win) then
        code_win = win
        break
      end
    end
  end

  if not code_win then
    self._rebuilding = false
    return
  end

  self:close({ goto_code_win = false })
  if not api.nvim_win_is_valid(code_win) then
    self._rebuilding = false
    return
  end

  self.code.winid = code_win
  if not api.nvim_buf_is_valid(self.code.bufnr) then self.code.bufnr = api.nvim_win_get_buf(code_win) end

  self:render({ show_logo = self.show_logo })

  if self.input_draft ~= "" then self:set_input_value(self.input_draft) end

  local focus_container = focus_on and self.containers[focus_on] or nil
  if focus_container and Utils.is_valid_container(focus_container, true) then
    if self:focused_container_name() == nil then pcall(api.nvim_set_current_win, focus_container.winid) end
  end

  self._rebuilding = false
end

function Sidebar:resize()
  local layout = self:get_layout()
  -- a resize must not move the cursor: remember which panel the user was in, as
  -- closing a container makes nvim park the cursor somewhere else
  local focused_panel = self:focused_container_name()

  for _, container in pairs(self.containers) do
    if container.winid and api.nvim_win_is_valid(container.winid) then
      if self.is_in_full_view then
        if layout == "vertical" then
          api.nvim_win_set_config(container.winid, { width = vim.o.columns - 1 })
        else
          api.nvim_win_set_config(container.winid, { height = vim.o.lines - 1 })
        end
      elseif layout == "vertical" then
        api.nvim_win_set_config(container.winid, { width = Config.get_window_width() })
      end
    end
  end

  self:render_result_header()
  self:render_input()
  self:render_selected_code()

  -- Other plugins handle VimResized too and may run after us, reshaping the
  -- container column into duplicated panels and redistributed heights. Repair in
  -- place once the event has settled, and rebuild only if that did not help: a
  -- rebuild is destructive, so it stays the last resort.
  vim.defer_fn(function() self:restore_container_layout() end, 50)

  vim.defer_fn(function()
    if self:layout_is_broken() then self:rebuild_layout(focused_panel) end
  end, 120)

  vim.defer_fn(function() vim.cmd("AvanteRefresh") end, 200)
end

function Sidebar:render_logo()
  local logo = require("avante.utils.logo")
  local logo_lines = vim.split(logo, "\n")
  local max_width = 30
  --- get editor width
  local editor_width = vim.api.nvim_win_get_width(self.containers.result.winid)
  local padding = math.max(0, math.floor((editor_width - max_width) / 2))
  Utils.unlock_buf(self.containers.result.bufnr)
  for i, line in ipairs(logo_lines) do
    --- center logo
    line = vim.trim(line)
    vim.api.nvim_buf_set_lines(self.containers.result.bufnr, i - 1, i, false, { string.rep(" ", padding) .. line })
    --- apply gradient color
    if line ~= "" then
      local hl_group = "AvanteLogoLine" .. i
      vim.api.nvim_buf_set_extmark(self.containers.result.bufnr, RESULT_BUF_HL_NAMESPACE, i - 1, padding, {
        end_col = padding + #line,
        hl_group = hl_group,
      })
    end
  end
  Utils.lock_buf(self.containers.result.bufnr)
  return #logo_lines
end

function Sidebar:toggle_code_window()
  -- Collect all windows that do not belong to the sidebar
  ---@type integer[]
  local winids = Utils.iter(api.nvim_tabpage_list_wins(self.id))
    :filter(function(winid) return not self:is_sidebar_winid(winid) end)
    :totable()

  if self.is_in_full_view then
    -- Transitioning to normal view: restore sizes of all non-sidebar windows
    for _, winid in ipairs(winids) do
      local old_size = self.win_size_store[winid]
      if old_size then
        api.nvim_win_set_config(winid, { width = old_size.width })
        api.nvim_win_set_config(winid, { height = old_size.height })
      end
    end
  else
    -- Transitioning to full view: hide all non-sidebar windows
    -- We need do this in 2 phases: first phase is to collect window sizes
    -- and 2nd phase is to actually maximize the sidebar. If we attempt to do
    -- everything is one pass sizes of windows may change in the process and
    -- we'll end up with a mess.
    self.win_size_store = {}
    for _, winid in ipairs(winids) do
      if Utils.is_floating_window(winid) then
        api.nvim_win_close(winid, true)
      else
        self.win_size_store[winid] = { width = api.nvim_win_get_width(winid), height = api.nvim_win_get_height(winid) }
      end
    end

    if self:get_layout() == "vertical" then
      api.nvim_win_set_config(self.code.winid, { width = 1 })
      api.nvim_win_set_config(self.containers.result.winid, { width = vim.o.columns - 1 })
    else
      api.nvim_win_set_config(self.containers.result.winid, { height = vim.o.lines })
    end
  end

  self.is_in_full_view = not self.is_in_full_view
end

--- Initialize the sidebar instance.
---@return avante.Sidebar The Sidebar instance.
function Sidebar:initialize()
  self.code.winid = api.nvim_get_current_win()
  self.code.bufnr = api.nvim_get_current_buf()
  self.code.selection = Utils.get_visual_selection_and_range()

  if not self.code.bufnr or not api.nvim_buf_is_valid(self.code.bufnr) then return self end

  -- check if the filetype of self.code.bufnr is disabled
  local buf_ft = api.nvim_get_option_value("filetype", { buf = self.code.bufnr })
  if vim.list_contains(Config.selector.exclude_auto_select, buf_ft) then return self end

  self.file_selector:reset()

  -- Only auto-add current file if configured to do so
  if Config.behaviour.auto_add_current_file then
    local buf_path = api.nvim_buf_get_name(self.code.bufnr)
    -- if the filepath is outside of the current working directory then we want the absolute path
    local filepath = Utils.filesystem.is_in_project(buf_path) and Utils.relative_path(buf_path) or buf_path
    Utils.debug("Sidebar:initialize adding buffer to file selector", buf_path)

    local stat = vim.uv.fs_stat(filepath)
    if stat == nil or stat.type == "file" then self.file_selector:add_selected_file(filepath) end
  end

  if self.is_generating then
    self:reload_chat_history()
  else
    self:reload_chat_history(HistoryStorage.get_latest_filename(self.code.bufnr, false))
  end

  return self
end

function Sidebar:is_focused_on_result()
  return self:is_open() and self.containers.result and self.containers.result.winid == api.nvim_get_current_win()
end

---Locates container object by its window ID
---@param winid integer
---@return NuiSplit|nil
function Sidebar:get_sidebar_window(winid)
  for _, container in pairs(self.containers) do
    if container.winid == winid then return container end
  end
end

---Checks if a window with given ID belongs to the sidebar
---@param winid integer
---@return boolean
function Sidebar:is_sidebar_winid(winid) return self:get_sidebar_window(winid) ~= nil end

---@return boolean
function Sidebar:should_auto_scroll()
  if not self.containers.result or not self.containers.result.winid then return false end
  if not api.nvim_win_is_valid(self.containers.result.winid) then return false end

  local win_height = api.nvim_win_get_height(self.containers.result.winid)
  local total_lines = api.nvim_buf_line_count(self.containers.result.bufnr)

  local topline = vim.fn.line("w0", self.containers.result.winid)

  local last_visible_line = topline + win_height - 1

  local is_scrolled_to_bottom = last_visible_line >= total_lines - 1

  return is_scrolled_to_bottom
end

Sidebar.throttled_update_content = Utils.throttle(function(self, ...)
  local args = { ... }
  self:update_content(unpack(args))
end, 50)

---@param content string concatenated content of the buffer
---@param opts? {focus?: boolean, scroll?: boolean, backspace?: integer, callback?: fun(): nil} whether to focus the result view
---@return avante.Sidebar?
function Sidebar:update_content(content, opts)
  if not Utils.is_valid_container(self.containers.result) then return end

  local should_auto_scroll = self:should_auto_scroll()

  opts = vim.tbl_deep_extend(
    "force",
    { focus = false, scroll = should_auto_scroll and self.scroll, callback = nil },
    opts or {}
  )

  ---@type avante.ui.Line[]
  local history_lines
  ---@type table<string, [integer, integer]>
  local tool_message_positions
  if not self._cached_history_lines or self._history_cache_invalidated then
    history_lines, tool_message_positions = self:get_history_lines(self.chat_history, self.show_logo)
    self.tool_message_positions = tool_message_positions
    self._cached_history_lines = history_lines
    self._history_cache_invalidated = false
  else
    history_lines = vim.deepcopy(self._cached_history_lines)
  end

  if content ~= nil and content ~= "" then
    table.insert(history_lines, Line:new({ { "" } }))
    for _, line in ipairs(vim.split(content, "\n")) do
      table.insert(history_lines, Line:new({ { line } }))
    end
  end

  -- Convert \(...\) to $...$ and standalone \[ and \] to $$ outside code fences.
  ---@type string?
  local fence_end_pattern
  ---@type integer?
  local math_start_line
  for i, line in ipairs(history_lines) do
    local text = tostring(line)
    local delimiter = vim.trim(text)
    ---@type string?
    local fence = text:match("^%s*(```+)") or text:match("^%s*(~~~+)")
    if fence_end_pattern then
      if text:match(fence_end_pattern) then fence_end_pattern = nil end
    elseif fence then
      fence_end_pattern = "^%s*" .. fence .. fence:sub(1, 1) .. "*%s*$"
      math_start_line = nil
    elseif delimiter == "\\[" then
      math_start_line = i
    elseif delimiter == "\\]" and math_start_line then
      local opening_line = tostring(history_lines[math_start_line]):gsub("\\%[", "$$")
      local closing_line = text:gsub("\\%]", "$$")
      history_lines[math_start_line] = Line:new({ { opening_line } })
      history_lines[i] = Line:new({ { closing_line } })
      math_start_line = nil
    else
      local normalized, replacements = text:gsub("\\%((.-)\\%)", "$%1$")
      if replacements > 0 then history_lines[i] = Line:new({ { normalized } }) end
    end
  end

  if not Utils.is_valid_container(self.containers.result) then return end

  self:clear_state()

  local skip_line_count = 0
  if self.show_logo then
    skip_line_count = self:render_logo()
    self.skip_line_count = skip_line_count
  end

  local bufnr = self.containers.result.bufnr
  Utils.unlock_buf(bufnr)

  Utils.update_buffer_lines(RESULT_BUF_HL_NAMESPACE, bufnr, self.old_result_lines, history_lines, skip_line_count)

  self.old_result_lines = history_lines

  Utils.lock_buf(bufnr)

  vim.defer_fn(function()
    if not Utils.is_valid_container(self.containers.result, true) then return end
    if self.permission_button_options and self.permission_handler then
      local cur_winid = api.nvim_get_current_win()
      if cur_winid == self.containers.result.winid then
        local line_count = api.nvim_buf_line_count(bufnr)
        api.nvim_win_set_cursor(cur_winid, { line_count - 3, 0 })
      end
    end
  end, 100)

  if opts.focus and not self:is_focused_on_result() then
    xpcall(function() api.nvim_set_current_win(self.containers.result.winid) end, function(err)
      Utils.debug("Failed to set current win:", err)
      return err
    end)
  end

  if opts.scroll then Utils.buf_scroll_to_end(bufnr) end

  if opts.callback then vim.schedule(opts.callback) end

  vim.schedule(function()
    if not Utils.is_valid_container(self.containers.result, true) then return end
    self:render_state()
    self:render_tool_use_control_buttons()
    vim.defer_fn(function() vim.cmd("redraw") end, 10)
  end)

  return self
end

---@param timestamp string|osdate
---@param provider string
---@param model string
---@param mode string?
---@param request string
---@param selected_filepaths string[]
---@param selected_code AvanteSelectedCode?
---@return string
local function render_chat_record_prefix(timestamp, provider, model, mode, request, selected_filepaths, selected_code)
  ---@type string
  local res
  local acp_provider = Config.acp_providers[provider]
  if acp_provider then
    res = "- Datetime: " .. timestamp .. "\n" .. "- ACP:      " .. provider
    if model and model ~= "" and model ~= "unknown" then res = res .. "\n" .. "- Model:    " .. model end
    if mode and mode ~= "" and mode ~= "unknown" then res = res .. "\n" .. "- Mode:     " .. mode end
  else
    provider = provider or "unknown"
    model = model or "unknown"
    res = "- Datetime: " .. timestamp .. "\n" .. "- Model:    " .. provider .. "/" .. model
  end
  if selected_filepaths ~= nil and #selected_filepaths > 0 then
    res = res .. "\n- Selected files:"
    for _, path in ipairs(selected_filepaths) do
      ---@type string
      res = res .. "\n  - " .. path
    end
  end
  if selected_code ~= nil then
    res = res
      .. "\n\n- Selected code: "
      .. "\n\n```"
      .. (selected_code.file_type or "")
      .. (selected_code.path and " " .. selected_code.path or "")
      .. "\n"
      .. selected_code.content
      .. "\n```"
  end

  return res .. "\n\n> " .. request:gsub("\n", "\n> "):gsub("([%w-_]+)%b[]", "`%0`")
end

local function calculate_config_window_position()
  local position = Config.windows.position
  if position == "smart" then
    -- get editor width
    local editor_width = vim.o.columns
    -- get editor height
    local editor_height = vim.o.lines * 3

    if editor_width > editor_height then
      position = "right"
    else
      position = "bottom"
    end
  end

  ---@cast position -"smart", -string
  return position
end

function Sidebar:get_layout()
  return vim.tbl_contains({ "left", "right" }, calculate_config_window_position()) and "vertical" or "horizontal"
end

---@param ctx table
---@param message avante.HistoryMessage
---@param messages avante.HistoryMessage[]
---@param ignore_record_prefix boolean | nil
---@return avante.ui.Line[]
function Sidebar:_get_message_lines(ctx, message, messages, ignore_record_prefix)
  local expanded = self.expanded_message_uuids[message.uuid]
  if message.visible == false then return {} end
  local lines = Render.message_to_lines(message, messages, expanded)
  if message.is_user_submission and not ignore_record_prefix then
    ctx.selected_filepaths = message.selected_filepaths
    local text = table.concat(
      vim.tbl_map(
        ---@param line avante.ui.Line
        ---@return string
        function(line) return tostring(line) end,
        lines
      ),
      "\n"
    )
    local prefix = render_chat_record_prefix(
      message.timestamp,
      message.provider,
      message.model,
      message.mode,
      text,
      message.selected_filepaths,
      message.selected_code
    )
    local res = {}
    for _, line_ in ipairs(vim.split(prefix, "\n")) do
      table.insert(res, Line:new({ { line_ } }))
    end
    return res
  end
  if message.message.role == "user" then
    local res = {}
    for _, line_ in ipairs(lines) do
      local sections = { { "# " } }
      sections = vim.list_extend(sections, line_.sections)
      table.insert(res, Line:new(sections))
    end
    return res
  end
  if message.message.role == "assistant" then
    if message.is_usage_summary or History.Helpers.is_tool_use_message(message) then return lines end
    local text = table.concat(
      vim.tbl_map(
        ---@param line avante.ui.Line
        ---@return string
        function(line) return tostring(line) end,
        lines
      ),
      "\n"
    )
    local transformed = transform_result_content(text, ctx.prev_filepath)
    ctx.prev_filepath = transformed.current_filepath
    local displayed_content = generate_display_content(transformed)
    local res = {}
    for _, line_ in ipairs(vim.split(displayed_content, "\n")) do
      table.insert(res, Line:new({ { line_ } }))
    end
    return res
  end
  return lines
end

---@type avante.LRUCache<string, avante.ui.Line[]>
local _message_to_lines_lru_cache = LRUCache:new(100)

---Get formatted conversation lines
---@param ctx table
---@param message avante.HistoryMessage
---@param messages avante.HistoryMessage[]
---@param ignore_record_prefix boolean | nil
---@return avante.ui.Line[]
function Sidebar:get_message_lines(ctx, message, messages, ignore_record_prefix)
  if message.is_usage_summary and not Config.behaviour.show_token_usage then return {} end
  local expanded = self.expanded_message_uuids[message.uuid]
  if message.state == "generating" or message.is_calling then
    local lines = self:_get_message_lines(ctx, message, messages, ignore_record_prefix)
    if self.permission_handler and self.permission_button_options then
      local ButtonGroupLine = require("avante.ui.button_group_line")
      local button_group_line = ButtonGroupLine:new(self.permission_button_options, {
        on_click = self.permission_handler,
        group_label = "Waiting for Confirmation... ",
      })
      table.insert(lines, Line:new({ { "" } }))
      table.insert(lines, button_group_line)
    end
    return lines
  end
  local text_len = 0
  local content = message.message.content
  if type(content) == "table" then
    for _, item in ipairs(content) do
      if type(item) == "string" then
        text_len = text_len + #item
      else
        for _, subitem in
          pairs(item --[[@as table<string, string|number|boolean|table|userdata>]])
        do
          if type(subitem) == "string" then text_len = text_len + #subitem end
        end
      end
    end
  elseif type(content) == "string" then
    text_len = #content
  end
  ---@type string
  local cache_key = message.uuid
    .. ":"
    .. message.state
    .. ":"
    .. tostring(text_len)
    .. ":"
    .. tostring(expanded == true)
  local cacheable = message.message.role ~= "assistant" or not History.Helpers.is_tool_use_message(message)
  local cached_lines = cacheable and _message_to_lines_lru_cache:get(cache_key)
  if cached_lines then return cached_lines end
  local lines = self:_get_message_lines(ctx, message, messages, ignore_record_prefix)
  --- trim suffix empty lines
  while #lines > 0 and tostring(lines[#lines]) == "" do
    table.remove(lines)
  end
  if cacheable then _message_to_lines_lru_cache:set(cache_key, lines) end
  return lines
end

---@param history avante.ChatHistory
---@param ignore_record_prefix boolean | nil
---@return avante.ui.Line[] history_lines
---@return table<string, [integer, integer]> tool_message_positions
function Sidebar:get_history_lines(history, ignore_record_prefix)
  local history_messages = History.get_history_messages(history)
  local ctx = {}
  ---@type avante.ui.Line[]
  local res = {}
  ---@type table<string, [integer, integer]>
  local tool_message_positions = {}
  local is_first_user_submission = true
  for _, message in ipairs(history_messages) do
    local lines = self:get_message_lines(ctx, message, history_messages, ignore_record_prefix)
    if #lines == 0 then goto continue end
    if message.is_user_submission then
      if not is_first_user_submission then
        if ignore_record_prefix then
          ---@type avante.ui.Line[]
          res = vim.list_extend(res, { Line:new({ { "" } }), Line:new({ { "" } }) })
        else
          res = vim.list_extend(res, { Line:new({ { "" } }), Line:new({ { RESP_SEPARATOR } }), Line:new({ { "" } }) })
        end
      end
      is_first_user_submission = false
    end
    if message.message.role == "assistant" and not message.just_for_display and tostring(lines[1]) ~= "" then
      table.insert(lines, 1, Line:new({ { "" } }))
      table.insert(lines, 1, Line:new({ { "" } }))
    end
    if History.Helpers.is_tool_use_message(message) then
      tool_message_positions[message.uuid] = { #res, #res + #lines }
    end
    res = vim.list_extend(res, lines)
    ::continue::
  end
  table.insert(res, Line:new({ { "" } }))
  table.insert(res, Line:new({ { "" } }))
  table.insert(res, Line:new({ { "" } }))
  return res, tool_message_positions
end

---@param message avante.HistoryMessage
---@param messages avante.HistoryMessage[]
---@param ctx table
---@return string | nil
local function render_message(message, messages, ctx)
  if message.visible == false then return nil end
  if message.is_usage_summary and not Config.behaviour.show_token_usage then return nil end
  local text = Render.message_to_text(message, messages)
  if text == "" then return nil end
  if message.is_user_submission then
    ctx.selected_filepaths = message.selected_filepaths
    local prefix = render_chat_record_prefix(
      message.timestamp,
      message.provider,
      message.model,
      message.mode,
      text,
      message.selected_filepaths,
      message.selected_code
    )
    return prefix
  end
  if message.message.role == "user" then
    local lines = vim.split(text, "\n")
    lines = Utils.iter(lines):map(function(line) return "> " .. line end):totable()
    text = table.concat(lines, "\n")
    return text
  end
  if message.message.role == "assistant" then
    local transformed = transform_result_content(text, ctx.prev_filepath)
    ctx.prev_filepath = transformed.current_filepath
    local displayed_content = generate_display_content(transformed)
    return displayed_content
  end
  return ""
end

---@param history avante.ChatHistory
---@return string
function Sidebar.render_history_content(history)
  local history_messages = History.get_history_messages(history)
  local ctx = {}
  ---@type string[][]
  local group = {}
  for _, message in ipairs(history_messages) do
    local text = render_message(message, history_messages, ctx)
    if text == nil then goto continue end
    if message.is_user_submission then table.insert(group, {}) end
    local last_item = group[#group]
    if last_item == nil then
      table.insert(group, {})
      last_item = group[#group]
    end
    if message.message.role == "assistant" and not message.just_for_display and text:sub(1, 2) ~= "\n\n" then
      text = "\n\n" .. text
    end
    table.insert(last_item, text)
    ::continue::
  end
  local pieces = {}
  for _, item in ipairs(group) do
    table.insert(pieces, table.concat(item, ""))
  end
  return table.concat(pieces, "\n\n" .. RESP_SEPARATOR .. "\n\n") .. "\n\n"
end

---@param filename? string
function Sidebar:update_content_with_history(filename)
  self:reload_chat_history(filename)
  self:render_result_header()
  self:update_content("")
end

---Reset chat history and stop the ACP client.
---The next ACP request starts a fresh agent process.
function Sidebar:reset_chat_history()
  self:stop_acp_client()
  self.chat_history = HistoryStorage.new(self.code.bufnr, self.chat_history_project_root)
  self.current_state = nil
  self.token_count = nil
  self.expanded_message_uuids = {}
  self.tool_message_positions = {}
  self.current_tool_use_extmark_id = nil
  self._history_cache_invalidated = true
  self:render_result_header()
  self:update_content("")
  self:create_todos_container()
  -- Provider switches reuse the input container, so refresh its history mappings.
  setup_prompt_logger(self.containers and self.containers.input)
end

---@param position? integer
---@return string, integer
function Sidebar:get_content_between_separators(position)
  local separator = RESP_SEPARATOR
  local cursor_line = position or Utils.get_cursor_pos()
  local lines = Utils.get_buf_lines(0, -1, self.containers.result.bufnr)
  ---@type integer?, integer?
  local start_line, end_line

  for i = cursor_line, 1, -1 do
    if lines[i] == separator then
      start_line = i + 1
      break
    end
  end
  start_line = start_line or 1

  for i = cursor_line, #lines do
    if lines[i] == separator then
      end_line = i - 1
      break
    end
  end
  end_line = end_line or #lines

  if lines[cursor_line] == separator then
    if cursor_line > 1 and lines[cursor_line - 1] ~= separator then
      end_line = cursor_line - 1
    elseif cursor_line < #lines and lines[cursor_line + 1] ~= separator then
      start_line = cursor_line + 1
    end
  end

  local content = table.concat(vim.list_slice(lines, start_line, end_line), "\n")
  return content, start_line
end

---@param sidebar avante.Sidebar
---@param stream_cancelled boolean
---@param callback fun(err: {message: string}?)
local function delete_acp_session(sidebar, stream_cancelled, callback)
  sidebar.acp_client_generation = sidebar.acp_client_generation + 1
  local client = sidebar.acp_client
  sidebar.acp_client = nil
  if not client then
    callback({ message = "ACP client is not connected; the remote session was not deleted" })
    return
  end

  if client.config then client.config.handlers = {} end

  local stopped = false
  local completed = false
  local function stop_client()
    if stopped then return end
    stopped = true
    pcall(client.stop, client)
  end

  local function finish(err)
    if completed then return end
    completed = true
    stop_client()
    callback(err)
  end

  local session_id = sidebar.chat_history.acp_session_id
  if not session_id or session_id == "" then
    finish(nil)
    return
  end

  if not stream_cancelled then pcall(client.cancel_session, client, session_id) end
  local function close_unsupported_session(delete_err)
    local ok = pcall(client.close_session, client, session_id, function() finish(delete_err) end)
    if not ok then finish(delete_err) end
  end
  local ok = pcall(client.delete_session, client, session_id, function(err)
    if err and err.kind == "unsupported" then
      close_unsupported_session(err)
    else
      finish(err)
    end
  end)
  if not ok then finish({ message = "Failed to delete ACP session" }) end
end

function Sidebar:clear_history(args, cb)
  self.current_state = nil
  local chat_history = self.chat_history
  if chat_history and next(chat_history) ~= nil then
    local code_bufnr = self.code.bufnr
    local history_project_root = self.chat_history_project_root
    local stream_cancelled = self.is_generating == true
    if stream_cancelled then Llm.cancel_inflight_request() end
    local function clear_local_history()
      chat_history._discarded = true
      local history_filepath = HistoryStorage.get_filepath(code_bufnr, chat_history.filename, history_project_root)
      if Utils.filesystem.exists(history_filepath) then
        HistoryStorage.delete(code_bufnr, chat_history.filename, history_project_root)
      end
      if self.chat_history == chat_history then
        self:reset_chat_history()
        self:update_content(
          "Chat history cleared",
          { focus = false, scroll = false, callback = function() self:focus_input() end }
        )
      end
      if cb then cb(args) end
    end

    local session_id = chat_history.acp_session_id
    if self.acp_client or (session_id and session_id ~= "") then
      delete_acp_session(self, stream_cancelled, function(err)
        if err then
          local message = type(err) == "table" and err.message or tostring(err)
          Utils.error("Couldn't clear ACP session: " .. (message or "unknown error"))
          return
        end
        clear_local_history()
      end)
    else
      clear_local_history()
    end
  else
    self:update_content(
      "Chat history is already empty",
      { focus = false, scroll = false, callback = function() self:focus_input() end }
    )
  end
end

function Sidebar:clear_state()
  if self.state_extmark_id and self.containers.result then
    pcall(api.nvim_buf_del_extmark, self.containers.result.bufnr, STATE_NAMESPACE, self.state_extmark_id)
  end
  self.state_extmark_id = nil
  self.state_spinner_idx = 1
  if self.state_timer then self.state_timer:stop() end
end

function Sidebar:render_state()
  if not Utils.is_valid_container(self.containers.result) then return end
  local current_state = self.current_state
  if not current_state then return end
  local lines = vim.api.nvim_buf_get_lines(self.containers.result.bufnr, 0, -1, false)
  if self.state_extmark_id then
    api.nvim_buf_del_extmark(self.containers.result.bufnr, STATE_NAMESPACE, self.state_extmark_id)
  end
  local spinner_chars = self.state_spinner_chars
  if self.current_state == "thinking" then spinner_chars = self.thinking_spinner_chars end
  local hl = "AvanteStateSpinnerGenerating"
  if self.current_state == "tool calling" then hl = "AvanteStateSpinnerToolCalling" end
  if self.current_state == "failed" then hl = "AvanteStateSpinnerFailed" end
  if self.current_state == "succeeded" then hl = "AvanteStateSpinnerSucceeded" end
  if self.current_state == "searching" then hl = "AvanteStateSpinnerSearching" end
  if self.current_state == "thinking" then hl = "AvanteStateSpinnerThinking" end
  if self.current_state == "compacting" then hl = "AvanteStateSpinnerCompacting" end
  local spinner_char = spinner_chars[self.state_spinner_idx]
  if not spinner_char then spinner_char = spinner_chars[1] end
  self.state_spinner_idx = (self.state_spinner_idx % #spinner_chars) + 1
  if
    self.current_state ~= "generating"
    and self.current_state ~= "tool calling"
    and self.current_state ~= "thinking"
    and self.current_state ~= "compacting"
  then
    spinner_char = ""
  end
  ---@type string
  local virt_line
  if spinner_char == "" then
    ---@type string
    virt_line = " " .. current_state .. " "
  else
    ---@type string
    virt_line = " " .. spinner_char .. " " .. current_state .. " "
  end

  local win_width = api.nvim_win_get_width(self.containers.result.winid)
  local padding = math.floor((win_width - vim.fn.strdisplaywidth(virt_line)) / 2)
  local centered_virt_lines = {
    { { string.rep(" ", padding) }, { virt_line, hl } },
  }

  local line_num = math.max(0, #lines - 2)
  self.state_extmark_id = api.nvim_buf_set_extmark(self.containers.result.bufnr, STATE_NAMESPACE, line_num, 0, {
    virt_lines = centered_virt_lines,
    hl_eol = true,
    hl_mode = "combine",
  })
  self.state_timer = vim.defer_fn(function() self:render_state() end, 160)
end

function Sidebar:init_current_project(args, cb)
  local user_input = [[
You are a responsible senior development engineer, and you are about to leave your position. Please carefully analyze the entire project and generate a handover document to be stored in the AGENTS.md file, so that subsequent developers can quickly get up to speed. The requirements are as follows:
- If there is an AGENTS.md file in the project root directory, combine it with the existing AGENTS.md content to generate a new AGENTS.md.
- If the existing AGENTS.md content conflicts with the newly generated content, replace the conflicting old parts with the new content.
- If there is no AGENTS.md file in the project root directory, create a new AGENTS.md file and write the new content in it.]]
  if self:new_chat(args, cb) == false then return false end
  self.code.selection = nil
  self.file_selector:reset()
  if self.containers.selected_files then self.containers.selected_files:unmount() end
  vim.api.nvim_exec_autocmds("User", { pattern = "AvanteInputSubmitted", data = { request = user_input } })
end

function Sidebar:compact_history_messages(args, cb)
  local chat_history = assert(self.chat_history, "Chat history must be initialized before compacting")
  local code_bufnr = self.code.bufnr
  local history_project_root = self.chat_history_project_root or Utils.root.get({ buf = code_bufnr })
  local history_memory = chat_history.memory
  local messages = History.get_history_messages(chat_history)
  self.current_state = "compacting"
  self:render_state()
  self:update_content(
    "compacting history messsages",
    { focus = false, scroll = true, callback = function() self:focus_input() end }
  )
  Llm.summarize_memory(history_memory and history_memory.content, messages, function(memory, failure)
    if memory and chat_history.memory == history_memory then
      chat_history.memory = memory
      HistoryStorage.write(code_bufnr, chat_history, history_project_root)
    end
    if self.chat_history ~= chat_history or self.code.bufnr ~= code_bufnr or self.current_state ~= "compacting" then
      return
    end
    if failure then
      self.current_state = failure.reason == "cancelled" and "cancelled" or "failed"
      self:clear_state()
      if failure.error then Utils.error(failure.error) end
      return
    end
    self:update_content("compacted!", { focus = false, scroll = true, callback = function() self:focus_input() end })
    self.current_state = "compacted"
    self:clear_state()
    if cb then cb(args) end
  end)
end

function Sidebar:new_chat(args, cb)
  if self.is_generating then
    Utils.warn("Cannot switch chats during generation")
    return false
  end
  local history = HistoryStorage.new(self.code.bufnr)
  -- Only point at the new file; it is written once the chat has something to save
  HistoryStorage.save_latest_filename(self.code.bufnr, history.filename)
  self:reload_chat_history(history.filename)
  self.current_state = nil
  self.expanded_message_uuids = {}
  self.tool_message_positions = {}
  self.current_tool_use_extmark_id = nil
  self:update_content("New chat", { focus = false, scroll = false, callback = function() self:focus_input() end })
  --- goto first line then go to last line
  vim.schedule(function()
    vim.api.nvim_win_call(self.containers.result.winid, function() vim.cmd("normal! ggG") end)
  end)
  if cb then cb(args) end
  vim.schedule(function() self:create_todos_container() end)
end

---@param sidebar avante.Sidebar
local function sync_result_busy(sidebar)
  local result = sidebar.containers and sidebar.containers.result
  if result and fn.exists("+busy") == 1 and Utils.is_valid_container(result) then
    api.nvim_set_option_value("busy", sidebar.is_generating and 1 or 0, { buf = result.bufnr })
  end
end

---Stop the ACP client so the next request starts a fresh agent process.
---A connection still in flight is discarded when it completes.
function Sidebar:stop_acp_client()
  self.acp_client_generation = self.acp_client_generation + 1
  self.pending_acp_import = nil
  self.is_generating = false
  sync_result_busy(self)
  local client = self.acp_client
  self.acp_client = nil
  local popup = require("avante.llm_tools.helpers").confirm_popups[self]
  if popup then popup:cancel() end
  self.permission_handler, self.permission_cancel_handler, self.permission_button_options = nil, nil, nil
  if client then pcall(client.stop, client) end
end

---Reload an ACP session whose imported replay was interrupted before being saved.
function Sidebar:resume_pending_acp_import()
  local history = self.chat_history
  if
    self.pending_acp_import
    or not history
    or history.acp_session_import_pending ~= true
    or not history.acp_session_id
    or history.acp_session_id == ""
  then
    return
  end

  self:stop_acp_client()
  self.pending_acp_import = {
    session_id = history.acp_session_id,
    filename = history.filename,
    created = false,
    resume_trigger = "automatic",
    timestamp = history.timestamp,
  }
end

---Show a chat history and reconnect the ACP agent for it
---@param filename? string chat to show; defaults to the one already shown
function Sidebar:switch_to_history_and_reconnect(filename)
  self.current_state = nil
  self.expanded_message_uuids = {}
  self.tool_message_positions = {}
  self.current_tool_use_extmark_id = nil
  self:update_content_with_history(filename)
  self:create_todos_container()
  self:initialize_token_count()
  if Api.is_acp_provider() then
    self:resume_pending_acp_import()
    self:handle_submit("")
  end
end

---@param import avante.PendingAcpImport
---@param session_id string
---@param messages avante.HistoryMessage[]
function Sidebar:finish_acp_import(import, session_id, messages)
  if self.pending_acp_import ~= import then return end
  self.pending_acp_import = nil

  local chat_history = self.chat_history
  if not chat_history or chat_history.filename ~= import.filename or chat_history.acp_session_id ~= session_id then
    -- Another chat was opened while the session loaded: the client now holds the wrong session
    self:stop_acp_client()
    self:discard_acp_import_chat(import)
    return
  end

  chat_history.acp_session_import_pending = nil
  if #messages == 0 then
    HistoryStorage.save(self.code.bufnr, chat_history)
    if not import.created then
      Utils.warn("The agent returned no conversation for this session; kept the chat as it was")
    end
    return
  end

  -- The agent's copy of the session is the source of truth, so re-importing picks up
  -- anything added outside avante
  for _, message in ipairs(messages) do
    set_user_message_metadata(self, message, import.timestamp)
  end
  chat_history.messages = messages
  chat_history.entries = {}
  chat_history.todos = {}
  chat_history.memory = nil
  chat_history.tokens_usage = nil
  chat_history.acp_context_usage = nil
  HistoryStorage.save(self.code.bufnr, chat_history)

  if not self:is_open() then return end
  self._history_cache_invalidated = true
  self:update_content("")
  self:create_todos_container()
  self:initialize_token_count()
end

---@param import avante.PendingAcpImport
---@param err avante.acp.ACPError
function Sidebar:fail_acp_import(import, err)
  if self.pending_acp_import ~= import then return end
  self.pending_acp_import = nil
  local chat_history = self.chat_history
  local missing_session = type(err) == "table" and (err.kind == "not_found" or err.kind == "session_not_found")
  if
    import.resume_trigger == "automatic"
    and missing_session
    and chat_history
    and chat_history.filename == import.filename
    and chat_history.acp_session_id == import.session_id
  then
    chat_history.acp_session_id = nil
    chat_history.acp_session_import_pending = nil
    HistoryStorage.save(self.code.bufnr, chat_history)
    self:stop_acp_client()
    if self:is_open() then self:handle_submit("") end
    return
  end
  Utils.error("Couldn't resume the ACP session: " .. ((err and err.message) or "unknown error"))
  self:stop_acp_client()
  if not import.created then return end

  local showing_import = self.chat_history ~= nil and self.chat_history.filename == import.filename
  self:discard_acp_import_chat(import)
  if not showing_import then return end
  if import.previous_filename then HistoryStorage.save_latest_filename(self.code.bufnr, import.previous_filename) end
  if self:is_open() then
    self:switch_to_history_and_reconnect(
      import.previous_filename or HistoryStorage.get_latest_filename(self.code.bufnr, false)
    )
  end
end

---Delete the chat an import created, as long as nothing was added to it
---@param import avante.PendingAcpImport
function Sidebar:discard_acp_import_chat(import)
  if not import.created then return end
  local ok, history = pcall(HistoryStorage.load, self.code.bufnr, import.filename)
  if ok and history and #History.get_history_messages(history) == 0 then
    HistoryStorage.delete(self.code.bufnr, import.filename)
  end
end

local debounced_save_history = Utils.debounce(
  function(bufnr, history, project_root) HistoryStorage.write(bufnr, history, project_root) end,
  1000
)

---@param history? avante.ChatHistory
---@param bufnr? integer
---@param project_root? string
function Sidebar:save_history(history, bufnr, project_root)
  debounced_save_history(bufnr or self.code.bufnr, history or self.chat_history, project_root)
end

---@param uuids string[]
function Sidebar:delete_history_messages(uuids)
  local history_messages = History.get_history_messages(self.chat_history)
  for _, msg in ipairs(history_messages) do
    if vim.list_contains(uuids, msg.uuid) then msg.is_deleted = true end
  end
  HistoryStorage.save(self.code.bufnr, self.chat_history)
end

---@param todos avante.TODO[]
---@param history? avante.ChatHistory
---@param bufnr? integer
---@param project_root? string
function Sidebar:update_todos(todos, history, bufnr, project_root)
  if history == nil and self.chat_history == nil then self:reload_chat_history() end
  history = history or self.chat_history
  if history == nil then return end
  history.todos = todos
  HistoryStorage.save(bufnr or self.code.bufnr, history, project_root)
  if history == self.chat_history then self:create_todos_container() end
end

---@param messages avante.HistoryMessage | avante.HistoryMessage[]
---@param opts? {eager_update?: boolean, history?: avante.ChatHistory, bufnr?: integer, project_root?: string}
function Sidebar:add_history_messages(messages, opts)
  opts = opts or {}
  local chat_history =
    assert(opts.history or self.chat_history, "Chat history must be initialized before adding messages")
  local bufnr = opts.bufnr or self.code.bufnr
  local history_messages = History.get_history_messages(chat_history)
  messages = vim.islist(messages) and messages or { messages }
  ---@cast messages avante.HistoryMessage[]
  for _, message in ipairs(messages) do
    set_user_message_metadata(self, message)
    local idx = nil
    for idx_, message_ in ipairs(history_messages) do
      if message_.uuid == message.uuid then
        idx = idx_
        break
      end
    end
    if idx ~= nil then
      history_messages[idx] = message
    else
      table.insert(history_messages, message)
    end
  end
  chat_history.messages = history_messages
  self:save_history(chat_history, bufnr, opts.project_root)
  if
    chat_history.title == "untitled"
    and #messages > 0
    and messages[1].just_for_display ~= true
    and messages[1].state == "generated"
  then
    local first_msg_text = Render.message_to_text(messages[1], messages)
    local lines_ = Utils.iter(vim.split(first_msg_text, "\n")):filter(function(line) return line ~= "" end):totable()
    if #lines_ > 0 then
      chat_history.title = lines_[1]
      self:save_history(chat_history, bufnr, opts.project_root)
    end
  end
  if chat_history ~= self.chat_history then return end
  self._history_cache_invalidated = true
  local last_message = messages[#messages]
  if last_message then
    local tool_use = History.Helpers.get_tool_use_data(last_message)
    if tool_use then
      self.current_state = tool_use.name == "attempt_completion" and "generating" or "tool calling"
    elseif History.Helpers.is_thinking_message(last_message) then
      self.current_state = "thinking"
    else
      self.current_state = "generating"
    end
  end
  if opts and opts.eager_update then
    pcall(function() self:update_content("") end)
    return
  end
  xpcall(function() self:throttled_update_content("") end, function(err)
    Utils.debug("Failed to update content:", err)
    return nil
  end)
end

-- FIXME: this is used by external plugin users
---@param messages AvanteLLMMessage | AvanteLLMMessage[]
---@param options {visible?: boolean}
function Sidebar:add_chat_history(messages, options)
  options = options or {}
  messages = vim.islist(messages) and messages or { messages }
  local is_first_user = true
  local history_messages = {}
  for _, message in ipairs(messages) do
    local role = message.role
    if role == "system" and type(message.content) == "string" then
      self.chat_history.system_prompt = message.content --[[@as string]]
    else
      ---@type AvanteLLMMessageContentItem
      local content = type(message.content) ~= "table" and message.content or message.content[1]
      local msg_opts = { visible = options.visible }
      if role == "user" and is_first_user then
        msg_opts.is_user_submission = true
        is_first_user = false
      end
      table.insert(history_messages, History.Message:new(role, content, msg_opts))
    end
  end
  self:add_history_messages(history_messages)
end

function Sidebar:create_selected_code_container()
  if self.containers.selected_code ~= nil then
    self.containers.selected_code:unmount()
    self.containers.selected_code = nil
  end

  local height = self:get_selected_code_container_height()

  if self.code.selection ~= nil then
    self.containers.selected_code = Split({
      enter = false,
      relative = {
        type = "win",
        winid = self:get_split_candidate("selected_code"),
      },
      buf_options = vim.tbl_deep_extend("force", buf_options, { filetype = "AvanteSelectedCode" }),
      win_options = {},
      size = {
        height = height,
      },
      position = "bottom",
    })
    self.containers.selected_code:mount()
    self:adjust_layout()
    self:setup_window_navigation(self.containers.selected_code)
  end
end

function Sidebar:close_input_hint()
  if self.input_hint_window and api.nvim_win_is_valid(self.input_hint_window) then
    local buf = api.nvim_win_get_buf(self.input_hint_window)
    api.nvim_buf_clear_namespace(buf, INPUT_HINT_NAMESPACE, 0, -1)
    api.nvim_win_close(self.input_hint_window, true)
    api.nvim_buf_delete(buf, { force = true })
    self.input_hint_window = nil
  end
end

function Sidebar:get_input_float_window_row()
  local win_height = api.nvim_win_get_height(self.containers.input.winid)
  local winline = Utils.winline(self.containers.input.winid)
  if winline >= win_height - 1 then return 0 end
  return winline
end

-- Create a floating window as a hint
function Sidebar:show_input_hint()
  self:close_input_hint() -- Close the existing hint window

  ---@type string
  local hint_text = (fn.mode() ~= "i" and Config.mappings.submit.normal or Config.mappings.submit.insert) .. ": submit"
  if Config.behaviour.enable_token_counting then
    local input_value = table.concat(api.nvim_buf_get_lines(self.containers.input.bufnr, 0, -1, false), "\n")
    if self.token_count == nil then self:initialize_token_count() end
    local tokens = self.token_count + Utils.tokens.calculate_tokens(input_value)
    hint_text = "Tokens: " .. tostring(tokens) .. "; " .. hint_text
  end

  local buf = api.nvim_create_buf(false, true)
  api.nvim_buf_set_lines(buf, 0, -1, false, { hint_text })
  api.nvim_buf_set_extmark(buf, INPUT_HINT_NAMESPACE, 0, 0, { hl_group = "AvantePopupHint", end_col = #hint_text })

  -- Get the current window size
  local win_width = api.nvim_win_get_width(self.containers.input.winid)
  local width = #hint_text

  -- Create the floating window
  self.input_hint_window = api.nvim_open_win(buf, false, {
    relative = "win",
    win = self.containers.input.winid,
    width = width,
    height = 1,
    row = self:get_input_float_window_row(),
    col = math.max(win_width - width, 0), -- Display in the bottom right corner
    style = "minimal",
    border = "none",
    focusable = false,
    zindex = 100,
  })
end

function Sidebar:close_selected_files_hint()
  if self.containers.selected_files and api.nvim_win_is_valid(self.containers.selected_files.winid) then
    pcall(api.nvim_buf_clear_namespace, self.containers.selected_files.bufnr, SELECTED_FILES_HINT_NAMESPACE, 0, -1)
  end
end

function Sidebar:show_selected_files_hint()
  self:close_selected_files_hint()

  local cursor_pos = api.nvim_win_get_cursor(self.containers.selected_files.winid)
  local line_number = cursor_pos[1]
  local col_number = cursor_pos[2]

  local selected_filepaths_ = self.file_selector:get_selected_filepaths()
  ---@type string
  local hint
  if #selected_filepaths_ == 0 then
    hint = string.format(" [%s: add] ", Config.mappings.sidebar.add_file)
  else
    hint =
      string.format(" [%s: delete, %s: add] ", Config.mappings.sidebar.remove_file, Config.mappings.sidebar.add_file)
  end

  api.nvim_buf_set_extmark(
    self.containers.selected_files.bufnr,
    SELECTED_FILES_HINT_NAMESPACE,
    line_number - 1,
    col_number,
    {
      virt_text = { { hint, "AvanteInlineHint" } },
      virt_text_pos = "right_align",
      hl_group = "AvanteInlineHint",
      priority = PRIORITY,
    }
  )
end

---@param filename? string
---@param project_root? string
function Sidebar:reload_chat_history(filename, project_root)
  self.token_count = nil
  if not self.code.bufnr or not api.nvim_buf_is_valid(self.code.bufnr) then return end
  project_root = project_root or Utils.root.get({ buf = self.code.bufnr })
  -- Keep the chat this sidebar shows as it is in memory. The project's latest chat in
  -- metadata.json is shared by every Neovim instance, and ACP chats are saved as just
  -- a session id, so rereading the file would drop their messages.
  local keep_shown = not filename and self.chat_history and self.chat_history_project_root == project_root
  -- Keep follow-ups and stream callbacks attached to the same active history.
  if
    not (
      self.is_generating
      and self.chat_history
      and (filename == nil or filename == self.chat_history.filename)
      and self.chat_history_project_root == project_root
    )
  then
    if not keep_shown then self.chat_history = HistoryStorage.load(self.code.bufnr, filename, project_root) end
    local history = self.chat_history
    local contexts = history and history.turn_contexts or {}
    local context = contexts[#contexts]
    -- New sessions keep the current defaults; saved sessions restore their provider and latest turn settings.
    if not self.is_generating and history and Config.acp_providers[history.acp_provider] then
      Config.override({ provider = history.acp_provider })
    elseif not self.is_generating and context and Config.providers[context.provider] then
      local params = vim.deepcopy(Providers[context.provider].extra_request_body or {})
      params.reasoning_effort = context.reasoning_effort
      if type(params.reasoning) == "table" then params.reasoning.effort = context.reasoning_effort end
      Config.override({
        provider = context.provider,
        providers = { [context.provider] = { model = context.model, extra_request_body = params } },
      })
      -- Rebuild the cached provider from the restored settings on next access.
      Providers[context.provider] = nil
    end
  end
  self.chat_history_project_root = project_root
  self._history_cache_invalidated = true
end

---@param opts? {all?: boolean, resolved_api_route?: "chat" | "responses", history?: avante.ChatHistory}
---@return avante.HistoryMessage[]
function Sidebar:get_history_messages_for_api(opts)
  opts = opts or {}
  local chat_history = opts.history or self.chat_history
  if chat_history == nil then return {} end
  ---@type avante.HistoryMessage[]
  local messages = History.get_history_messages(chat_history)

  -- Scan the initial set of messages, filtering out "uninteresting" ones, but also
  -- check if the last message mentioned in the chat memory is actually present.
  local last_message = chat_history.memory and chat_history.memory.last_message_uuid
  local last_message_present = false
  messages = Utils.iter(messages)
    :filter(function(message)
      if message.just_for_display or message.is_compacted then return false end
      if not opts.all then
        if message.state == "generating" then return false end
        if last_message and message.uuid == last_message then last_message_present = true end
      end
      return true
    end)
    :totable()

  if not opts.all then
    if last_message and last_message_present then
      -- Drop all old messages preceding the "last" one from the memory
      local last_message_seen = false
      ---@type avante.HistoryMessage[]
      local recent_messages = Utils.iter(messages)
        :filter(
          ---@param message avante.HistoryMessage
          ---@return boolean
          function(message)
            if not last_message_seen then
              if message.uuid == last_message then last_message_seen = true end
              return false
            end
            return true
          end
        )
        :totable()
      messages = recent_messages
    end

    if not Api.is_acp_provider() then
      local provider = Providers[Config.provider]
      local route = opts.resolved_api_route or Providers.resolve_api_route(provider, nil)
      ---@type integer?
      local tool_limit = 25
      if route == "responses" then tool_limit = nil end
      messages = History.update_tool_invocation_history(messages, tool_limit, Config.behaviour.auto_check_diagnostics)
    end
  end

  return messages
end

---@param request string
---@param cb? fun(opts: AvanteGeneratePromptsOptions): nil
function Sidebar:get_generate_prompts_options(request, cb)
  local session_ctx = {
    project_root = self.chat_history_project_root or Utils.root.get({ buf = self.code.bufnr }),
  }
  if self.chat_history.filename then
    -- Keep cache routing stable across turns without exposing local paths.
    session_ctx.session_id = fn.sha256(session_ctx.project_root .. "/" .. self.chat_history.filename)
  end
  if not Api.is_acp_provider() then
    session_ctx.resolved_api_route = Providers.resolve_api_route(Providers[Config.provider], nil)
  end
  local filetype = api.nvim_get_option_value("filetype", { buf = self.code.bufnr })
  local file_ext = nil

  -- Get file extension safely
  local buf_name = api.nvim_buf_get_name(self.code.bufnr)
  if buf_name and buf_name ~= "" then file_ext = fn.fnamemodify(buf_name, ":e") end

  ---@type AvanteSelectedCode | nil
  local selected_code = nil
  if self.code.selection ~= nil then
    selected_code = {
      path = self.code.selection.filepath,
      file_type = self.code.selection.filetype,
      content = self.code.selection.content,
    }
  end

  local mentions = Utils.extract_mentions(request)
  request = mentions.new_content

  local project_context = mentions.enable_project_context
      and file_ext
      and require("avante.repo_map").get_repo_map(file_ext)
    or nil

  local diagnostics = nil
  if mentions.enable_diagnostics then
    if self.code ~= nil and self.code.bufnr ~= nil and self.code.selection ~= nil then
      diagnostics = Utils.lsp.get_current_selection_diagnostics(self.code.bufnr, self.code.selection)
    else
      diagnostics = Utils.lsp.get_diagnostics(self.code.bufnr)
    end
  end

  local history_messages = self:get_history_messages_for_api({ resolved_api_route = session_ctx.resolved_api_route })

  local LLMTools = require("avante.llm_tools")
  local tools = vim.deepcopy(LLMTools.get_tools(request, history_messages))
  local Context = require("avante.llm_tools.context")
  vim.list_extend(tools, { Context.add_file_to_context, Context.remove_file_from_context })

  local selected_filepaths = self.file_selector.selected_filepaths or {}

  local ask = Config.ask_opts.ask
  if ask == nil then ask = true end

  ---@type AvanteGeneratePromptsOptions
  local prompts_opts = {
    ask = ask,
    project_context = vim.json.encode(project_context),
    selected_filepaths = selected_filepaths,
    recently_viewed_files = Utils.get_recent_filepaths(),
    diagnostics = vim.json.encode(diagnostics),
    history_messages = history_messages,
    code_lang = filetype,
    selected_code = selected_code,
    tools = tools,
    session_ctx = session_ctx,
  }

  if self.chat_history.system_prompt then
    prompts_opts.prompt_opts = {
      system_prompt = self.chat_history.system_prompt,
      messages = {},
    }
  end

  if self.chat_history.memory then prompts_opts.memory = self.chat_history.memory.content end

  if Config.behaviour.enable_token_counting then self.token_count = Llm.calculate_tokens(prompts_opts) end

  if cb then cb(prompts_opts) end
end

function Sidebar:submit_input()
  if not vim.g.avante_login then
    Utils.warn("Sending message to fast!, API key is not yet set", { title = "Avante" })
    return
  end
  if not Utils.is_valid_container(self.containers.input) then return end
  local lines = api.nvim_buf_get_lines(self.containers.input.bufnr, 0, -1, false)
  local request = table.concat(lines, "\n")
  if request == "" then return end
  api.nvim_buf_set_lines(self.containers.input.bufnr, 0, -1, false, {})
  api.nvim_win_set_cursor(self.containers.input.winid, { 1, 0 })
  self:handle_submit(request)
end

---@param request string
function Sidebar:handle_submit(request)
  local is_acp = Api.is_acp_provider()
  if Config.prompt_logger.enabled and not is_acp then PromptLogger.log_prompt(request) end

  if self.is_generating then
    if request ~= "" then self:add_history_messages({ History.Message:new("user", request) }) end
    return
  end

  if request:match("@codebase") and not vim.fn.expand("%:e") then
    self:update_content("Please open a file first before using @codebase", { focus = false, scroll = false })
    return
  end

  if request:sub(1, 1) == "/" then
    local command, args = request:match("^/(%S+)%s*(.*)")
    if command == nil then
      self:update_content("Invalid command", { focus = false, scroll = false })
      return
    end
    local cmds = Utils.get_commands(self)
    ---@type AvanteSlashCommand
    local cmd = Utils.iter(cmds):filter(function(cmd) return cmd.name == command end):totable()[1]
    if cmd then
      if cmd.callback then
        if command == "lines" then
          cmd.callback(self, args, function(args_)
            local _, _, question = args_:match("(%d+)-(%d+)%s+(.*)")
            request = question
          end)
        elseif command == "commit" then
          cmd.callback(self, args, function(question) request = question end)
        else
          cmd.callback(self, args)
          return
        end
      end
    else
      self:update_content("Unknown command: " .. command, { focus = false, scroll = false })
      return
    end
  end

  -- Process shortcut replacements
  local chat_history = assert(self.chat_history, "Chat history must be initialized before submitting")
  local acp_client_generation = self.acp_client_generation
  local code_bufnr = self.code.bufnr
  local history_project_root = self.chat_history_project_root or Utils.root.get({ buf = code_bufnr })
  self.chat_history_project_root = self.chat_history_project_root or history_project_root
  ---@type AvanteACPProvider?
  local acp_provider = Config.acp_providers[Config.provider]
  local acp_context = acp_provider
    and {
      cwd = Utils.root.get({ buf = code_bufnr }),
      provider = vim.deepcopy(acp_provider),
    }
  local function is_current_request()
    if chat_history._discarded then return false end
    return not acp_provider
      or (self.chat_history == chat_history and self.acp_client_generation == acp_client_generation)
  end
  local new_content, has_shortcuts = Utils.extract_shortcuts(request)
  if has_shortcuts then request = new_content end

  local selected_filepaths = self.file_selector:get_selected_filepaths()

  ---@type AvanteSelectedCode | nil
  local selected_code = self.code.selection
    and {
      path = self.code.selection.filepath,
      file_type = self.code.selection.filetype,
      content = self.code.selection.content,
    }

  if request ~= "" then
    --- HACK: we need to set focus to true and scroll to false to
    --- prevent the cursor from jumping to the bottom of the
    --- buffer at the beginning
    self:update_content("", { focus = true, scroll = false })
  end

  ---stop scroll when user presses j/k keys
  local function on_j()
    self.scroll = false
    ---perform scroll
    vim.cmd("normal! j")
  end

  local function on_k()
    self.scroll = false
    ---perform scroll
    vim.cmd("normal! k")
  end

  local function on_G()
    self.scroll = true
    ---perform scroll
    vim.cmd("normal! G")
  end

  vim.keymap.set("n", "j", on_j, { buffer = self.containers.result.bufnr })
  vim.keymap.set("n", "k", on_k, { buffer = self.containers.result.bufnr })
  vim.keymap.set("n", "G", on_G, { buffer = self.containers.result.bufnr })

  ---@type table<string, number>, table<string, integer>
  local task_usage, usage_reports = {}, {}
  local usage_requests = 0
  local function is_request_history_visible()
    return self.chat_history ~= nil
      and self.chat_history.filename == chat_history.filename
      and self.chat_history_project_root == history_project_root
  end

  local function sync_request_history()
    if not is_request_history_visible() then return false end
    if self.chat_history ~= chat_history then
      self.token_count = nil
      self.chat_history = HistoryStorage.load(code_bufnr, chat_history.filename, history_project_root)
      self.chat_history_project_root = history_project_root
      self._history_cache_invalidated = true
    end
    return true
  end

  ---@type AvanteLLMStartCallback
  local function on_start(_) end

  ---@param messages avante.HistoryMessage[]
  local function on_messages_add(messages)
    if not is_current_request() then return end
    self:add_history_messages(
      messages,
      { history = chat_history, bufnr = code_bufnr, project_root = history_project_root }
    )
  end

  ---@param state avante.GenerateState
  local function on_state_change(state)
    if not is_current_request() or not is_request_history_visible() then return end
    self:clear_state()
    self.current_state = state
    self:render_state()
  end

  ---@param tool_id string
  ---@param tool_name string
  ---@param log string
  ---@param state AvanteLLMToolUseState
  local function on_tool_log(tool_id, tool_name, log, state)
    if not is_current_request() then return end
    if state == "generating" then
      on_state_change(tool_name == "attempt_completion" and "generating" or "tool calling")
    end
    local tool_use_message = History.Helpers.get_tool_use_message(tool_id, chat_history.messages)
    if not tool_use_message then
      -- Utils.debug("tool_use message not found", tool_id, tool_name)
      return
    end

    local tool_use_logs = tool_use_message.tool_use_logs or {}
    local content = string.format("[%s]: %s", tool_name, log)
    table.insert(tool_use_logs, content)
    tool_use_message.tool_use_logs = tool_use_logs

    local orig_is_calling = tool_use_message.is_calling
    tool_use_message.is_calling = true
    if self.chat_history == chat_history then self:update_content("") end
    tool_use_message.is_calling = orig_is_calling
    self:save_history(chat_history, code_bufnr, history_project_root)
  end

  ---@param tool_id string
  ---@param key string
  ---@param value any
  local function set_tool_use_store(tool_id, key, value)
    if not is_current_request() then return end
    local tool_use_message = History.Helpers.get_tool_use_message(tool_id, chat_history.messages)
    if tool_use_message then
      ---@type table<string, any>
      local tool_use_store = tool_use_message.tool_use_store or {}
      tool_use_store[key] = value
      tool_use_message.tool_use_store = tool_use_store
      self:save_history(chat_history, code_bufnr, history_project_root)
    end
  end

  ---@type AvanteLLMStopCallback
  local function on_stop(stop_opts)
    if not is_current_request() then return end
    self.is_generating = false
    sync_result_busy(self)

    pcall(function()
      ---remove keymaps
      vim.keymap.del("n", "j", { buffer = self.containers.result.bufnr })
      vim.keymap.del("n", "k", { buffer = self.containers.result.bufnr })
      vim.keymap.del("n", "G", { buffer = self.containers.result.bufnr })
    end)

    if stop_opts.error ~= nil and stop_opts.error ~= vim.NIL then
      local msg_content = stop_opts.error
      if type(msg_content) ~= "string" then msg_content = vim.inspect(msg_content) end
      self:add_history_messages({
        History.Message:new("assistant", "\n\nError: " .. msg_content, {
          just_for_display = true,
        }),
      }, { history = chat_history, bufnr = code_bufnr, project_root = history_project_root })
      HistoryStorage.save(code_bufnr, chat_history, history_project_root)
      if sync_request_history() then
        on_state_change("failed")
        self:update_content("")
      else
        self:clear_state()
        self.current_state = nil
      end
      return
    end

    if stop_opts.reason == "complete" and usage_requests > 0 then
      local function count(key)
        local value = task_usage[key]
        if value == nil then return "not reported" end
        local formatted = tostring(value):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
        return formatted .. (usage_reports[key] < usage_requests and " (partial)" or "")
      end
      local cached = count("cached_input_tokens")
      if
        usage_reports.prompt_tokens == usage_requests
        and usage_reports.cached_input_tokens == usage_requests
        and task_usage.prompt_tokens > 0
      then
        cached = cached .. string.format(" (%.2f%%)", task_usage.cached_input_tokens / task_usage.prompt_tokens * 100)
      end
      local lines = {
        string.format("Usage · %d %s · tokens", usage_requests, usage_requests == 1 and "request" or "requests"),
        "Total        " .. count("uncached_total_tokens"),
        "Input        " .. count("uncached_input_tokens"),
        "Output       " .. count("completion_tokens"),
        "Cached       " .. cached,
        "Reasoning    " .. count("reasoning_tokens"),
      }
      if task_usage.tool_use_prompt_tokens ~= nil then
        lines[#lines + 1] = "Tool prompt  " .. count("tool_use_prompt_tokens")
      end
      on_messages_add({
        History.Message:new("assistant", "\n" .. table.concat(lines, "\n"), {
          just_for_display = true,
          is_usage_summary = true,
        }),
      })
    end

    HistoryStorage.save(code_bufnr, chat_history, history_project_root)
    local showing_request_history = sync_request_history()

    if not showing_request_history then
      self:clear_state()
      self.current_state = nil
    elseif stop_opts.reason == "cancelled" then
      on_state_change("cancelled")
    else
      on_state_change("succeeded")
    end

    if showing_request_history then
      self:update_content("", {
        callback = function() api.nvim_exec_autocmds("User", { pattern = VIEW_BUFFER_UPDATED_PATTERN }) end,
      })
    end

    vim.defer_fn(function()
      if not is_current_request() then return end
      if Utils.is_valid_container(self.containers.result, true) and Config.behaviour.jump_result_buffer_on_finish then
        api.nvim_set_current_win(self.containers.result.winid)
      end
      if is_request_history_visible() and Config.behaviour.auto_apply_diff_after_generation then self:apply(false) end
    end, 0)
  end

  ---@type avante.HistoryMessage?
  local user_message
  if request and request ~= "" then
    user_message = History.Message:new("user", request, {
      is_user_submission = true,
      selected_filepaths = selected_filepaths,
      selected_code = selected_code,
    })
    self:add_history_messages({
      user_message,
    }, { history = chat_history, bufnr = code_bufnr, project_root = history_project_root })
  end

  local turn_context_saved = false
  self:get_generate_prompts_options(request, function(generate_prompts_options)
    if not is_current_request() then return end
    local acp_import = self.pending_acp_import
    if not (request == "" and acp_import and acp_import.session_id == chat_history.acp_session_id) then
      acp_import = nil
    end

    ---@type AvanteLLMStreamOptions
    ---@diagnostic disable-next-line: assign-type-mismatch
    local stream_options = vim.tbl_deep_extend("force", generate_prompts_options, {
      just_connect_acp_client = request == "",
      on_start = on_start,
      on_stop = on_stop,
      on_tool_log = on_tool_log,
      on_messages_add = on_messages_add,
      on_state_change = on_state_change,
      on_request = function(context, snapshot)
        if not is_current_request() or turn_context_saved then return end
        context.user_message_uuid = user_message and user_message.uuid
        History.record_turn(chat_history, context, snapshot)
        HistoryStorage.write(code_bufnr, chat_history, history_project_root)
        turn_context_saved = true
      end,
      acp_client = self.acp_client,
      on_save_acp_client = function(client)
        if not is_current_request() then
          pcall(client.stop, client)
          return false
        end
        self.acp_client = client
        return true
      end,
      on_acp_config_change = vim.schedule_wrap(function()
        if is_current_request() then self:render_result_header() end
      end),
      acp_session_id = chat_history.acp_session_id,
      acp_session_cwd = chat_history.acp_session_cwd,
      on_save_acp_session_id = function(session_id)
        if not is_current_request() then return end
        chat_history.acp_session_id = session_id
        HistoryStorage.save(code_bufnr, chat_history, history_project_root)
      end,
      on_acp_session_replay = acp_import
        and function(session_id, messages)
          if is_current_request() then self:finish_acp_import(acp_import, session_id, messages) end
        end,
      on_acp_session_load_error = acp_import and function(_, err)
        if is_current_request() then self:fail_acp_import(acp_import, err) end
      end,
      set_tool_use_store = set_tool_use_store,
      get_history_messages = function(opts)
        if not is_current_request() then return chat_history.messages end
        opts = opts or {}
        opts.resolved_api_route = generate_prompts_options.session_ctx.resolved_api_route
        opts.history = chat_history
        return self:get_history_messages_for_api(opts)
      end,
      get_todos = function() return chat_history.todos or {} end,
      update_todos = function(todos)
        if is_current_request() then self:update_todos(todos, chat_history, code_bufnr, history_project_root) end
      end,
      ---@param usage avante.LLMTokenUsage
      update_tokens_usage = function(usage)
        if not is_current_request() then return end
        if not usage then return end
        usage_requests = usage_requests + 1
        ---@type table<string, number>
        local counts = vim.tbl_extend("force", {}, usage)
        if usage.prompt_tokens ~= nil and usage.cached_input_tokens ~= nil then
          counts.uncached_input_tokens = math.max(0, usage.prompt_tokens - usage.cached_input_tokens)
          if usage.completion_tokens ~= nil then
            counts.uncached_total_tokens = counts.uncached_input_tokens + usage.completion_tokens
          end
        end
        for key, value in pairs(counts) do
          if type(value) == "number" then
            task_usage[key] = (task_usage[key] or 0) + value
            usage_reports[key] = (usage_reports[key] or 0) + 1
          end
        end
        -- Context compaction needs the latest request, not the task's cumulative usage.
        if usage.completion_tokens ~= nil and usage.prompt_tokens ~= nil then chat_history.tokens_usage = usage end
        self:save_history(chat_history, code_bufnr, history_project_root)
      end,
      get_tokens_usage = function() return chat_history.tokens_usage end,
      ---@param usage avante.ACPContextUsage
      update_acp_context_usage = function(usage)
        if not is_current_request() then return end
        -- Agents may send this often during a turn; the turn's final save persists it.
        chat_history.acp_context_usage = usage
      end,
    })

    ---@param pending_compaction_history_messages avante.HistoryMessage[]
    ---@param on_stop AvanteLLMStopCallback
    local function on_memory_summarize(pending_compaction_history_messages, on_stop)
      if not is_current_request() then return end
      local history_memory = chat_history.memory
      Llm.summarize_memory(
        history_memory and history_memory.content,
        pending_compaction_history_messages,
        function(memory, failure)
          if not is_current_request() then return end
          if failure then return on_stop(failure) end
          local request_state = rawget(stream_options, "_request_state")
          if request_state and request_state.finished then return end
          if memory then
            chat_history.memory = memory
            HistoryStorage.save(code_bufnr, chat_history, history_project_root)
            stream_options.memory = memory.content
          end
          stream_options.history_messages = stream_options.get_history_messages()
          Llm._stream(stream_options)
        end
      )
    end

    stream_options.on_memory_summarize = on_memory_summarize
    stream_options.acp_sidebar = self
    stream_options.acp_context = acp_context

    if request ~= "" then
      self.is_generating = true
      sync_result_busy(self)
      on_state_change("generating")
    end
    Llm.stream(stream_options)
  end)
end

function Sidebar:initialize_token_count()
  if Config.behaviour.enable_token_counting then self:get_generate_prompts_options("") end
end

function Sidebar:create_input_container()
  if self.containers.input then self.containers.input:unmount() end

  if not self.code.bufnr or not api.nvim_buf_is_valid(self.code.bufnr) then return end

  if self.chat_history == nil then self:reload_chat_history() end

  local function get_position()
    if self:get_layout() == "vertical" then return "bottom" end
    return "right"
  end

  local function get_size()
    if self:get_layout() == "vertical" then return {
      height = Config.windows.input.height,
    } end

    local selected_code_container_height = self:get_selected_code_container_height()

    return {
      width = "40%",
      height = math.max(1, api.nvim_win_get_height(self.containers.result.winid) - selected_code_container_height),
    }
  end

  self.containers.input = Split({
    enter = false,
    relative = {
      type = "win",
      winid = self.containers.result.winid,
    },
    buf_options = {
      swapfile = false,
      buftype = "nofile",
    },
    position = get_position(),
    size = get_size(),
  })

  local function on_submit() self:submit_input() end

  self.containers.input:mount()

  self.place_sign_at_first_line(self.containers.input.bufnr)

  if Utils.in_visual_mode() then
    -- Exit visual mode. Unfortunately there is no appropriate command
    -- so we have to simulate keystrokes.
    local esc_key = api.nvim_replace_termcodes("<Esc>", true, false, true)
    vim.api.nvim_feedkeys(esc_key, "n", false)
  end

  self:setup_window_navigation(self.containers.input)
  self.containers.input:map("n", Config.mappings.submit.normal, on_submit)
  self.containers.input:map("i", Config.mappings.submit.insert, on_submit)
  setup_prompt_logger(self.containers.input)

  if Config.mappings.sidebar.close_from_input ~= nil then
    if Config.mappings.sidebar.close_from_input.normal ~= nil then
      self.containers.input:map("n", Config.mappings.sidebar.close_from_input.normal, function() self:shutdown() end)
    end
    if Config.mappings.sidebar.close_from_input.insert ~= nil then
      self.containers.input:map("i", Config.mappings.sidebar.close_from_input.insert, function() self:shutdown() end)
    end
  end

  if Config.mappings.sidebar.toggle_code_window_from_input ~= nil then
    if Config.mappings.sidebar.toggle_code_window_from_input.normal ~= nil then
      self.containers.input:map(
        "n",
        Config.mappings.sidebar.toggle_code_window_from_input.normal,
        function() self:toggle_code_window() end
      )
    end
    if Config.mappings.sidebar.toggle_code_window_from_input.insert ~= nil then
      self.containers.input:map(
        "i",
        Config.mappings.sidebar.toggle_code_window_from_input.insert,
        function() self:toggle_code_window() end
      )
    end
  end

  api.nvim_set_option_value("filetype", "AvanteInput", { buf = self.containers.input.bufnr })
end

-- FIXME: this is used by external plugin users
---@param value string
function Sidebar:set_input_value(value)
  if not self.containers.input then return end
  if not value then return end
  api.nvim_buf_set_lines(self.containers.input.bufnr, 0, -1, false, vim.split(value, "\n"))
end

---@return string
function Sidebar:get_input_value()
  if not self.containers.input then return "" end
  local lines = api.nvim_buf_get_lines(self.containers.input.bufnr, 0, -1, false)
  return table.concat(lines, "\n")
end

function Sidebar:get_selected_code_container_height()
  if not self.code.selection then return 0 end

  local max_height = 5

  local count = Utils.count_lines(self.code.selection.content)
  if Config.windows.sidebar_header.enabled then count = count + 1 end

  return math.min(count, max_height)
end

function Sidebar:get_todos_container_height()
  local history = self.chat_history
  if history == nil or #history.todos == 0 then return 0 end
  return 3
end

function Sidebar:get_result_container_height()
  local todos_container_height = self:get_todos_container_height()
  local selected_code_container_height = self:get_selected_code_container_height()
  local selected_files_container_height = self:get_selected_files_container_height()

  if self:get_layout() == "horizontal" then return math.floor(Config.windows.height / 100 * vim.o.lines) end

  return math.max(
    1,
    api.nvim_get_option_value("lines", {})
      - selected_files_container_height
      - selected_code_container_height
      - todos_container_height
      - Config.windows.input.height
  )
end

function Sidebar:get_result_container_width()
  if self:get_layout() == "vertical" then return math.floor(Config.windows.width / 100 * vim.o.columns) end

  return math.max(1, api.nvim_win_get_width(self.code.winid))
end

function Sidebar:adjust_result_container_layout()
  local width = self:get_result_container_width()
  local height = self:get_result_container_height()

  if self.is_in_full_view then width = vim.o.columns - 1 end

  api.nvim_win_set_config(self.containers.result.winid, { width = math.max(1, width) })
  api.nvim_win_set_config(self.containers.result.winid, { height = math.max(1, height) })
end

---@param opts AskOptions
---@return avante.Sidebar
function Sidebar:render(opts)
  self.augroup = api.nvim_create_augroup("avante_sidebar_" .. self.id, { clear = true })

  -- This autocommand needs to be registered first, before NuiSplit
  -- registers their own handlers for WinClosed events that will set
  -- container.winid to nil, which will cause Sidebar:get_sidebar_window()
  -- to fail.
  api.nvim_create_autocmd("WinClosed", {
    group = self.augroup,
    callback = function(args)
      local closed_winid = tonumber(args.match)
      if closed_winid then
        local container = self:get_sidebar_window(closed_winid)
        -- Ignore closing selected files and todos windows because they can disappear during normal operation
        if container and container ~= self.containers.selected_files and container ~= self.containers.todos then
          self:close()
        end
      end
    end,
  })

  if opts.sidebar_pre_render then opts.sidebar_pre_render(self) end

  self:reload_chat_history()

  local function get_position()
    return (opts and opts.win and opts.win.position) and opts.win.position or calculate_config_window_position()
  end

  self.containers.result = Split({
    enter = false,
    relative = "editor",
    position = get_position(),
    buf_options = vim.tbl_deep_extend("force", buf_options, {
      modifiable = false,
      swapfile = false,
      buftype = "nofile",
      bufhidden = "wipe",
      filetype = "markdown.Avante",
    }),
    win_options = vim.tbl_deep_extend("force", base_win_options, {
      wrap = Config.windows.wrap,
      fillchars = Config.windows.fillchars,
    }),
    size = {
      width = self:get_result_container_width(),
      height = self:get_result_container_height(),
    },
  })

  self.containers.result:mount()
  sync_result_busy(self)

  self.containers.result:on(event.BufWinEnter, function()
    xpcall(function() api.nvim_buf_set_name(self.containers.result.bufnr, RESULT_BUF_NAME) end, function(_) end)
  end)

  self.containers.result:map("n", Config.mappings.sidebar.close, function() self:shutdown() end)
  self.containers.result:map("n", Config.mappings.sidebar.toggle_code_window, function() self:toggle_code_window() end)
  self.containers.result:map("n", Config.mappings.sidebar.focus_input, function() self:focus_input() end)

  self:create_input_container()

  self:create_selected_files_container()

  if self.code.bufnr and api.nvim_buf_is_valid(self.code.bufnr) then
    -- reset states when buffer is closed
    api.nvim_buf_attach(self.code.bufnr, false, {
      -- File reloads must keep the active chat and its request callbacks attached.
      on_reload = function() end,
      on_detach = function(_, _)
        vim.schedule(function()
          if not self.code.winid or not api.nvim_win_is_valid(self.code.winid) then return end
          local bufnr = api.nvim_win_get_buf(self.code.winid)
          self.code.bufnr = bufnr
          self:reload_chat_history()
        end)
      end,
    })
  end

  self:create_selected_code_container()

  self:create_todos_container()

  self:on_mount(opts)

  self:setup_colors()

  self:update_content("")
  if opts.sidebar_post_render then
    self.post_render = opts.sidebar_post_render
    vim.defer_fn(function()
      opts.sidebar_post_render(self)
      self:update_content("")
    end, 100)
  end

  self:record_container_geometry()

  api.nvim_create_autocmd("User", {
    group = self.augroup,
    pattern = "AvanteInputSubmitted",
    callback = function(ev)
      if ev.data and ev.data.request then self:handle_submit(ev.data.request) end
    end,
  })

  return self
end

function Sidebar:get_selected_files_container_height()
  local selected_filepaths_ = self.file_selector:get_selected_filepaths()
  return math.min(Config.windows.selected_files.height, #selected_filepaths_ + 1)
end

function Sidebar:adjust_selected_files_container_layout()
  if not Utils.is_valid_container(self.containers.selected_files, true) then return end

  local win_height = self:get_selected_files_container_height()
  api.nvim_win_set_config(self.containers.selected_files.winid, { height = math.max(1, win_height) })
end

function Sidebar:adjust_selected_code_container_layout()
  if not Utils.is_valid_container(self.containers.selected_code, true) then return end

  local win_height = self:get_selected_code_container_height()
  api.nvim_win_set_config(self.containers.selected_code.winid, { height = math.max(1, win_height) })
end

function Sidebar:adjust_todos_container_layout()
  if not Utils.is_valid_container(self.containers.todos, true) then return end

  local win_height = self:get_todos_container_height()
  api.nvim_win_set_config(self.containers.todos.winid, { height = math.max(1, win_height) })
end

function Sidebar:create_selected_files_container()
  if self.containers.selected_files then self.containers.selected_files:unmount() end

  local selected_filepaths = self.file_selector:get_selected_filepaths()
  if #selected_filepaths == 0 then
    self.file_selector:off("update")
    self.file_selector:on("update", function() self:create_selected_files_container() end)
    return
  end

  self.containers.selected_files = Split({
    enter = false,
    relative = {
      type = "win",
      winid = self:get_split_candidate("selected_files"),
    },
    buf_options = vim.tbl_deep_extend("force", buf_options, {
      modifiable = false,
      buftype = "nofile",
      filetype = "AvanteSelectedFiles",
    }),
    win_options = vim.tbl_deep_extend("force", base_win_options, {
      fillchars = Config.windows.fillchars,
    }),
    position = "bottom",
    size = {
      height = 2,
    },
  })
  self.containers.selected_files:mount()

  local function render()
    local selected_filepaths_ = self.file_selector:get_selected_filepaths()
    if #selected_filepaths_ == 0 then
      if Utils.is_valid_container(self.containers.selected_files) then self.containers.selected_files:unmount() end
      return
    end

    if not Utils.is_valid_container(self.containers.selected_files, true) then
      self:create_selected_files_container()
      if not Utils.is_valid_container(self.containers.selected_files, true) then
        Utils.warn("Failed to create or find selected files container window.")
        return
      end
    end

    local lines_to_set = {}
    ---@type {line_nr: integer, icon: string, hl: string?}[]
    local highlights_to_apply = {}

    local project_path = Utils.root.get()
    for i, filepath in ipairs(selected_filepaths_) do
      local icon, hl = Utils.filesystem.get_file_icon(filepath)
      local renderpath = Utils.filesystem.normalize_display(filepath, project_path)
      local formatted_line = string.format("%s %s", icon, renderpath)
      table.insert(lines_to_set, formatted_line)
      if hl and hl ~= "" then table.insert(highlights_to_apply, { line_nr = i, icon = icon, hl = hl }) end
    end

    ---@type integer
    local selected_files_count = #lines_to_set
    local selected_files_buf = api.nvim_win_get_buf(self.containers.selected_files.winid)
    Utils.unlock_buf(selected_files_buf)
    api.nvim_buf_clear_namespace(selected_files_buf, SELECTED_FILES_ICON_NAMESPACE, 0, -1)
    api.nvim_buf_set_lines(selected_files_buf, 0, -1, true, lines_to_set)

    for _, highlight_info in ipairs(highlights_to_apply) do
      local line_idx = highlight_info.line_nr - 1
      local icon_bytes = #highlight_info.icon
      pcall(api.nvim_buf_set_extmark, selected_files_buf, SELECTED_FILES_ICON_NAMESPACE, line_idx, 0, {
        end_col = icon_bytes,
        hl_group = highlight_info.hl,
        priority = PRIORITY,
      })
    end

    Utils.lock_buf(selected_files_buf)
    local win_height = self:get_selected_files_container_height()
    api.nvim_win_set_config(self.containers.selected_files.winid, { height = math.max(1, win_height) })
    self:render_header(
      self.containers.selected_files.winid,
      selected_files_buf,
      string.format(
        "%sSelected (%d file%s)",
        Utils.icon(" "),
        selected_files_count,
        selected_files_count > 1 and "s" or ""
      ),
      Highlights.SUBTITLE,
      Highlights.REVERSED_SUBTITLE
    )
    self:adjust_layout()
  end

  self.file_selector:on("update", render)

  local function remove_file(line_number) self.file_selector:remove_selected_filepaths_with_index(line_number) end

  -- Set up keybinding to remove files
  self.containers.selected_files:map("n", Config.mappings.sidebar.remove_file, function()
    local line_number = api.nvim_win_get_cursor(self.containers.selected_files.winid)[1]
    remove_file(line_number)
  end, { noremap = true, silent = true })

  self.containers.selected_files:map("x", Config.mappings.sidebar.remove_file, function()
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
    local start_line = math.min(vim.fn.line("v"), vim.fn.line("."))
    local end_line = math.max(vim.fn.line("v"), vim.fn.line("."))
    for _ = start_line, end_line do
      remove_file(start_line)
    end
  end, { noremap = true, silent = true })

  self.containers.selected_files:map(
    "n",
    Config.mappings.sidebar.add_file,
    function() self.file_selector:open() end,
    { noremap = true, silent = true }
  )

  -- Set up autocmd to show hint on cursor move
  self.containers.selected_files:on({ event.CursorMoved }, function() self:show_selected_files_hint() end, {})

  -- Clear hint when leaving the window
  self.containers.selected_files:on(event.BufLeave, function() self:close_selected_files_hint() end, {})

  self:setup_window_navigation(self.containers.selected_files)

  render()
end

function Sidebar:create_todos_container()
  local history = self.chat_history
  if history == nil or #history.todos == 0 then
    if self.containers.todos and Utils.is_valid_container(self.containers.todos) then
      self.containers.todos:unmount()
    end
    self.containers.todos = nil
    self:adjust_layout()
    return
  end

  -- Calculate safe height to prevent "Not enough room" error
  local safe_height = math.min(3, math.max(1, vim.o.lines - 5))

  if not Utils.is_valid_container(self.containers.todos, true) then
    self.containers.todos = Split({
      enter = false,
      relative = {
        type = "win",
        winid = self:get_split_candidate("todos"),
      },
      buf_options = vim.tbl_deep_extend("force", buf_options, {
        modifiable = false,
        swapfile = false,
        buftype = "nofile",
        bufhidden = "wipe",
        filetype = "AvanteTodos",
      }),
      win_options = vim.tbl_deep_extend("force", base_win_options, {
        fillchars = Config.windows.fillchars,
      }),
      position = "bottom",
      size = {
        height = safe_height,
      },
    })

    local ok, err = pcall(function()
      self.containers.todos:mount()
      self:setup_window_navigation(self.containers.todos)
    end)
    if not ok then
      Utils.debug("Failed to create todos container:", err)
      self.containers.todos = nil
      return
    end
  end
  local done_count = 0
  local total_count = #history.todos
  local focused_idx = 1
  local todos_content_lines = {}
  for idx, todo in ipairs(history.todos) do
    local status_content = "[ ]"
    if todo.status == "done" then
      done_count = done_count + 1
      status_content = "[x]"
    end
    if todo.status == "doing" then status_content = "[-]" end
    local line = string.format("%s %d. %s", status_content, idx, todo.content)
    if todo.status == "cancelled" then line = "~~" .. line .. "~~" end
    if todo.status ~= "todo" then focused_idx = idx + 1 end
    table.insert(todos_content_lines, line)
  end
  if focused_idx > #todos_content_lines then focused_idx = #todos_content_lines end
  local todos_buf = api.nvim_win_get_buf(self.containers.todos.winid)
  Utils.unlock_buf(todos_buf)
  api.nvim_buf_set_lines(todos_buf, 0, -1, false, todos_content_lines)
  pcall(function() api.nvim_win_set_cursor(self.containers.todos.winid, { focused_idx, 0 }) end)
  Utils.lock_buf(todos_buf)
  self:render_header(
    self.containers.todos.winid,
    todos_buf,
    Utils.icon(" ") .. "Todos" .. " (" .. done_count .. "/" .. total_count .. ")",
    Highlights.SUBTITLE,
    Highlights.REVERSED_SUBTITLE
  )

  local ok, err = pcall(function() self:adjust_layout() end)
  if not ok then Utils.debug("Failed to adjust layout after todos creation:", err) end
end

function Sidebar:adjust_layout()
  self:adjust_result_container_layout()
  self:adjust_todos_container_layout()
  self:adjust_selected_code_container_layout()
  self:adjust_selected_files_container_layout()
end

return Sidebar
