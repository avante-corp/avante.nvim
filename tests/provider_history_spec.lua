local stub = require("luassert.stub")
local Api = require("avante.api")
local Avante = require("avante")
local Config = require("avante.config")
local HistoryStorage = require("avante.history.storage")
local Providers = require("avante.providers")
local RigClient = require("avante.libs.rig_client")
local Sidebar = require("avante.sidebar")
local environment = require("avante.utils.environment")

describe("provider selection when opening the sidebar", function()
  local dir, sidebar, history, stubs
  local previous_env, previous_login, previous_cache, previous_options, previous_avante, previous_preferred

  local function setup(provider)
    Config.setup({
      provider = provider,
      providers = {
        gemini = { model = "gemini-2.5-flash", api_key_name = "AVANTE_GEMINI_API_KEY" },
      },
      history = { storage_path = dir },
      behaviour = { auto_add_current_file = false },
    })
  end

  before_each(function()
    previous_login, previous_avante = vim.g.avante_login, vim.g.avante
    previous_preferred = Config.preferred_provider
    previous_cache, previous_options = environment.cache, Config._options
    previous_env = {}
    for _, name in ipairs({ "AVANTE_GEMINI_API_KEY", "AVANTE_OPENAI_API_KEY", "OPENAI_API_KEY" }) do
      previous_env[name] = vim.env[name] or false
      vim.env[name] = nil
    end
    vim.env.AVANTE_GEMINI_API_KEY = "fake-gemini-key"
    environment.cache, vim.g.avante = {}, nil
    dir = vim.fn.tempname()
    local stdpath = vim.fn.stdpath
    stubs = {
      stub(vim.fn, "stdpath").invokes(function(kind) return kind == "state" and dir or stdpath(kind) end),
      stub(RigClient, "check_provider"),
      stub(require("avante.tokenizers"), "setup"),
      stub(Avante, "get").invokes(function() return sidebar end),
      stub(Avante, "open_sidebar").invokes(function(opts) return sidebar:open(opts) end),
    }
    setup("gemini")
    sidebar = Sidebar:new(vim.api.nvim_get_current_tabpage())
    sidebar.render = function(self) self:reload_chat_history() end
    sidebar.focus = function() end
    sidebar.focus_input = function() end
    sidebar.handle_submit = stub()
    history = HistoryStorage.new(0)
    history.messages = { { message = { role = "user", content = "previous question" } } }
    history.turn_contexts = { { provider = "openai", model = "saved-model" } }
    HistoryStorage.save(0, history)
  end)

  after_each(function()
    for _, s in ipairs(stubs) do
      s:revert()
    end
    vim.fn.delete(dir, "rf")
    for name, value in pairs(previous_env) do
      vim.env[name] = value or nil
    end
    vim.g.avante_login, vim.g.avante = previous_login, previous_avante
    Config.preferred_provider = previous_preferred
    environment.cache, Config._options = previous_cache, previous_options
    Providers.gemini, Providers.openai = nil, nil
  end)

  it("resumes the OpenAI chat and builds the next request with the configured Gemini provider", function()
    Providers.setup()
    sidebar:open()
    local request = RigClient._build_request(Providers[Config.provider], {
      system_prompt = "",
      messages = { sidebar.chat_history.messages[1].message },
    })
    assert.equals("gemini", request.provider.name)
    assert.equals("gemini-2.5-flash", request.provider.model)
    assert.equals("fake-gemini-key", request.provider.apiKey)
    assert.equals(history.filename, sidebar.chat_history.filename)
    assert.equals("previous question", request.prompt.messages[1].content)
  end)

  it("keeps a saved provider when no provider is configured", function()
    Api.switch_provider("gemini", true)
    setup(nil)
    sidebar:open()
    assert.equals(history.filename, sidebar.chat_history.filename)
    assert.equals("gemini", Config.provider)
  end)

  it("keeps a temporary provider switch until the next setup", function()
    setup(nil)
    local initial_provider = Config.provider
    Api.switch_provider("gemini")
    sidebar:open()
    assert.equals("gemini", Config.provider)

    sidebar:close()
    setup(nil)
    assert.equals(initial_provider, Config.provider)
    sidebar:open()
    assert.equals("openai", Config.provider)
  end)

  it("restores the selected chat's provider and model and keeps them after reopening", function()
    Api.select_history(history.filename)
    assert.equals(history.filename, sidebar.chat_history.filename)
    assert.equals("openai", Config.provider)
    assert.equals("saved-model", Providers.openai.model)

    sidebar:close()
    sidebar:open()
    assert.equals(history.filename, sidebar.chat_history.filename)
    assert.equals("openai", Config.provider)
    assert.equals("saved-model", Providers.openai.model)
  end)

  it("keeps the selected provider when another sidebar resumes a different chat", function()
    Api.select_history(history.filename)
    local latest = HistoryStorage.new(0)
    latest.turn_contexts = { { provider = "gemini", model = "other-model" } }
    HistoryStorage.save(0, latest)
    local other = Sidebar:new(vim.api.nvim_get_current_tabpage())
    other:initialize()
    assert.equals(latest.filename, other.chat_history.filename)
    assert.equals("openai", Config.provider)
  end)

  it("resumes the latest ACP chat with its own agent", function()
    history.acp_provider = "gemini-cli"
    history.acp_session_id = "saved-session"
    HistoryStorage.save(0, history)
    sidebar:open()
    assert.equals("gemini-cli", Config.provider)
    assert.equals("saved-session", sidebar.pending_acp_import.session_id)
    assert.stub(sidebar.handle_submit).was_called_with(sidebar, "")
  end)

  it("restores a non-ACP chat's provider when an ACP provider is configured", function()
    setup("gemini-cli")
    sidebar:open()
    assert.equals("openai", Config.provider)
    assert.stub(sidebar.handle_submit).was_not_called()
  end)

  it("restores the latest provider and model without an explicit choice", function()
    setup(nil)
    sidebar:open()
    assert.equals(history.filename, sidebar.chat_history.filename)
    assert.equals("openai", Config.provider)
    assert.equals("saved-model", Providers.openai.model)
  end)
end)
