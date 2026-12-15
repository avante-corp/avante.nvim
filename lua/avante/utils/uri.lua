---@alias avante.UriEncode fun(value: string, rfc?: "rfc2396"|"rfc2732"|"rfc3986"): string
---@alias avante.UriPath fun(value: string): string

---@class avante.UriModule
---@field encode? avante.UriEncode
---@field to_fname? avante.UriPath
---@field from_fname? avante.UriPath
---@field uri_encode? avante.UriEncode
---@field uri_to_fname? avante.UriPath
---@field uri_from_fname? avante.UriPath

local uri = require("vim.uri") --[[@as avante.UriModule]]

---@class avante.utils.uri
local M = {
  encode = assert(uri.encode or uri.uri_encode),
  to_fname = assert(uri.to_fname or uri.uri_to_fname),
  from_fname = assert(uri.from_fname or uri.uri_from_fname),
}

return M
