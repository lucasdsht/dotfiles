-- lua/plugins/telescope.lua
-- findFiles/liveGrep mappings match your nvf `telescope.mappings` block.

return {
  "nvim-telescope/telescope.nvim",
  branch = "0.1.x",
  dependencies = {
    "nvim-lua/plenary.nvim",
    { "nvim-telescope/telescope-fzf-native.nvim", build = "make" },
  },
  cmd = "Telescope",
  keys = {
    { "<leader>pf", "<cmd>Telescope find_files<CR>", desc = "Find files" },
    { "<leader>ps", "<cmd>Telescope live_grep<CR>", desc = "Live grep (search)" },
    { "<leader>pb", "<cmd>Telescope buffers<CR>", desc = "Buffers" },
    { "<leader>ph", "<cmd>Telescope help_tags<CR>", desc = "Help tags" },
    { "<leader>pd", "<cmd>Telescope diagnostics<CR>", desc = "Diagnostics" },
    { "<leader>pr", "<cmd>Telescope oldfiles<CR>", desc = "Recent files" },
  },
  config = function()
    local telescope = require("telescope")
    telescope.setup({
      defaults = {
        prompt_prefix = "  ",
        selection_caret = " ",
        sorting_strategy = "ascending",
        layout_config = { prompt_position = "top" },
        preview = {
          -- nvim-treesitter's ongoing rewrite keeps breaking telescope's
          -- treesitter preview highlighter; disable it, fall back to
          -- plain/filetype highlighting instead. If you've since updated
          -- telescope.nvim past the ft_to_lang fix, this is optional.
          treesitter = false,
        },
      },
    })
    pcall(telescope.load_extension, "fzf")
  end,
}
