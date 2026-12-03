return {
	{
		"neovim/nvim-lspconfig",
		event = "BufReadPre", -- Set event to BufReadPre for faster loading
		dependencies = {
			{ "mason-org/mason.nvim", cmd = "Mason" },
			"mason-org/mason-lspconfig.nvim",
			"WhoIsSethDaniel/mason-tool-installer.nvim",
		},
		config = function()
			-- Load diagnostic configuration
			require("core.lsp.config")

			require("mason").setup({
				registries = {
					"github:mason-org/mason-registry",
					"github:crashdummyy/mason-registry",
				},
				ui = {
					icons = {
						package_installed = "✓",
						package_pending = "➜",
						package_uninstalled = "✗",
					},
				},
			})

			-- Per-server configs (vim.lsp.config) before mason-lspconfig enables them
			require("core.lsp")

			require("mason-lspconfig").setup({
				ensure_installed = {
					"bashls",
					"elixirls",
					"eslint",
					"graphql",
					"html",
					"jsonls",
					"lua_ls",
					"tailwindcss",
					"tsc", -- TypeScript 7 native (Go) language server
					"vtsls", -- for older projects tsc can't handle (core/lsp/servers/ts_legacy.lua)
					"astro",
					"emmet_language_server",
					"svelte",
				},
				automatic_enable = {
					exclude = {
						"emmet_language_server",
						"tsgo", -- deprecated alias of tsc
						"ts_ls", -- replaced by vtsls
					},
				},
			})

			require("mason-tool-installer").setup({
				ensure_installed = {
					"prettier",
					"djlint",
					-- mix comes with Elixir, not Mason
				},
			})
		end,
	},
	{
		"folke/lazydev.nvim",
		ft = "lua",
		opts = {
			library = {
				{ path = "${3rd}/luv/library", words = { "vim%.uv" } },
				{ path = "snacks.nvim", words = { "Snacks" } },
			},
		},
	},
	{
		"antosha417/nvim-lsp-file-operations",
		event = "LspAttach",
		dependencies = {
			{ "nvim-lua/plenary.nvim" },
			{ "folke/snacks.nvim" },
		},
		config = function()
			require("lsp-file-operations").setup()
		end,
	},
}