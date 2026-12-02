local group = vim.api.nvim_create_augroup("core_autocmds", { clear = true })

-- Per-project shada (scopes jumplist, oldfiles, marks to project root)
vim.api.nvim_create_autocmd("VimEnter", {
	group = group,
	callback = function()
		local root = vim.fs.root(0, { ".git", ".hg", ".svn" }) or vim.uv.cwd()
		local shadafile = root .. "/.nvim-shada"
		vim.opt.shadafile = shadafile
		-- Read existing shada if it exists (suppress error on first run)
		pcall(vim.cmd, "rshada!")
	end,
})

-- Highlight on yank
vim.api.nvim_create_autocmd("TextYankPost", {
	group = group,
	callback = function()
		vim.hl.on_yank({ higroup = "TabLineSel", timeout = 200 })
	end,
})

-- No comment leader on new lines. FileType, not BufEnter: ftplugins add
-- c/r/o back when they load, and this must only touch the buffer's own value.
vim.api.nvim_create_autocmd("FileType", {
	group = group,
	callback = function()
		vim.opt_local.formatoptions:remove({ "c", "r", "o" })
	end,
})

-- Spell check only where there's prose (it flags code identifiers otherwise)
vim.api.nvim_create_autocmd("FileType", {
	group = group,
	pattern = { "markdown", "gitcommit", "text", "NeogitCommitMessage" },
	callback = function()
		vim.opt_local.spell = true
	end,
})

-- Built-in folding: treesitter folds where there's a parser, upgraded to LSP
-- folds when a server supports them (on_attach in core/lsp/init.lua).
vim.api.nvim_create_autocmd("FileType", {
	group = group,
	callback = function(ev)
		if pcall(vim.treesitter.get_parser, ev.buf) then
			vim.wo[0][0].foldmethod = "expr"
			vim.wo[0][0].foldexpr = "v:lua.vim.treesitter.foldexpr()"
		end
	end,
})

-- Open files at the last edit location
vim.api.nvim_create_autocmd("BufReadPost", {
	desc = "Open file at the last position it was edited earlier",
	group = group,
	command = 'silent! normal! g`"zv',
})

-- :QFilter pattern   keep quickfix entries whose file name matches pattern
-- :QFilter! pattern  drop them instead (Vim regex, case-sensitive)
vim.cmd([[
function! s:FilterQuickfixList(bang, pattern)
  let cmp = a:bang ? '!~#' : '=~#'
  call setqflist(filter(getqflist(), "bufname(v:val['bufnr']) " . cmp . " a:pattern"))
endfunction
command! -bang -nargs=1 -complete=file QFilter call s:FilterQuickfixList(<bang>0, <q-args>)
]])

-- Don't scroll past the end: Neovim lets <C-e>, the mouse wheel and zt scroll
-- until the last line is at the top. When that leaves empty space below the
-- last line, scroll back so it sits at the bottom of the window. Counts
-- wrapped lines and folds (nvim_win_text_height), skips floats and buffers
-- shorter than the window.
local function clamp_scroll(win)
	if not vim.api.nvim_win_is_valid(win) or vim.api.nvim_win_get_config(win).relative ~= "" then
		return
	end
	local buf = vim.api.nvim_win_get_buf(win)
	if vim.bo[buf].buftype ~= "" then
		return
	end
	local height = vim.api.nvim_win_get_height(win) - (vim.wo[win].winbar ~= "" and 1 or 0)
	local last = vim.api.nvim_buf_line_count(buf)
	local top = vim.fn.line("w0", win)
	local function rows(from) -- screen rows lines from..last take
		return vim.api.nvim_win_text_height(win, { start_row = from - 1, end_row = last - 1 }).all
	end
	if top <= 1 or rows(top) >= height then
		return
	end
	-- the lowest topline that still fills the window
	local new_top = top
	while new_top > 1 and rows(new_top - 1) <= height do
		new_top = new_top - 1
	end
	if new_top ~= top then
		vim.api.nvim_win_call(win, function()
			vim.fn.winrestview({ topline = new_top })
		end)
	end
end

vim.api.nvim_create_autocmd("WinScrolled", {
	desc = "Don't scroll past the last line",
	group = group,
	callback = function()
		local any = false
		for win_id in pairs(vim.v.event) do
			local win = tonumber(win_id)
			if win then
				any = true
				clamp_scroll(win)
			end
		end
		if not any then -- fired by hand, without window data
			clamp_scroll(vim.api.nvim_get_current_win())
		end
	end,
})
