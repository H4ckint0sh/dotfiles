local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  -- bootstrap lazy.nvim
  -- stylua: ignore
  vim.fn.system({ "git", "clone", "--filter=blob:none", "https://github.com/folke/lazy.nvim.git", "--branch=stable", lazypath })
end
vim.opt.runtimepath:prepend(lazypath)

require("lazy").setup("plugins", {
	-- Plugins without event/cmd/ft/keys load at startup. Add a trigger to a
	-- spec (or `lazy = true`) to defer it.
	defaults = { lazy = false },
	checker = { enabled = true, notify = false }, -- updates show in :Lazy, no popups
	change_detection = { notify = false },
	concurrency = 5,
	ui = {
		border = "rounded",
		-- The backdrop opacity. 0 is fully opaque, 100 is fully transparent.
		backdrop = 100,
	},
	performance = {
		rtp = {
			disabled_plugins = {
				"gzip",
				"matchit",
				"matchparen",
				"netrwPlugin",
				"spellfile",
				"tarPlugin",
				"tohtml",
				"tutor",
				"zipPlugin",
			},
		},
	},
})

vim.keymap.set("n", "<leader>l", "<cmd>Lazy<cr>")
