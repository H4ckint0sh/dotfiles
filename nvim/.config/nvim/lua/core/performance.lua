-- Settings for speed. Built-in plugins that aren't needed are turned off in
-- core/lazy.lua (performance.rtp.disabled_plugins); other options live in
-- core/options.lua, so each setting is set in exactly one place.

-- Limit syntax highlighting for better performance
vim.opt.synmaxcol = 200

-- Limit the number of screen lines to be redrawn
vim.opt.redrawtime = 1500

-- Command-line history entries
vim.opt.history = 500

-- What ShaDa remembers: 1000 files for marks/oldfiles, 50 lines per register,
-- registers up to 10 KiB, no hlsearch on startup
vim.opt.shada = "!,'1000,<50,s10,h"

-- Large file optimizations (disable heavy features for files > 1MB)
local large_file_group = vim.api.nvim_create_augroup("LargeFileOptimizations", { clear = true })
vim.api.nvim_create_autocmd("BufReadPre", {
	group = large_file_group,
	callback = function(args)
		local ok, stats = pcall(vim.uv.fs_stat, args.file)
		if ok and stats and stats.size > 1024 * 1024 then -- 1MB
			vim.b[args.buf].large_file = true
			-- Disable treesitter
			vim.treesitter.stop(args.buf)
			-- Disable LSP
			vim.schedule(function()
				vim.lsp.buf_detach_client(args.buf, 0)
			end)
			-- Disable syntax
			vim.bo[args.buf].syntax = "off"
			-- Disable folds
			vim.wo.foldenable = false
			-- Disable cursorline
			vim.wo.cursorline = false
			-- Disable diagnostics
			vim.diagnostic.enable(false, { bufnr = args.buf })
			-- Disable undo
			vim.bo[args.buf].undofile = false
			-- Disable swapfile
			vim.bo[args.buf].swapfile = false
		end
	end,
})

-- Disable cursorline in insert mode (reduces redraws)
vim.api.nvim_create_autocmd("InsertEnter", {
	callback = function()
		vim.wo.cursorline = false
	end,
})
vim.api.nvim_create_autocmd("InsertLeave", {
	callback = function()
		vim.wo.cursorline = true
	end,
})

-- Don't redraw during macros/execution (speed up)
vim.opt.lazyredraw = true
