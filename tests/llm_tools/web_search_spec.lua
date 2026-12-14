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
describe("web_search_spider", function()
  ---@param status integer
  ---@param body string
  local function run(status, body)
    Config.setup()
    local parse = stub(Utils.environment, "parse", function() return "test-key" end)
    local request = stub(Curl, "post", function(_, opts) opts.callback({ status = status, body = body }) end)
    local done, result, err = false, nil, nil
    WebSearch.web_search_spider.func({ query = "neovim" }, {
      on_complete = function(r, e)
        result = r
        err = e
        done = true
      end,
    })
    local url, opts = unpack(request.calls[1].refs)
    parse:revert()
    request:revert()
    assert.is_true(vim.wait(1000, function() return done end), "web search did not complete")
    return result, err, url, opts
  end

  it("posts the query and maps results to title, url and snippet", function()
    local result, err, url, opts = run(
      200,
      vim.json.encode({
        content = { { url = "https://neovim.io/", title = "Neovim", description = "Vim-based editor" } },
      })
    )
    assert.is_nil(err)
    assert.equals("https://api.spider.cloud/search", url)
    assert.equals("Bearer test-key", opts.headers["Authorization"])
    assert.are.same({ search = "neovim", num = 10, fetch_page_content = false }, vim.json.decode(opts.body))
    assert.are.same(
      { { title = "Neovim", url = "https://neovim.io/", snippet = "Vim-based editor" } },
      vim.json.decode(result)
    )
  end)

  it("returns zero results for a 404 with empty content", function()
    local result, err = run(404, vim.json.encode({ content = {} }))
    assert.is_nil(err)
    assert.are.same({}, vim.json.decode(result))
  end)

  it("returns an error when the search is degraded with no content", function()
    local _, err = run(200, vim.json.encode({ content = {}, degraded = true }))
    assert.is_not_nil(err)
  end)

  it("names the status for a bad key, no credits and rate limiting", function()
    for _, status in ipairs({ 401, 402, 403, 429 }) do
      local result, err = run(status, "{}")
      assert.is_nil(result)
      assert.is_truthy(err:find(tostring(status), 1, true))
    end
  end)
end)
