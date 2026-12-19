local opt = vim.opt

-- font only applies in GUIs (neovide etc); in a terminal set it in Alacritty
opt.guifont = "0xProto Nerd Font Mono:h12"

opt.termguicolors = true
opt.relativenumber = true
opt.number = true
opt.cursorline = true
opt.scrolloff = 8
opt.signcolumn = "yes"
opt.laststatus = 3          -- one global statusline
opt.cmdheight = 0           -- hide cmdline until needed
opt.showmode = false
opt.wrap = false
opt.mouse = "a"
opt.clipboard = "unnamedplus"
opt.undofile = true
opt.updatetime = 200
opt.timeoutlen = 300
opt.splitright = true
opt.splitbelow = true
opt.pumheight = 10

-- quiet, thin UI chrome
opt.fillchars = { eob = " ", vert = "│", horiz = "─" }
opt.list = true
opt.listchars = { tab = "» ", trail = "·", nbsp = "␣" }

-- faster on the older i5 / HDD
opt.swapfile = false
opt.synmaxcol = 240
