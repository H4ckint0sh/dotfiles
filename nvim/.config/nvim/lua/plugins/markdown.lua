return {
	{
		"toppair/peek.nvim",
		event = { "VeryLazy" },
		build = "deno task --quiet build:fast",
		keys = {
			{ "<leader>mp", function() require("peek").open() end, desc = "Markdown Preview (side-by-side)" },
			{ "<leader>mc", function() require("peek").close() end, desc = "Markdown Preview Close" },
		},
		opts = {
			auto_load = false, -- only open via <leader>mp
			close_on_bdelete = true,
			syntax = true,
			theme = "dark",
			update_on_change = true,
			app = "browser", -- "browser", "webview", or "chrome"
			filetype = { "markdown" },
			throttle = 100,
		},
	},
}
