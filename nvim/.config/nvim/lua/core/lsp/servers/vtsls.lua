-- vtsls (VS Code's TypeScript extension as a server, bundled TypeScript 5),
-- for projects tsc (TypeScript 7) can't handle. See ts_legacy.lua.
local legacy = require("core.lsp.servers.ts_legacy")
legacy.only_when("vtsls", legacy.is_legacy)
