-- lua/plugins/colorscheme.lua
--
-- The palette comes from matugen's generated ~/.config/nvim/nvim-colors.lua.
-- It's applied here at startup (it needs this plugin loaded, so it can't run
-- earlier) and again by config/autocmds.lua on SIGUSR1 after a theme switch.
-- base16-default-dark is the fallback until matugen has generated it.

return {
  "RRethy/base16-nvim",
  lazy = false,
  priority = 1000,
  config = function()
    local path = vim.fn.stdpath("config") .. "/nvim-colors.lua"
    if not (vim.uv.fs_stat(path) and pcall(dofile, path)) then
      pcall(vim.cmd, "colorscheme base16-default-dark")
    end
  end,
}
