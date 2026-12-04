-- fnm switches `node` per project (.nvmrc), so in an old project it can be
-- Node 12, too old to run the language servers. Start them with fnm's default.
local default_node = vim.fn.expand("~/.local/share/fnm/aliases/default/bin")

-- Nvim colors LSP color names (tailwind classes) with a background by default;
-- nvim-highlight-colors already shows a swatch (plugins/color-highlights.lua).
vim.lsp.document_color.enable(false)

-- Setup default configs for all LSP clients
vim.lsp.config("*", {
	cmd_env = vim.fn.isdirectory(default_node) == 1 and { PATH = default_node .. ":" .. vim.env.PATH } or nil,
	handlers = {
		-- (vim.lsp.with was removed in Neovim 0.13)
		["textDocument/signatureHelp"] = function(err, result, ctx, config)
			config = vim.tbl_extend("force", config or {}, { border = "rounded" })
			return vim.lsp.handlers.signature_help(err, result, ctx, config)
		end,
	},
	capabilities = (function()
		local capabilities = require("blink.cmp").get_lsp_capabilities()

		-- Disable semantic tokens (causes lag on large files)
		capabilities.textDocument.semanticTokens = nil

		return capabilities
	end)(),
	on_attach = function(client, bufnr)
		-- Skip heavy features for large files
		if vim.b[bufnr].large_file then
			return
		end

		vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })
		-- LSP folds replace the treesitter ones (core/autocmds.lua) when the server has them
		if client:supports_method("textDocument/foldingRange") then
			for _, win in ipairs(vim.fn.win_findbuf(bufnr)) do
				vim.wo[win][0].foldexpr = "v:lua.vim.lsp.foldexpr()"
			end
		end
	end,
})

-- Override floating preview border
local orig_util_open_floating_preview = vim.lsp.util.open_floating_preview
function vim.lsp.util.open_floating_preview(contents, syntax, opts, ...)
	opts = opts or {}
	opts.border = opts.border or "rounded"
	return orig_util_open_floating_preview(contents, syntax, opts, ...)
end

-- Load all the LSP server configurations from individual files
require("core.lsp.servers.lua_ls")
require("core.lsp.servers.jsonls")
require("core.lsp.servers.cssls")
require("core.lsp.servers.eslint")
require("core.lsp.servers.tailwindcss")
require("core.lsp.servers.vuels")
require("core.lsp.servers.html")
require("core.lsp.servers.bashls")
require("core.lsp.servers.graphql")
require("core.lsp.servers.prismals")
require("core.lsp.servers.denols")
require("core.lsp.servers.tsc")
require("core.lsp.servers.vtsls") -- older projects tsc can't handle
require("core.lsp.servers.elixirls")

-- Note: Server enabling is now handled by mason-lspconfig's automatic_enable feature
return {}
