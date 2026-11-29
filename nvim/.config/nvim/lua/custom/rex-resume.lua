-- Resume nvim after the Rex server restarts (Mac reboot, Rex update,
-- `rex server stop`), using Rex's Program Resume protocol (OSC 7577):
-- https://www.superlogical.com/rex/docs/build/program-resume
--
-- Each Rex pane keeps its own session file in stdpath("state")/rex-resume/,
-- saved as you work. At startup nvim tells Rex to bring it back with
-- `nvim -S <that file>`. The trust rule for it is `resume.trust.nvim` in
-- ~/.config/rex/init.lua. Quitting nvim yourself ends the record (Rex drops it
-- about 2 seconds after nvim exits), so the pane comes back as a shell.
-- Check it from inside the pane: rex block call -b "$REX_BLOCK" program_resume_records

-- Read the token, then hide it from everything nvim starts (:terminal, jobs):
-- a program inside nvim can't report to Rex through nvim anyway.
local token = vim.env.OSC7577_TOKEN
vim.env.OSC7577_TOKEN = nil
if not token or token == "" or not vim.env.REX_BLOCK then
	return
end

local dir = vim.fn.stdpath("state") .. "/rex-resume"
vim.fn.mkdir(dir, "p", tonumber("700", 8))
local file = ("%s/%s.vim"):format(dir, (vim.env.REX_BLOCK:gsub("[^%w._-]", "_")))

-- Files of panes that are gone: drop them after 30 days without a save.
for _, f in ipairs(vim.fn.glob(dir .. "/*.vim", true, true)) do
	local st = vim.uv.fs_stat(f)
	if st and os.time() - st.mtime.sec > 30 * 24 * 3600 then
		os.remove(f)
	end
end

local function save()
	-- Keep v:this_session as it was: this file is only for Rex.
	local this = vim.v.this_session
	pcall(vim.cmd.mksession, { args = { vim.fn.fnameescape(file) }, bang = true, mods = { silent = true } })
	vim.v.this_session = this
end

local function report()
	local argv = { "nvim", "-S", file }
	for i, arg in ipairs(argv) do
		argv[i] = vim.base64.encode(arg)
	end
	-- This process is nvim's server; the pane runs its parent, the TUI.
	local body = ("pid=%d:time=%d:argv=%s"):format(vim.uv.os_getppid(), os.time(), table.concat(argv, ","))
	io.stderr:write("\27]7577;", body, ":mac=", vim.fn.sha256(body .. ":" .. token), "\27\\")
end

-- Save shortly after things change, at most once per second.
local timer = assert(vim.uv.new_timer())
local function schedule_save()
	timer:stop()
	timer:start(1000, 0, vim.schedule_wrap(save))
end

local group = vim.api.nvim_create_augroup("RexResume", { clear = true })

vim.api.nvim_create_autocmd("VimEnter", {
	group = group,
	callback = function()
		-- After `nvim -S`, the session has loaded by now. Save before reporting so
		-- the file Rex will run exists.
		save()
		report()
	end,
})

vim.api.nvim_create_autocmd(
	{ "BufEnter", "BufWritePost", "BufDelete", "WinNew", "WinClosed", "TabNew", "TabClosed", "DirChanged", "FocusLost" },
	{ group = group, callback = schedule_save }
)

-- A program that took the terminal (e.g. :!cmd) may have reported over us.
vim.api.nvim_create_autocmd("FocusGained", { group = group, callback = report })

vim.api.nvim_create_autocmd("VimLeavePre", {
	group = group,
	callback = function()
		timer:stop()
		save()
	end,
})
