-- Settings for speed. Built-in plugins that aren't needed are turned off in
-- core/lazy.lua (performance.rtp.disabled_plugins); other options live in
-- core/options.lua, so each setting is set in exactly one place.

-- Limit syntax highlighting for better performance
vim.opt.synmaxcol = 200

-- Limit the number of screen lines to be redrawn
vim.opt.redrawtime = 1500

-- Command-line history entries
vim.opt.history = 500

-- What ShaDa remembers: 1000 files for marks/oldfiles, 50 lines per register,
-- registers up to 10 KiB, no hlsearch on startup
vim.opt.shada = "!,'1000,<50,s10,h"
