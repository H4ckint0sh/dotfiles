-- Rex configuration (terminal multiplexer; replaces tmux)
--
-- Two layers of keys, same as the old Ghostty + tmux setup:
--   * cmd+<key>     the keys Ghostty used to translate into tmux prefix sequences
--   * ctrl+b><key>  the tmux prefix itself, for the binds in tmux.conf and the
--                   tmux defaults that were in use
--
-- Reload with cmd+r, ctrl+b>r, or `rex config reload`.
-- Check with `rex config check` and `rex keymap`.

local HOME = os.getenv("HOME")
local BIN = HOME .. "/bin"
local SHELL = "com.superlogical.terminal.shell"
local P = "ctrl+b" -- prefix, kept from tmux (C-b)

-- Appearance, applied by the "appearance" action (`rex do appearance` or the
-- command palette). Rex stores these in its app settings.
local FONT = { 
  -- MonoLisa with Zed's buffer_font_features (ss02 script italics, zero)
  -- built in, since Rex can't turn features on. Build it with ~/bin/rex-font.
  family = "MonoLisa Rex",
  size = 13,
  line_height = 10, -- extra line spacing, in percent
  style = "Medium", -- weight; MonoLisa's default face is too thin
  italic = true, -- italic face for italic text (nvim comments/keywords, like Zed)
  bold = true,
  ligatures = true,
}
local THEME = HOME .. "/.config/rex/themes/Nord"

-- Tab bar like the old tmux status line: tabs across the top, always shown.
local TABS = {
  layout = "above", -- above | left | right
  toolbar = "always_show", -- always_show | on_hover | hidden
  density = "compact", -- compact | comfortable: smaller toolbar, tabs and spacing
  fill = false, -- true stretches tabs to fill the bar
}

local data = os.getenv('XDG_DATA_HOME') or (os.getenv('HOME') .. '/.local/share')
local plugin = data .. '/nvim/lazy/rex-navigator.nvim'
local ok, err = pcall(function()
  dofile(plugin .. '/rex/navigator.lua').setup()
end)
if not ok then
  rex.log('warn', 'rex-navigator not loaded: ' .. tostring(err))
end

-- ============================================================================
-- Program resume: what comes back after the Rex server restarts
-- ============================================================================
-- Claude Code: built-in rule; its SessionStart hook (`rex skill setup`) reports
-- `claude --resume <id>`. Run Claude in its own pane: inside nvim's :terminal
-- its report never reaches Rex.
-- nvim: ~/.config/nvim/lua/custom/rex-resume.lua saves a session per pane and
-- reports `nvim -S <file>`; trust only session files in that one directory,
-- since -S runs the file as a script.
-- Debug from a pane: rex block call -b "$REX_BLOCK" program_resume_records
rex.set("resume.trust.nvim", {
  command = { "nvim", "-S", rex.match.under(HOME .. "/.local/state/nvim/rex-resume") },
})
-- ============================================================================
-- Helpers
-- ============================================================================

-- Open a command in a floating layer over the current window, like
-- `display-popup` / `fzf-tmux -p`. The layer closes when the command exits.
-- When the command exits, focus goes back to the pane the popup was opened from
-- (otherwise Rex picks the window's last pane as the layer closes).
local REX_CLI = HOME .. "/Library/Application Support/com.superlogical.rex/RexServer/Versions/Current/Rex Server.app/Contents/MacOS/rex"
local RETURN_FOCUS = [[
s=$1 b=$2 cli=$3; shift 3
"$@"; status=$?
[ -n "$REX_BIN_DIR" ] && cli="$REX_BIN_DIR/rex"
[ -n "$s" ] && [ -n "$b" ] && "$cli" focus -s "$s" "$b" >/dev/null 2>&1
exit $status
]]

local function popup(ctx, argv, opts)
  opts = opts or {}
  if ctx.session_id and ctx.block_id then
    local wrapped = { "/bin/sh", "-c", RETURN_FOCUS, "sh", ctx.session_id, ctx.block_id, REX_CLI }
    for _, a in ipairs(argv) do
      wrapped[#wrapped + 1] = a
    end
    argv = wrapped
  end
  return rex.call("session.new_layer", {
    session_id = ctx.session_id,
    bounds = opts.bounds or { 0.1, 0.1, 0.8, 0.8 },
    focus = true,
    layout = {
      block = {
        flavor = SHELL,
        label = opts.label,
        options = {
          command = argv,
          cwd = opts.cwd,
          path_prepend = { BIN, "/opt/homebrew/bin" },
        },
      },
    },
  })
end

-- The first block (leftmost/topmost) of a layout node.
local function first_block(node)
  while node.split do
    node = node.split.before
  end
  return node.block_id
end

-- Foreground process of a block: { name = "zsh", pid = 123, cwd = "..." }.
local function foreground(ctx)
  if not (ctx.session_id and ctx.block_id) then
    return nil
  end
  local p = rex.call("com.superlogical.terminal.process", {
    session_id = ctx.session_id,
    block_id = ctx.block_id,
  })
  return p and p.foreground
end

-- Scratch terminal (cmd+j): one floating shell per session. The first press
-- opens it in the focused pane's directory; after that cmd+j hides it
-- (minimized, so the shell and whatever runs in it keep going) and shows it
-- again. It's gone only when its shell exits.
local SCRATCH = "scratch"
local scratch_return = {} -- session_id -> block to focus when scratch hides

-- The session's floating block labelled `label`: its layer, block id and window.
local function find_floating(session_id, label)
  local view = rex.call("session.view", { session_id = session_id })
  for _, w in ipairs((view and view.windows) or {}) do
    for _, layer in ipairs(w.layers or {}) do
      if layer.kind == "floating" then
        for _, b in ipairs(layer.blocks or {}) do
          if b.label == label then
            return layer, b.block_id, w
          end
        end
      end
    end
  end
end

local function find_scratch(session_id)
  return find_floating(session_id, SCRATCH)
end

-- Detect the appropriate dev server command for a project directory.
-- Returns the command string (e.g., "npm run dev", "cargo run") or nil if none detected.
local function detect_dev_command(dir)
  local checks = {
    -- Node.js projects (check package.json first for scripts)
    {
      file = "package.json",
      detect = function(content)
        local scripts = content:match('"scripts"%s*:%s*({[^}]+})')
        if scripts then
          if scripts:match('"dev"%s*:') then return "npm run dev" end
          if scripts:match('"start"%s*:') then return "npm run start" end
          if scripts:match('"serve"%s*:') then return "npm run serve" end
        end
        return "npm run dev"
      end
    },
    -- Rust projects
    { file = "Cargo.toml", detect = function(_) return "cargo run" end },
    -- Go projects
    { file = "go.mod", detect = function(_) return "go run ." end },
    -- Python projects (pyproject.toml)
    {
      file = "pyproject.toml",
      detect = function(content)
        if content:match("fastapi") or content:match("uvicorn") then
          return "uvicorn main:app --reload"
        end
        if content:match("flask") then
          return "flask run --debug"
        end
        return "python main.py"
      end
    },
    -- Python projects (requirements.txt)
    { file = "requirements.txt", detect = function(_) return "python main.py" end },
    -- Deno projects
    {
      file = "deno.json",
      detect = function(content)
        if content:match('"dev"%s*:') then return "deno task dev" end
        return "deno run --watch main.ts"
      end
    },
    -- Bun projects
    { file = "bun.lockb", detect = function(_) return "bun run dev" end },
    -- pnpm projects
    { file = "pnpm-lock.yaml", detect = function(_) return "pnpm run dev" end },
    -- Yarn projects
    { file = "yarn.lock", detect = function(_) return "yarn run dev" end },
  }

  for _, check in ipairs(checks) do
    local path = dir .. "/" .. check.file
    local r = rex.exec({ "/bin/cat", path }, { timeout = 2 })
    if r and r.ok and r.stdout and r.stdout ~= "" then
      local cmd = check.detect(r.stdout)
      if cmd then return cmd end
    end
  end

  return nil
end

-- Get the project directory for a session by looking at the editor pane's cwd
local function get_project_dir(session_id)
  local view = rex.call("session.view", { session_id = session_id })
  if not (view and view.windows) then return nil end
  for _, w in ipairs(view.windows) do
    for _, layer in ipairs(w.layers or {}) do
      if layer.kind == "tiled" then
        for _, b in ipairs(layer.blocks or {}) do
          -- Find the editor pane (not claude, not scratch)
          if b.label and b.label ~= CLAUDE and b.label ~= SCRATCH then
            local p = rex.call("com.superlogical.terminal.process", {
              session_id = session_id,
              block_id = b.block_id,
            })
            if p and p.foreground and p.foreground.cwd then
              return p.foreground.cwd
            end
          end
        end
      end
    end
  end
  return nil
end

-- lazygit (cmd+g) in a floating pane over 90% of the window, started in the
-- focused pane's working directory (nvim's or the shell's); closes when
-- lazygit quits and focus goes back to where it was opened from.
-- If the session already has one open, cmd+g goes to that one instead.
-- `rex do lazygit cwd=DIR` picks the directory.
rex.action({
  name = "lazygit",
  title = "Lazygit (floating)",
  args = { cwd = "string?" },
  run = function(ctx, args)
    local layer, block
    if ctx.session_id then layer, block = find_floating(ctx.session_id, "lazygit") end
    if layer then
      rex.call("session.set_layer_state", {
        session_id = ctx.session_id, layer_id = layer.layer_id, state = "normal", focus = true,
      })
      return rex.call("session.focus_block", { session_id = ctx.session_id, block_id = block })
    end
    local fg = foreground(ctx)
    local cwd = args.cwd or (fg and fg.cwd)
    return popup(ctx, { "lazygit" }, { bounds = { 0.05, 0.05, 0.9, 0.9 }, cwd = cwd, label = "lazygit" })
  end,
})

rex.action({
  name = "scratch",
  title = "Scratch terminal (toggle)",
  run = function(ctx)
    local sid = ctx.session_id
    if not sid then return end
    local layer, block, window = find_scratch(sid)
    if not layer then
      scratch_return[sid] = ctx.block_id
      local fg = foreground(ctx)
      local cwd = fg and fg.cwd

      -- Detect dev command for this project
      local dev_cmd = nil
      if cwd then
        dev_cmd = detect_dev_command(cwd)
      end

      local initial_input = ""
      if dev_cmd then
        initial_input = " " .. dev_cmd .. "\n"
      end

      return rex.call("session.new_layer", {
        session_id = sid,
        bounds = { 0.1, 0.1, 0.8, 0.8 },
        focus = true,
        layout = { block = { flavor = SHELL, label = SCRATCH,
          options = { cwd = cwd, initial_input = initial_input, path_prepend = { BIN, "/opt/homebrew/bin" } } } },
      })
    end
    if layer.state == "minimized" or ctx.block_id ~= block then
      if ctx.block_id ~= block then scratch_return[sid] = ctx.block_id end
      return rex.call("session.set_layer_state", {
        session_id = sid, layer_id = layer.layer_id, state = "normal", focus = true,
      })
    end
    -- visible and focused: hide it and go back to where it was opened from
    rex.call("session.set_layer_state", { session_id = sid, layer_id = layer.layer_id, state = "minimized" })
    local back = scratch_return[sid]
    if not back then
      local tiled = window and window.layers and window.layers[1]
      back = tiled and tiled.layout and first_block(tiled.layout)
    end
    if back then
      rex.call("session.focus_block", { session_id = sid, block_id = back })
    end
  end,
})

-- Claude pane: Claude Code in a pane right of nvim, 1/4 of the width. Every
-- project session gets one (new_session). cmd+z hides it (zooms the editor)
-- and shows it again; in a window without one it opens one. Claude runs in a
-- shell, so quitting it leaves you at a prompt in the pane. After a Rex server
-- restart Claude comes back in the same conversation (Program Resume).
-- A closed session has no resume record, so a new Claude pane continues the
-- directory's most recent conversation (a new one when it has none).
local CLAUDE = "claude"
-- typed into a login shell so claude gets your PATH and env (the leading
-- space keeps it out of the shell history)
local CLAUDE_INPUT = " claude --continue\n"
local CLAUDE_RATIO = 0.75 -- the editor's share of the width

-- Split a Claude pane off the right of `anchor`, in `cwd`. Returns its block id.
local function add_claude(sid, anchor, cwd)
  local b = rex.call("session.new_block", {
    session_id = sid,
    flavor = SHELL,
    label = CLAUDE,
    options = { cwd = cwd, initial_input = CLAUDE_INPUT },
  })
  rex.call("session.move_block", {
    session_id = sid, block_id = b.block_id, anchor_block_id = anchor,
    direction = "horizontal", side = "after", ratio = CLAUDE_RATIO,
  })
  return b.block_id
end

-- The tiled layer of the window that holds `block`, and that window.
local function tiled_of(sid, block)
  local view = rex.call("session.view", { session_id = sid })
  for _, w in ipairs((view and view.windows) or {}) do
    for _, layer in ipairs(w.layers or {}) do
      for _, b in ipairs(layer.blocks or {}) do
        if b.block_id == block then
          for _, l in ipairs(w.layers) do
            if l.kind == "tiled" then return l, w end
          end
        end
      end
    end
  end
end

rex.action({
  name = "claude_pane",
  title = "Claude pane (toggle)",
  description = "Hide or show the Claude Code pane right of the editor; opens one if the window has none",
  keywords = "claude agent ai pane toggle hide",
  run = function(ctx)
    local sid = ctx.session_id
    if not (sid and ctx.block_id) then return end
    local tiled, window = tiled_of(sid, ctx.block_id)
    if not tiled then return end
    local claude, editor
    for _, b in ipairs(tiled.blocks or {}) do
      if b.label == CLAUDE then claude = claude or b.block_id
      else editor = editor or b.block_id end
    end
    if not claude then
      local fg = foreground(ctx)
      local anchor = editor or first_block(tiled.layout)
      local id = add_claude(sid, anchor, fg and fg.cwd)
      return rex.call("session.focus_block", { session_id = sid, block_id = id })
    end
    if window.tiled_zoomed_block_id and window.tiled_zoomed_block_id ~= claude then
      -- hidden: show it and go to it
      rex.call("session.zoom_block", { session_id = sid, block_id = window.tiled_zoomed_block_id, zoom = false })
      return rex.call("session.focus_block", { session_id = sid, block_id = claude })
    end
    if editor then
      -- shown: zoom the editor over it (Claude keeps running)
      rex.call("session.zoom_block", { session_id = sid, block_id = editor, zoom = true })
    end
  end,
})

-- Same test as tmux.conf's is_vim_or_fzf: any running process on the pane's
-- tty that is vim/nvim or fzf. Checking the whole tty (not just the foreground
-- program) catches fzf started from zsh widgets such as fzf-tab, ctrl+t, ctrl+r.
local IS_VIM_OR_FZF = [[
tty=$(ps -o tty= -p "$1" 2>/dev/null | tr -d ' ')
[ -n "$tty" ] || exit 1
ps -o state= -o comm= -t "$tty" |
  grep -iqE '^[^TXZ ]+ +(\S+/)?g?(view|n?vim?x?)(diff)?$|fzf'
]]

local function vim_or_fzf_running(ctx)
  local fg = foreground(ctx)
  if not (fg and fg.pid) then
    return false
  end
  local r = rex.exec({ "/bin/sh", "-c", IS_VIM_OR_FZF, "sh", tostring(fg.pid) }, { timeout = 2 })
  return r ~= nil and r.ok == true
end

-- ============================================================================
-- Custom actions
-- ============================================================================

-- Resize in small steps (Rex's pane.resize jumps too far): move the border of
-- the nearest split around the focused pane. left/up move it left/up,
-- right/down move it right/down, like tmux resize-pane.
local RESIZE_STEP = 0.01 -- fraction of the split's size per key press

-- The innermost split of the given direction that contains block.
local function find_split(node, block, direction)
  if not node.split then
    return nil, node.block_id == block
  end
  for _, side in ipairs({ "before", "after" }) do
    local found, here = find_split(node.split[side], block, direction)
    if found then
      return found
    end
    if here then
      return node.split.direction == direction and node.split or nil, true
    end
  end
  return nil, false
end

rex.action({
  name = "resize_pane",
  title = "Resize Pane (small steps)",
  args = { direction = "string" },
  run = function(ctx, args)
    local axis = (args.direction == "left" or args.direction == "right") and "horizontal" or "vertical"
    local sign = (args.direction == "left" or args.direction == "up") and -1 or 1
    local view = rex.call("session.view", { session_id = ctx.session_id })
    for _, window in ipairs(view.windows or {}) do
      for _, layer in ipairs(window.layers or {}) do
        local split = layer.layout and find_split(layer.layout, ctx.block_id, axis)
        if split then
          local ratio = math.min(0.95, math.max(0.05, split.ratio + sign * RESIZE_STEP))
          rex.call("session.resize_pane", {
            session_id = ctx.session_id,
            direction = axis,
            before_block_id = first_block(split.before),
            after_block_id = first_block(split.after),
            ratio = ratio,
          })
          return
        end
      end
    end
  end,
})

-- Close sessions (cmd+s): Rex's own session switcher (cmd+k) has no close key.
-- Pick a session to close it; the list comes back so you can close more, Esc
-- ends. "Close all sessions…" asks first. When the last session goes, Rex
-- opens a new one with the cmd+n picker (~/bin/rex-session-init).
-- Also the "Close session…" row of the cmd+n picker (new_session).
local function close_sessions(ctx)
  do
    local function sessions()
      local r = rex.call("session.list", {})
      return (r and r.sessions) or {}
    end
    -- closing the session this runs in ends the action, so it always goes last
    local function close_current()
      for _, s in ipairs(sessions()) do
        if s.session_id ~= ctx.session_id then
          rex.client.queue("session.select", { session_id = s.session_id })
          break
        end
      end
      rex.call("session.destroy", { session_id = ctx.session_id })
    end
    while true do
      local list = sessions()
      if #list == 0 then return end
      local items = {}
      for i, s in ipairs(list) do
        local current = s.session_id == ctx.session_id
        table.insert(items, {
          id = s.session_id,
          title = s.label,
          subtitle = current and "current session" or nil,
          icon = "terminal",
          detail = i <= 9 and ("⌘" .. i) or nil,
        })
      end
      table.insert(items, {
        id = "close_all", title = "Close all sessions…",
        subtitle = #list .. " open · asks first", icon = "star",
      })
      local choice = rex.ui.pick({
        title = "Close session",
        placeholder = "Pick a session to close (Esc: done)",
        confirm = "Close",
        items = items,
      })
      if type(choice) ~= "string" then return end
      if choice == "close_all" then
        local sure = rex.ui.pick({
          title = "Close all " .. #list .. " sessions?",
          confirm = "Choose",
          items = {
            { id = "no", title = "No, keep them" },
            { id = "yes", title = "Yes, close every session", subtitle = "Rex then opens a new one with the cmd+n picker" },
          },
        })
        if sure == "yes" then
          for _, s in ipairs(list) do
            if s.session_id ~= ctx.session_id then
              rex.call("session.destroy", { session_id = s.session_id })
            end
          end
          if ctx.session_id then rex.call("session.destroy", { session_id = ctx.session_id }) end
          return { closed = #list }
        end
      elseif choice == ctx.session_id then
        close_current()
        return { closed = choice }
      elseif choice:match("^session:") then
        rex.call("session.destroy", { session_id = choice })
      end
    end
  end
end

rex.action({
  name = "close_sessions",
  title = "Close Sessions...",
  description = "Close a session, or all of them",
  keywords = "session close kill quit destroy all",
  run = close_sessions,
})

-- tmux.conf: bind -n C-q if-shell "$is_vim_or_fzf" 'send-keys C-q' 'kill-pane'
rex.action({
  name = "close_pane_unless_vim",
  title = "Close Pane (vim aware)",
  run = function(ctx)
    if vim_or_fzf_running(ctx) then
      rex.client.queue("pane.send_key", { key = "ctrl+q" })
    else
      rex.client.queue("pane.close")
    end
  end,
})

-- ============================================================================
-- Sessions: Rex's built-in session management
--   cmd+n            New Project Session: a Rex picker of ~/projects (or type
--                    a name), then nvim with a Claude pane on its right (cmd+z
--                    hides/shows it); cmd+j toggles the
--                    session's floating scratch shell
--   cmd+s            Close a session, or all of them (close_sessions)
--   cmd+k            Rex session switcher (its "New Session" uses the flow below)
--   cmd+ctrl+n       Same picker as cmd+n. Rex's "New Session" (cmd+k menu)
--                    makes an empty session whose shell runs ~/bin/rex-session-init
--                    from ~/.zshrc, which shows this picker too.
-- ============================================================================

-- New project session (cmd+n): pick a directory in ~/projects or type a name
-- (a plain name means ~/projects/NAME, ~/... and /... are used as they are;
-- a missing directory is created), then open a session named after it:
-- nvim with Claude Code right of it (1/4 width, cmd+z hides/shows it); the
-- session's shell is the cmd+j scratch terminal.
-- `rex do new_session dir=NAME` does the same without the prompt.
-- With here=true it lays out the calling session instead of making a new one
-- and leaves starting nvim to the caller: ~/bin/rex-session-init runs it this
-- way for a brand-new session (first launch, or "New Session" in cmd+k).
local function project_dirs()
  local r = rex.exec({ "/usr/bin/find", HOME .. "/projects", "-mindepth", "1", "-maxdepth", "1",
    "-type", "d", "-not", "-name", ".*" }, { timeout = 5 })
  local dirs = {}
  for path in ((r and r.stdout) or ""):gmatch("[^\n]+") do
    table.insert(dirs, path)
  end
  table.sort(dirs, function(a, b) return a:lower() < b:lower() end)
  return dirs
end

local function list_sessions()
  local r = rex.call("session.list", {})
  return (r and r.sessions) or {}
end

-- The name a session was given by new_session or the zsh naming hook
-- (~/.zshrc), from ~/.cache/rex/session-names/<id>; nil when it has none.
local function session_mark(session_id)
  local id = session_id:gsub("^session:", "")
  local r = rex.exec({ "/bin/cat", HOME .. "/.cache/rex/session-names/" .. id }, { timeout = 2 })
  if not (r and r.ok) then return nil end
  return (r.stdout or ""):match("^[^\n]*")
end

-- The session Rex opens at launch (or "New Session"): one window, one shell,
-- and not named after a project. A project session you trimmed down to one
-- pane (nvim alone, say) is never blank, so switching away never closes it.
local function is_blank_session(session_id)
  local v = session_id and rex.call("session.view", { session_id = session_id })
  local w = v and v.windows
  if not (w ~= nil and #w == 1 and w[1].layers and #w[1].layers == 1
    and w[1].layers[1].layout and w[1].layers[1].layout.block_id ~= nil) then
    return false
  end
  local mark = session_mark(session_id)
  return mark == nil or mark == HOME:match("([^/]+)$")
end

local function resolve_dir(name)
  name = name:match("^%s*(.-)%s*$")
  if name == "" then return nil end
  if name == "~" then return HOME end
  if name:sub(1, 2) == "~/" then return HOME .. name:sub(2) end
  if name:sub(1, 1) == "/" then return name end
  return HOME .. "/projects/" .. name
end

-- cmd+l (a tap of left shift, via Karabiner) and C-b L: the session you
-- were in before this one. Rex's client.navigate.back steps through pane focus,
-- so it can stop in another pane of the same session; this skips to the last
-- block focused in any other session and shows that session.
rex.action({
  name = "last_session",
  title = "Go to Last Session",
  run = function(ctx)
    local r = rex.call("focus_history.reverse", ctx.session_id and { not_session_id = ctx.session_id } or {})
    if r and r.reversed and r.session_id then
      rex.client.queue("session.select", { session_id = r.session_id })
    else
      rex.client.queue("client.navigate.back")
    end
  end,
})

-- cmd+1..9: go to the Nth open session (the numbers shown in the cmd+n list)
rex.action({
  name = "goto_session",
  title = "Go to Session N",
  args = { index = "integer" },
  run = function(_, args)
    local s = list_sessions()[args.index]
    if s then rex.client.queue("session.select", { session_id = s.session_id }) end
  end,
})

rex.action({
  name = "new_session",
  title = "New Project Session",
  description = "Pick or type a project directory and open nvim + Claude in it (cmd+z: hide Claude, cmd+j: scratch shell)",
  keywords = "project session new directory folder nvim",
  args = { dir = "string?", here = "boolean?" },
  run = function(ctx, args)
    local dir = args.dir and resolve_dir(args.dir)
    if not dir then
      local choice, why
      -- Laid out like Rex's cmd+k switcher, as far as rex.ui.pick allows (no
      -- separators or checkmark icon): open sessions first, ✓ on the current
      -- one and ⌘N on the right (cmd+1..9); picking one switches to it. Then
      -- the projects with no open session, to start a new one.
      local items, open = {}, {}
      for i, s in ipairs(list_sessions()) do
        if not (args.here and s.session_id == ctx.session_id) then
          open[s.label] = true
          local current = s.session_id == ctx.session_id
          table.insert(items, {
            id = s.session_id,
            -- U+2003 (em space) stands in for the ✓ so the names line up
            title = (current and "✓ " or "\226\128\131") .. s.label,
            detail = i <= 9 and ("⌘" .. i) or nil,
          })
        end
      end
      -- no close key per row in rex.ui.pick: this row opens the cmd+s picker
      if next(open) ~= nil then
        table.insert(items, { id = "close", title = "Close session…", icon = "star", detail = "⌘S" })
      end
      if not open[".dotfiles"] then
        table.insert(items, { id = HOME .. "/.dotfiles", title = ".dotfiles", subtitle = "new session", icon = "gear" })
      end
      for _, path in ipairs(project_dirs()) do
        local title = path:match("([^/]+)$")
        if not open[title] then
          table.insert(items, { id = path, title = title, subtitle = "new session", icon = "folder" })
        end
      end
      -- at app launch the shell can ask before the window is ready for prompts
      for _ = 1, 20 do
        choice, why = rex.ui.pick({
          title = "Sessions",
          placeholder = "Filter or create...",
          confirm = "Open",
          items = items,
          allow_other = true,
        })
        if choice ~= nil or not (why == "no_client" or why == "unsupported" or why == "busy") then break end
        rex.exec({ "/bin/sleep", "0.5" })
      end
      if choice == nil then
        if why ~= "cancelled" then rex.log("warn", "new_session: " .. tostring(why)) end
        return { cancelled = why }
      end
      if choice == "close" then return close_sessions(ctx) end
      if type(choice) == "string" and choice:match("^session:") then
        if choice == ctx.session_id then return { session_id = choice } end
        rex.client.queue("session.select", { session_id = choice })
        if ctx.session_id and (args.here or is_blank_session(ctx.session_id)) then
          -- the empty session Rex opened is not needed
          rex.call("session.destroy", { session_id = ctx.session_id })
        end
        return { session_id = choice }
      end
      dir = type(choice) == "table" and resolve_dir(choice.text) or choice
      if not dir then return end
    end
    dir = dir:gsub("/+$", "")
    local made = rex.exec({ "/bin/mkdir", "-p", dir })
    if not (made and made.ok) then
      error("new_session: can't create " .. dir, 0)
    end
    local name = dir:match("([^/]+)$") or dir

    -- a session with this name is already open: go there instead of
    -- making a second one (it may be the one this ran from: stay there)
    for _, sess in ipairs(list_sessions()) do
      if sess.label == name and not (args.here and sess.session_id == ctx.session_id) then
        if sess.session_id == ctx.session_id then return { session_id = sess.session_id } end
        rex.client.queue("session.select", { session_id = sess.session_id })
        if ctx.session_id and (args.here or is_blank_session(ctx.session_id)) then
          rex.call("session.destroy", { session_id = ctx.session_id })
        end
        return { session_id = sess.session_id }
      end
    end

    local function shell(opts)
      opts.cwd = dir
      return rex.layout.block({ flavor = SHELL, options = opts })
    end
    local function mark_named(session_id)
      -- tell the zsh session-naming hook (~/.zshrc) this session is named
      rex.exec({ "/bin/sh", "-c", 'mkdir -p "$1" && printf "%s\\n" "$2" > "$1/$3"', "sh",
        HOME .. "/.cache/rex/session-names", name, (session_id:gsub("^session:", "")) })
    end

    -- Detect dev server command for this project (returned for info, scratch action will use it)
    local dev_cmd = detect_dev_command(dir)

    if args.here and ctx.session_id and ctx.block_id then
      local sid = ctx.session_id
      rex.call("session.set_label", { session_id = sid, label = name })
      local view = rex.call("session.view", { session_id = sid })
      local window = view and view.windows and view.windows[1]
      if window then
        rex.call("session.set_window_label", { session_id = sid, window_id = window.window_id, label = name })
      end
      mark_named(sid)
      add_claude(sid, ctx.block_id, dir)
      rex.call("session.focus_block", { session_id = sid, block_id = ctx.block_id })
      return { session_id = sid, dir = dir, dev_cmd = dev_cmd }
    end

    -- Build layout: editor (left) | claude (right)
    local r, err = rex.call("session.create", {
      label = name,
      initial_windows = {
        {
          window_label = name,
          -- nvim is typed into a login shell so it gets your PATH and env;
          -- nvim-pane (~/.zshrc) clears the scrollback first: no Rex scrollbar
          -- (the leading space keeps it out of the shell history)
          -- and Claude Code right of it (labelled, so cmd+z finds it)
          layout = rex.layout.horizontal(CLAUDE_RATIO,
            shell({ initial_input = " nvim-pane\n" }),
            { block = { flavor = SHELL, label = CLAUDE, options = { cwd = dir, initial_input = CLAUDE_INPUT } } }),
        },
      },
    })
    if not r then error("new_session: " .. tostring(err), 0) end
    mark_named(r.session_id)

    local w = r.initial_windows and r.initial_windows[1]
    if w and w.block_ids and w.block_ids[1] then
      rex.call("session.focus_block", { session_id = r.session_id, block_id = w.block_ids[1] })
    end
    rex.client.queue("session.select", { session_id = r.session_id })
    -- cmd+n from the empty session Rex opened at launch: it's not needed
    if ctx.session_id and is_blank_session(ctx.session_id) then
      rex.call("session.destroy", { session_id = ctx.session_id })
    end
    return { session_id = r.session_id, dir = dir, dev_cmd = dev_cmd }
  end,
})

-- tmux.conf: bind -r i run-shell "tmux neww tmux-cht.sh"
-- Rex native UI: pick a topic, type a query in the command palette, then read the
-- answer in a floating pane (q closes it). Topics: ~/.config/rex/cht/{languages,commands}.
local CHT = HOME .. "/.config/rex/cht"

local function cht_topics(file, icon, detail)
  local items = {}
  local r = rex.exec({ "/bin/cat", CHT .. "/" .. file })
  for line in ((r and r.ok and r.stdout) or ""):gmatch("[^\r\n]+") do
    local name = line:match("^%s*(.-)%s*$")
    if name ~= "" then
      items[#items + 1] = { name = name, icon = icon, detail = detail }
    end
  end
  return items
end

rex.action({
  name = "cheat_sheet",
  title = "cht.sh Cheat Sheet",
  run = function(ctx)
    local items, seen = {}, {}
    for _, t in ipairs(cht_topics("languages", "code", "language")) do
      items[#items + 1] = { id = "lang:" .. t.name, title = t.name, icon = t.icon, detail = t.detail }
    end
    for _, t in ipairs(cht_topics("commands", "terminal", "command")) do
      if not seen[t.name] then -- the list has duplicates (cp)
        seen[t.name] = true
        items[#items + 1] = { id = "cmd:" .. t.name, title = t.name, icon = t.icon, detail = t.detail }
      end
    end

    local picked = rex.ui.pick({
      title = "cht.sh",
      placeholder = "Language or command",
      confirm = "Choose",
      items = items,
      allow_other = true, -- any other cht.sh topic
    })
    if picked == nil then
      return
    end
    local kind, topic
    if type(picked) == "table" then
      kind, topic = "cmd", picked.text
    else
      kind, topic = picked:match("^(%a+):(.*)$")
    end
    if not topic or topic == "" then
      return
    end

    local query = rex.ui.input({
      title = "cht.sh " .. topic,
      placeholder = kind == "lang" and "e.g. reverse a list (empty: overview)" or "e.g. delete branch (empty: whole sheet)",
      confirm = "Search",
    })
    if query == nil then
      return
    end
    query = query:match("^%s*(.-)%s*$")

    -- languages: cht.sh/lua/reverse+a+list   commands: cht.sh/git~delete+branch
    local url = "cht.sh/" .. topic
    if query ~= "" then
      url = url .. (kind == "lang" and "/" or "~") .. query:gsub("%s+", "+")
    end
    local layer = popup(ctx, { "/bin/sh", "-c", 'curl -s "$1" | less -R', "sh", url }, {
      label = "cht.sh " .. topic .. (query ~= "" and (" " .. query) or ""),
      bounds = { 0.15, 0.1, 0.7, 0.8 },
    })
    -- The command palette hands focus back to the pane it was opened from as it
    -- closes, after the layer appears; take it back once the palette is gone.
    local block = layer and layer.block_ids and layer.block_ids[1]
    if block then
      rex.exec({ "/bin/sleep", "0.3" })
      rex.call("session.focus_block", { session_id = ctx.session_id, block_id = block })
    end
  end,
})

-- tmux-fzf-url (prefix u): pick a URL from the focused pane and open it.
rex.action({
  name = "fzf_url",
  title = "Open URL from Pane",
  run = function(ctx)
    popup(ctx, { BIN .. "/rex-fzf-url", ctx.session_id or "", ctx.block_id or "" }, {
      label = "Open URL",
      bounds = { 0.2, 0.35, 0.6, 0.3 },
    })
  end,
})

-- Nord theme and the FONT settings above.
rex.action({
  name = "appearance",
  title = "Apply Nord Theme, Font and Tab Bar",
  run = function()
    rex.client.queue("client.theme.import", { path = THEME })
    rex.client.queue("client.setting.interface.appearance.scheme", { value = "dark" })
    rex.client.queue("client.setting.interface.toolbar.layout", { value = TABS.layout })
    rex.client.queue("client.setting.interface.toolbar.auto_hide_toolbar", { value = TABS.toolbar })
    rex.client.queue("client.setting.interface.panes.density", { value = TABS.density })
    rex.client.queue("client.setting.interface.tab_behavior.fill", { value = TABS.fill })
    rex.client.queue("client.setting.terminal.typography.font", { value = FONT.family })
    rex.client.queue("client.setting.terminal.typography.size", { value = FONT.size })
    rex.client.queue("client.setting.terminal.typography.line_height", { value = FONT.line_height })
    rex.client.queue("client.setting.terminal.typography.style", { value = FONT.style })
    local faces = (FONT.bold and FONT.italic) and "both" or FONT.bold and "bold_only" or FONT.italic and "italic_only" or "neither"
    rex.client.queue("client.setting.terminal.advanced_fonts.bold_italic", { value = faces })
    rex.client.queue("client.setting.terminal.advanced_fonts.ligatures", { value = FONT.ligatures })
  end,
})

-- ============================================================================
-- Prefix (ctrl+b) bindings
-- ============================================================================

-- Programs that use ctrl+b themselves still get it with ctrl+b ctrl+b
-- (tmux default: bind C-b send-prefix).
rex.bind(P .. ">ctrl+b", "pane.send_key", { key = "ctrl+b" })

-- tmux.conf: bind r source-file ... ; display-message "Config Reloaded."
rex.bind(P .. ">r", "client.config.reload")

-- tmux.conf: bind-key -r i run-shell "tmux neww tmux-cht.sh"
rex.bind(P .. ">i", "cheat_sheet")

-- tmux.conf: bind-key & kill-window (no confirm)
rex.bind(P .. ">shift+7", "client.tab.close")
-- tmux.conf: bind-key x kill-pane (no confirm)
rex.bind(P .. ">x", "pane.close")

-- tmux.conf: bind L (last session)
rex.bind(P .. ">shift+l", "last_session")

-- tmux.conf: bind-key s run-shell -b tmux-switch-pane.sh
-- Rex's Go to Anything lists every session, tab and pane.
rex.bind(P .. ">s", "pane.go_to")

-- tmux.conf: bind-key K (session picker) -> Rex session switcher
rex.bind(P .. ">shift+k", "session.switch")
rex.bind(P .. ">shift+x", "close_sessions")                       -- old k picker: ctrl-d kill session

-- new-session, laid out as nvim + terminal
rex.bind(P .. ">shift+n", "new_session")

-- tmux-fzf-url default key
rex.bind(P .. ">u", "fzf_url")

-- tmux defaults that were in use
rex.bind(P .. ">c", "client.tab.new")                                -- new-window
rex.bind(P .. ">shift+'", "pane.split", { direction = "down" })      -- "  split-window
rex.bind(P .. ">shift+5", "pane.split", { direction = "right" })     -- %  split-window -h
rex.bind(P .. ">n", "client.tab.next")                               -- next-window
rex.bind(P .. ">p", "client.tab.previous")                           -- previous-window
rex.bind(P .. ">z", "pane.zoom")                                     -- resize-pane -Z
rex.bind(P .. ">o", "pane.focus_next")                               -- select-pane -t :.+
rex.bind(P .. ">w", "pane.go_to")                                    -- choose-tree
rex.bind(P .. ">[", "pane.copy_mode.enter")                          -- copy-mode
rex.bind(P .. ">,", "client.tab.rename")                             -- rename-window
rex.bind(P .. ">shift+1", "pane.move_to_new_tab")                    -- !  break-pane
rex.bind(P .. ">shift+9", "session.previous")                        -- (  switch-client -p
rex.bind(P .. ">shift+0", "session.next")                            -- )  switch-client -n
rex.bind(P .. ">left", "pane.focus", { direction = "left" })
rex.bind(P .. ">right", "pane.focus", { direction = "right" })
rex.bind(P .. ">up", "pane.focus", { direction = "up" })
rex.bind(P .. ">down", "pane.focus", { direction = "down" })
rex.bind(P .. ">ctrl+left", "resize_pane", { direction = "left" })
rex.bind(P .. ">ctrl+right", "resize_pane", { direction = "right" })
rex.bind(P .. ">ctrl+up", "resize_pane", { direction = "up" })
rex.bind(P .. ">ctrl+down", "resize_pane", { direction = "down" })
-- select-window -t :0..9 (tmux windows start at 0, Rex tabs at 1)
for i = 0, 9 do
  rex.bind(P .. ">" .. i, "client.tab.goto", { index = i + 1 })
end

-- ============================================================================
-- No-prefix bindings (tmux `bind -n`)
-- ============================================================================

-- Pane navigation: ctrl+h/j/k/l moves between Rex panes
-- Vim aware (like vim-tmux-navigator): when nvim runs in the pane, the key goes on to nvim
-- as ctrl+<key>; nvim moves between its splits and calls `rex focus <dir>`
-- at the edge (rex-navigator.nvim, nvim/.config/nvim/lua/plugins/rex-navigator.lua).
-- fzf (also fzf-tab completion) gets the keys too, for ctrl+j/k up and down its list.
local IS_NVIM = [[
tty=$(ps -o tty= -p "$1" 2>/dev/null | tr -d ' ')
[ -n "$tty" ] || exit 1
ps -o state= -o comm= -t "$tty" | grep -iqE '^[^TXZ ]+ +(\S+/)?(n?vim|fzf)$'
]]

local function nvim_running(ctx)
  local fg = foreground(ctx)
  if not (fg and fg.pid) then
    return false
  end
  local r = rex.exec({ "/bin/sh", "-c", IS_NVIM, "sh", tostring(fg.pid) }, { timeout = 2 })
  return r ~= nil and r.ok == true
end

for key, dir in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  rex.action({
    name = "navigate_" .. dir,
    title = "Focus Pane " .. dir .. " (vim and fzf aware)",
    run = function(ctx)
      if nvim_running(ctx) then
        rex.client.queue("pane.send_key", { key = "ctrl+" .. key }) -- send_key skips Rex bindings, so no loop
      else
        rex.client.queue("pane.focus", { direction = dir })
      end
    end,
  })
  rex.bind("ctrl+" .. key, "navigate_" .. dir)
end
rex.bind("ctrl+q", "close_pane_unless_vim")

-- ============================================================================
-- cmd keys (the ghostty `keybind = cmd+x=text:\x02...` lines)
-- ============================================================================

-- Rex's defaults also put pane focus on cmd+alt+arrows; drop them so these only switch
-- tabs (Rex windows) and pane focus lives on ctrl+h/j/k/l
for _, dir in ipairs({ "left", "right", "up", "down" }) do
  rex.unbind("cmd+alt+" .. dir)
end
rex.bind("cmd+alt+left", "client.tab.previous")                 -- C-b p
rex.bind("cmd+alt+right", "client.tab.next")                     -- C-b n
-- cmd+k: Rex's session switcher (Rex default, not rebound)
rex.bind("cmd+s", "close_sessions")                               -- close a session, or all of them
rex.bind("cmd+ctrl+n", "new_session")                            -- same picker as cmd+n (the cmd+k "New Session" item shows this key)
rex.bind("cmd+l", "last_session")                                 -- C-b L (last session; left shift tap)
rex.bind("cmd+n", "new_session")                                 -- New Project Session picker
for i = 1, 9 do
  rex.bind("cmd+" .. i, "goto_session", { index = i })             -- Nth session (tabs: C-b 1..9)
end
rex.bind("cmd+shift+n", "pane.split", { direction = "right" })   -- C-b %
-- cmd+s was pane.go_to: still on C-b s and C-b w
rex.bind("cmd+i", "cheat_sheet")                                 -- C-b i
rex.bind("cmd+g", "lazygit")                                     -- floating lazygit
rex.bind("cmd+j", "scratch")                                     -- toggle the session's scratch shell
rex.bind("cmd+z", "claude_pane")                                 -- hide/show the Claude pane (zoom: C-b z)
rex.bind("cmd+o", "pane.focus_next")                             -- C-b o
rex.bind("cmd+r", "client.config.reload")                        -- C-b r / ghostty reload_config
for _, dir in ipairs({ "left", "right", "up", "down" }) do
  rex.bind("cmd+" .. dir, "resize_pane", { direction = dir })     -- C-b C-arrows: resize pane
end
-- Already Rex defaults: cmd+t new tab (C-b c). cmd+1..9 now go to sessions; tabs: C-b 1..9.
-- cmd+w (Rex: close pane) now closes the session; close a pane with C-b x or ctrl+q.
