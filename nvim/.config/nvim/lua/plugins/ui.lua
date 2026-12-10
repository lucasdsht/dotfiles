-- lua/plugins/ui.lua

return {
  {
    "nvim-lualine/lualine.nvim",
    event = "VeryLazy",
    opts = {
      -- "auto" reads the active colorscheme's highlight groups, so it
      -- follows your matugen/base16 palette automatically on every
      -- theme switch — no manual re-setup needed (autocmds.lua also
      -- nudges lualine to re-init after each matugen reload, belt & braces).
      options = { theme = "auto", globalstatus = true },
    },
  },
  {
    "akinsho/bufferline.nvim",
    event = "VeryLazy",
    version = "*",
    opts = { options = { diagnostics = "nvim_lsp", separator_style = "slant" } },
  },
  {
    "lukas-reineke/indent-blankline.nvim",
    main = "ibl",
    event = { "BufReadPost", "BufNewFile" },
    opts = {},
  },
  {
    "nvim-tree/nvim-tree.lua",
    dependencies = { "nvim-tree/nvim-web-devicons" },
    cmd = { "NvimTreeToggle", "NvimTreeFindFile" },
    keys = {
      -- matches nvf filetree.nvimTree.mappings.toggle = "ff"
      { "<leader>ff", "<cmd>NvimTreeToggle<CR>", desc = "Toggle file explorer" },
    },
    opts = {},
  },
  {
    "folke/which-key.nvim",
    event = "VeryLazy",
    opts = {},
  },
  {
    "j-hui/fidget.nvim",
    event = "LspAttach",
    opts = {},
  },
}
