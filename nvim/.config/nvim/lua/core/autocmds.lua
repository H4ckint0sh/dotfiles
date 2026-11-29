local group = vim.api.nvim_create_augroup("core_autocmds", { clear = true })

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
