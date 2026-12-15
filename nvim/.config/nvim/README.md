# Neovim config (Arch, plain lazy.nvim — migrated from nvf)

Ported from your nvf config: same telescope/tree mappings, same cmp
keymaps, base16 + matugen live theme reload, snacks.nvim, claudecode.nvim.

## Structure

```
init.lua
lua/config/options.lua     -- tabstop=2, shiftwidth=2, wrap=false, etc.
lua/config/keymaps.lua     -- global keymaps only
lua/config/autocmds.lua    -- includes the matugen/SIGUSR1 reload logic
lua/config/lazy.lua        -- bootstraps lazy.nvim, auto-imports lua/plugins/*
lua/plugins/*.lua          -- one file per plugin/group, auto-loaded
```

## Install on Arch

```bash
sudo pacman -S neovim git ripgrep fd unzip curl base-devel nodejs npm python-pip

mv ~/.config/nvim ~/.config/nvim.bak 2>/dev/null  # back up if anything's there
cp -r nvim-config ~/.config/nvim

nvim   # lazy.nvim bootstraps and installs plugins on first launch
```

Language-specific extras:
- **rust**: `rustup` (gives you `rustfmt` too) or `rust-analyzer`/`rustfmt` via pacman
- **csharp**: `dotnet-sdk` — omnisharp needs the .NET runtime present
- **nix**: `nix` itself if you still write Nix files; `nixd` and `alejandra` are installed by Mason, no extra system package needed

Run `:checkhealth` after first launch to catch anything still missing.

## Mappings that differ from generic kickstart-style configs (matching your nvf setup)

| Key | Action |
|---|---|
| `<leader>ff` | Toggle file tree (was `findFiles` in some configs — here it's the tree toggle, per your nvf mapping) |
| `<leader>pf` | Telescope find files |
| `<leader>ps` | Telescope live grep |
| `<leader>ac` / `af` / `ar` / `aC` / `am` | Claude: toggle / focus / resume / continue / select model |
| `<leader>ab` | Add current buffer to Claude |
| `<leader>as` (visual) | Send selection to Claude |
| `<leader>as` (in file tree) | Add file/dir under cursor to Claude |
| `<leader>aa` / `ad` | Accept / deny Claude diff |

cmp: `<C-Space>` complete, `<C-e>` close, `<CR>` confirm, `<C-n>`/`<C-p>` next/prev, `<C-f>`/`<C-b>` scroll docs — identical to your nvf mappings.

## LSP servers enabled

`lua_ls`, `nixd`, `rust_analyzer`, `ts_ls`, `pyright`, `omnisharp`, plus `html`/`cssls`/`jsonls`. Add more in `lua/plugins/lsp.lua` — see the comment at the top of that file.

## Matugen / quickshell live theme reload

This reproduces your nvf `luaConfigRC.matugen` block exactly:

1. On startup, and whenever nvim receives a `SIGUSR1` signal, it looks for
   `~/.config/nvim/nvim-colors.lua`.
2. If that file exists, nvim `dofile()`s it (this is where your matugen
   base16-nvim template does the actual `require('base16-colorscheme').setup(...)` call)
   and re-inits lualine so the statusline picks up the new palette.
3. If the file doesn't exist yet, it falls back to a static `base16-default-dark` colorscheme.

**What you need on the quickshell side**, same as before on NixOS:

1. A matugen template that renders to `~/.config/nvim/nvim-colors.lua` and
   calls `require('base16-colorscheme').setup({ base00 = "...", ... })`
   with the generated palette (base16-nvim, not any nvf-specific wrapper,
   since we're on plain lazy.nvim now — the plugin is `RRethy/base16-nvim`).
2. After matugen regenerates that file, send `SIGUSR1` to every running
   nvim process, e.g.:
   ```bash
   pkill -USR1 nvim
   ```
   or, if you want to target only nvim instances launched from a terminal
   session tracked by quickshell, loop over the relevant PIDs instead of a
   blanket `pkill`.
3. Hook that command into whatever quickshell already runs after a theme
   switch (the same place it used to trigger the NixOS-side matugen run).

Nothing else changes — the `dofile`/signal mechanism is identical to what
you had, just living in a plain `.lua` file instead of nvf's `luaConfigRC`.
