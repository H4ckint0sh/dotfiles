local function are_buffers_listed()
	return #vim.fn.getbufinfo({ buflisted = 1 }) > 0
end

local keep = {
	"buffers", -- hidden and unloaded buffers, not just those in windows
	"curdir", -- the current directory
	"globals", -- global variables that start with an uppercase letter and contain at least one lowercase letter.
	"tabpages", -- all tab pages
	-- "blank", -- empty windows
	-- "folds", -- manually created folds, opened/closed folds and local fold options
	-- "help", -- 	the help window
	-- "localoptions", -- options and mappings local to a window or buffer (not global values for local options)
	-- "options", -- all options and mappings (also global values for local options)
	-- "sesdir", -- the directory in which the session file is located will become the current directory
	-- "skiprtp", -- exclude 'runtimepath' and 'packpath' from the options
	-- "terminal", -- include terminal windows where the command can be restored
	-- "winpos", -- position of the whole Vim window
	-- "winsize", -- window sizes
}

vim.opt.sessionoptions = table.concat(keep, ",")

local sessions_dir = vim.fn.expand(("%s/sessions/"):format(vim.fn.stdpath("state")))

vim.fn.mkdir(sessions_dir, "p")

-- Get the session name based on the current working directory
local function get_current_session()
	local name = vim.fn.getcwd():gsub("/", "%%")
	return ("%s%s.vim"):format(sessions_dir, name)
end

-- List all session files in the sessions directory
local function list_sessions()
	return vim.fn.glob(("%s*.vim"):format(sessions_dir), true, true)
end

-- Escape file name to be safely used in command
local fnameescape = vim.fn.fnameescape

-- Save the current session if there are listed buffers
local function session_save()
	if are_buffers_listed() then
		vim.cmd.mksession({ args = { fnameescape(get_current_session()) }, bang = true })
	end
end

-- Check if the current session matches any session file
local function session_exists()
	local current_session = get_current_session() -- Get the current session file name
	local sessions = list_sessions() -- Get all session files

	-- Check if any session file matches the current session
	for _, session in ipairs(sessions) do
		if session == current_session then
			return true -- Matching session found
		end
	end

	return false -- No matching session found
end

-- Load the session if the current session file is readable
local function session_load()
	local sfile = get_current_session()

	if sfile and vim.fn.filereadable(sfile) ~= 0 then
		vim.cmd.source({
			args = { fnameescape(sfile) },
			mods = { silent = false, emsg_silent = true },
		})

		Snacks.notifier.notify("Session loaded", "info", { title = "Session" })
	end
end

-- Create autocommand group for sessions
local group = vim.api.nvim_create_augroup(("User%s"):format("Sessions"), { clear = true })

-- Save on leave, and shortly after things change: closing a Rex session kills
-- nvim, which may not get to VimLeavePre. Keep v:this_session as it was.
local function save_quietly()
	local this = vim.v.this_session
	pcall(session_save)
	vim.v.this_session = this
end
local timer = assert(vim.uv.new_timer())
vim.api.nvim_create_autocmd(
	{ "BufEnter", "BufWritePost", "BufDelete", "WinClosed", "TabClosed", "FocusLost" },
	{
		group = group,
		callback = function()
			-- not before startup is done: a half-loaded session would overwrite the file
			if vim.v.vim_did_enter == 0 then return end
			timer:stop()
			timer:start(1000, 0, vim.schedule_wrap(save_quietly))
		end,
	}
)
vim.api.nvim_create_autocmd("VimLeavePre", {
	group = group,
	callback = function()
		timer:stop()
		save_quietly()
	end,
})

-- Plain `nvim` (no files, no -S, not reading stdin) reopens this directory's
-- session. nvim-pane (~/.zshrc) and Rex resume pass -S, so they skip this.
local read_stdin = false
vim.api.nvim_create_autocmd("StdinReadPre", { group = group, callback = function() read_stdin = true end })
vim.api.nvim_create_autocmd("VimEnter", {
	group = group,
	nested = true, -- let the session's buffers fire BufRead/FileType
	callback = function()
		if vim.fn.argc(-1) == 0 and vim.v.this_session == "" and not read_stdin and session_exists() then
			session_load()
		end
	end,
})

-- :SessionLoad loads it by hand.
vim.api.nvim_create_user_command("SessionLoad", function()
	if session_exists() then
		session_load()
	else
		Snacks.notifier.notify("No session for " .. vim.fn.getcwd(), "warn", { title = "Session" })
	end
end, {
	desc = "Load the session saved for the current directory",
})

return {}
