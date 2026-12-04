-- Migrated from zellij, Herdr and Tern. Ghostty and tmux contribute no bindings.

-- Decision: cmd+k clears the terminal; the session picker moves to ctrl+k.
rex.bind("cmd+k", "com.superlogical.terminal.clear")
rex.bind("ctrl+k", "session.switch")

-- Actions -----------------------------------------------------------------
rex.action{
  name  = "then_normal",
  title = "Run an action and return to normal mode",
  args  = { action = "string", args = "object?" },
  run   = function(ctx, args)
    rex.client.queue(args.action, args.args or {})
    rex.client.queue("client.mode.exit_all")
  end,
}

rex.action{
  name  = "switch_mode",
  title = "Leave every mode and enter another",
  args  = { name = "string" },
  run   = function(ctx, args)
    rex.client.queue("client.mode.exit_all")
    rex.client.queue("client.mode.enter", { name = args.name })
  end,
}

-- zellij modes. zellij starts in "locked" (default_mode), which is Rex with no
-- mode active; zellij's "normal" is the exclusive mode "menu".
local modes = { "menu", "pane", "tab", "resize", "move", "scroll", "session" }
for _, m in ipairs(modes) do
  rex.mode(m, { exclusive = true })
end

local function bind_in(list, key, action, args)
  for _, m in ipairs(list) do
    rex.bind(m .. "/" .. key, action, args)
  end
end

local function except(...)
  local skip, out = {}, {}
  for _, m in ipairs({ ... }) do skip[m] = true end
  for _, m in ipairs(modes) do
    if not skip[m] then out[#out + 1] = m end
  end
  return out
end

-- zellij locked: Ctrl a leaves locked mode (config.kdl:3)
rex.bind("ctrl+a", "client.mode.enter", { name = "menu" })

-- zellij shared_among normal/locked (config.kdl:139-160), after conflict rulings
for _, scope in ipairs({ "", "menu/" }) do
  rex.bind(scope .. "alt+left", "client.tab.previous")
  rex.bind(scope .. "alt+right", "client.tab.next")
  rex.bind(scope .. "alt+up", "session.previous")
  rex.bind(scope .. "alt+down", "session.next")
  rex.bind(scope .. "alt+n", "client.tab.new")
  rex.bind(scope .. "alt+f", "pane.zoom")
  rex.bind(scope .. "alt+pageup", "client.tab.previous")
  rex.bind(scope .. "alt+pagedown", "client.tab.next")
  rex.bind(scope .. "ctrl+shift+l", "com.superlogical.terminal.clear")
end

-- Herdr plain keys
rex.bind("alt+shift+left", "pane.focus", { direction = "left" })
rex.bind("alt+shift+right", "pane.focus", { direction = "right" })

-- zellij shared_except blocks (config.kdl:161-190)
bind_in(modes, "enter", "client.mode.exit_all")
bind_in(modes, "ctrl+a", "client.mode.exit_all")
-- Menu only: pass ctrl+a to the pane, then leave the mode
rex.bind("menu/ctrl+a", "then_normal", { action = "pane.send_key", args = { key = "ctrl+a" } })
bind_in(modes, "esc", "client.mode.exit_all")
bind_in(except("move"), "m", "switch_mode", { name = "move" })
bind_in(except("session"), "o", "switch_mode", { name = "session" })
bind_in(except("tab"), "t", "switch_mode", { name = "tab" })
bind_in(except("tab", "scroll"), "s", "switch_mode", { name = "scroll" })
bind_in({ "menu", "resize", "tab", "scroll" }, "p", "switch_mode", { name = "pane" })
bind_in(except("resize", "pane", "tab"), "r", "switch_mode", { name = "resize" })

-- zellij pane (config.kdl:5-26)
local dirs = { left = "left", down = "down", up = "up", right = "right", h = "left", j = "down", k = "up", l = "right" }
for key, dir in pairs(dirs) do
  rex.bind("pane/" .. key, "pane.focus", { direction = dir })
end
rex.bind("pane/c", "then_normal", { action = "pane.rename" })
rex.bind("pane/d", "then_normal", { action = "pane.split", args = { direction = "down" } })
rex.bind("pane/f", "then_normal", { action = "pane.zoom" })
rex.bind("pane/n", "then_normal", { action = "pane.split.auto" })
rex.bind("pane/p", "switch_mode", { name = "menu" })
rex.bind("pane/r", "then_normal", { action = "pane.split", args = { direction = "right" } })
rex.bind("pane/x", "then_normal", { action = "pane.close" })

-- zellij tab (config.kdl:27-54)
rex.bind("tab/left", "client.tab.previous")
rex.bind("tab/down", "client.tab.next")
rex.bind("tab/up", "client.tab.previous")
rex.bind("tab/right", "client.tab.next")
rex.bind("tab/h", "client.tab.previous")
rex.bind("tab/j", "client.tab.next")
rex.bind("tab/k", "client.tab.previous")
rex.bind("tab/l", "client.tab.next")
for i = 1, 9 do
  rex.bind("tab/" .. i, "then_normal", { action = "client.tab.goto", args = { index = i } })
end
rex.bind("tab/b", "then_normal", { action = "pane.move_to_new_tab" })
rex.bind("tab/n", "then_normal", { action = "client.tab.new" })
rex.bind("tab/r", "then_normal", { action = "client.tab.rename" })
rex.bind("tab/t", "switch_mode", { name = "menu" })
rex.bind("tab/x", "then_normal", { action = "client.tab.close" })

-- zellij resize (config.kdl:55-72): the increase bindings
rex.bind("resize/left", "pane.resize", { direction = "left" })
rex.bind("resize/down", "pane.resize", { direction = "down" })
rex.bind("resize/up", "pane.resize", { direction = "up" })
rex.bind("resize/right", "pane.resize", { direction = "right" })
rex.bind("resize/h", "pane.resize", { direction = "left" })
rex.bind("resize/j", "pane.resize", { direction = "down" })
rex.bind("resize/k", "pane.resize", { direction = "up" })
rex.bind("resize/l", "pane.resize", { direction = "right" })
rex.bind("resize/r", "switch_mode", { name = "menu" })

-- zellij move (config.kdl:73-86)
rex.bind("move/left", "pane.move", { direction = "left" })
rex.bind("move/down", "pane.move", { direction = "down" })
rex.bind("move/up", "pane.move", { direction = "up" })
rex.bind("move/right", "pane.move", { direction = "right" })
rex.bind("move/h", "pane.move", { direction = "left" })
rex.bind("move/j", "pane.move", { direction = "down" })
rex.bind("move/k", "pane.move", { direction = "up" })
rex.bind("move/l", "pane.move", { direction = "right" })
rex.bind("move/m", "switch_mode", { name = "menu" })

-- zellij scroll (config.kdl:87-99)
rex.bind("scroll/alt+left", "then_normal", { action = "pane.focus", args = { direction = "left" } })
rex.bind("scroll/alt+down", "then_normal", { action = "pane.focus", args = { direction = "down" } })
rex.bind("scroll/alt+up", "then_normal", { action = "pane.focus", args = { direction = "up" } })
rex.bind("scroll/alt+right", "then_normal", { action = "pane.focus", args = { direction = "right" } })
rex.bind("scroll/alt+h", "then_normal", { action = "pane.focus", args = { direction = "left" } })
rex.bind("scroll/alt+j", "then_normal", { action = "pane.focus", args = { direction = "down" } })
rex.bind("scroll/alt+k", "then_normal", { action = "pane.focus", args = { direction = "up" } })
rex.bind("scroll/alt+l", "then_normal", { action = "pane.focus", args = { direction = "right" } })
rex.bind("scroll/s", "switch_mode", { name = "menu" })

-- zellij shared_among scroll/search (config.kdl:191-207), scroll only
rex.bind("scroll/pagedown", "client.scroll.page_down")
rex.bind("scroll/pageup", "client.scroll.page_up")
rex.bind("scroll/left", "client.scroll.page_up")
rex.bind("scroll/down", "client.scroll.lines", { count = 1 })
rex.bind("scroll/up", "client.scroll.lines", { count = -1 })
rex.bind("scroll/right", "client.scroll.page_down")
rex.bind("scroll/ctrl+b", "client.scroll.page_up")
rex.bind("scroll/ctrl+c", "then_normal", { action = "client.scroll.bottom" })
rex.bind("scroll/d", "client.scroll.pages", { count = 0.5 })
rex.bind("scroll/ctrl+f", "client.scroll.page_down")
rex.bind("scroll/h", "client.scroll.page_up")
rex.bind("scroll/j", "client.scroll.lines", { count = 1 })
rex.bind("scroll/k", "client.scroll.lines", { count = -1 })
rex.bind("scroll/l", "client.scroll.page_down")
rex.bind("scroll/u", "client.scroll.pages", { count = -0.5 })

-- zellij session (config.kdl:107-138)
rex.bind("session/o", "switch_mode", { name = "menu" })

-- Program Resume: omp reports `<nix store path>/bin/omp --restore <session file>`.
-- The store paths change on every omp update, so home-manager generates them into
-- omp-resume.lua (see nix/modules/home/oh_my_pi.nix); Rex has no glob for the program.
local ok, omp_programs = pcall(dofile, os.getenv("HOME") .. "/.config/rex/omp-resume.lua")
if not ok then omp_programs = { "omp" } end
rex.set("resume.trust.omp", {
  command = { omp_programs, "--restore", rex.match.under("~/.omp/agent/sessions") },
  env = { PI_CODING_AGENT_DIR = "keep" },
})
