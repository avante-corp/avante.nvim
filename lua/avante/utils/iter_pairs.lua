---@generic K, V
---@param src table<K, V>
---@return avante.PairIter<K, V>
local function iter_pairs(src)
  return vim.iter(pairs(src)) --[[@as avante.PairIter]]
end

return iter_pairs
