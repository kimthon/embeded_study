-- Practical defaults for the container environment
local opt = vim.opt
opt.number = true
opt.relativenumber = true
opt.termguicolors = true
opt.mouse = 'a'
opt.cursorline = true
opt.signcolumn = 'yes'
opt.ignorecase = true
opt.smartcase = true
opt.incsearch = true
opt.updatetime = 300
opt.timeoutlen = 500
opt.splitright = true
opt.splitbelow = true
opt.scrolloff = 5
opt.confirm = true
opt.showcmd = true
opt.wildmenu = true
opt.wildmode = 'longest:full,full'
opt.undofile = true
local undodir = vim.fn.stdpath('state') .. '/undo'
vim.fn.mkdir(undodir, 'p')
opt.undodir = undodir

-- Indentation: pressing Tab inserts spaces (4-wide) instead of a hard tab.
-- <Tab> follows shiftwidth at line start and softtabstop elsewhere, and
-- <BS> removes the inserted spaces as expected.
opt.expandtab = true
opt.tabstop = 4
opt.softtabstop = 4
opt.shiftwidth = 4
opt.shiftround = true
opt.smarttab = true
opt.autoindent = true
opt.smartindent = true

-- Makefiles require real tab characters for recipe lines, so keep tabs there.
local indent_group = vim.api.nvim_create_augroup('user_indent', { clear = true })
vim.api.nvim_create_autocmd({ 'BufRead', 'BufNewFile' }, {
  group = indent_group,
  pattern = { 'Makefile', 'makefile', 'GNUmakefile', '*.mk', '*.mak' },
  command = 'setfiletype make',
})
vim.api.nvim_create_autocmd('FileType', {
  group = indent_group,
  pattern = { 'make', 'automake' },
  callback = function()
    local bo = vim.bo
    bo.expandtab = false
    bo.tabstop = 8
    bo.softtabstop = 8
    bo.shiftwidth = 8
  end,
})

-- Use the terminal's OSC 52 clipboard so the '+' / '*' registers work inside
-- the Docker container. The escape sequence is relayed by the host terminal,
-- which lets text copied with `"+y` be pasted outside Neovim.
-- Note: the host terminal (and tmux, if used) must allow OSC 52; some terminals
-- only allow writing the clipboard, not reading it back.
local ok, osc52 = pcall(require, 'vim.ui.clipboard.osc52')
if ok then
  vim.g.clipboard = {
    name = 'OSC 52',
    copy = {
      ['+'] = osc52.copy('+'),
      ['*'] = osc52.copy('*'),
    },
    paste = {
      ['+'] = osc52.paste('+'),
      ['*'] = osc52.paste('*'),
    },
  }
end
