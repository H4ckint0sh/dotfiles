local options = {
	cmdheight = 1, --- Give more space for displaying messages
	completeopt = "menu,menuone,noselect", --- Better autocompletion
	emoji = false, --- Fix emoji display
	expandtab = true, --- Use spaces instead of tabs
	ignorecase = true, --- Needed for smart case
	laststatus = 3, --- Have a global status line at the bottom instead of one for each window
	-- statusline = "[%{(mode()=='n'?'NORMAL':mode()=='i'?'INSERT':mode()=='R'?'REPLACE':mode()=='v'?'VISUAL':mode())}] %<%f%m [%{&ff}:%{&fenc}:%Y] %{getcwd()} %= line:%l/%l Column:%c%V %P",
	mouse = "a", --- Enable mouse
	mousescroll = "ver:3,hor:0", --- no sideways scrolling from the trackpad/mouse





	number = false, --- Shows current line number
	pumheight = 15, --- Max num of items in completion menu
	relativenumber = true, --- Enables relative number
	scrolloff = 8, --- Always keep space when scrolling to bottom/top edge
	shiftwidth = 4, --- Change a number of space characters inserted for indentation
	showtabline = 0, --- Hide tabline
	spelllang = "en_us,sv", --- Languages when spell is on (core/autocmds.lua turns it on for prose)
	numberwidth = 3, --- Number of digits to display when printing line numbers
	signcolumn = "yes",
	smartcase = true, --- Uses case in search
	softtabstop = 4, --- Insert 4 spaces for a tab
	splitright = true, --- Vertical splits will automatically be to the right
	winborder = "rounded", --- Borders for windows
	tabstop = 4, --- Insert 4 spaces for a tab
	termguicolors = true, --- Correct terminal colors
	wildignore = "*node_modules/**", --- Don't search inside Node.js modules (works for gutentag)
	path = ",,,**", --- Allow find commnnd to search in nested files
	wrap = false, --- Display long lines as just one line
	writebackup = false, --- Not needed
	autoindent = true, --- Good auto indent
	backspace = "indent,eol,start", --- Making sure backspace works
	swapfile = false,
	-- Undo optimizations
	undofile = true, -- Persistent undo
	undodir = vim.fn.stdpath("data") .. "/undo",
	undolevels = 10000, -- Increase undo history
	undoreload = 10000, -- Save more lines for undo

	timeoutlen = 300, --- Faster completion (cannot be lower than 200 because then commenting doesn't work)
	updatetime = 250, --- CursorHold delay (LSP highlights, diagnostics float)
	conceallevel = 2,
	concealcursor = "", --- Set to an empty string to expand tailwind class when on cursorline
	cursorline = true,
	cursorlineopt = "number,line",
	errorbells = false, --- Disables sound effect for errors
	fileencoding = "utf-8", --- The encoding written to file
	incsearch = true, --- Start searching before pressing enter
	showmode = false, --- Don't show things like -- INSERT -- anymore
	inccommand = "split", -- Show what is changing shen substituting
	foldopen = "insert,mark,search,tag", --Which commands to open a fold
	fillchars = [[eob: ,fold: ,foldopen:,foldsep: ,foldclose:]],
	foldlevel = 99, -- Start with all folds open
	foldlevelstart = 99,
	foldcolumn = "1",
	foldtext = "", -- Fold line shows its first line with syntax highlighting
	jumpoptions = "stack,view", -- Jumplist works like browser history and keeps the view
	autoread = true, -- disable neovim generating a swapfile and showing the error
}
local globals = {
	mapleader = " ", --- Map leader key to SPC
	maplocalleader = " ", --- Map local leader key to comma
}

vim.opt.shortmess:append("c")

-- Syncing with the system clipboard calls pbcopy/pbpaste; set it after
-- startup so it doesn't slow nvim down. (unnamedplus is enough on macOS.)
vim.schedule(function()
	vim.opt.clipboard = "unnamedplus"
end)
vim.opt.fillchars:append("stl: ")

for k, v in pairs(options) do
	vim.opt[k] = v
end

for k, v in pairs(globals) do
	vim.g[k] = v
end
