local stub = require("luassert.stub")

local Config = require("avante.config")
local HistoryMessage = require("avante.history.message")
local Llm = require("avante.llm")
local HistoryStorage = require("avante.history.storage")
local Sidebar = require("avante.sidebar")
local Utils = require("avante.utils")

describe("Sidebar request history", function()
  local bufnr
  local saved_acp_providers
  local saved_login
  local saved_provider
  local stubs

  before_each(function()
    if not Config.windows then Config.setup({}) end
    saved_acp_providers = Config.acp_providers
    saved_login = vim.g.avante_login
    saved_provider = Config.provider
    bufnr = vim.api.nvim_create_buf(false, true)
    stubs = {
      stub(HistoryStorage, "save"),
      stub(HistoryStorage, "write"),
      stub(Utils, "warn"),
    }
  end)

  after_each(function()
    Config.acp_providers = saved_acp_providers
    Config.provider = saved_provider
    vim.g.avante_login = saved_login
    for _, value in ipairs(stubs) do
      value:revert()
    end
    if vim.api.nvim_buf_is_valid(bufnr) then vim.api.nvim_buf_delete(bufnr, { force = true }) end
  end)

  it("keeps the entire rendered prompt available for retry and edit", function()
    local sidebar = setmetatable({
      containers = { result = { bufnr = bufnr } },
      expanded_message_uuids = {},
    }, { __index = Sidebar })

    local cases = {
      { request = "explain this" },
      { request = "first paragraph\n\n  indented last line" },
      {
        request = "summarize",
        selected_code = { file_type = "markdown", path = "notes.md", content = "one\n-------\n> quote" },
      },
    }
    for _, case in ipairs(cases) do
      local message = HistoryMessage:new("user", case.request, {
        is_user_submission = true,
        selected_code = case.selected_code,
      })
      local history = { messages = { message } }
      local rendered, _, blocks = sidebar:get_history_lines(history)
      sidebar.user_request_blocks = blocks
      local lines = vim.tbl_map(tostring, rendered)
      local last = #lines
      while lines[last] == "" do
        last = last - 1
      end
      table.insert(lines, "answer")
      vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)

      local block = assert(sidebar:get_current_user_request_block(last))
      assert.equals(case.request, block.content)
      assert.equals(last, block.end_line)
    end
  end)

  it("reuses the lines of every finished message on the next render", function()
    local sidebar = setmetatable({
      containers = { result = { bufnr = bufnr } },
      expanded_message_uuids = {},
    }, { __index = Sidebar })
    local messages = {}
    for i = 1, 150 do
      table.insert(messages, HistoryMessage:new(i % 2 == 1 and "user" or "assistant", "message " .. i))
    end
    local rendered = 0
    sidebar._get_message_lines = function(...)
      rendered = rendered + 1
      return Sidebar._get_message_lines(...)
    end

    local first = vim.tbl_map(tostring, (sidebar:get_history_lines({ messages = messages })))
    assert.equals(150, rendered)
    rendered = 0
    assert.same(first, vim.tbl_map(tostring, (sidebar:get_history_lines({ messages = messages }))))
    assert.equals(0, rendered)

    -- Only the messages of the last render stay cached.
    sidebar:get_history_lines({ messages = { HistoryMessage:new("user", "another chat") } })
    assert.equals(1, vim.tbl_count(sidebar._message_lines_cache))
  end)

  it("keeps the file path that a reused reply passes on to the next one", function()
    local sidebar = setmetatable({
      containers = { result = { bufnr = bufnr } },
      expanded_message_uuids = {},
    }, { __index = Sidebar })
    local first = HistoryMessage:new("assistant", "Editing it.\n<FILEPATH>src/example.lua</FILEPATH>")
    local second = HistoryMessage:new("assistant", "Then:\n<SEARCH>\nold\n</SEARCH>\n<REPLACE>\nnew\n</REPLACE>")

    sidebar:get_history_lines({ messages = { first } })
    for _ = 1, 2 do
      local lines = vim.tbl_map(tostring, (sidebar:get_history_lines({ messages = { first, second } })))
      local paths = vim.tbl_filter(function(line) return line == "Filepath: src/example.lua" end, lines)
      assert.equals(2, #paths)
    end
  end)

  it("rejects direct new-chat calls while generating", function()
    local sidebar = setmetatable({
      is_generating = true,
      code = { bufnr = bufnr },
      reload_chat_history = function() end,
      update_content = function() end,
      create_todos_container = function() end,
    }, { __index = Sidebar })

    local created = sidebar:new_chat()

    assert.is_false(created)
  end)

  it("does not preconnect ACP against the previous history for a new chat", function()
    local previous = { acp_session_id = "previous-session" }
    local submitted = {}
    Config.provider = "test-acp"
    Config.acp_providers = { ["test-acp"] = {} }
    vim.g.avante_login = true
    local sidebar = setmetatable({
      chat_history = previous,
      is_open = function() return true end,
      focus = function() end,
      resume_pending_acp_import = function() error("must not resume the previous history") end,
      handle_submit = function(_, request) submitted[#submitted + 1] = request end,
    }, { __index = Sidebar })

    sidebar:open({ new_chat = true })

    assert.equals("previous-session", previous.acp_session_id)
    assert.same({}, submitted)
  end)

  it("still preconnects ACP when opening the current chat", function()
    local submitted = {}
    Config.provider = "test-acp"
    Config.acp_providers = { ["test-acp"] = {} }
    vim.g.avante_login = true
    local sidebar = setmetatable({
      is_open = function() return true end,
      focus = function() end,
      resume_pending_acp_import = function() end,
      handle_submit = function(_, request) submitted[#submitted + 1] = request end,
    }, { __index = Sidebar })

    sidebar:open({})

    assert.same({ "" }, submitted)
  end)

  it("adds request messages to the captured history", function()
    local original = { filename = "original.json", title = "untitled", messages = {} }
    local current = { filename = "current.json", title = "untitled", messages = {} }
    local sidebar = setmetatable({
      code = { bufnr = bufnr },
      chat_history = current,
      throttled_update_content = function() end,
    }, { __index = Sidebar })
    local message = HistoryMessage:new("assistant", "answer")

    sidebar:add_history_messages({ message }, { history = original, bufnr = bufnr })

    assert.same({ message }, original.messages)
    assert.same({}, current.messages)
  end)

  it("loads the same filename from another project during generation", function()
    local original = { filename = "original.json", messages = {} }
    local other = { filename = "original.json", messages = { HistoryMessage:new("user", "other project") } }
    local sidebar = setmetatable({
      is_generating = true,
      code = { bufnr = bufnr },
      chat_history = original,
      chat_history_project_root = "/original-project",
    }, { __index = Sidebar })
    stubs[#stubs + 1] = stub(HistoryStorage, "load").returns(other)

    sidebar:reload_chat_history(other.filename, "/other-project")

    assert.equals(other, sidebar.chat_history)
    assert.equals("/other-project", sidebar.chat_history_project_root)
  end)

  it("reloads saved history when no request is generating", function()
    local original = { filename = "original.json", messages = {} }
    local updated = { filename = "original.json", messages = { HistoryMessage:new("user", "saved update") } }
    local sidebar = setmetatable({
      is_generating = false,
      code = { bufnr = bufnr },
      chat_history = original,
      chat_history_project_root = "/original-project",
    }, { __index = Sidebar })
    stubs[#stubs + 1] = stub(HistoryStorage, "load").returns(updated)

    sidebar:reload_chat_history(original.filename, "/original-project")

    assert.equals(updated, sidebar.chat_history)
  end)

  it("restores the latest turn settings even when reselecting the current session", function()
    local history = {
      filename = "restored.json",
      turn_contexts = {
        { provider = "openai", model = "old-model" },
        { provider = "openai", model = "saved-model", reasoning_effort = "high" },
      },
    }
    local restored
    stubs[#stubs + 1] = stub(Config, "override").invokes(function(opts) restored = opts end)
    stubs[#stubs + 1] = stub(HistoryStorage, "load").returns(history)
    local sidebar = setmetatable({ code = { bufnr = bufnr }, update_content = function() end }, { __index = Sidebar })
    stubs[#stubs + 1] = stub(sidebar, "render_result_header").invokes(
      function() assert.equals("saved-model", restored.providers.openai.model) end
    )
    local provider = require("avante.providers").openai
    local original_params = provider.extra_request_body
    provider.extra_request_body = { reasoning_effort = "low", reasoning = { effort = "medium", summary = "auto" } }

    sidebar:reload_chat_history(history.filename, "/project")
    provider.extra_request_body = original_params

    assert.equals("openai", restored.provider)
    assert.equals("saved-model", restored.providers.openai.model)
    assert.equals("high", restored.providers.openai.extra_request_body.reasoning_effort)
    assert.same({ effort = "high", summary = "auto" }, restored.providers.openai.extra_request_body.reasoning)

    sidebar:reload_chat_history(nil, "/project")
    assert.stub(Config.override).was_called(2)

    sidebar:update_content_with_history()
    assert.stub(Config.override).was_called(3)
    assert.stub(sidebar.render_result_header).was_called(1)
  end)

  it("keeps the current provider and loads history when the saved provider was removed", function()
    Config.provider = "openai"
    local history = { turn_contexts = { { provider = "removed-provider" } } }
    stubs[#stubs + 1] = stub(HistoryStorage, "load").returns(history)
    local sidebar = setmetatable({ code = { bufnr = bufnr } }, { __index = Sidebar })

    sidebar:reload_chat_history(nil, "/project")

    assert.equals("openai", Config.provider)
    assert.equals(history, sidebar.chat_history)
  end)

  it("restores the ACP provider that owns the latest session", function()
    Config.provider = "test-acp"
    Config.acp_providers = {
      ["test-acp"] = { command = "test-agent" },
      ["other-acp"] = { command = "other-agent" },
    }
    local history = { filename = "restored.json", acp_provider = "other-acp", messages = {} }
    local restored
    stubs[#stubs + 1] = stub(Config, "override").invokes(function(opts) restored = opts end)
    stubs[#stubs + 1] = stub(HistoryStorage, "load").returns(history)
    local sidebar = setmetatable({ code = { bufnr = bufnr } }, { __index = Sidebar })

    sidebar:reload_chat_history(history.filename, "/project")

    assert.equals("other-acp", restored.provider)
  end)

  it("reports Codex-style usage after each turn and preserves latest context usage", function()
    local history = { filename = "usage.json", messages = {} }
    local stream_opts
    local sidebar = setmetatable({
      code = { bufnr = bufnr },
      chat_history = history,
      containers = { result = { bufnr = bufnr } },
      file_selector = { get_selected_filepaths = function() return {} end },
      update_content = function() end,
      throttled_update_content = function() end,
      clear_state = function() end,
      render_state = function() end,
      get_generate_prompts_options = function(self, _, cb)
        cb({ session_ctx = { project_root = self.chat_history_project_root } })
      end,
    }, { __index = Sidebar })
    stubs[#stubs + 1] = stub(Llm, "stream").invokes(function(opts) stream_opts = opts end)

    sidebar:handle_submit("first task")
    local context = { turn_id = "request-1", model = "model-1" }
    local snapshot = { system_prompt = "system", instructions = "rules" }
    stream_opts.on_request(context, snapshot)
    stream_opts.on_request({ turn_id = "tool-continuation" }, { system_prompt = "continuation" })
    assert.equals(1, #history.turn_contexts)
    assert.equals(history.messages[1].uuid, history.turn_contexts[1].user_message_uuid)
    assert.equals("request-1", history.turn_contexts[1].turn_id)
    stream_opts.update_tokens_usage({
      prompt_tokens = 100,
      completion_tokens = 10,
      total_tokens = 110,
      cached_input_tokens = 60,
      cache_creation_input_tokens = 0,
      reasoning_tokens = 4,
    })
    local latest = {
      prompt_tokens = 40,
      completion_tokens = 6,
      total_tokens = 46,
      cached_input_tokens = 20,
      cache_creation_input_tokens = 0,
      reasoning_tokens = 2,
    }
    stream_opts.update_tokens_usage(latest)
    stream_opts.on_messages_add({ HistoryMessage:new("assistant", "Task Completed") })
    stream_opts.on_stop({ reason = "complete" })

    local summary = history.messages[#history.messages]
    assert.is_true(summary.just_for_display)
    assert.is_true(summary.is_usage_summary)
    assert.same(latest, stream_opts.get_tokens_usage())
    assert.same(
      "\nUsage · 2 requests · tokens\nTotal        76\nInput        60\nOutput       16\nCached       80 (57.14%)\nReasoning    6",
      summary.message.content
    )
    assert.same("Task Completed", history.messages[#history.messages - 1].message.content)
    assert.same(2, #sidebar:get_history_messages_for_api({ all = true }))

    sidebar:handle_submit("second task")
    stream_opts.on_request({ turn_id = "request-2", model = "model-2" }, snapshot)
    assert.equals(2, #history.turn_contexts)
    assert.equals(history.messages[#history.messages].uuid, history.turn_contexts[2].user_message_uuid)
    stream_opts.update_tokens_usage({
      prompt_tokens = 12345,
      completion_tokens = 2,
      total_tokens = 12347,
      cached_input_tokens = 0,
    })
    stream_opts.on_messages_add({ HistoryMessage:new("assistant", "Plain reply without a completion tool.") })
    assert.same("Plain reply without a completion tool.", history.messages[#history.messages].message.content)
    stream_opts.on_stop({ reason = "complete" })
    local second = history.messages[#history.messages].message.content
    local rendered =
      require("avante.history.render").message_to_lines(history.messages[#history.messages], history.messages)
    sidebar.expanded_message_uuids = {}
    assert.same(rendered, sidebar:_get_message_lines({}, history.messages[#history.messages], history.messages))
    assert.same("Title", rendered[2].sections[1][2])
    assert.same("Number", rendered[3].sections[2][2])
    assert.same("", tostring(rendered[1]))
    assert.same("Usage · 1 request · tokens", tostring(rendered[2]))
    assert.matches("Input        12,345", second, nil, true)
    assert.matches("Cached       0 (0.00%)", second, nil, true)
    assert.matches("Total        12,347", second, nil, true)
    assert.matches("Output       2", second, nil, true)
    assert.matches("Reasoning    not reported", second, nil, true)

    sidebar:handle_submit("partially reported task")
    stream_opts.update_tokens_usage(latest)
    stream_opts.update_tokens_usage({ prompt_tokens = 5, completion_tokens = 2, total_tokens = 7 })
    stream_opts.on_stop({ reason = "complete" })
    local partial = history.messages[#history.messages].message.content
    assert.matches("Input        20 (partial)", partial, nil, true)
    assert.matches("Cached       20 (partial)", partial, nil, true)
    assert.is_nil(partial:find("%%"))
    assert.matches("Output       8", partial, nil, true)
    assert.matches("Reasoning    2 (partial)", partial, nil, true)
    assert.matches("Total        26 (partial)", partial, nil, true)

    sidebar:handle_submit("task without cache counters")
    stream_opts.update_tokens_usage({ prompt_tokens = 100, completion_tokens = 10, total_tokens = 110 })
    stream_opts.on_stop({ reason = "complete" })
    local unknown_cache = history.messages[#history.messages].message.content
    assert.matches("Total        not reported", unknown_cache, nil, true)
    assert.matches("Input        not reported", unknown_cache, nil, true)
    assert.matches("Cached       not reported", unknown_cache, nil, true)
    assert.is_nil(unknown_cache:find("%%"))
    assert.matches("Output       10", unknown_cache, nil, true)

    sidebar:handle_submit("fully cached task without a reported total")
    stream_opts.update_tokens_usage({ prompt_tokens = 100, cached_input_tokens = 100, completion_tokens = 10 })
    stream_opts.on_stop({ reason = "complete" })
    local fully_cached = history.messages[#history.messages].message.content
    assert.matches("Total        10", fully_cached, nil, true)
    assert.matches("Input        0", fully_cached, nil, true)
    assert.matches("Cached       100 (100.00%)", fully_cached, nil, true)

    sidebar:handle_submit("task without output counters")
    stream_opts.update_tokens_usage({ prompt_tokens = 100, cached_input_tokens = 60 })
    stream_opts.on_stop({ reason = "complete" })
    local unknown_output = history.messages[#history.messages].message.content
    assert.matches("Total        not reported", unknown_output, nil, true)
    assert.matches("Input        40", unknown_output, nil, true)
    assert.matches("Cached       60 (60.00%)", unknown_output, nil, true)

    sidebar:handle_submit("task without input tokens")
    stream_opts.update_tokens_usage({ prompt_tokens = 0, cached_input_tokens = 0, completion_tokens = 1 })
    stream_opts.on_stop({ reason = "complete" })
    local zero_input = history.messages[#history.messages].message.content
    assert.matches("Cached       0\n", zero_input, nil, true)
    assert.is_nil(zero_input:find("%%"))

    sidebar:handle_submit("task with only cache counters")
    stream_opts.update_tokens_usage({ cached_input_tokens = 60 })
    stream_opts.on_stop({ reason = "complete" })
    local cache_only = history.messages[#history.messages].message.content
    assert.matches("Cached       60\n", cache_only, nil, true)
    assert.is_nil(cache_only:find("%%"))

    sidebar:handle_submit("cancelled task")
    stream_opts.update_tokens_usage(latest)
    local count = #history.messages
    stream_opts.on_stop({ reason = "cancelled" })
    assert.same(count, #history.messages)

    sidebar:handle_submit("task without reported usage")
    stream_opts.update_tokens_usage({})
    stream_opts.on_stop({ reason = "complete" })
    local missing = history.messages[#history.messages].message.content
    assert.matches("Input        not reported", missing, nil, true)
    assert.matches("Total        not reported", missing, nil, true)
  end)

  it("clears a finished request state after the visible history changes", function()
    local original = { filename = "original.json", messages = {} }
    local current = { filename = "current.json", messages = {} }
    local stream_opts
    local cleared = 0
    local sidebar = setmetatable({
      code = { bufnr = bufnr },
      chat_history = original,
      containers = { result = { bufnr = bufnr } },
      file_selector = { get_selected_filepaths = function() return {} end },
      update_content = function() end,
      clear_state = function() cleared = cleared + 1 end,
      render_state = function() end,
      add_history_messages = function() end,
      get_generate_prompts_options = function(self, _, cb)
        cb({ session_ctx = { project_root = self.chat_history_project_root } })
      end,
    }, { __index = Sidebar })
    stubs[#stubs + 1] = stub(Llm, "stream").invokes(function(opts) stream_opts = opts end)

    sidebar:handle_submit("hello")
    sidebar.chat_history = current
    stream_opts.on_request({ turn_id = "original-request" }, { system_prompt = "original instructions" })
    assert.equals(1, #original.turn_contexts)
    assert.is_nil(current.turn_contexts)
    assert.stub(HistoryStorage.write).was_called()
    assert.stub(HistoryStorage.save).was_not_called()
    stream_opts.on_stop({ reason = "complete" })

    assert.is_false(sidebar.is_generating)
    assert.is_nil(sidebar.current_state)
    assert.equals(2, cleared)
  end)

  it("saves to the captured project and refreshes a reloaded copy of the same history", function()
    local project_root = "/original-project"
    local original = { filename = "original.json", messages = {} }
    local reloaded = { filename = "original.json", messages = {} }
    local stream_opts
    local saved_history
    local saved_root
    local sidebar = setmetatable({
      code = { bufnr = bufnr },
      chat_history = original,
      chat_history_project_root = project_root,
      containers = { result = { bufnr = bufnr } },
      file_selector = { get_selected_filepaths = function() return {} end },
      update_content = function() end,
      clear_state = function() end,
      render_state = function() end,
      get_generate_prompts_options = function(self, _, cb)
        cb({ session_ctx = { project_root = self.chat_history_project_root } })
      end,
    }, { __index = Sidebar })
    stubs[#stubs + 1] = stub(Llm, "stream").invokes(function(opts) stream_opts = opts end)
    HistoryStorage.save:revert()
    stubs[1] = stub(HistoryStorage, "save").invokes(function(_, history, root)
      saved_history = vim.deepcopy(history)
      saved_root = root
    end)
    stubs[#stubs + 1] = stub(HistoryStorage, "load").invokes(function() return vim.deepcopy(saved_history) end)

    sidebar:handle_submit("hello")
    vim.api.nvim_buf_delete(bufnr, { force = true })
    sidebar.chat_history = reloaded
    stream_opts.on_messages_add({ HistoryMessage:new("assistant", "answer") })
    stream_opts.on_stop({ reason = "complete" })

    assert.equals(project_root, saved_root)
    assert.equals("answer", sidebar.chat_history.messages[#sidebar.chat_history.messages].message.content)
  end)
end)
