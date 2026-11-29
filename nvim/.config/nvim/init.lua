require("core.performance")

require("core.options")

-- lazy
require("core.lazy")

-- Custom
require("custom.session") -- :SessionLoad, sessions saved per directory on exit
require("custom.rex-resume") -- Rex brings nvim back after a server restart
require("custom.statusline") -- Substitutes in the statusline

-- These are not Loaded by lazy.nvim
require("core.autocmds")
require("core.keymaps")
