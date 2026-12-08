describe("providers.api_key_cmd", function()
  local Config
  local previous_avante
  local previous_scoped

  before_each(function()
    previous_avante = vim.g.avante
    previous_scoped = vim.env.AVANTE_CMD_SPEC_SCOPED_KEY
    package.loaded["avante.config"] = nil
    package.loaded["avante.providers"] = nil
    Config = require("avante.config")
    Config.get_last_used_model = function() end
  end)

  after_each(function()
    vim.g.avante = previous_avante
    vim.env.AVANTE_CMD_SPEC_SCOPED_KEY = previous_scoped
    package.loaded["avante.config"] = nil
    package.loaded["avante.providers"] = nil
  end)

  local function setup_provider(api_key_cmd, api_key_name)
    local cmd = api_key_cmd
    if cmd == false then
      cmd = nil
    elseif cmd == nil then
      cmd = { "printf", "%s", "cmd-secret" }
    end
    Config.setup({
      provider = "test_cmd",
      providers = {
        test_cmd = {
          __inherited_from = "openai",
          api_key_cmd = cmd,
          api_key_name = api_key_name,
          model = "gpt-test",
          setup = function() end,
        },
      },
    })
    return require("avante.providers").test_cmd
  end

  it("reads the key from an argv command", function()
    local provider = setup_provider()
    assert.are.same("cmd-secret", provider.parse_api_key())
    assert.is_true(provider.is_env_set())
    assert.is_true(require("avante.providers").env.require_api_key(provider))
  end)

  it("passes arguments verbatim, without shell quoting or splitting", function()
    local value = require("avante.providers").env.parse_envvar({ api_key_cmd = { "printf", "%s", "a b" } })
    assert.are.same("a b", value)
  end)

  it("uses the first line of stdout and trims surrounding whitespace", function()
    local value = require("avante.providers").env.parse_envvar({ api_key_cmd = { "printf", "  first  \nsecond" } })
    assert.are.same("first", value)
  end)

  it("takes precedence over api_key_name", function()
    vim.env.AVANTE_CMD_SPEC_SCOPED_KEY = "env-secret"
    local provider = setup_provider(nil, "CMD_SPEC_SCOPED_KEY")
    assert.are.same("cmd-secret", provider.parse_api_key())
  end)

  it("returns nil without raising when the command cannot be run", function()
    local ok, value = pcall(
      function()
        return require("avante.providers").env.parse_envvar({ api_key_cmd = { "avante-missing-binary-for-tests" } })
      end
    )
    assert.is_true(ok)
    assert.is_nil(value)
  end)

  it("returns nil without raising when the command exits non-zero", function()
    local ok, value = pcall(
      function() return require("avante.providers").env.parse_envvar({ api_key_cmd = { "sh", "-c", "exit 3" } }) end
    )
    assert.is_true(ok)
    assert.is_nil(value)
  end)

  it("returns nil when the command prints nothing", function()
    local value = require("avante.providers").env.parse_envvar({ api_key_cmd = { "true" } })
    assert.is_nil(value)
  end)

  it("keeps the legacy environment variable behavior", function()
    vim.env.AVANTE_CMD_SPEC_SCOPED_KEY = "env-secret"
    local provider = setup_provider(false, "CMD_SPEC_SCOPED_KEY")
    assert.are.same("env-secret", provider.parse_api_key())
  end)

  it("keeps the legacy cmd: api_key_name behavior", function()
    local provider = setup_provider(false, "cmd:printf legacy-secret")
    assert.are.same("legacy-secret", provider.parse_api_key())
  end)
end)
