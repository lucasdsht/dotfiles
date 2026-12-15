-- lua/plugins/snacks.lua
-- Minimal setup matching your nvf `snacks.setup({})` call. snacks.nvim is a
-- large utility collection (dashboard, notify, terminal, etc.) — claudecode.nvim
-- uses its terminal/window UI. Flip on individual modules here as you want them,
-- e.g. `bigfile = { enabled = true }`.

return {
  "folke/snacks.nvim",
  lazy = false,
  priority = 1000,
  opts = {},
}
