-- Markdown specific settings (buffer/window-local, so other buffers keep nowrap)
vim.opt_local.wrap = true -- Wrap text
vim.opt_local.breakindent = true -- Match indent on line break
vim.opt_local.linebreak = true -- Line break on whole words

-- Allow j/k when navigating wrapped lines
vim.keymap.set("n", "j", "gj", { buffer = true })
vim.keymap.set("n", "k", "gk", { buffer = true })

-- Spell check
vim.opt_local.spelllang = "en_us"
vim.opt_local.spell = true

-- Show raw markdown (global conceallevel=2 hides **, `, links etc.)
vim.opt_local.conceallevel = 0
