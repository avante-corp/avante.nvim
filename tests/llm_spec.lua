local utils = require("avante.utils")

local llm = require("avante.llm")
local RigClient = require("avante.libs.rig_client")
local Config = require("avante.config")
local Providers = require("avante.providers")

describe("generate_prompts", function()
  local project_root = "/tmp/project_root"

  before_each(function()
    local mock_dir = vim.fs.joinpath("tests", project_root)
    vim.fn.mkdir(mock_dir, "p")

    local mock_file = vim.fs.joinpath("tests", project_root, "avante.md")
    local file = assert(io.open(mock_file, "w"))
    file:write("# Mock Instructions\nThis is a mock instruction file.")
    file:close()

    -- Mock the project root
    utils.root = {}
    utils.root.get = function() return mock_dir end

    -- Mock Config.providers
    local Config = require("avante.config")
    Config.setup() -- TODO remove we should be able to do without
    Config.instructions_file = "avante.md"
    Config.provider = "openai"
    Config.acp_providers = {}
    Config.providers = {
      openai = {
        endpoint = "https://api.mock.com/v1",
        model = "gpt-mock",
        context_window = 1000,
        extra_request_body = {
          temperature = 0.5,
          max_tokens = 1000,
        },
      },
    }
    -- Mock Config.history to prevent nil access error in Path.setup()
    Config.history = {
      max_tokens = 4096,
      carried_entry_count = nil,
      storage_path = "/tmp/test_avante_history",
      paste = {
        extension = "png",
        filename = "pasted-%Y-%m-%d-%H-%M-%S",
      },
    }

    -- Mock Config.behaviour
    Config.behaviour = {
      auto_focus_sidebar = true,
      auto_suggestions = false, -- Experimental stage
      auto_suggestions_respect_ignore = false,
      auto_set_highlight_group = true,
      auto_set_keymaps = true,
      auto_apply_diff_after_generation = false,
      jump_result_buffer_on_finish = false,
      support_paste_from_clipboard = false,
      minimize_diff = true,
      enable_token_counting = true,
      use_cwd_as_project_root = false,
      auto_focus_on_diff_view = false,
      auto_approve_tool_permissions = false, -- Default: show permission prompts for all tools
      auto_check_diagnostics = true,
      enable_fastapply = false,
    }

    -- Mock Config.rules to prevent nil access error in get_templates_dir()
    Config.rules = {
      project_dir = nil,
      global_dir = nil,
    }

    -- Mock P.available to always return true
    local Path = require("avante.path")
    ---@diagnostic disable-next-line: duplicate-set-field
    Path.available = function() return true end

    -- Mock the Prompt functions directly since _templates_lib is a local variable
    -- that we can't easily access from outside the module
    Path.prompts.initialize = function(_cache_directory, _project_directory)
      -- Mock initialization - no-op for tests
    end

    Path.prompts.render_file = function(_path, _opts)
      -- Mock render - return empty string for tests
      return ""
    end

    Path.prompts.render_mode = function(_mode, _opts)
      -- Mock render_mode - return empty string for tests
      return ""
    end

    Path.setup() -- Initialize necessary paths like cache_path
  end)

  after_each(function()
    Config.providers.prompt_test = nil
    rawset(Providers, "prompt_test", nil)
    -- Clean up created test files and directories
    local mock_dir = vim.fs.joinpath("tests", project_root)
    if vim.uv.fs_stat(mock_dir) then vim.fs.rm(mock_dir, { recursive = true }) end
  end)

  it("should include instruction file content when the file exists", function()
    local opts = {}
    llm.generate_prompts(opts)
    assert.are.same("\n# Mock Instructions\nThis is a mock instruction file.", opts.instructions)
  end)

  it("should not modify instructions if the file does not exist", function()
    local mock_file = vim.fs.joinpath("tests", project_root, "avante.md")
    if vim.uv.fs_stat(mock_file) then vim.fs.rm(mock_file) end

    local opts = {}
    llm.generate_prompts(opts)
    assert.are.same(opts.instructions, nil)
  end)

  it("should set tools to nil when no tools are provided", function()
    local opts = {}
    local result = llm.generate_prompts(opts)
    assert.are.same(result.tools, nil)
  end)

  it("should set tools to nil when empty tools array is provided", function()
    local opts = {
      tools = {},
    }
    local result = llm.generate_prompts(opts)
    assert.are.same(result.tools, nil)
  end)

  it("should set tools to nil when empty prompt_opts.tools array is provided", function()
    local opts = {
      prompt_opts = {
        tools = {},
      },
    }
    local result = llm.generate_prompts(opts)
    assert.are.same(result.tools, nil)
  end)

  it("should include tools when non-empty tools are provided", function()
    local mock_tool = {
      name = "test_tool",
      description = "A test tool",
      func = function() end,
    }
    local opts = {
      tools = { mock_tool },
    }
    local result = llm.generate_prompts(opts)
    assert.are.same(#result.tools, 1)
    assert.are.same(result.tools[1].name, "test_tool")
  end)

  describe("deferred tools", function()
    local LLMTools = require("avante.llm_tools")

    local function deferred(name)
      return {
        name = name,
        defer_loading = true,
        param = { type = "table", fields = {} },
        returns = {},
        func = function() return "called " .. name end,
      }
    end

    local function names_of(tools)
      return vim.tbl_map(function(tool) return tool.name end, tools)
    end

    local function search(tools, opts, query)
      return LLMTools.process_tool_use(tools, { name = "tool_search", input = { query = query } }, {
        session_ctx = opts.session_ctx,
      })
    end

    it("keeps deferred tools out of the provider payload until discovered in this turn", function()
      local eager = deferred("eager")
      eager.defer_loading = nil
      local issues = deferred("github_issues")
      issues.get_description = function() return "List project tickets" end
      local opts = { tools = { eager, issues }, prompt_opts = { tools = { deferred("calendar") } } }

      local first = llm.generate_prompts(opts).tools
      local definitions = RigClient.tool_definitions(first)
      assert.same({ "eager", "tool_search" }, names_of(definitions))
      assert.same({ "query" }, definitions[2].parameters.required)
      assert.is_nil(LLMTools.process_tool_use(first, { name = "github_issues" }, { session_ctx = opts.session_ctx }))
      assert.matches("github_issues", search(first, opts, " TICKETS "))

      local next_tools = llm.generate_prompts(opts).tools
      assert.same({ "eager", "github_issues", "tool_search" }, names_of(next_tools))
      local result = LLMTools.process_tool_use(
        next_tools,
        { name = "github_issues" },
        { session_ctx = opts.session_ctx }
      )
      assert.equals("called github_issues", result)
      assert.matches("calendar", search(next_tools, opts, "cal"))
      assert.same({ "eager", "github_issues", "calendar" }, names_of(llm.generate_prompts(opts).tools))
      assert.same({ "eager", "tool_search" }, names_of(llm.generate_prompts({ tools = opts.tools }).tools))
    end)

    it("treats searches for deferred tools as literal keywords and bounds broad matches", function()
      local opts = { tools = {} }
      for i = 1, 7 do
        table.insert(opts.tools, deferred("example_" .. i))
      end
      local first = llm.generate_prompts(opts).tools
      assert.is_nil(search(first, opts, "  "))
      assert.matches("No matching", search(first, opts, ".*"))
      assert.same({ "tool_search" }, names_of(llm.generate_prompts(opts).tools))
      search(first, opts, "example")
      local names = names_of(llm.generate_prompts(opts).tools)
      assert.same({ "example_1", "example_2", "example_3", "example_4", "example_5", "tool_search" }, names)
    end)

    it("keeps deferred tools available when tool_search is disabled", function()
      local disabled = Config.disabled_tools
      Config.disabled_tools = { "tool_search" }
      local opts = { tools = { deferred("calendar") } }
      local tools = llm.generate_prompts(opts).tools
      Config.disabled_tools = disabled
      assert.same(opts.tools, tools)
    end)

    it("preserves an existing tool_search alongside deferred tools", function()
      local custom = deferred("tool_search")
      custom.defer_loading = nil
      local opts = { tools = { deferred("calendar"), custom } }
      assert.same(opts.tools, llm.generate_prompts(opts).tools)
    end)
  end)

  it("uses local compaction for Responses and Chat routes", function()
    local history_messages = {
      { message = { role = "user", content = "old context" } },
    }
    local function generate(provider)
      return llm.generate_prompts({
        provider = provider,
        history_messages = history_messages,
        get_tokens_usage = function() return { prompt_tokens = 950, completion_tokens = 1 } end,
      })
    end

    Config.providers.prompt_test = {
      __inherited_from = "openai",
      endpoint = "https://api.openai.com/v1",
      model = "gpt-5.6-sol",
      context_window = 1000,
      use_response_api = true,
    }
    local responses = generate(Providers.prompt_test)
    Config.providers.prompt_test = {
      __inherited_from = "openai",
      model = "custom-chat-model",
      context_window = 1000,
      use_response_api = false,
    }
    rawset(Providers, "prompt_test", nil)
    local chat = generate(Providers.prompt_test)

    assert.same(history_messages, responses.pending_compaction_history_messages)
    assert.same(history_messages, chat.pending_compaction_history_messages)
  end)

  it("preserves synthetic provenance when projecting saved history into the prompt", function()
    local history = { message = { role = "assistant", content = "synthetic view" }, is_dummy = true }
    local prompt = llm.generate_prompts({ history_messages = { history } })
    local projected = vim.iter(prompt.messages):find(function(message) return message.content == "synthetic view" end)

    assert.is_true(projected.is_dummy)
    assert.is_nil(history.message.is_dummy)
  end)

  it("resolves a dynamic Responses route once for prompt generation and transport", function()
    local calls = 0
    Config.providers.prompt_test = {
      __inherited_from = "openai",
      endpoint = "https://api.openai.com/v1",
      model = "gpt-mock",
      context_window = 1000,
      use_response_api = function()
        calls = calls + 1
        return true
      end,
      api_key_name = "",
    }
    local provider = Providers.prompt_test
    local opts = { provider = provider, session_ctx = {} }

    local prompt = llm.generate_prompts(opts)
    local request = RigClient._build_request(provider, prompt, opts.session_ctx)

    assert.same("responses", request.provider.route)
    assert.same(1, calls)
  end)

  it("should not duplicate instruction file content when called multiple times with same opts", function()
    local opts = {}
    llm.generate_prompts(opts)
    local first_instructions = opts.instructions

    -- Call again with the same opts object
    llm.generate_prompts(opts)
    local second_instructions = opts.instructions

    -- Instructions should be the same, not duplicated
    assert.are.same(first_instructions, second_instructions)
    -- Verify that mock content is present (more flexible than hardcoded exact match)
    assert.truthy(string.find(opts.instructions, "Mock Instructions"))
  end)

  it("should not duplicate instructions in messages when called multiple times with same opts", function()
    local opts = {
      instructions = "Test instructions",
    }

    -- First call
    local result1 = llm.generate_prompts(opts)
    local instruction_message_count1 = 0
    for _, msg in ipairs(result1.messages) do
      if
        msg.role == "user"
        and type(msg.content) == "string"
        and string.find(msg.content, "Test instructions", 1, true)
      then
        instruction_message_count1 = instruction_message_count1 + 1
      end
    end

    -- Second call with same opts
    local result2 = llm.generate_prompts(opts)
    local instruction_message_count2 = 0
    for _, msg in ipairs(result2.messages) do
      if
        msg.role == "user"
        and type(msg.content) == "string"
        and string.find(msg.content, "Test instructions", 1, true)
      then
        instruction_message_count2 = instruction_message_count2 + 1
      end
    end

    -- Should have instructions message only once in both calls
    assert.are.same(1, instruction_message_count1)
    assert.are.same(1, instruction_message_count2)
  end)
end)
