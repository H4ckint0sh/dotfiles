-- Breadcrumbs in the winbar (file path > symbols), replaces the archived barbecue.nvim.
-- Click a crumb, or <leader>; to pick one with the keyboard.
return {
	"Bekaboo/dropbar.nvim",
	event = { "BufReadPost", "BufNewFile" },
	keys = {
		{ "<leader>;", function() require("dropbar.api").pick() end, desc = "Pick breadcrumb" },
	},
	opts = {},
}
