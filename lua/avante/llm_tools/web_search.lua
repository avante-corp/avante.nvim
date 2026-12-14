---@mod avante-tools-web-search Web search tools
---@brief [[
---<
---  vim.g.avante = {
---    web_search_engine = {
---      proxy = nil,
---    },
---  }
--->
---
--- Supported providers and environment variables:
---
--- - Tavily: `TAVILY_API_KEY`
--- - SerpApi: `SERPAPI_API_KEY`
--- - SearchAPI: `SEARCHAPI_API_KEY`
--- - Google: `GOOGLE_SEARCH_API_KEY` and `GOOGLE_SEARCH_ENGINE_ID`
--- - Kagi: `KAGI_API_KEY`
--- - Brave Search: `BRAVE_API_KEY`
--- - Firecrawl: `FIRECRAWL_API_KEY`
--- - Serply: `SERPLY_API_KEY`
--- - Outcrawl: `OUTCRAWL_API_KEY`
--- - Sofya: `SOFYA_API_KEY`
--- - SpecStream: `SPECSTREAM_API_KEY`
--- - SearXNG: `SEARXNG_API_URL`
--- - Keenable: `KEENABLE_API_KEY` (optional; the public endpoint works without a key)
--- - Parallel: `PARALLEL_API_KEY`
--- - Spider: `SPIDER_API_KEY`
---@brief ]]

local Config = require("avante.config")
local Utils = require("avante.utils")
local curl = require("avante.utils.curl")

---@alias WebSearchProviderName
---| '"tavily"'
---| '"serpapi"'
---| '"searchapi"'
---| '"google"'
---| '"kagi"'
---| '"brave"'
---| '"firecrawl"'
---| '"serply"'
---| '"outcrawl"'
---| '"sofya"'
---| '"specstream"'
---| '"searxng"'
---| '"keenable"'
---| '"parallel"'
---| '"spider"'

---@alias WebSearchResponseFormatter fun(body: table): (string, string?)

---@param provider WebSearchProviderName
---@param input { query: string }
---@param opts AvanteLLMToolFuncOpts
local function log_search(provider, input, opts)
  if opts.on_log then opts.on_log("provider: " .. provider) end
  if opts.on_log then opts.on_log("query: " .. input.query) end
end

---@param api_key_name string
---@return string? api_key
---@return string? error
local function get_api_key(api_key_name)
  if api_key_name == "" then return nil, "No API key provided" end
  local api_key = Utils.environment.parse(api_key_name)
  if api_key == nil or api_key == "" then return nil, "Environment variable " .. api_key_name .. " is not set" end
  return api_key, nil
end

---@param query_params table<string, string>
---@return string
local function encode_query(query_params)
  ---@type string
  local query_string = ""
  for key, value in pairs(query_params) do
    ---@type string
    query_string = query_string .. key .. "=" .. vim.uri_encode(value) .. "&"
  end
  return query_string
end

---@param method string
---@param url string
---@param request_opts table
---@param opts AvanteLLMToolFuncOpts
---@param formatter WebSearchResponseFormatter
---@param status_formatter? fun(status: integer, body: string): (boolean, string?, string?) handles a non-2xx status when it returns true
---@return string? result
---@return string? error
local function request(method, url, request_opts, opts, formatter, status_formatter)
  local send = method == "GET" and curl.get or curl.post
  local curl_opts = vim.tbl_extend("force", request_opts, {
    proxy = Config.web_search_engine.proxy,
    callback = vim.schedule_wrap(function(resp)
      local ok, result, format_err = pcall(function()
        if resp.status < 200 or resp.status >= 300 then
          if status_formatter then
            local handled, status_result, status_err = status_formatter(resp.status, resp.body)
            if handled then return status_result, status_err end
          end
          return nil, string.format("Search returned HTTP status %d", resp.status)
        end
        return formatter(vim.json.decode(resp.body))
      end)
      if not ok then
        result, format_err = nil, tostring(result)
      end
      opts.on_complete(result, format_err)
    end),
    on_error = vim.schedule_wrap(function(err) opts.on_complete(nil, err.message) end),
  })
  local ok, err = pcall(send, url, curl_opts)
  if not ok then opts.on_complete(nil, tostring(err)) end
  return nil, nil
end

---@type AvanteLLMToolFunc<{ query: string }>
---Expects TAVILY_API_KEY in environment
local function web_search_tavily_func(input, opts)
  log_search("tavily", input, opts)
  local api_key, api_key_err = get_api_key("TAVILY_API_KEY")
  if not api_key then return nil, api_key_err end
  return request("POST", "https://api.tavily.com/search", {
    headers = {
      ["Content-Type"] = "application/json",
      ["Authorization"] = "Bearer " .. api_key,
    },
    body = vim.json.encode({
      query = input.query,
      include_answer = "basic",
    }),
  }, opts, function(body) return body.answer, nil end)
end

---@type AvanteLLMToolFunc<{ query: string }>
---Export your key as SERPAPI_API_KEY
---Free plan asks for phone number
local function web_search_serpapi_func(input, opts)
  log_search("serpapi", input, opts)
  local api_key, api_key_err = get_api_key("SERPAPI_API_KEY")
  if not api_key then return nil, api_key_err end
  local query = encode_query({
    api_key = api_key,
    q = input.query,
    engine = "google",
    google_domain = "google.com",
  })
  return request(
    "GET",
    "https://serpapi.com/search?" .. query,
    {
      headers = { ["Content-Type"] = "application/json" },
    },
    opts,
    function(body)
      if body.answer_box ~= nil and body.answer_box.result ~= nil then return body.answer_box.result, nil end
      if body.organic_results ~= nil then
        local results = vim
          .iter(body.organic_results)
          :map(
            ---@param result {title: string, link?: string, url?: string, snippet?: string, date?: string, description?: string, content?: string}
            ---@return table<string, string>
            function(result)
              return {
                title = result.title,
                link = result.link,
                snippet = result.snippet,
                date = result.date,
              }
            end
          )
          :take(10)
          :totable()
        return vim.json.encode(results), nil
      end
      return "", nil
    end
  )
end

---@type AvanteLLMToolFunc<{ query: string }>
local function web_search_searchapi_func(input, opts)
  log_search("searchapi", input, opts)
  local api_key, api_key_err = get_api_key("SEARCHAPI_API_KEY")
  if not api_key then return nil, api_key_err end
  local query = encode_query({
    api_key = api_key,
    q = input.query,
    engine = "google",
  })
  return request(
    "GET",
    "https://searchapi.io/api/v1/search?" .. query,
    {
      headers = { ["Content-Type"] = "application/json" },
    },
    opts,
    function(body)
      if body.answer_box ~= nil then return body.answer_box.result, nil end
      if body.organic_results ~= nil then
        local results = vim
          .iter(body.organic_results)
          :map(
            ---@param result {title: string, link?: string, url?: string, snippet?: string, date?: string, description?: string, content?: string}
            ---@return table<string, string>
            function(result)
              return {
                title = result.title,
                link = result.link,
                snippet = result.snippet,
                date = result.date,
              }
            end
          )
          :take(10)
          :totable()
        return vim.json.encode(results), nil
      end
      return "", nil
    end
  )
end

---@type AvanteLLMToolFunc<{ query: string }>
---Lets you ask your custom search engine
--- Note: Closed to new customers: https://developers.google.com/custom-search/v1/overview
---Needs:
---- GOOGLE_SEARCH_API_KEY: get it from https://console.cloud.google.com ("customsearch" section)
---- GOOGLE_SEARCH_ENGINE_ID: create one from https://programmablesearchengine.google.com
local function web_search_google_func(input, opts)
  log_search("google", input, opts)
  local api_key, api_key_err = get_api_key("GOOGLE_SEARCH_API_KEY")
  if not api_key then return nil, api_key_err end
  local engine_id = Utils.environment.parse("GOOGLE_SEARCH_ENGINE_ID")
  if engine_id == nil or engine_id == "" then return nil, "Environment variable GOOGLE_SEARCH_ENGINE_ID is not set" end
  local query = encode_query({
    key = api_key,
    cx = engine_id,
    q = input.query,
  })
  return request(
    "GET",
    "https://www.googleapis.com/customsearch/v1?" .. query,
    {
      headers = { ["Content-Type"] = "application/json" },
    },
    opts,
    function(body)
      if body.items ~= nil then
        local results = vim
          .iter(body.items)
          :map(
            ---@param result {title: string, link?: string, url?: string, snippet?: string, date?: string, description?: string, content?: string}
            ---@return table<string, string>
            function(result)
              return {
                title = result.title,
                link = result.link,
                snippet = result.snippet,
              }
            end
          )
          :take(10)
          :totable()
        return vim.json.encode(results), nil
      end
      return "", nil
    end
  )
end

---@type AvanteLLMToolFunc<{ query: string }>
local function web_search_kagi_func(input, opts)
  log_search("kagi", input, opts)
  local api_key, api_key_err = get_api_key("KAGI_API_KEY")
  if not api_key then return nil, api_key_err end
  local query = encode_query({ q = input.query, limit = "10" })
  return request(
    "GET",
    "https://kagi.com/api/v0/search?" .. query,
    {
      headers = {
        ["Authorization"] = "Bot " .. api_key,
        ["Content-Type"] = "application/json",
      },
    },
    opts,
    function(body)
      if body.data ~= nil then
        local results = vim
          .iter(body.data)
          :filter(
            ---@param result {t: integer}
            ---@return boolean
            function(result) return result.t == 0 end
          )
          :map(
            ---@param result {title: string, link?: string, url?: string, snippet?: string, date?: string, description?: string, content?: string}
            ---@return table<string, string>
            function(result)
              return {
                title = result.title,
                url = result.url,
                snippet = result.snippet,
              }
            end
          )
          :take(10)
          :totable()
        return vim.json.encode(results), nil
      end
      return "", nil
    end
  )
end

---@type AvanteLLMToolFunc<{ query: string }>
---Paying service. Export your key as BRAVE_API_KEY
local function web_search_brave_func(input, opts)
  log_search("brave", input, opts)
  local api_key, api_key_err = get_api_key("BRAVE_API_KEY")
  if not api_key then return nil, api_key_err end
  local query = encode_query({ q = input.query, count = "10", result_filter = "web" })
  return request(
    "GET",
    "https://api.search.brave.com/res/v1/web/search?" .. query,
    {
      headers = {
        ["Content-Type"] = "application/json",
        ["X-Subscription-Token"] = api_key,
      },
    },
    opts,
    function(body)
      if body.web == nil then return "", nil end
      local results = vim.iter(body.web.results):map(
        ---@param result {title: string, link?: string, url?: string, snippet?: string, date?: string, description?: string, content?: string}
        ---@return table<string, string>
        function(result)
          return {
            title = result.title,
            url = result.url,
            snippet = result.description,
          }
        end
      )
      return vim.json.encode(results), nil
    end
  )
end

---@type AvanteLLMToolFunc<{ query: string }>
---Expects FIRECRAWL_API_KEY in environment
local function web_search_firecrawl_func(input, opts)
  log_search("firecrawl", input, opts)
  local api_key, api_key_err = get_api_key("FIRECRAWL_API_KEY")
  if not api_key then return nil, api_key_err end
  return request(
    "POST",
    "https://api.firecrawl.dev/v2/search",
    {
      headers = {
        ["Content-Type"] = "application/json",
        ["Authorization"] = "Bearer " .. api_key,
      },
      body = vim.json.encode({
        query = input.query,
        limit = 10,
        sources = { "web" },
        -- identifies avante as the caller in Firecrawl usage stats
        origin = "avante",
      }),
    },
    opts,
    function(body)
      if body.data == nil or body.data.web == nil then return "", nil end
      local results = vim
        .iter(body.data.web)
        :map(
          ---@param result {title: string, link?: string, url?: string, snippet?: string, date?: string, description?: string, content?: string}
          ---@return table<string, string>
          function(result)
            return {
              title = result.title,
              url = result.url,
              snippet = result.description,
            }
          end
        )
        :totable()
      return vim.json.encode(results), nil
    end
  )
end

---@type AvanteLLMToolFunc<{ query: string }>
---Expects SERPLY_API_KEY in environment
local function web_search_serply_func(input, opts)
  log_search("serply", input, opts)
  local api_key, api_key_err = get_api_key("SERPLY_API_KEY")
  if not api_key then return nil, api_key_err end
  local query = encode_query({ q = input.query, num = "10" })
  return request(
    "GET",
    "https://api.serply.io/v1/search?" .. query,
    {
      headers = {
        ["Content-Type"] = "application/json",
        ["X-Api-Key"] = api_key,
        -- identifies avante as the caller in Serply usage stats
        ["User-Agent"] = "avante",
      },
    },
    opts,
    function(body)
      if body.results == nil then return "", nil end
      local results = vim
        .iter(body.results)
        -- skip the occasional result whose link is not a page URL
        :filter(
          ---@param result {title: string, link?: string, url?: string, snippet?: string, date?: string, description?: string, content?: string}
          ---@return boolean
          function(result) return type(result.link) == "string" and result.link:match("^https?://") ~= nil end
        )
        :map(
          ---@param result {title: string, link?: string, url?: string, snippet?: string, date?: string, description?: string, content?: string}
          ---@return table<string, string>
          function(result)
            return {
              title = result.title,
              url = result.link,
              snippet = result.description,
            }
          end
        )
        :totable()
      return vim.json.encode(results), nil
    end
  )
end

---@type AvanteLLMToolFunc<{ query: string }>
---Expects OUTCRAWL_API_KEY in environment
local function web_search_outcrawl_func(input, opts)
  log_search("outcrawl", input, opts)
  local api_key, api_key_err = get_api_key("OUTCRAWL_API_KEY")
  if not api_key then return nil, api_key_err end
  return request(
    "POST",
    "https://api.outcrawl.ai/v1/search",
    {
      headers = {
        ["Content-Type"] = "application/json",
        ["Authorization"] = "Bearer " .. api_key,
      },
      body = vim.json.encode({
        query = input.query,
        limit = 10,
      }),
    },
    opts,
    function(body)
      if body.hits == nil then return "", body.message end
      local results = vim
        .iter(body.hits)
        :map(
          ---@param result {title: string, link?: string, url?: string, snippet?: string, date?: string, description?: string, content?: string}
          ---@return table<string, string>
          function(result)
            return {
              title = result.title,
              url = result.url,
              snippet = result.snippet,
            }
          end
        )
        :totable()
      return vim.json.encode(results), nil
    end
  )
end

---@type AvanteLLMToolFunc<{ query: string }>
---Expects SPECSTREAM_API_KEY in environment
local function web_search_specstream_func(input, opts)
  log_search("specstream", input, opts)
  local api_key, api_key_err = get_api_key("SPECSTREAM_API_KEY")
  if not api_key then return nil, api_key_err end
  local query = encode_query({ q = input.query })
  return request(
    "GET",
    "https://api.specstream.ai/v1/web-search?" .. query,
    {
      headers = {
        ["Authorization"] = "Bearer " .. api_key,
      },
    },
    opts,
    function(body)
      -- The API wraps every reply as { data, error }; a body without the wrapper is read as it is.
      local data = type(body.data) == "table" and body.data or body
      if type(data.sources) ~= "table" then
        ---@type string?
        local err = type(body.error) == "table" and body.error.message or body.message
        return "", type(err) == "string" and err or nil
      end
      local results = vim
        .iter(data.sources)
        :map(
          ---@param result {title: string, link?: string, url?: string, snippet?: string, date?: string, description?: string, content?: string}
          ---@return table<string, string>
          function(result)
            return {
              title = result.title,
              url = result.url,
              snippet = result.snippet,
            }
          end
        )
        :totable()
      return vim.json.encode(results), nil
    end
  )
end

---@type AvanteLLMToolFunc<{ query: string }>
---Expects SOFYA_API_KEY in environment
local function web_search_sofya_func(input, opts)
  log_search("sofya", input, opts)
  local api_key, api_key_err = get_api_key("SOFYA_API_KEY")
  if not api_key then return nil, api_key_err end
  return request(
    "POST",
    "https://sofya.co/v1/search",
    {
      headers = {
        ["Content-Type"] = "application/json",
        ["Authorization"] = "Bearer " .. api_key,
      },
      body = vim.json.encode({
        query = input.query,
        search_depth = "snippets",
        max_results = 10,
      }),
    },
    opts,
    function(body)
      if body.results == nil then return "", body.detail end
      local results = vim
        .iter(body.results)
        :map(
          ---@param result {title: string, link?: string, url?: string, snippet?: string, date?: string, description?: string, content?: string}
          ---@return table<string, string>
          function(result)
            return {
              title = result.title,
              url = result.url,
              snippet = result.content,
            }
          end
        )
        :totable()
      return vim.json.encode(results), nil
    end
  )
end

---@type AvanteLLMToolFunc<{ query: string }>
local function web_search_searxng_func(input, opts)
  log_search("searxng", input, opts)
  local api_url = Utils.environment.parse("SEARXNG_API_URL")
  if api_url == nil or api_url == "" then return nil, "Environment variable SEARXNG_API_URL is not set" end
  local query = encode_query({ q = input.query, format = "json" })
  return request(
    "GET",
    api_url .. "?" .. query,
    { headers = { ["Content-Type"] = "application/json" } },
    opts,
    function(body)
      if body.results == nil then return "", nil end
      local results = vim.iter(body.results):map(
        ---@param result {title: string, link?: string, url?: string, snippet?: string, date?: string, description?: string, content?: string}
        ---@return table<string, string>
        function(result)
          return {
            title = result.title,
            url = result.url,
            snippet = result.content,
          }
        end
      )
      return vim.json.encode(results), nil
    end
  )
end

local KEENABLE_SNIPPET_MAX_CHARS = 1000

---@type AvanteLLMToolFunc<{ query: string }>
---Uses KEENABLE_API_KEY when set; otherwise Keenable's free public endpoint (no key needed)
local function web_search_keenable_func(input, opts)
  log_search("keenable", input, opts)
  local api_key = Utils.environment.parse("KEENABLE_API_KEY")
  local headers = {
    ["Content-Type"] = "application/json",
    -- identifies avante as the caller in Keenable usage stats
    ["X-Keenable-Title"] = "avante",
  }
  local url = "https://api.keenable.ai/v1/search/public"
  if api_key ~= nil and api_key ~= "" then
    headers["X-API-Key"] = api_key
    url = "https://api.keenable.ai/v1/search"
  end
  return request(
    "POST",
    url,
    {
      headers = headers,
      body = vim.json.encode({ query = input.query, max_results = 10 }),
    },
    opts,
    function(body)
      if body.results == nil then return "", nil end
      local results = vim
        .iter(body.results)
        :filter(function(result) return type(result.url) == "string" and result.url ~= "" end)
        :map(
          ---@param result {title: string, url: string, description?: string, snippet?: string}
          ---@return table<string, string>
          function(result)
            -- prefer the short description; the snippet can be a long page excerpt
            local snippet = result.description
            if snippet == nil or snippet == "" then
              snippet = result.snippet or ""
              if vim.fn.strchars(snippet) > KEENABLE_SNIPPET_MAX_CHARS then
                snippet = vim.fn.strcharpart(snippet, 0, KEENABLE_SNIPPET_MAX_CHARS) .. "…"
              end
            end
            return { title = result.title, url = result.url, snippet = snippet }
          end
        )
        :totable()
      return vim.json.encode(results), nil
    end
  )
end

local PARALLEL_MAX_RESULTS = 10
local PARALLEL_MAX_CHARS_TOTAL = 10000

---JSON `null` decodes to `vim.NIL`, which is truthy, so `or` fallbacks do not catch it.
---@param value any
---@return string?
local function nullable_string(value)
  if type(value) ~= "string" then return nil end
  return value
end

---@type AvanteLLMToolFunc<{ query: string }>
---Expects PARALLEL_API_KEY in environment
local function web_search_parallel_func(input, opts)
  log_search("parallel", input, opts)
  local api_key, api_key_err = get_api_key("PARALLEL_API_KEY")
  if not api_key then return nil, api_key_err end
  return request(
    "POST",
    "https://api.parallel.ai/v1/search",
    {
      headers = {
        ["Content-Type"] = "application/json",
        ["x-api-key"] = api_key,
      },
      body = vim.json.encode({
        objective = input.query,
        search_queries = { input.query },
        max_chars_total = PARALLEL_MAX_CHARS_TOTAL,
        advanced_settings = { max_results = PARALLEL_MAX_RESULTS },
      }),
    },
    opts,
    function(body)
      if type(body.results) ~= "table" then return "", nil end
      local results = vim
        .iter(body.results)
        :map(
          ---@param result {title?: string, url?: string, excerpts?: string[]}
          ---@return table<string, string>
          function(result)
            -- the API returns ranked excerpts rather than one snippet, and may return none at all
            local excerpts = type(result.excerpts) == "table" and result.excerpts or {}
            return {
              title = nullable_string(result.title),
              url = nullable_string(result.url),
              snippet = table.concat(excerpts, " "),
            }
          end
        )
        :totable()
      return vim.json.encode(results), nil
    end
  )
end

---@param body table
---@return string result
---@return string? error
local function spider_format(body)
  local content = type(body.content) == "table" and body.content or {}
  if body.degraded == true and #content == 0 then return "", "Spider search is degraded and returned no results" end
  local results = vim
    .iter(content)
    :map(
      ---@param result {title?: string, url?: string, description?: string}
      ---@return table<string, string>
      function(result)
        return {
          title = nullable_string(result.title),
          url = nullable_string(result.url),
          snippet = nullable_string(result.description),
        }
      end
    )
    :totable()
  return vim.json.encode(results), nil
end

local SPIDER_STATUS_ERRORS = {
  [401] = "Spider returned HTTP 401: invalid API key",
  [402] = "Spider returned HTTP 402: out of credits",
  [403] = "Spider returned HTTP 403: invalid API key",
  [429] = "Spider returned HTTP 429: rate limited",
}

---@type AvanteLLMToolFunc<{ query: string }>
---Expects SPIDER_API_KEY in environment
local function web_search_spider_func(input, opts)
  log_search("spider", input, opts)
  local api_key, api_key_err = get_api_key("SPIDER_API_KEY")
  if not api_key then return nil, api_key_err end
  return request(
    "POST",
    "https://api.spider.cloud/search",
    {
      headers = {
        ["Content-Type"] = "application/json",
        ["Authorization"] = "Bearer " .. api_key,
      },
      body = vim.json.encode({
        search = input.query,
        num = 10,
        fetch_page_content = false,
      }),
    },
    opts,
    spider_format,
    function(status, raw_body)
      if SPIDER_STATUS_ERRORS[status] then return true, nil, SPIDER_STATUS_ERRORS[status] end
      if status == 404 then
        -- a 404 with an empty content list is a confirmed empty result
        local ok, body = pcall(vim.json.decode, raw_body)
        if ok and type(body) == "table" and type(body.content) == "table" and #body.content == 0 then
          return true, spider_format(body)
        end
      end
      return false
    end
  )
end

---@param provider WebSearchProviderName
---@param func AvanteLLMToolFunc<{ query: string }>
---@return AvanteLLMTool
local function web_search_tool(provider, func)
  return {
    name = "web_search_" .. provider, ---@type string
    description = "Search the web using " .. provider, ---@type string
    param = {
      type = "table",
      fields = {
        { name = "query", description = "Query to search", type = "string" },
      },
    },
    returns = {
      { name = "result", description = "Result of the search", type = "string" },
      {
        name = "error",
        description = "Error message if the search was not successful",
        type = "string",
        optional = true,
      },
    },
    func = func,
  }
end

local M = {}

---@brief Search with tavily
M.web_search_tavily = web_search_tool("tavily", web_search_tavily_func)
M.web_search_serpapi = web_search_tool("serpapi", web_search_serpapi_func)
M.web_search_searchapi = web_search_tool("searchapi", web_search_searchapi_func)
M.web_search_google = web_search_tool("google", web_search_google_func)
M.web_search_kagi = web_search_tool("kagi", web_search_kagi_func)
M.web_search_brave = web_search_tool("brave", web_search_brave_func)
M.web_search_firecrawl = web_search_tool("firecrawl", web_search_firecrawl_func)
M.web_search_serply = web_search_tool("serply", web_search_serply_func)
M.web_search_outcrawl = web_search_tool("outcrawl", web_search_outcrawl_func)
M.web_search_sofya = web_search_tool("sofya", web_search_sofya_func)
M.web_search_specstream = web_search_tool("specstream", web_search_specstream_func)
M.web_search_searxng = web_search_tool("searxng", web_search_searxng_func)
M.web_search_keenable = web_search_tool("keenable", web_search_keenable_func)
M.web_search_parallel = web_search_tool("parallel", web_search_parallel_func)
M.web_search_spider = web_search_tool("spider", web_search_spider_func)

return M
