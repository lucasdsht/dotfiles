-- lua/plugins/colorscheme.lua
--
-- Base plugin only. The actual palette comes from matugen's generated
-- ~/.config/nvim/nvim-colors.lua, sourced by config/autocmds.lua on
-- startup and again whenever quickshell sends SIGUSR1 after a theme
-- switch. This file just makes sure base16-nvim is present and gives a
-- sane fallback if matugen hasn't generated anything yet.

return {
  "RRethy/base16-nvim",
  lazy = false,
  priority = 1000,
  config = function()
    -- Fallback only; config/autocmds.lua immediately overrides this with
    -- the matugen-generated palette if present.
    pcall(vim.cmd, "colorscheme base16-default-dark")
  end,
}
