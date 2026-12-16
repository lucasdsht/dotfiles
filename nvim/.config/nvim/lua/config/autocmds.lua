-- lua/config/autocmds.lua

local augroup = vim.api.nvim_create_augroup
local autocmd = vim.api.nvim_create_autocmd

-- Highlight on yank
autocmd("TextYankPost", {
  group = augroup("HighlightYank", { clear = true }),
  callback = function()
    vim.highlight.on_yank({ higroup = "IncSearch", timeout = 150 })
  end,
})

-- Remove trailing whitespace on save
autocmd("BufWritePre", {
  group = augroup("TrimWhitespace", { clear = true }),
  pattern = "*",
  command = [[%s/\s\+$//e]],
})

-- Restore cursor position when reopening a file
autocmd("BufReadPost", {
  group = augroup("RestoreCursor", { clear = true }),
  callback = function()
    local mark = vim.api.nvim_buf_get_mark(0, '"')
    local lcount = vim.api.nvim_buf_line_count(0)
    if mark[1] > 0 and mark[1] <= lcount then
      pcall(vim.api.nvim_win_set_cursor, 0, mark)
    end
  end,
})

autocmd("VimResized", {
  group = augroup("ResizeSplits", { clear = true }),
  command = "wincmd =",
})

-- ---------------------------------------------------------------------
-- Matugen / quickshell live theme reload
--
-- Your theme switcher (quickshell) runs matugen on theme change, which
-- writes a generated base16 palette to ~/.config/nvim/nvim-colors.lua and
-- then signals every running nvim with SIGUSR1. This mirrors the
-- `luaConfigRC.matugen` block from your old nvf config exactly.
-- ---------------------------------------------------------------------

local function source_matugen()
  local path = vim.fn.stdpath("config") .. "/nvim-colors.lua"

  local f = io.open(path, "r")
  if f == nil then
    pcall(vim.cmd, "colorscheme base16")
    return
  end
  f:close()

  pcall(dofile, path)

  pcall(function()
    require("lualine").setup({
      options = { theme = "auto" }, -- adapts to whatever base16 palette just loaded
    })
  end)
end

-- (at startup the palette is applied by plugins/colorscheme.lua, once
-- base16-nvim is loaded: this file runs before lazy.nvim)

autocmd("Signal", {
  group = augroup("MatugenReload", { clear = true }),
  pattern = "SIGUSR1",
  callback = function()
    source_matugen()
  end,
})
