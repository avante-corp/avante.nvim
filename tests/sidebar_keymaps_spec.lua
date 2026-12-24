local Config = require("avante.config")
local Sidebar = require("avante.sidebar")

describe("Sidebar keymaps", function()
  local sidebar

  before_each(function()
    -- token counting renders the prompt templates, which this test doesn't need
    Config.setup({ provider = "claude", behaviour = { enable_token_counting = false } })
    -- normally defined by avante's setup(), needed to render the input container
    vim.fn.sign_define("AvanteInputPromptSign", { text = Config.windows.input.prefix })
    sidebar = Sidebar:new(vim.api.nvim_get_current_tabpage())
    sidebar:open({})
  end)

  after_each(function()
    -- let the callbacks scheduled while rendering run before tearing down
    vim.wait(100)
    sidebar:close()
  end)

  it("focuses the input when pressing i in the result window", function()
    vim.api.nvim_set_current_win(sidebar.containers.result.winid)
    vim.api.nvim_feedkeys("i", "x", false)
    assert.are.equal(sidebar.containers.input.winid, vim.api.nvim_get_current_win())
  end)

  it("jumps between codeblocks and wraps in both directions", function()
    local bufnr = sidebar.containers.result.bufnr
    local winid = sidebar.containers.result.winid
    local lines = {}
    for i = 1, 25 do
      lines[i] = "line " .. i
    end
    vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
    sidebar.codeblocks = {
      { start_line = 10, end_line = 12, lang = "lua" },
      { start_line = 20, end_line = 22, lang = "lua" },
    }

    vim.api.nvim_win_set_cursor(winid, { 1, 0 })
    assert.is_true(sidebar:jump_to_codeblock("next"))
    assert.are.equal(10, vim.api.nvim_win_get_cursor(winid)[1])

    assert.is_true(sidebar:jump_to_codeblock("next"))
    assert.are.equal(20, vim.api.nvim_win_get_cursor(winid)[1])

    assert.is_true(sidebar:jump_to_codeblock("prev"))
    assert.are.equal(10, vim.api.nvim_win_get_cursor(winid)[1])

    vim.api.nvim_win_set_cursor(winid, { 1, 0 })
    assert.is_true(sidebar:jump_to_codeblock("prev"))
    assert.are.equal(20, vim.api.nvim_win_get_cursor(winid)[1])
  end)
end)
