-- lua/plugins/lsp.lua
--
-- Uses Neovim's native vim.lsp.config()/vim.lsp.enable() API (0.11+),
-- with mason-lspconfig bridging installed servers into it automatically.
--
-- HOW TO ADD A NEW LSP:
-- 1. Find its Mason package/server name: https://mason-registry.dev/registry/list
-- 2. Add an entry to the `servers` table below, e.g. `gopls = {}`.
-- 3. Restart nvim — Mason installs it, vim.lsp.enable attaches it.

local servers = {
  lua_ls = {
    settings = {
      Lua = {
        diagnostics = { globals = { "vim" } },
        workspace = { checkThirdParty = false },
        telemetry = { enable = false },
      },
    },
  },

  -- from your nvf `languages` block:
  -- nixd = {}, -- nix
  rust_analyzer = {}, -- rust
  ts_ls = {},         -- typescript / javascript
  pyright = {},       -- python
  omnisharp = {},     -- csharp — requires the .NET SDK installed system-wide

  -- extras kept from the base config, handy for web-adjacent work
  html = {},
  cssls = {},
  jsonls = {},
}

return {
  {
    "neovim/nvim-lspconfig",
    event = { "BufReadPre", "BufNewFile" },
    dependencies = {
      "williamboman/mason.nvim",
      "williamboman/mason-lspconfig.nvim",
      "hrsh7th/cmp-nvim-lsp",
    },
    config = function()
      require("mason").setup()

      local capabilities = require("cmp_nvim_lsp").default_capabilities()

      vim.lsp.config("*", { capabilities = capabilities })

      for name, opts in pairs(servers) do
        vim.lsp.config(name, opts)
      end

      require("mason-lspconfig").setup({
        ensure_installed = vim.tbl_keys(servers),
      })

      vim.api.nvim_create_autocmd("LspAttach", {
        group = vim.api.nvim_create_augroup("UserLspAttach", { clear = true }),
        callback = function(event)
          local map = function(mode, lhs, rhs, desc)
            vim.keymap.set(mode, lhs, rhs, { buffer = event.buf, desc = desc })
          end

          map("n", "gd", vim.lsp.buf.definition, "Goto definition")
          map("n", "gD", vim.lsp.buf.declaration, "Goto declaration")
          map("n", "gr", vim.lsp.buf.references, "Goto references")
          map("n", "gI", vim.lsp.buf.implementation, "Goto implementation")
          map("n", "K", vim.lsp.buf.hover, "Hover docs")
          map("n", "<leader>rn", vim.lsp.buf.rename, "Rename symbol")
          map("n", "<leader>ca", vim.lsp.buf.code_action, "Code action")
          map("n", "<leader>d", vim.diagnostic.open_float, "Line diagnostics")
          map("n", "[d", vim.diagnostic.goto_prev, "Prev diagnostic")
          map("n", "]d", vim.diagnostic.goto_next, "Next diagnostic")
        end,
      })

      vim.diagnostic.config({
        virtual_text = { prefix = "●" },
        severity_sort = true,
        float = { border = "rounded" },
      })
    end,
  },
}
