-- LuaLS cannot substitute Neovim's variadic iterator types. Keep a typed view
-- of the list and key/value pipelines used here, with Neovim owning iteration.
---@class avante.ListIter<T>
---@field map fun<U>(self: avante.ListIter<T>, f: fun(item: T): U?): avante.ListIter<U>
---@field filter fun(self: avante.ListIter<T>, f: fun(item: T): any): avante.ListIter<T>
---@field each fun(self: avante.ListIter<T>, f: fun(item: T))
---@field any fun(self: avante.ListIter<T>, f: fun(item: T): any): boolean
---@field find fun(self: avante.ListIter<T>, f: fun(item: T): any): T?
---@field take fun(self: avante.ListIter<T>, count: integer): avante.ListIter<T>
---@field enumerate fun(self: avante.ListIter<T>): avante.PairIter<integer, T>
---@field flatten fun<U>(self: avante.ListIter<U|U[]>, depth?: integer): avante.ListIter<U>
---@field join fun(self: avante.ListIter<T>, delimiter: string): string
---@field totable fun(self: avante.ListIter<T>): T[]

---@class avante.PairIter<K, V>
---@field map fun<U>(self: avante.PairIter<K, V>, f: fun(key: K, value: V): U?): avante.ListIter<U>
---@field filter fun(self: avante.PairIter<K, V>, f: fun(key: K, value: V): any): avante.PairIter<K, V>
---@field each fun(self: avante.PairIter<K, V>, f: fun(key: K, value: V))
---@field totable fun(self: avante.PairIter<K, V>): [K, V][]

---@class avante.Iter
---@overload fun<T>(src: T[]): avante.ListIter<T>

return vim.iter --[[@as avante.Iter]]
