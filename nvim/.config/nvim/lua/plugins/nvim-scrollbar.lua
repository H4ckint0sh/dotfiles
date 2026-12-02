---@diagnostic disable-next-line: missing-fields
local palette = require("nord.colors").palette

return {
	"petertriho/nvim-scrollbar",
	branch = "v1", -- v2 lands on main 2026-11-16 with breaking config changes; see issue #121
	dependencies = {
		"lewis6991/gitsigns.nvim", -- git hunks
		-- search matches: hlslens finds them; its lens labels are turned off
		-- below, so it only feeds the scrollbar
		{
			"kevinhwang91/nvim-hlslens",
			config = function()
				require("hlslens").setup()
			end,
		},
	},
	init = function()
		vim.g.scrollbar_v2_notice = false
	end,
	config = function()
		require("scrollbar").setup({
			show = true,
			show_in_active_only = false,
			set_highlights = true,
			folds = 1000, -- handle folds, set to number to disable folds if no. of lines in buffer exceeds this
			max_lines = 5000, -- disables if no. of lines in buffer exceeds this
			hide_if_all_visible = true, -- Hides everything if all lines are visible
			throttle_ms = 200, -- reduce refresh rate
			handle = {
				text = " ",
				blend = 0,
				color = palette.polar_night.bright,
				hide_if_all_visible = true, -- Hides handle if all lines are visible
			},
			marks = {
				Cursor = {
					text = "",
					priority = 0,
					color = palette.snow_storm.origin,
				},
				Search = {
					text = { "󰿟", "󰿟" },
					priority = 1,
					color = palette.frost.polar_water,
				},
				Error = {
					text = { "-", "=" },
					priority = 2,
					highlight = "DiagnosticVirtualTextError",
				},
				Warn = {
					text = { "-", "=" },
					priority = 3,
					highlight = "DiagnosticVirtualTextWarn",
				},
				Info = {
					text = { "-", "=" },
					priority = 4,
					highlight = "DiagnosticVirtualTextInfo",
				},
				Hint = {
					text = { "-", "=" },
					priority = 5,
					highlight = "DiagnosticVirtualTextHint",
				},
				Misc = {
					text = { "-", "=" },
					priority = 6,
					highlight = "Normal",
				},
				GitAdd = {
					text = "┃",
					priority = 7,
					highlight = "GitSignsAdd",
				},
				GitChange = {
					text = "┃",
					priority = 7,
					highlight = "GitSignsChange",
				},
				GitDelete = {
					text = "▂",
					priority = 7,
					highlight = "GitSignsDelete",
				},
			},
			excluded_buftypes = {
				"terminal",
				"nofile",
			},
			excluded_filetypes = {
				"dropbar_menu",
				"snacks_picker_input",
				"dropbar_menu_fzf",
				"DressingInput",
				"cmp_docs",
				"cmp_menu",
				"noice",
				"prompt",
				"TelescopePrompt",
			},
			autocmd = {
				render = {
					"BufWinEnter",
					"TabEnter",
					"TermEnter",
					"WinEnter",
					"CmdwinLeave",
					"TextChanged",
					"VimResized",
					"WinScrolled",
				},
				clear = {
					"BufWinLeave",
					"TabLeave",
					"TermLeave",
					"WinLeave",
				},
			},
			handlers = {
				cursor = true,
				diagnostic = true,
				gitsigns = true, -- Requires gitsigns
				handle = true,
				search = true, -- Requires hlslens
				ale = false, -- Requires ALE
			},
		})
		require("scrollbar.handlers.gitsigns").setup()
		-- marks only: no virtual-text lens next to the matches
		require("scrollbar.handlers.search").setup({ override_lens = function() end })
	end,
}
