return {
	"arminveres/md-pdf.nvim",
	branch = "main", -- you can assume that main is somewhat stable until releases will be made
	lazy = true,
	keys = {
		{
			"<leader>,",
			function()
				require("md-pdf").convert_md_to_pdf()
			end,
			desc = "Markdown to PDF",
		},
	},
	opts = { pdf_engine = "typst" }, -- pdflatex (the default) needs a TeX install
}
