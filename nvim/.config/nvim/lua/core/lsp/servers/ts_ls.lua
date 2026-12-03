-- typescript-language-server, for projects tsc (TypeScript 7) can't handle.
-- See ts_legacy.lua.
local legacy = require("core.lsp.servers.ts_legacy")

-- Use project's TypeScript version for proper path resolution (baseUrl, paths, etc.)
local function get_project_tsdk(root_dir)
  local tsdk = vim.fs.joinpath(root_dir, "node_modules", "typescript", "lib")
  if vim.fn.isdirectory(tsdk) == 1 then
    return tsdk
  end
end

legacy.only_when("ts_ls", legacy.is_legacy)

vim.lsp.config("ts_ls", {
  cmd = function(dispatchers, config)
    local root_dir = config.root_dir
    local cmd = "typescript-language-server"
    local args = { "--stdio" }
    local env = {}

    if root_dir then
      local tsdk = get_project_tsdk(root_dir)
      if tsdk then
        env.TYPESCRIPT_TSDK = tsdk
      end
      -- Also check for local typescript-language-server in project
      local local_cmd = vim.fs.joinpath(root_dir, "node_modules", ".bin", "typescript-language-server")
      if vim.fn.executable(local_cmd) == 1 then
        cmd = local_cmd
      end
    end

    return vim.lsp.rpc.start({ cmd, unpack(args) }, dispatchers, { env = env })
  end,
})