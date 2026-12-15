-- lua/config/options.lua

local opt = vim.opt
local g = vim.g

g.mapleader = " "
g.maplocalleader = " "

-- UI
opt.number = true
opt.relativenumber = true
opt.cursorline = true
opt.signcolumn = "yes"
opt.termguicolors = true
opt.scrolloff = 8
opt.wrap = false -- from your nvf config
opt.splitright = true
opt.splitbelow = true

-- Indentation (matches your nvf config: tabstop=2, shiftwidth=2)
opt.tabstop = 2
opt.shiftwidth = 2
opt.softtabstop = 2
opt.expandtab = true
opt.smartindent = true

-- Search
opt.ignorecase = true
opt.smartcase = true
opt.incsearch = true
opt.hlsearch = true

-- Files / backup
opt.swapfile = false
opt.backup = false
opt.undofile = true
opt.undodir = vim.fn.stdpath("state") .. "/undo"

-- Completion / UX
opt.updatetime = 250
opt.timeoutlen = 300
opt.completeopt = { "menu", "menuone", "noselect" }
opt.pumheight = 12
opt.mouse = "a"
opt.clipboard = "unnamedplus"

opt.laststatus = 3
