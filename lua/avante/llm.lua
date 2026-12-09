---@mod avante-llm Stream manager
---@brief [[
---A central module of avante in charge of coordinating other modules to submit information and handle the stream.
---@brief ]]
---@tag avante-upload
---@brief [[
---An LLM accepts text or often images. Some providers exceptionally accepts other formats
---like pdfs for openai.
---Avante warns you when it does not support sending a type of file
---@brief ]]
local api = vim.api
local fn = vim.fn
local uv = vim.uv

local ACPClient = require("avante.libs.acp_client")
local RigClient = require("avante.libs.rig_client")

local Utils = require("avante.utils")
local Filesystem = require("avante.utils.filesystem")
local Prompts = require("avante.utils.prompts")
local Config = require("avante.config")
local Api = require("avante.api")
local Path = require("avante.path")
local Providers = require("avante.providers")
local LLMToolHelpers = require("avante.llm_tools.helpers")
local LLMTools = require("avante.llm_tools")
local History = require("avante.history")
local HistoryRender = require("avante.history.render")
local AcpReplay = require("avante.history.acp_replay")
local log = require("avante.utils.log")

---@class avante.LLM
local M = {}

M.CANCEL_PATTERN = "AvanteLLMEscape"

------------------------------Prompt and type------------------------------

local group = api.nvim_create_augroup("avante_llm", { clear = true })

---@param prev_memory string | nil
---@param history_messages avante.HistoryMessage[]
---@param cb fun(memory: avante.ChatMemory | nil, failure?: AvanteLLMStopCallbackOptions): nil
function M.summarize_memory(prev_memory, history_messages, cb)
  local system_prompt =
    [[You are an expert coding assistant. Your goal is to generate a concise, structured summary of the conversation below that captures all essential information needed to continue development after context replacement. Include tasks performed, code areas modified or reviewed, key decisions or assumptions, test results or errors, and outstanding tasks or next steps.]]
  if #history_messages == 0 then
    cb(nil)
    return
  end
  ---@type string?
  local latest_timestamp = nil
  ---@type string?
  local latest_message_uuid = nil
  for idx = #history_messages, 1, -1 do
    local message = history_messages[idx]
    if not message.is_dummy then
      latest_timestamp = message.timestamp
      latest_message_uuid = message.uuid
      break
    end
  end
  if not latest_timestamp or not latest_message_uuid then
    cb(nil)
    return
  end
  local conversation_items = vim
    .iter(history_messages)
    :map(function(msg) return msg.message.role .. ": " .. HistoryRender.message_to_text(msg, history_messages) end)
    :totable()
  local conversation_text = table.concat(conversation_items, "\n")
  local user_prompt = "Here is the conversation so far:\n"
    .. conversation_text
    .. "\n\nPlease summarize this conversation, covering:\n1. Tasks performed and outcomes\n2. Code files, modules, or functions modified or examined\n3. Important decisions or assumptions made\n4. Errors encountered and test or build results\n5. Remaining tasks, open questions, or next steps\nProvide the summary in a clear, concise format."
  if prev_memory then user_prompt = user_prompt .. "\n\nThe previous summary is:\n\n" .. prev_memory end
  local messages = {
    {
      role = "user",
      content = user_prompt,
    },
  }
  local response_content = ""
  local provider = Providers.get_memory_summary_provider()
  M.request({
    provider = provider,
    prompt_opts = {
      system_prompt = system_prompt,
      messages = messages,
    },
    handler_opts = {
      on_start = function(_) end,
      on_chunk = function(chunk)
        if not chunk then return end
        response_content = response_content .. chunk
      end,
      on_stop = function(stop_opts)
        if stop_opts.error ~= nil or stop_opts.reason ~= "complete" then
          local failure = stop_opts
          if stop_opts.reason ~= "cancelled" then
            failure = {
              reason = "error",
              error = string.format("summarize memory failed: %s", vim.inspect(stop_opts.error or stop_opts.reason)),
            }
          end
          cb(nil, failure)
          return
        end
        response_content = Utils.trim_think_content(response_content)
        local memory = {
          content = response_content,
          last_summarized_timestamp = latest_timestamp,
          last_message_uuid = latest_message_uuid,
        }
        cb(memory)
      end,
    },
  })
end

---@param user_input string
---@param cb fun(error: string | nil): nil
function M.generate_todos(user_input, cb)
  local system_prompt =
    [[You are an expert coding assistant. Please generate a todo list to complete the task based on the user input and pass the todo list to the write_todos tool.]]
  local messages = {
    { role = "user", content = user_input },
  }

  local provider = Providers[Config.provider]
  local tools = {
    require("avante.llm_tools.write_todos"),
  }

  ---@type avante.HistoryMessage[]
  local history_messages = {}
  cb = Utils.call_once(cb)

  M.request({
    provider = provider,
    prompt_opts = {
      system_prompt = system_prompt,
      messages = messages,
      tools = tools,
    },
    handler_opts = {
      on_start = function() end,
      on_chunk = function() end,
      on_messages_add = function(msgs)
        msgs = vim.islist(msgs) and msgs or { msgs }
        ---@cast msgs avante.HistoryMessage[]
        for _, msg in ipairs(msgs) do
          if not msg.uuid then msg.uuid = Utils.uuid() end
          local idx = nil
          for i, m in ipairs(history_messages) do
            if m.uuid == msg.uuid then
              idx = i
              break
            end
          end
          if idx ~= nil then
            history_messages[idx] = msg
          else
            table.insert(history_messages, msg)
          end
        end
      end,
      on_stop = function(stop_opts)
        if stop_opts.error ~= nil then
          Utils.error(string.format("generate todos failed: %s", vim.inspect(stop_opts.error)))
          return
        end
        if stop_opts.reason == "tool_use" then
          local pending_tools = History.get_pending_tools(history_messages)
          for _, pending_tool in ipairs(pending_tools) do
            if pending_tool.state == "generated" and pending_tool.name == "write_todos" then
              local result = LLMTools.process_tool_use(tools, pending_tool, {
                session_ctx = {},
                on_complete = function() cb() end,
                tool_use_id = pending_tool.id,
              })
              if result ~= nil then cb() end
            end
          end
        else
          cb()
        end
      end,
    },
  })
end

---@class avante.AgentLoopOptions
---@field system_prompt string
---@field user_input string
---@field tools AvanteLLMTool[]
---@field on_complete fun(error: string | nil): nil
---@field session_ctx? avante.SessionContext
---@field on_tool_log? fun(tool_id: string, tool_name: string, log: string, state: AvanteLLMToolUseState): nil
---@field on_start? fun(): nil
---@field on_chunk? fun(chunk: string): nil
---@field on_messages_add? fun(messages: avante.HistoryMessage[]): nil

---@param opts avante.AgentLoopOptions
function M.agent_loop(opts)
  local messages = {}
  table.insert(messages, { role = "user", content = "<task>" .. opts.user_input .. "</task>" })

  local memory_content = nil
  ---@type avante.HistoryMessage[]
  local history_messages = {}
  local function no_op() end
  ---@type avante.SessionContext
  local session_ctx = vim.tbl_extend("force", {}, opts.session_ctx or {})
  session_ctx.previous_response_id = nil
  session_ctx.resolved_api_route = nil

  ---@type AvanteLLMStreamOptions
  local stream_options = {
    ask = true,
    memory = memory_content,
    code_lang = "unknown",
    provider = Providers[Config.provider],
    get_history_messages = function() return history_messages end,
    on_tool_log = opts.on_tool_log or no_op,
    on_messages_add = function(msgs)
      msgs = vim.islist(msgs) and msgs or { msgs }
      ---@cast msgs avante.HistoryMessage[]
      for _, msg in ipairs(msgs) do
        local idx = nil
        for i, m in ipairs(history_messages) do
          if m.uuid == msg.uuid then
            idx = i
            break
          end
        end
        if idx ~= nil then
          history_messages[idx] = msg
        else
          table.insert(history_messages, msg)
        end
      end
      if opts.on_messages_add then opts.on_messages_add(msgs) end
    end,
    session_ctx = session_ctx,
    prompt_opts = {
      system_prompt = opts.system_prompt,
      tools = opts.tools,
      messages = messages,
    },
    on_start = opts.on_start or no_op,
    on_chunk = opts.on_chunk or no_op,
    on_stop = function(stop_opts)
      if stop_opts.error ~= nil then
        local err = string.format("dispatch_agent failed: %s", vim.inspect(stop_opts.error))
        opts.on_complete(err)
        return
      end
      opts.on_complete(nil)
    end,
  }

  ---@type AvanteLLMMemorySummarizeCallback
  local function on_memory_summarize(pending_compaction_history_messages, on_stop)
    ---@type table<string, boolean>
    local compaction_history_message_uuids = {}
    for _, msg in ipairs(pending_compaction_history_messages or {}) do
      compaction_history_message_uuids[msg.uuid] = true
    end
    M.summarize_memory(memory_content, pending_compaction_history_messages or {}, function(memory, failure)
      if failure then return on_stop(failure) end
      local request_state = rawget(stream_options, "_request_state")
      if request_state and request_state.finished then return end
      if memory then stream_options.memory = memory.content end
      local new_history_messages = {}
      for _, msg in ipairs(history_messages) do
        if not compaction_history_message_uuids[msg.uuid] then table.insert(new_history_messages, msg) end
      end
      history_messages = new_history_messages
      M._stream(stream_options)
    end)
  end

  stream_options.on_memory_summarize = on_memory_summarize

  M._stream(stream_options)
end

--- Loads prompt from various locations:
--- - see config.instructions_file (defaults to avante.md)
--- - depending on your mode either legacy.avanterules or agentic.avanterules
--- - system info
--- - selected files
---@see avante-sidebar:get_generate_prompts_options
---@param opts AvanteGeneratePromptsOptions
---@return AvantePromptOptions
function M.generate_prompts(opts)
  local project_instruction_file = Config.instructions_file
  local project_root = opts.acp_context and opts.acp_context.cwd
    or (opts.session_ctx and opts.session_ctx.project_root)
    or Utils.get_project_root()
  local instruction_file_path = vim.fs.joinpath(project_root, project_instruction_file)

  if Utils.filesystem.exists(instruction_file_path) and not opts._instructions_loaded then
    log.info("Loading instructions from " .. instruction_file_path)
    local lines = Utils.read_file_from_buf_or_disk(vim.fs.abspath(instruction_file_path))
    local instruction_content = lines and table.concat(lines, "\n") or ""

    opts.instructions = (opts.instructions or "") .. "\n" .. instruction_content
    opts._instructions_loaded = true
  end

  local mode = opts.mode or Config.mode

  -- Check if the instructions contains an image path
  local image_paths = {}
  if opts.prompt_opts and opts.prompt_opts.image_paths then
    image_paths = vim.list_extend(image_paths, opts.prompt_opts.image_paths)
  end
  local document_paths = {}
  if opts.prompt_opts and opts.prompt_opts.document_paths then
    document_paths = vim.list_extend(document_paths, opts.prompt_opts.document_paths)
  end

  Path.prompts.initialize(Path.prompts.get_templates_dir(project_root), project_root)

  local system_info = Utils.get_system_info()

  local tools = {}
  if opts.tools then tools = vim.list_extend(tools, opts.tools) end
  if opts.prompt_opts and opts.prompt_opts.tools then tools = vim.list_extend(tools, opts.prompt_opts.tools) end

  local is_acp_provider = false
  if not opts.provider then is_acp_provider = opts.acp_context ~= nil or Api.is_acp_provider() end
  local model_name = "unknown"
  local context_window = nil
  ---@type "chat"|"responses"|nil
  local resolved_api_route = opts.session_ctx and opts.session_ctx.resolved_api_route or nil
  local use_file_paths = false
  ---@type AvanteProviderFunctor?
  local provider
  if not is_acp_provider then
    provider = opts.provider or Providers[Config.provider]
    model_name = provider.model or "unknown"
    if resolved_api_route == nil then resolved_api_route = Providers.resolve_api_route(provider, opts.prompt_opts) end
    context_window = provider.context_window
    use_file_paths = mode == "agentic"
      and not provider.disable_tools
      and vim.iter(tools):any(function(tool) return tool.name == "view" end)
  end

  local selected_files = opts.selected_files or {}
  -- Binary files cannot be rendered into the text prompt; skip them instead of failing the whole render.
  local function skip_binary(filepath)
    Utils.warn("Not sending binary unsupported file: " .. filepath .. " (see `:h avante-upload`)", { once = true })
  end
  if opts.selected_filepaths then
    for _, filepath in ipairs(opts.selected_filepaths) do
      local path = vim.fn.isabsolutepath(filepath) == 0
          and filepath:sub(1, 7) ~= "term://"
          and vim.fs.joinpath(project_root, filepath)
        or filepath
      local kind = Utils.file_kind(path)
      if kind == "image" then
        -- Sent as image content next to the user message rather than as prompt text.
        if not vim.tbl_contains(image_paths, path) then table.insert(image_paths, path) end
      elseif kind == "pdf" and Providers.support_pdf(provider) then
        if not vim.tbl_contains(document_paths, path) then table.insert(document_paths, path) end
      elseif kind == "pdf" then
        -- The provider cannot read PDFs: inline their text, even in agentic mode, since `view` cannot read them.
        local text, err = Utils.pdf_to_text(path)
        if text then
          table.insert(selected_files, { path = filepath, content = text, file_type = "text" })
        else
          Utils.warn("Not sending PDF " .. filepath .. " to the model: " .. err, { once = true })
        end
      elseif kind == "binary" then
        skip_binary(filepath)
      elseif use_file_paths and filepath:sub(1, 7) ~= "term://" and LLMToolHelpers.has_permission_to_access(path) then
        table.insert(selected_files, { path = filepath, file_type = Utils.get_filetype(filepath) })
      else
        local lines, error = Utils.read_file_from_buf_or_disk(path)
        if error ~= nil then
          Utils.error("error reading file: " .. error)
        else
          local content = table.concat(lines or {}, "\n")
          if Utils.is_text(content) then
            local filetype = Utils.get_filetype(filepath)
            table.insert(selected_files, { path = filepath, content = content, file_type = filetype })
          else
            skip_binary(filepath)
          end
        end
      end
    end
  end

  ---@type table<string, string>
  local viewed_files = {}
  if opts.history_messages then
    for _, message in ipairs(opts.history_messages) do
      local use = History.Helpers.get_tool_use_data(message)
      if use and use.name == "view" and use.input.path then
        local uniform_path = Utils.uniform_path(use.input.path)
        viewed_files[uniform_path] = use.id
      end
    end
  end

  selected_files = vim
    .iter(selected_files)
    :filter(function(file) return file.content == nil or viewed_files[file.path] == nil end)
    :totable()

  local template_opts = {
    ask = opts.ask, -- TODO: add mode without ask instruction
    code_lang = opts.code_lang,
    selected_files = selected_files,
    selected_code = opts.selected_code,
    recently_viewed_files = opts.recently_viewed_files,
    project_context = opts.project_context,
    diagnostics = opts.diagnostics,
    system_info = system_info,
    model_name = model_name,
    memory = opts.memory,
    enable_fastapply = Config.behaviour.enable_fastapply,
  }

  -- Removed the original todos processing logic, now handled in context_messages

  ---@type string
  local system_prompt
  if opts.prompt_opts and opts.prompt_opts.system_prompt then
    system_prompt = opts.prompt_opts.system_prompt
  else
    Utils.debug("Load system_prompt for mode " .. mode)
    system_prompt = Path.prompts.render_mode(mode, template_opts)
  end

  local configured_system_prompt = Config.system_prompt
  if configured_system_prompt ~= nil then
    ---@type string
    local custom_system_prompt
    if type(configured_system_prompt) == "function" then
      Utils.debug("Loading system_prompt from function...")
      custom_system_prompt = configured_system_prompt()
    elseif type(configured_system_prompt) == "string" then
      custom_system_prompt = configured_system_prompt
    end

    if custom_system_prompt ~= nil and custom_system_prompt ~= "" and custom_system_prompt ~= "null" then
      Utils.debug("Appending g:avante.system_prompt to system prompt")
      system_prompt = system_prompt .. "\n\n" .. custom_system_prompt
    end
  end

  ---@type AvanteLLMMessage[]
  local context_messages = {}
  if opts.prompt_opts and opts.prompt_opts.messages then
    context_messages = vim.list_extend(context_messages, opts.prompt_opts.messages)
  end

  if opts.project_context ~= nil and opts.project_context ~= "" and opts.project_context ~= "null" then
    local project_context = Path.prompts.render_file("_project.avanterules", template_opts)
    if project_context ~= "" then
      table.insert(context_messages, { role = "user", content = project_context, visible = false, is_context = true })
    end
  end

  if opts.diagnostics ~= nil and opts.diagnostics ~= "" and opts.diagnostics ~= "null" then
    local diagnostics = Path.prompts.render_file("_diagnostics.avanterules", template_opts)
    if diagnostics ~= "" then
      table.insert(context_messages, { role = "user", content = diagnostics, visible = false, is_context = true })
    end
  end

  if #selected_files > 0 or opts.selected_code ~= nil then
    local code_context = Path.prompts.render_file("_context.avanterules", template_opts)
    if code_context ~= "" then
      table.insert(context_messages, { role = "user", content = code_context, visible = false, is_context = true })
    end
  end

  if opts.memory ~= nil and opts.memory ~= "" and opts.memory ~= "null" then
    local memory = Path.prompts.render_file("_memory.avanterules", template_opts)
    if memory ~= "" then
      table.insert(context_messages, { role = "user", content = memory, visible = false, is_context = true })
    end
  end

  local pending_compaction_history_messages = {}
  if opts.prompt_opts and opts.prompt_opts.pending_compaction_history_messages then
    pending_compaction_history_messages =
      vim.list_extend(pending_compaction_history_messages, opts.prompt_opts.pending_compaction_history_messages)
  end

  if context_window and context_window > 0 then
    if opts.get_tokens_usage then
      local tokens_usage = opts.get_tokens_usage()
      if tokens_usage and tokens_usage.prompt_tokens ~= nil and tokens_usage.completion_tokens ~= nil then
        local target_tokens = context_window * 0.9
        local tokens_count = tokens_usage.prompt_tokens + tokens_usage.completion_tokens
        if tokens_count > target_tokens then pending_compaction_history_messages = opts.history_messages end
      end
    end
  end

  ---@type AvanteLLMMessage[]
  local messages = vim.deepcopy(context_messages)
  for _, msg in ipairs(History.sort_messages(opts.history_messages or {})) do
    local message = msg.message
    if msg.is_user_submission or msg.is_dummy then message = vim.deepcopy(message) end
    if msg.is_dummy then message.is_dummy = true end
    if msg.is_user_submission then
      local content = message.content
      if Config.mode == "agentic" then
        if type(content) == "string" then
          message.content = "<task>" .. content .. "</task>"
        elseif type(content) == "table" then
          for idx, item in ipairs(content) do
            if type(item) == "string" then
              item = "<task>" .. item .. "</task>"
              content[idx] = item
            elseif type(item) == "table" and item.type == "text" then
              item.content = "<task>" .. item.content .. "</task>"
              content[idx] = item
            end
          end
        end
      end
    end
    table.insert(messages, message)
  end

  messages = vim
    .iter(messages)
    :filter(function(msg) return type(msg.content) ~= "string" or msg.content ~= "" end)
    :totable()

  if opts.instructions ~= nil and opts.instructions ~= "" then
    ---@type AvanteLLMMessage[]
    messages = vim.list_extend(messages, { { role = "user", content = opts.instructions } })
  end

  opts.session_ctx = opts.session_ctx or {}
  opts.session_ctx.project_root = project_root
  opts.session_ctx.resolved_api_route = resolved_api_route
  opts.session_ctx.system_prompt = system_prompt
  opts.session_ctx.messages = messages

  -- Set tools to nil if empty to avoid sending empty arrays to APIs that require
  -- tools to be either non-existent or have at least one item
  if #tools == 0 then tools = nil end

  local agents_rules = Prompts.get_agents_rules_prompt()
  if agents_rules then system_prompt = system_prompt .. "\n\n" .. agents_rules end
  local cursor_rules = Prompts.get_cursor_rules_prompt(selected_files)
  if cursor_rules then
    Utils.debug("Found cursor rules prompt")
    system_prompt = system_prompt .. "\n\n" .. cursor_rules
  end

  ---@type AvantePromptOptions
  return {
    system_prompt = system_prompt,
    instructions = opts.instructions,
    messages = messages,
    image_paths = image_paths,
    document_paths = document_paths,
    tools = tools,
    pending_compaction_history_messages = pending_compaction_history_messages,
  }
end

---@param opts AvanteGeneratePromptsOptions
---@return integer
function M.calculate_tokens(opts)
  if Api.is_acp_provider() then return 0 end
  local prompt_opts = M.generate_prompts(opts)
  local tokens = Utils.tokens.calculate_tokens(prompt_opts.system_prompt)
  for _, message in ipairs(prompt_opts.messages) do
    tokens = tokens + Utils.tokens.calculate_tokens(message.content)
  end
  return tokens
end

---@param opts avante.LLMRequestOpts
---@return table?
function M.request(opts)
  local provider = opts.provider
  local prompt_opts = opts.prompt_opts
  local handler_opts = opts.handler_opts

  return RigClient.start(provider, prompt_opts, handler_opts, opts.on_response_headers, opts.session_ctx)
end

---@type table<avante.LLMRequestState, boolean>
local active_request_states = setmetatable({}, { __mode = "k" })

---@param request_state avante.LLMRequestState
local function stop_retry_timer(request_state)
  if request_state.retry_timer then
    request_state.retry_timer:stop()
    pcall(function() request_state.retry_timer:close() end)
    request_state.retry_timer = nil
  end
end

---@param request_state avante.LLMRequestState
---@return boolean
local function finish_request(request_state)
  if request_state.finished then return false end
  request_state.finished = true
  request_state.on_cancel = nil
  request_state.request = nil
  stop_retry_timer(request_state)
  active_request_states[request_state] = nil
  return true
end

local function release_transient_acp_client(opts, acp_client)
  if opts.acp_transient_client then pcall(acp_client.stop, acp_client) end
end

---@param opts AvanteLLMStreamOptions
local function close_acp_request(opts)
  local request = opts.acp_request
  if not request then return end
  request.finished = true
  if request.cancel_autocmd then
    pcall(api.nvim_del_autocmd, request.cancel_autocmd)
    request.cancel_autocmd = nil
  end
end

local function finish_acp_request(opts, acp_client, result, stop_client)
  if opts.acp_request and opts.acp_request.finished then return end
  close_acp_request(opts)
  if stop_client then
    pcall(acp_client.stop, acp_client)
  else
    release_transient_acp_client(opts, acp_client)
  end
  if opts.on_stop then opts.on_stop(result) end
end

local function track_acp_request(opts, acp_client)
  if opts.acp_request then return opts.acp_request end
  local request = { finished = false, cancelled = false }
  opts.acp_request = request
  request.cancel_autocmd = api.nvim_create_autocmd("User", {
    group = group,
    pattern = M.CANCEL_PATTERN,
    once = true,
    callback = function()
      request.cancel_autocmd = nil
      if request.finished then return end
      request.cancelled = true
      local cancelled_text = "\n*[Request cancelled by user.]*\n"
      if opts.on_messages_add then
        opts.on_messages_add({ History.Message:new("assistant", cancelled_text, { just_for_display = true }) })
      end
      if request.prompt_session_id then
        acp_client:cancel_session(request.prompt_session_id)
      else
        finish_acp_request(opts, acp_client, { reason = "cancelled" }, true)
      end
    end,
  })
  return request
end

---@param opts AvanteLLMStreamOptions
---@return { cwd: string, provider: AvanteACPProvider }
local function acp_context(opts)
  if not opts.acp_context then
    opts.acp_context = {
      cwd = Utils.root.get(),
      provider = vim.deepcopy(assert(Config.acp_providers[Config.provider], "ACP provider is not configured")),
    }
  end
  return opts.acp_context
end

---@protected
---@param opts AvanteLLMStreamOptions
function M._stream_acp(opts)
  Utils.debug("use ACP", Config.provider)
  opts.acp_sidebar = opts.acp_sidebar or require("avante").get()
  close_acp_request(opts)
  opts.acp_request = nil
  opts.acp_transient_client = opts.on_save_acp_client == nil
  ---@type table<string, avante.HistoryMessage>
  local tool_call_messages = {}
  local resolved_tool_calls = {}
  ---@type avante.HistoryMessage?
  local last_tool_call_message = nil
  local acp_provider = acp_context(opts).provider
  ---@type string?, integer
  local prev_text_message_id, prev_text_message_length = nil, 0
  ---@type avante.HistoryMessage[]
  local history_messages = {}
  local get_history_messages = function()
    if opts.get_history_messages then return opts.get_history_messages() end
    return history_messages
  end
  ---@param messages avante.HistoryMessage[]
  local on_messages_add = function(messages)
    if opts.on_chunk then
      for _, message in ipairs(messages) do
        if message.message.role == "assistant" and type(message.message.content) == "string" then
          ---@type string
          local content = message.message.content --[[@as string]]
          if message.uuid ~= prev_text_message_id then prev_text_message_length = 0 end
          local chunk = content:sub(prev_text_message_length + 1)
          opts.on_chunk(chunk)
          prev_text_message_id, prev_text_message_length = message.uuid, #message.message.content
        end
      end
    end
    if opts.on_messages_add then
      opts.on_messages_add(messages)
    else
      for _, message in ipairs(messages) do
        local idx = nil
        for i, m in ipairs(history_messages) do
          if m.uuid == message.uuid then
            idx = i
            break
          end
        end
        if idx ~= nil then
          history_messages[idx] = message
        else
          table.insert(history_messages, message)
        end
      end
    end
  end
  local function apply_conversation_update(update)
    local changed, tool_call = AcpReplay.apply_update({
      messages = get_history_messages(),
      tool_calls = tool_call_messages,
      resolved_tool_calls = resolved_tool_calls,
    }, update)
    if tool_call then last_tool_call_message = tool_call end
    if #changed > 0 then on_messages_add(changed) end
    return tool_call
  end
  local acp_client = opts.acp_client
  local session_id = opts.acp_session_id
  local acp_client_config = acp_client and acp_client.config
  local is_same_acp_command_invocation = ACPClient.is_same_process_config(acp_client_config, acp_provider)
  local can_update_request = acp_client and type(acp_client.update_request_context) == "function"
  if acp_client and (not is_same_acp_command_invocation or not acp_client:is_ready() or not can_update_request) then
    Utils.debug("reset stale ACP client", acp_client_config and acp_client_config.command, acp_provider.command)
    pcall(function() acp_client:stop() end)
    acp_client = nil
    opts.acp_client = nil
    if not is_same_acp_command_invocation then
      session_id = nil
      opts.acp_session_id = nil
    end
  end
  if acp_client then acp_client.update_request_context(opts) end
  if not acp_client then
    local acp_config = vim.tbl_deep_extend("force", acp_provider, {
      ---@type ACPHandlers
      handlers = {
        on_config_change = function()
          if opts.on_acp_config_change then opts.on_acp_config_change() end
        end,
        on_session_update = function(update)
          if update.sessionUpdate == "notice" then
            ---@cast update {severity: "info"|"warning"|"error", title: string, description?: string}
            local notify = ({ info = Utils.info, warning = Utils.warn, error = Utils.error })[update.severity]
              or Utils.info
            local message = update.title
            if update.description and update.description ~= "" then message = message .. "\n" .. update.description end
            notify(message)
            return
          end

          -- Replayed updates from session/load duplicate content already in
          -- the chat history; rendering them would re-append old messages and
          -- navigate the editor to files edited in the loaded session.
          if update._replayed then return end

          if update.sessionUpdate == "plan" then
            local request_opts = opts
            local todos = {}
            ---@type {status: string, content: string, priority: string}[]
            local entries = update.entries
            for idx, entry in ipairs(entries) do
              local status = "todo"
              if entry.status == "in_progress" then status = "doing" end
              if entry.status == "completed" then status = "done" end
              ---@type avante.TODO
              local todo = {
                id = tostring(idx),
                content = entry.content,
                status = status,
                priority = entry.priority,
              }
              table.insert(todos, todo)
            end
            vim.schedule(function()
              if opts == request_opts and request_opts.update_todos then request_opts.update_todos(todos) end
            end)
            return
          end

          -- Context window occupancy (and optional cumulative cost), not
          -- per-request token counts: keep it apart from update_tokens_usage,
          -- which accumulates values.
          if update.sessionUpdate == "usage_update" then
            if type(update.used) ~= "number" or type(update.size) ~= "number" then return end
            local request_opts = opts
            ---@type avante.ACPContextUsage
            local usage = { used = update.used, size = update.size }
            ---@type table|nil
            local cost = update.cost
            if type(cost) == "table" and type(cost.amount) == "number" and type(cost.currency) == "string" then
              usage.cost = { amount = cost.amount, currency = cost.currency }
            end
            vim.schedule(function()
              if opts == request_opts and request_opts.update_acp_context_usage then
                request_opts.update_acp_context_usage(usage)
              end
            end)
            return
          end

          -- Follow agent edit locations: navigate to the file being edited.
          -- Extracted as a function so it can be called from both tool_call
          -- and tool_call_update (some ACP adapters send locations in the
          -- update rather than the initial tool_call).
          local function try_follow_agent_location(upd)
            if
              not Config.behaviour.acp_follow_agent_locations
              or upd.kind ~= "edit"
              or not upd.locations
              or #upd.locations < 1
            then
              return
            end

            local request_opts = opts
            local sidebar = request_opts.acp_sidebar
            if not sidebar or sidebar.is_in_full_view then return end

            vim.schedule(function()
              if
                opts ~= request_opts
                or not acp_client
                or sidebar.acp_client ~= acp_client
                or acp_client.stop_requested
                or (request_opts.acp_request and request_opts.acp_request.cancelled)
                or not sidebar:is_open()
              then
                return
              end

              -- Find a valid code window (non-sidebar window)
              local code_winid = nil
              if sidebar.code.winid and sidebar.code.winid ~= 0 and api.nvim_win_is_valid(sidebar.code.winid) then
                code_winid = sidebar.code.winid
              else
                if not sidebar.id or not api.nvim_tabpage_is_valid(sidebar.id) then return end
                local all_wins = api.nvim_tabpage_list_wins(sidebar.id)
                for _, winid in ipairs(all_wins) do
                  if api.nvim_win_is_valid(winid) and not sidebar:is_sidebar_winid(winid) then
                    code_winid = winid
                    break
                  end
                end
              end

              if not code_winid then return end

              -- Short debounce to prevent double-fires from the same tool call
              local now = uv.now()
              local last_auto_nav = sidebar.acp_last_auto_nav or 0
              if now - last_auto_nav < 200 then return end

              -- Only follow first location to avoid rapid jumping
              ---@type {path: string, line?: integer}?
              local location = upd.locations[1]
              if not location or not location.path then return end

              local abs_path = vim.fn.isabsolutepath(location.path) == 1 and location.path
                or vim.fs.joinpath(request_opts.acp_session_cwd or request_opts.acp_context.cwd, location.path)
              local bufnr = vim.fn.bufadd(abs_path)

              if not bufnr or bufnr == -1 then return end

              if not api.nvim_buf_is_loaded(bufnr) then pcall(vim.fn.bufload, bufnr) end

              local ok = pcall(api.nvim_win_set_buf, code_winid, bufnr)
              if not ok then return end

              local line = location.line or 1
              local line_count = api.nvim_buf_line_count(bufnr)
              local target_line = math.min(line, line_count)

              pcall(api.nvim_win_set_cursor, code_winid, { target_line, 0 })
              pcall(api.nvim_win_call, code_winid, function() vim.cmd("normal! zz") end)

              sidebar.acp_last_auto_nav = now
            end)
          end

          local tool_call_message = apply_conversation_update(update)
          if tool_call_message then
            tool_call_message.tool_use_logs = tool_call_message.tool_use_logs or {}
            tool_call_message.tool_use_log_lines = tool_call_message.tool_use_log_lines or {}
            try_follow_agent_location(tool_call_message.acp_tool_call)
          end

          if update.sessionUpdate == "available_commands_update" then
            local has_cmp, cmp = pcall(require, "cmp")
            if has_cmp then
              local slash_commands_id = require("avante").slash_commands_id
              if slash_commands_id ~= nil then cmp.unregister_source(slash_commands_id) end
              local avante = require("avante")
              avante.slash_commands_id = cmp.register_source("avante_commands", require("cmp_avante.commands"):new())
            end
          end
        end,

        on_request_permission = function(tool_call, options, callback)
          local request = opts.acp_request
          if not request or request.cancelled or request.finished then
            callback(nil)
            return
          end
          local sidebar = opts.acp_sidebar
          if not sidebar then
            Utils.error("Avante sidebar not found")
            callback(nil)
            return
          end

          ---@cast tool_call avante.acp.ToolCall

          local update_type = tool_call_messages[tool_call.toolCallId] and "tool_call_update" or "tool_call"
          local message =
            apply_conversation_update(vim.tbl_extend("force", { sessionUpdate = update_type }, tool_call))
          if not message then
            callback(nil)
            return
          end

          local description = HistoryRender.get_tool_display_name(message)
          local ACPConfirmAdapter = require("avante.ui.acp_confirm_adapter")
          local acp_mapped_options = ACPConfirmAdapter.map_acp_options(options)
          LLMToolHelpers.confirm(description, function(ok, reason, option_id)
            if request.cancelled or request.finished or reason == LLMToolHelpers.CANCEL_TOKEN then
              callback(nil)
            elseif option_id then
              callback(option_id)
            elseif ok and opts.session_ctx and opts.session_ctx.always_yes then
              callback(acp_mapped_options.all)
            elseif ok then
              callback(acp_mapped_options.yes)
            else
              callback(acp_mapped_options.no)
            end

            sidebar.scroll = true
            sidebar._history_cache_invalidated = true
            sidebar:update_content("")
          end, {
            focus = true,
            skip_reject_prompt = true,
            permission_options = options,
            sidebar = sidebar,
          }, opts.session_ctx, tool_call.kind)
        end,
        on_read_file = function(path, line, limit, callback, error_callback)
          local abs_path = vim.fs.abspath(path)
          local lines, err, errname = Utils.read_file_from_buf_or_disk(abs_path)
          if err then
            if error_callback then
              local kind = errname == "ENOENT" and "not_found" or nil
              error_callback(err, kind)
            end
            return
          end
          ---@type string[]
          local file_lines = lines or {}
          if line ~= nil or limit ~= nil then file_lines = ACPClient._slice_lines(file_lines, line, limit) end
          local content = table.concat(file_lines, "\n")
          if
            last_tool_call_message
            and last_tool_call_message.acp_tool_call
            and last_tool_call_message.acp_tool_call.kind == "read"
          then
            if
              last_tool_call_message.acp_tool_call.content
              and next(last_tool_call_message.acp_tool_call.content) == nil
            then
              last_tool_call_message.acp_tool_call.content = {
                {
                  type = "content",
                  content = {
                    type = "text",
                    text = content,
                  },
                },
              }
            end
          end
          callback(content)
        end,
        on_write_file = function(path, content, callback)
          local abs_path = vim.fs.abspath(path)
          local normalized_abs_path = vim.uv.fs_realpath(abs_path) or fn.resolve(vim.fs.abspath(abs_path))
          ---@type integer[]
          local buffers = vim.tbl_filter(
            ---@param bufnr integer
            ---@return boolean
            function(bufnr)
              if not vim.api.nvim_buf_is_valid(bufnr) then return false end
              local name = vim.api.nvim_buf_get_name(bufnr)
              return name ~= ""
                and (vim.uv.fs_realpath(name) or fn.resolve(vim.fs.abspath(name))) == normalized_abs_path
            end,
            vim.api.nvim_list_bufs()
          )
          for _, buf in ipairs(buffers) do
            if vim.bo[buf].modified then
              callback("Cannot write file with unsaved changes: " .. abs_path)
              return
            end
          end
          local ok, err = Filesystem.write_atomically(abs_path, content)
          if not ok then
            callback(err or ("Failed to write file: " .. abs_path))
            return
          end
          for _, buf in ipairs(buffers) do
            if vim.api.nvim_buf_is_loaded(buf) then vim.cmd("checktime " .. buf) end
          end
          callback(nil)
        end,
      },
    })
    ---@cast acp_config avante.acp.ClientConfig
    acp_client = ACPClient:new(acp_config)
    acp_client.update_request_context = function(next_opts)
      close_acp_request(opts)
      opts = next_opts
      tool_call_messages = {}
      resolved_tool_calls = {}
      last_tool_call_message = nil
      prev_text_message_id, prev_text_message_length = nil, 0
      history_messages = {}
    end
    track_acp_request(opts, acp_client)

    -- Save the connecting client so chat switches and cancellation can stop initialization.
    if opts.on_save_acp_client and opts.on_save_acp_client(acp_client) == false then
      close_acp_request(opts)
      pcall(acp_client.stop, acp_client)
      return
    end

    local client_id = "acp_" .. tostring(acp_client) .. "_" .. os.time()
    local has_avante, Avante = pcall(require, "avante")
    if has_avante and Avante.register_acp_client then
      Avante.register_acp_client(client_id, acp_client)
      acp_client.on_dispose = function()
        close_acp_request(opts)
        if Avante.unregister_acp_client then Avante.unregister_acp_client(client_id) end
      end
    end

    acp_client:connect(function(conn_err)
      if opts.acp_request.finished then return end
      -- When importing a session, report failures to the import instead of falling back
      local import_session_id = opts.on_acp_session_load_error and opts.acp_session_id

      if conn_err then
        if acp_client.stop_requested then return end
        if import_session_id then
          close_acp_request(opts)
          pcall(acp_client.stop, acp_client)
          opts.on_acp_session_load_error(import_session_id, conn_err)
          return
        end
        finish_acp_request(opts, acp_client, { reason = "error", error = conn_err })
        return
      end

      -- If we create a new client and it does not support session loading,
      -- remove the old session
      if not acp_client:supports_load_session() then
        if import_session_id then
          close_acp_request(opts)
          pcall(acp_client.stop, acp_client)
          opts.on_acp_session_load_error(import_session_id, {
            kind = "unsupported",
            message = "Agent does not support loading sessions",
          })
          return
        end
        opts.acp_session_id = nil
      end
      -- The caller rejects a client it no longer wants (e.g. it switched chats meanwhile)
      if opts.on_save_acp_client and opts.on_save_acp_client(acp_client) == false then
        close_acp_request(opts)
        pcall(acp_client.stop, acp_client)
        return
      end

      session_id = opts.acp_session_id
      if not session_id then
        M._create_acp_session_and_continue(opts, acp_client)
      else
        M._load_acp_session_and_continue(opts, acp_client, session_id)
      end
    end)
    return
  elseif not session_id then
    M._create_acp_session_and_continue(opts, acp_client)
    return
  end

  if opts.just_connect_acp_client then
    close_acp_request(opts)
    return
  end
  M._continue_stream_acp(opts, acp_client, session_id)
end

---@private
---@param opts AvanteLLMStreamOptions
---@param acp_client avante.acp.ACPClient
function M._create_acp_session_and_continue(opts, acp_client)
  local request = track_acp_request(opts, acp_client)
  if request.finished then return end
  local context = acp_context(opts)
  acp_client:create_session(context.cwd, context.provider.mcp_servers or {}, function(session_id_, err)
    if request.finished then return end
    if err then
      finish_acp_request(opts, acp_client, { reason = "error", error = err })
      return
    end
    if not session_id_ then
      finish_acp_request(opts, acp_client, { reason = "error", error = "Failed to create session" })
      return
    end
    opts.acp_session_id = session_id_
    if opts.on_save_acp_session_id then opts.on_save_acp_session_id(session_id_) end
    if opts.on_acp_config_change then opts.on_acp_config_change() end

    if opts.just_connect_acp_client then
      close_acp_request(opts)
      release_transient_acp_client(opts, acp_client)
      return
    end
    M._continue_stream_acp(opts, acp_client, session_id_)
  end)
end

local function is_missing_acp_session(err)
  return type(err) == "table" and (err.kind == "not_found" or err.kind == "session_not_found")
end

---@param opts AvanteLLMStreamOptions
---@param acp_client avante.acp.ACPClient
---@param session_id string
function M._load_acp_session_and_continue(opts, acp_client, session_id)
  local request = track_acp_request(opts, acp_client)
  if request.finished then return end
  local context = acp_context(opts)
  local project_root = opts.acp_session_cwd or context.cwd
  local mcp_servers = context.provider.mcp_servers or {}

  local on_replay = opts.on_acp_session_replay
  ---@type table[]
  local replayed_updates = {}
  -- When importing a session, collect the conversation the agent replays. (On a normal reload
  -- the replay is marked `_replayed` and ignored, since the chat history already holds it.)
  ---@type avante.acp.LoadSessionOpts|nil
  local load_opts = nil
  if on_replay then
    load_opts = {
      on_replay = function(update)
        if not AcpReplay.is_conversation_update(update) then return false end
        table.insert(replayed_updates, update)
        return true
      end,
    }
  end

  acp_client:load_session(session_id, project_root, mcp_servers, function(_, err)
    if request.finished then return end
    if err then
      if on_replay then
        close_acp_request(opts)
        if opts.on_acp_session_load_error then opts.on_acp_session_load_error(session_id, err) end
      elseif is_missing_acp_session(err) then
        opts.acp_session_id = nil
        M._create_acp_session_and_continue(opts, acp_client)
      else
        finish_acp_request(opts, acp_client, { reason = "error", error = err })
      end
      return
    end

    -- Apply history before the client dispatches any live updates following session/load.
    if on_replay then on_replay(session_id, AcpReplay.to_messages(replayed_updates)) end
    if opts.on_acp_config_change then opts.on_acp_config_change() end

    if opts.just_connect_acp_client then
      close_acp_request(opts)
      vim.schedule(function()
        if opts.on_state_change then opts.on_state_change("initialized") end
      end)
      release_transient_acp_client(opts, acp_client)
      return
    end
    M._continue_stream_acp(opts, acp_client, session_id)
  end, load_opts)
end

---@private
---@param opts AvanteLLMStreamOptions
---@param acp_client avante.acp.ACPClient
---@param session_id string
function M._continue_stream_acp(opts, acp_client, session_id)
  local request = track_acp_request(opts, acp_client)
  if request.finished then return end
  local prompt = {}
  local donot_use_builtin_system_prompt = opts.history_messages ~= nil and #opts.history_messages > 0
  if donot_use_builtin_system_prompt then
    if opts.selected_filepaths then
      for _, filepath in ipairs(opts.selected_filepaths) do
        local abs_path = vim.fn.isabsolutepath(filepath) == 1 and filepath
          or vim.fs.joinpath(acp_context(opts).cwd, filepath)
        local file_name = vim.fn.fnamemodify(abs_path, ":t")
        table.insert(prompt, { type = "resource_link", uri = vim.uri_from_fname(abs_path), name = file_name })
      end
    end
    if opts.selected_code then
      local prompt_item = {
        type = "text",
        text = string.format(
          "<selected_code>\n<path>%s</path>\n<snippet>%s</snippet>\n</selected_code>",
          opts.selected_code.path,
          opts.selected_code.content
        ),
      }
      table.insert(prompt, prompt_item)
    end
  end
  local history_messages = opts.history_messages or {}
  ---@type {content: AvanteLLMMessageContent}?
  local current_message
  for i = #history_messages, 1, -1 do
    if history_messages[i].is_user_submission then
      current_message = history_messages[i].message
      break
    end
  end

  if not current_message then
    -- Internal flows (e.g. inline edit) submit through `instructions` without a history message.
    -- Their system prompt and context messages (selected code, output format) are the task, so send them all.
    local prompt_opts = M.generate_prompts(opts)
    local content = { prompt_opts.system_prompt }
    for _, message in ipairs(prompt_opts.messages) do
      if message.role == "user" then
        local message_content = message.content
        if type(message_content) == "table" then
          vim.list_extend(content, message_content)
        else
          table.insert(content, message_content)
        end
      end
    end
    current_message = { content = content }
  end

  if current_message then
    local content = current_message.content
    if type(content) == "table" then
      for _, item in ipairs(content) do
        if type(item) == "string" then
          table.insert(prompt, { type = "text", text = item })
        elseif type(item) == "table" and item.type == "text" then
          table.insert(prompt, { type = "text", text = item.text })
        end
      end
    elseif type(content) == "string" then
      table.insert(prompt, { type = "text", text = content })
    end
  end
  request.prompt_session_id = session_id
  acp_client:send_prompt(session_id, prompt, function(result, err_)
    if request.finished then return end
    request.prompt_session_id = nil
    if request.cancelled or (result and result.stopReason == "cancelled") then
      finish_acp_request(opts, acp_client, {
        reason = "cancelled",
        error = type(err_) == "table" and err_.kind == "timeout" and err_ or nil,
      })
      return
    end
    if err_ then
      if is_missing_acp_session(err_) and not rawget(opts, "_acp_session_recreated") then
        rawset(opts, "_acp_session_recreated", true)
        if opts.on_save_acp_session_id then opts.on_save_acp_session_id("") end
        opts.acp_session_id = nil
        M._create_acp_session_and_continue(opts, acp_client)
        return
      end
      finish_acp_request(opts, acp_client, { reason = "error", error = err_ })
      return
    end
    rawset(opts, "_acp_session_recreated", nil)
    -- Agents may report token usage in the prompt response (ACP `usage` field).
    local usage = type(result) == "table" and result.usage or nil
    if type(usage) == "table" and opts.update_tokens_usage then
      opts.update_tokens_usage({
        prompt_tokens = usage.inputTokens,
        completion_tokens = usage.outputTokens,
        total_tokens = usage.totalTokens,
        cached_input_tokens = usage.cachedReadTokens,
        cache_creation_input_tokens = usage.cachedWriteTokens,
        reasoning_tokens = usage.thoughtTokens,
      })
    end
    finish_acp_request(opts, acp_client, { reason = "complete" })
  end)
end

-- should be @protected but used in sidebar.lua
---@nodoc
---@param opts AvanteLLMStreamOptions
---@return table?
function M._stream(opts)
  if opts.acp_context or (not opts.provider and Api.is_acp_provider()) then return M._stream_acp(opts) end

  local provider = opts.provider or Providers[Config.provider]
  opts.session_ctx = opts.session_ctx or {}
  local request_state = rawget(opts, "_request_state") or { cancelled = false }
  rawset(opts, "_request_state", request_state)
  if request_state.cancelled then
    if finish_request(request_state) then opts.on_stop({ reason = "cancelled" }) end
    return
  end
  active_request_states[request_state] = true

  local function protect_callback(callback)
    return function(...)
      local ok, err = pcall(callback, ...)
      if ok then return end
      local request = request_state.request
      if not finish_request(request_state) then error(err) end
      if request then pcall(request.cancel, request) end
      opts.on_stop({ reason = "error", error = tostring(err) })
    end
  end

  local function dispatch_cancel_message()
    if not finish_request(request_state) then return end
    local cancelled_text = "\n*[Request cancelled by user.]*\n"
    if opts.on_messages_add then
      local message = History.Message:new("assistant", cancelled_text, {
        just_for_display = true,
      })
      opts.on_messages_add({ message })
    end
    return opts.on_stop({ reason = "cancelled" })
  end
  request_state.on_cancel = dispatch_cancel_message

  if not opts.session_ctx.on_messages_add then opts.session_ctx.on_messages_add = opts.on_messages_add end
  if not opts.session_ctx.on_state_change then opts.session_ctx.on_state_change = opts.on_state_change end
  if not opts.session_ctx.on_start then opts.session_ctx.on_start = opts.on_start end
  if not opts.session_ctx.on_chunk then opts.session_ctx.on_chunk = opts.on_chunk end
  if not opts.session_ctx.on_stop then opts.session_ctx.on_stop = opts.on_stop end
  if not opts.session_ctx.on_tool_log then opts.session_ctx.on_tool_log = opts.on_tool_log end
  if not opts.session_ctx.get_history_messages then
    opts.session_ctx.get_history_messages = opts.get_history_messages
  end

  ---@cast provider AvanteProviderFunctor

  local prompt_opts = M.generate_prompts(opts)

  if
    prompt_opts.pending_compaction_history_messages
    and #prompt_opts.pending_compaction_history_messages > 0
    and opts.on_memory_summarize
  then
    opts.on_memory_summarize(prompt_opts.pending_compaction_history_messages, function(failure)
      if failure.reason == "cancelled" then return dispatch_cancel_message() end
      if finish_request(request_state) then opts.on_stop(failure) end
    end)
    return
  end

  local resp_headers = {}

  ---@type AvanteHandlerOptions
  local handler_opts = {
    on_request = opts.on_request,
    on_messages_add = opts.on_messages_add,
    on_state_change = opts.on_state_change,
    update_tokens_usage = opts.update_tokens_usage,
    on_start = opts.on_start,
    on_chunk = opts.on_chunk,
    on_stop = function(stop_opts)
      if request_state.finished then return end
      if stop_opts.usage and opts.update_tokens_usage then opts.update_tokens_usage(stop_opts.usage) end

      ---@param tool_uses AvantePartialLLMToolUse[]
      ---@param tool_use_messages avante.HistoryMessage[]
      ---@param tool_use_index integer
      ---@param tool_results AvanteLLMToolResult[]
      ---@return nil
      local function handle_next_tool_use(tool_uses, tool_use_messages, tool_use_index, tool_results)
        if tool_use_index > #tool_uses then
          ---@type avante.HistoryMessage[]
          local messages = {}
          for _, tool_result in ipairs(tool_results) do
            messages[#messages + 1] = History.Message:new("user", {
              type = "tool_result",
              tool_use_id = tool_result.tool_use_id,
              content = tool_result.content,
              is_error = tool_result.is_error,
              is_user_declined = tool_result.is_user_declined,
            })
          end
          if opts.on_messages_add then opts.on_messages_add(messages) end
          local the_last_tool_use = tool_uses[#tool_uses]
          if the_last_tool_use and the_last_tool_use.name == "attempt_completion" then
            if finish_request(request_state) then opts.on_stop({ reason = "complete" }) end
            return
          end
          local new_opts = vim.tbl_deep_extend("force", opts, {
            history_messages = opts.get_history_messages and opts.get_history_messages() or {},
          })
          rawset(new_opts, "_request_state", request_state)
          if provider.get_rate_limit_sleep_time then
            local sleep_time = provider:get_rate_limit_sleep_time(resp_headers)
            if sleep_time and sleep_time > 0 then
              Utils.info("Rate limit reached. Sleeping for " .. sleep_time .. " seconds ...")
              vim.defer_fn(function() M._stream(new_opts) end, sleep_time * 1000)
              return
            end
          end
          M._stream(new_opts)
          return
        end
        local partial_tool_use = tool_uses[tool_use_index]
        local partial_tool_use_message = tool_use_messages[tool_use_index]
        ---@param result string | nil
        ---@param error string | nil
        ---@return nil
        local handle_tool_result = protect_callback(function(result, error)
          partial_tool_use_message.is_calling = false
          if request_state.finished then return end
          if opts.on_messages_add then opts.on_messages_add({ partial_tool_use_message }) end
          -- Special handling for cancellation signal from tools
          if error == LLMToolHelpers.CANCEL_TOKEN then
            if not finish_request(request_state) then return end
            Utils.debug("Tool execution was cancelled by user")
            local cancelled_text = "\n*[Request cancelled by user during tool execution.]*\n"
            if opts.on_messages_add then
              local message = History.Message:new("assistant", cancelled_text, {
                just_for_display = true,
              })
              opts.on_messages_add({ message })
            end
            return opts.on_stop({ reason = "cancelled" })
          end

          local is_user_declined = error and error:match("^User declined")
          local tool_result = {
            tool_use_id = partial_tool_use.id,
            content = error ~= nil and error or result,
            is_error = error ~= nil, -- Keep this as error to prevent processing as success
            is_user_declined = is_user_declined ~= nil,
          }
          table.insert(tool_results, tool_result)
          return handle_next_tool_use(tool_uses, tool_use_messages, tool_use_index + 1, tool_results)
        end)
        partial_tool_use_message.is_calling = true
        if opts.on_messages_add then opts.on_messages_add({ partial_tool_use_message }) end
        -- Either on_complete handles the tool result asynchronously or we receive the result and error synchronously when either is not nil
        local result, error = LLMTools.process_tool_use(prompt_opts.tools, partial_tool_use, {
          session_ctx = opts.session_ctx,
          on_log = opts.on_tool_log,
          set_tool_use_store = opts.set_tool_use_store,
          on_complete = handle_tool_result,
          tool_use_id = partial_tool_use_message.uuid,
          is_cancelled = function() return request_state.cancelled end,
        })
        if result ~= nil or error ~= nil then return handle_tool_result(result, error) end
      end
      if stop_opts.reason == "cancelled" then return dispatch_cancel_message() end
      local history_messages = opts.get_history_messages and opts.get_history_messages({ all = true }) or {}
      local pending_tools, pending_tool_use_messages = History.get_pending_tools(history_messages)
      if stop_opts.reason == "complete" and Config.mode == "agentic" then
        local completed_attempt_completion_tool_use = nil
        for idx = #history_messages, 1, -1 do
          local message = history_messages[idx]
          if message.is_user_submission then break end
          local use = History.Helpers.get_tool_use_data(message)
          if use and use.name == "attempt_completion" then
            completed_attempt_completion_tool_use = message
            break
          end
        end
        local unfinished_todos = {}
        if opts.get_todos then
          local todos = opts.get_todos()
          unfinished_todos = vim.tbl_filter(
            ---@param todo avante.TODO
            ---@return boolean
            function(todo) return todo.status ~= "done" and todo.status ~= "cancelled" end,
            todos
          )
        end
        local user_reminder_count = opts.session_ctx.user_reminder_count or 0
        if
          not completed_attempt_completion_tool_use
          and opts.on_messages_add
          and (user_reminder_count < 3 or #unfinished_todos > 0)
        then
          opts.session_ctx.user_reminder_count = user_reminder_count + 1
          Utils.debug("user reminder count", user_reminder_count)
          ---@type avante.HistoryMessage
          local message
          if #unfinished_todos > 0 then
            message = History.Message:new(
              "user",
              "<system-reminder>You should use tool calls to answer the question, for example, use write_todos if the task step is done or cancelled.</system-reminder>",
              {
                visible = false,
              }
            )
          else
            message = History.Message:new(
              "user",
              "<system-reminder>You should use tool calls to answer the question, for example, use attempt_completion if the job is done.</system-reminder>",
              {
                visible = false,
              }
            )
          end
          opts.on_messages_add({ message })
          local new_opts = vim.tbl_deep_extend("force", opts, {
            history_messages = opts.get_history_messages(),
          })
          rawset(new_opts, "_request_state", request_state)
          if provider.get_rate_limit_sleep_time then
            local sleep_time = provider:get_rate_limit_sleep_time(resp_headers)
            if sleep_time and sleep_time > 0 then
              Utils.info("Rate limit reached. Sleeping for " .. sleep_time .. " seconds ...")
              vim.defer_fn(function() M._stream(new_opts) end, sleep_time * 1000)
              return
            end
          end
          M._stream(new_opts)
          return
        end
      end
      if stop_opts.reason == "tool_use" then
        opts.session_ctx.user_reminder_count = 0
        if stop_opts.streaming_tool_use then
          for index, tool_use in ipairs(pending_tools) do
            local tool = vim.iter(prompt_opts.tools):find(function(item) return item.name == tool_use.name end)
            if
              tool_use.state == "generating"
              and type(tool_use.input) == "table"
              and (Utils.is_edit_tool_use(tool_use) or tool and tool.support_streaming)
            then
              LLMTools.process_tool_use(prompt_opts.tools, tool_use, {
                session_ctx = opts.session_ctx,
                tool_use_id = pending_tool_use_messages[index].uuid,
                streaming = true,
                on_complete = function() end,
                is_cancelled = function() return request_state.cancelled end,
              })
            end
          end
          return
        end
        return handle_next_tool_use(pending_tools, pending_tool_use_messages, 1, {})
      end
      if stop_opts.reason == "rate_limit" then
        local message = opts.on_messages_add
          and History.Message:new(
            "assistant",
            "", -- Actual content will be set below
            {
              just_for_display = true,
            }
          )

        local retry_count = stop_opts.retry_after
        Utils.info("Rate limit reached. Retrying in " .. retry_count .. " seconds", { title = "Avante" })

        local function countdown()
          if request_state.cancelled then
            Utils.info("Retry aborted due to user requested cancellation.")
            stop_retry_timer(request_state)
            dispatch_cancel_message()
            return
          end

          local msg_content = "*[Rate limit reached. Retrying in " .. retry_count .. " seconds ...]*"
          if opts.on_chunk then
            -- Use ANSI escape codes to clear line and move cursor up only for subsequent updates
            local prefix = ""
            if retry_count < stop_opts.retry_after then prefix = [[\033[1A\033[K]] end
            opts.on_chunk(prefix .. "\n" .. msg_content .. "\n")
          end
          if opts.on_messages_add and message then
            message:update_content("\n\n" .. msg_content)
            opts.on_messages_add({ message })
          end

          if retry_count <= 0 then
            stop_retry_timer(request_state)

            Utils.info("Restarting stream after rate limit pause")
            M._stream(opts)
          else
            retry_count = retry_count - 1
          end
        end

        stop_retry_timer(request_state)
        request_state.retry_timer = uv.new_timer()
        if request_state.retry_timer then
          request_state.retry_timer:start(0, 1000, vim.schedule_wrap(function() countdown() end))
        end
        return
      end
      if finish_request(request_state) then return opts.on_stop(stop_opts) end
    end,
  }

  handler_opts.on_stop = protect_callback(handler_opts.on_stop)

  local request = M.request({
    provider = provider,
    prompt_opts = prompt_opts,
    handler_opts = handler_opts,
    session_ctx = opts.session_ctx,
    on_response_headers = function(headers) resp_headers = headers end,
  })
  if not request_state.finished then request_state.request = request end
  return request
end

---@param first_response string
---@param second_response string
---@param opts AvanteLLMStreamOptions
local function _merge_response(first_response, second_response, opts)
  ---@type string
  local prompt = "\n" .. Config.dual_boost.prompt
  prompt = prompt
    :gsub("{{[%s]*provider1_output[%s]*}}", function() return first_response end)
    :gsub("{{[%s]*provider2_output[%s]*}}", function() return second_response end)

  prompt = prompt .. "\n"

  if opts.instructions == nil then opts.instructions = "" end

  -- append this reference prompt to the prompt_opts messages at last
  opts.instructions = opts.instructions .. prompt

  M._stream(opts)
end

---@private
---@param opts AvanteLLMStreamOptions
---@param Provider1 AvanteProviderFunctor
---@param Provider2 AvanteProviderFunctor
---@return nil
function M._dual_boost_stream(opts, Provider1, Provider2)
  Utils.debug("Starting Dual Boost Stream")

  ---@type string[], AvanteLLMStreamOptions[]
  local collector, streams = {}, {}
  local terminal = false
  local timer = uv.new_timer()
  if not timer then
    opts.on_stop({ reason = "error", error = "Failed to create dual boost timer" })
    return
  end

  local function finish(result)
    if terminal then return end
    terminal = true
    timer:stop()
    if not timer:is_closing() then timer:close() end
    if result then
      for _, stream_opts in ipairs(streams) do
        ---@type avante.LLMRequestState
        local state = rawget(stream_opts, "_request_state")
        local request = state.request
        state.cancelled = true
        finish_request(state)
        if request then pcall(request.cancel, request) end
      end
      return opts.on_stop(result)
    end
    local ok, err = pcall(_merge_response, collector[1], collector[2], opts)
    if not ok then opts.on_stop({ reason = "error", error = tostring(err) }) end
  end

  -- Create options for both streams
  ---@param index integer
  ---@return AvanteLLMStreamOptions
  local function create_stream_opts(index)
    ---@type string
    local response = ""
    local stream_opts = vim.tbl_extend("force", opts, {
      ---@param chunk string
      on_chunk = function(chunk)
        if terminal then return end
        if chunk then response = response .. chunk end
      end,
      on_stop = function(stop_opts)
        if terminal then return end
        if stop_opts.reason ~= "complete" then return finish(stop_opts) end
        Utils.debug(string.format("Response %d completed", index))
        collector[index] = response
        if collector[1] ~= nil and collector[2] ~= nil then finish() end
      end,
    }) ---@type AvanteLLMStreamOptions
    stream_opts.on_request = nil
    stream_opts.session_ctx = vim.deepcopy(opts.session_ctx or {})
    stream_opts.session_ctx.resolved_api_route = nil
    rawset(stream_opts, "_request_state", { cancelled = false })
    ---@cast stream_opts AvanteLLMStreamOptions
    return stream_opts
  end

  local success, err = pcall(function()
    timer:start(
      Config.dual_boost.timeout,
      0,
      vim.schedule_wrap(function() finish({ reason = "error", error = "Dual boost stream timeout reached" }) end)
    )
    for index, provider in ipairs({ Provider1, Provider2 }) do
      if terminal then break end
      local stream_opts = create_stream_opts(index)
      streams[index] = stream_opts
      stream_opts.provider = provider
      M._stream(stream_opts)
    end
  end)
  if not success then finish({ reason = "error", error = tostring(err) }) end
end

---@param opts AvanteLLMStreamOptions
function M.stream(opts)
  local is_completed = false
  if opts.on_tool_log ~= nil then
    local original_on_tool_log = opts.on_tool_log
    opts.on_tool_log = vim.schedule_wrap(function(...)
      if not original_on_tool_log then return end
      return original_on_tool_log(...)
    end)
  end
  if opts.set_tool_use_store ~= nil then
    local original_set_tool_use_store = opts.set_tool_use_store
    opts.set_tool_use_store = vim.schedule_wrap(function(...)
      if not original_set_tool_use_store then return end
      return original_set_tool_use_store(...)
    end)
  end
  if opts.on_chunk ~= nil then
    local original_on_chunk = opts.on_chunk
    opts.on_chunk = vim.schedule_wrap(function(chunk)
      if is_completed then return end
      if original_on_chunk then return original_on_chunk(chunk) end
    end)
  end
  if opts.on_stop ~= nil then
    local original_on_stop = opts.on_stop
    opts.on_stop = vim.schedule_wrap(function(stop_opts)
      if is_completed then return end
      if
        stop_opts.reason == "complete"
        or stop_opts.reason == "error"
        or stop_opts.reason == "aborted"
        or stop_opts.reason == "cancelled"
      then
        is_completed = true
      end
      return original_on_stop(stop_opts)
    end)
  end

  local valid_dual_boost_modes = {
    legacy = true,
  }

  opts.mode = opts.mode or Config.mode
  local dual_boost = Config.dual_boost.enabled and valid_dual_boost_modes[opts.mode] or false
  rawset(opts, "_request_state", nil)
  if dual_boost then
    M._dual_boost_stream(
      opts,
      Providers[Config.dual_boost.first_provider],
      Providers[Config.dual_boost.second_provider]
    )
  else
    M._stream(opts)
  end
end

function M.cancel_inflight_request()
  local popups = LLMToolHelpers.confirm_popups
  LLMToolHelpers.confirm_popups = {}
  for _, popup in pairs(popups) do
    popup:cancel()
  end
  for request_state in pairs(active_request_states) do
    local on_cancel = request_state.on_cancel
    request_state.cancelled = true
    if on_cancel then on_cancel() end
  end

  api.nvim_exec_autocmds("User", { pattern = M.CANCEL_PATTERN })
end

return M
