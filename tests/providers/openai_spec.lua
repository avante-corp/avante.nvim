describe("OpenAI subscription model selection", function()
  it("uses Rig's ChatGPT catalog without an API key or HTTP request", function()
    local RigClient = require("avante.libs.rig_client")
    local models = { { id = "gpt-6.1-sol", name = "gpt-6.1-sol" } }
    local list = stub(RigClient, "chatgpt_models").returns(models)
    local result = require("avante.providers.openai").list_models({
      auth_type = "subscription",
      _model_list_cache = { { id = "stale-api-model" } },
      parse_api_key = function() error("must not read an API key") end,
    })
    list:revert()
    assert.same(models, result)
    assert.stub(list).was_called(1)
  end)
end)

describe("OpenAI model query errors", function()
  local stub = require("luassert.stub")
  local Curl = require("avante.utils.curl")
  local Utils = require("avante.utils")
  local request, info, report

  before_each(function()
    request = stub(Curl, "get")
    info = stub(Utils, "info")
    report = stub(Utils, "error")
  end)

  after_each(function()
    request:revert()
    info:revert()
    report:revert()
  end)

  it("limits Infron discovery to active chat models without filtering other providers", function()
    local chat = { id = "openai/gpt-4o-mini", category_type = "LLM", supported_endpoint_types = { "openai" } }
    local data = {
      chat,
      vim.tbl_extend("force", chat, { id = "retired", deprecated = true }),
      vim.tbl_extend("force", chat, { id = "preview", is_display_only = true }),
      vim.tbl_extend("force", chat, { id = "image", category_type = "Image" }),
      { id = "other", category_type = "LLM", supported_endpoint_types = { "anthropic" } },
      { id = "unknown" },
    }
    request.returns({ status = 200, body = vim.json.encode({ data = data }) })
    local list = require("avante.providers.openai").list_models
    local conf = { _name = "infron", endpoint = "https://llm.onerouter.pro/v1", api_key_name = "" }
    local models = list(conf)
    assert.same(1, #models)
    assert.same(chat.id, models[1].id)
    assert.same(#data, #list({ endpoint = "https://example.com/v1", api_key_name = "" }))
  end)

  it("includes HTTP status for empty and nonempty error responses", function()
    for _, response in ipairs({ { status = 302, body = "" }, { status = 403, body = "forbidden" } }) do
      request.returns(response)
      local models = require("avante.providers.openai").list_models({
        endpoint = "https://api.example.com/v1",
        api_key_name = "",
      })
      assert.same({}, models)
      assert
        .stub(report)
        .was_called_with(string.format("Failed to fetch OpenAI-compatible models (HTTP %d): %s", response.status, response.body))
    end
  end)
end)
