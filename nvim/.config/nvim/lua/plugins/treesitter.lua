-- lua/plugins/treesitter.lua
--
-- nvim-treesitter/nvim-treesitter was archived in April 2026 after Neovim
-- 0.12 brought Tree-sitter into core. The old `master` branch (with
-- `require('nvim-treesitter.configs').setup{ensure_installed=...}`) is no
-- longer a reliable target. This uses the plugin's current `main` branch
-- API instead — just a parser installer now, `require('...').install{...}`
-- — paired with Neovim's own built-in `vim.treesitter.start()` for
-- highlighting.
--
-- HOW TO ADD A LANGUAGE: add its parser name to `ensure_installed` below.

local ensure_installed = {
  "lua",
  "vim",
  "vimdoc",
  "bash",
  "markdown",
  "markdown_inline",
  "json",
  "yaml",
  "nix",
  "rust",
  "python",
  "javascript",
  "typescript",
  "tsx",
  "c_sharp",
  "html",
  "css",
}

return {
  "nvim-treesitter/nvim-treesitter",
  branch = "main",
  build = ":TSUpdate",
  lazy = false,
  config = function()
    require("nvim-treesitter").install(ensure_installed)

    -- Start highlighting for any filetype that has a matching parser.
    vim.api.nvim_create_autocmd("FileType", {
      group = vim.api.nvim_create_augroup("TSHighlight", { clear = true }),
      callback = function(args)
        local ft = args.match
        local lang = vim.treesitter.language.get_lang(ft) or ft
        if vim.treesitter.language.add(lang) then
          vim.treesitter.start(args.buf, lang)
        end
      end,
    })
  end,
}
