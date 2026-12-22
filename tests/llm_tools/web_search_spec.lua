local stub = require("luassert.stub")
local Config = require("avante.config")
local Curl = require("avante.utils.curl")
local Utils = require("avante.utils")
local WebSearch = require("avante.llm_tools.web_search")

describe("web_search_firecrawl", function()
  it("posts the query and maps results to title, url and snippet", function()
    Config.setup()
    local parse = stub(Utils.environment, "parse", function() return "test-key" end)
    local request = stub(
      Curl,
      "post",
      function(url, opts)
        opts.callback({
          status = 200,
          body = vim.json.encode({
            success = true,
            data = { web = { { url = "https://neovim.io/", title = "Neovim", description = "Vim-based editor" } } },
          }),
        })
      end
    )

    local result
    WebSearch.web_search_firecrawl.func({ query = "neovim" }, { on_complete = function(r) result = r end })

    local url, opts = unpack(request.calls[1].refs)
    local body = vim.json.decode(opts.body)
    parse:revert()
    request:revert()
    assert.is_true(vim.wait(1000, function() return result ~= nil end), "web search did not complete")
    assert.equals("https://api.firecrawl.dev/v2/search", url)
    assert.equals("Bearer test-key", opts.headers["Authorization"])
    assert.are.same({ query = "neovim", limit = 10, sources = { "web" }, origin = "avante" }, body)
    assert.are.same(
      { { title = "Neovim", url = "https://neovim.io/", snippet = "Vim-based editor" } },
      vim.json.decode(result)
    )
  end)
end)
describe("web_search_outcrawl", function()
  it("posts the query and maps hits to title, url and snippet", function()
    Config.setup()
    local parse = stub(Utils.environment, "parse", function() return "test-key" end)
    local request = stub(
      Curl,
      "post",
      function(url, opts)
        opts.callback({
          status = 200,
          body = vim.json.encode({
            hits = { { url = "https://neovim.io/", title = "Neovim", snippet = "Vim-based editor", rank = 1 } },
            usage = { credits = "0.5" },
          }),
        })
      end
    )

    local result
    WebSearch.web_search_outcrawl.func({ query = "neovim" }, { on_complete = function(r) result = r end })

    local url, opts = unpack(request.calls[1].refs)
    local body = vim.json.decode(opts.body)
    parse:revert()
    request:revert()
    assert.is_true(vim.wait(1000, function() return result ~= nil end), "web search did not complete")
    assert.equals("https://api.outcrawl.ai/v1/search", url)
    assert.equals("Bearer test-key", opts.headers["Authorization"])
    assert.are.same({ query = "neovim", limit = 10 }, body)
    assert.are.same(
      { { title = "Neovim", url = "https://neovim.io/", snippet = "Vim-based editor" } },
      vim.json.decode(result)
    )
  end)
end)
describe("web_search_parallel", function()
  it("posts the query as the objective and joins excerpts into a snippet", function()
    Config.setup()
    local parse = stub(Utils.environment, "parse", function() return "test-key" end)
    local request = stub(
      Curl,
      "post",
      function(url, opts)
        opts.callback({
          status = 200,
          body = vim.json.encode({
            search_id = "search_test",
            results = {
              {
                url = "https://neovim.io/",
                title = "Neovim",
                excerpts = { "Vim-based editor", "hyperextensible" },
              },
            },
          }),
        })
      end
    )

    local result
    WebSearch.web_search_parallel.func({ query = "neovim" }, { on_complete = function(r) result = r end })

    local url, opts = unpack(request.calls[1].refs)
    local body = vim.json.decode(opts.body)
    parse:revert()
    request:revert()
    assert.is_true(vim.wait(1000, function() return result ~= nil end), "web search did not complete")
    assert.equals("https://api.parallel.ai/v1/search", url)
    assert.equals("test-key", opts.headers["x-api-key"])
    assert.are.same({
      objective = "neovim",
      search_queries = { "neovim" },
      max_chars_total = 10000,
      advanced_settings = { max_results = 10 },
    }, body)
    assert.are.same(
      { { title = "Neovim", url = "https://neovim.io/", snippet = "Vim-based editor hyperextensible" } },
      vim.json.decode(result)
    )
  end)

  it("treats a null excerpts list as an empty snippet", function()
    Config.setup()
    local parse = stub(Utils.environment, "parse", function() return "test-key" end)
    local request = stub(
      Curl,
      "post",
      function(url, opts)
        opts.callback({
          status = 200,
          body = '{"search_id":"search_test","results":[{"url":"https://neovim.io/","title":"Neovim","publish_date":null,"excerpts":null}],"warnings":null}',
        })
      end
    )

    local result, err
    WebSearch.web_search_parallel.func({ query = "neovim" }, {
      on_complete = function(r, e)
        result = r
        err = e
      end,
    })

    parse:revert()
    request:revert()
    assert.is_true(vim.wait(1000, function() return result ~= nil end), "web search did not complete")
    assert.is_nil(err)
    assert.are.same({ { title = "Neovim", url = "https://neovim.io/", snippet = "" } }, vim.json.decode(result))
  end)
end)
describe("web_search_olostep", function()
  it("posts the query and maps links to title, url and snippet", function()
    Config.setup()
    local parse = stub(Utils.environment, "parse", function() return "test-key" end)
    local request = stub(
      Curl,
      "post",
      function(url, opts)
        opts.callback({
          status = 200,
          body = vim.json.encode({
            id = "search_test",
            object = "search",
            result = {
              json_content = vim.NIL,
              links = { { url = "https://neovim.io/", title = "Neovim", description = "Vim-based editor" } },
            },
          }),
        })
      end
    )

    local result
    WebSearch.web_search_olostep.func({ query = "neovim" }, { on_complete = function(r) result = r end })

    local url, opts = unpack(request.calls[1].refs)
    local body = vim.json.decode(opts.body)
    parse:revert()
    request:revert()
    assert.is_true(vim.wait(1000, function() return result ~= nil end), "web search did not complete")
    assert.equals("https://api.olostep.com/v1/searches", url)
    assert.equals("Bearer test-key", opts.headers["Authorization"])
    assert.are.same({ query = "neovim", limit = 10 }, body)
    assert.are.same(
      { { title = "Neovim", url = "https://neovim.io/", snippet = "Vim-based editor" } },
      vim.json.decode(result)
    )
  end)

  it("shortens long descriptions to 1000 characters", function()
    Config.setup()
    local parse = stub(Utils.environment, "parse", function() return "test-key" end)
    local request = stub(
      Curl,
      "post",
      function(_, opts)
        opts.callback({
          status = 200,
          body = vim.json.encode({
            result = {
              links = { { url = "https://neovim.io/", title = "Neovim", description = string.rep("a", 1500) } },
            },
          }),
        })
      end
    )

    local result
    WebSearch.web_search_olostep.func({ query = "neovim" }, { on_complete = function(r) result = r end })

    parse:revert()
    request:revert()
    assert.is_true(vim.wait(1000, function() return result ~= nil end), "web search did not complete")
    assert.equals(string.rep("a", 1000) .. "…", vim.json.decode(result)[1].snippet)
  end)
end)
