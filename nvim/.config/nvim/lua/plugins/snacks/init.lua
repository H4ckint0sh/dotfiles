return {
	"folke/snacks.nvim",
	dependencies = {
		"nvim-tree/nvim-web-devicons",
		{
			"dmtrKovalenko/fff.nvim",
			build = function()
				require("fff.download").download_or_build_binary()
			end,
			-- scan for faster first load
			event = "VeryLazy",
			opts = {
				prompt = "",
				layout = {
					prompt_position = "top",
				},
			},
		},
	},
	priority = 1000,
	opts = {
		bigfile = {
			enabled = true,
			notify = true,
		},
		picker = require("plugins.snacks.picker"),
		explorer = require("plugins.snacks.explorer"),
		notifier = {
			enabled = true,
			timeout = 3000,
		},
		quickfile = { enabled = true },
		statuscolumn = {
			left = { "git" },
			right = { "fold" },
			folds = {
				open = true,
				git_hl = false,
			},
			git = {
				patterns = { "GitSigns" },
			},
			refresh = 200, -- reduce refresh rate (was 50ms)
		},
		words = { enabled = true },
		lazygit = {
			enabled = true,
			win = {
				style = "lazygit",
			},
		},

		image = {
			enabled = true,
			doc = {
				inline = false,
				float = true,
			},
		},
		input = {
			enabled = true,
			icon = "",
		},
		styles = {
			input = {
				relative = "cursor",
				col = 0,
				row = -3,
				height = 1,
			},
		},
		indent = {
			scope = { hl = "Normal" },
			chunk = {
				enabled = true,
				hl = "Normal",
				char = {
					corner_top = "╭",
					corner_bottom = "╰",
					horizontal = "─",
					vertical = "│",
					arrow = "󰁔",
				},
			},
		},
		scope = {},
		zen = {
			enabled = false,
		},
		scroll = {
			enabled = false,
			animate = {
				duration = { step = 15, total = 150 },
				easing = "linear",
			},
		},
		dashboard = require("plugins.snacks.dashboard"),
	},
	keys = require("plugins.snacks.keys"),
	init = function()
		vim.api.nvim_create_autocmd("User", {
			pattern = "VeryLazy",
			callback = function()
				-- Setup some globals for debugging (lazy-loaded)
				_G.dd = function(...)
					Snacks.debug.inspect(...)
				end
				_G.bt = function()
					Snacks.debug.backtrace()
				end
				vim.print = _G.dd -- Override print to use snacks for `:=` command

				-- Create some toggle mappings
				Snacks.toggle.diagnostics():map("<leader>sd")
				Snacks.toggle.inlay_hints():map("<leader>sh")
			end,
		})
		require("snacks").util.icon = function(name, cat)
			local try = {
				function()
					if cat == "directory" then
						return " ", "Directory"
					end
					local Icons = require("nvim-web-devicons")

					if cat == "filetype" then
						return Icons.get_icon_by_filetype(name, { default = true })
					elseif cat == "file" then
						local ext = name:match("%.(%w+)$")
						return Icons.get_icon(name, ext, { default = true }) --[[@as string, string]]
					elseif cat == "extension" then
						return Icons.get_icon(nil, name, { default = true }) --[[@as string, string]]
					end
					return require("mini.icons").get(cat or "file", name)
				end,
			}
			for _, fn in ipairs(try) do
				local ret = { pcall(fn) }
				if ret[1] and ret[2] then
					return ret[2], ret[3]
				end
			end
			return " "
		end
	end,
}
