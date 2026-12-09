local terminal = "com.superlogical.terminal"
local shell = "com.superlogical.terminal.shell"
local float_bounds = { 0.15, 0.15, 0.7, 0.7 }
local vim_keys = { left = "h", down = "j", up = "k", right = "l" }
local palette_settle = "0.2"

local function must(label, value, err)
  if err ~= nil then error(label .. ": " .. tostring(err), 0) end
  return value
end

local function find_block(match)
  local view = must("view", rex.session.view({}))
  for _, window in ipairs(view.windows) do
    for _, layer in ipairs(window.layers) do
      for i, block in ipairs(layer.blocks) do
        if match(block, layer, window, view) then return block, layer, window, i end
      end
    end
  end
end

local function find_by_id(block_id)
  return find_block(function(block) return block.block_id == block_id end)
end

local function cwd_of(block_id)
  local proc = rex.block.call(terminal, "process", { block_id = block_id })
  return proc and proc.foreground and proc.foreground.cwd
end

local function after_palette(action, args, settle)
  if settle then rex.exec({ "sleep", palette_settle }) end
  rex.client.queue(action, args)
end

-- Floats
local float_labels = {}

local function toggle_float(ctx, label, command)
  local block, layer, window = find_block(
    function(b, l, w, view) return w.window_id == view.active_window_id and l.kind == "floating" and b.label == label end
  )
  if layer then
    local focused = layer.state ~= "minimized" and window.focused_block_id == block.block_id
    local state = focused and "minimized" or "normal"
    must(
      "set_layer_state",
      rex.session.set_layer_state({ layer_id = layer.layer_id, state = state, focus = not focused })
    )
    return
  end

  return must(
    "new_layer",
    rex.session.new_layer({
      bounds = float_bounds,
      focus = true,
      layout = rex.layout.block({
        flavor = shell,
        label = label,
        options = { command = command, cwd = cwd_of(ctx.block_id) },
      }),
    })
  )
end

local function float_action(name, title, command, label)
  label = label or command[1]
  float_labels[label] = true
  rex.action({ name = name, title = title, run = function(ctx) return toggle_float(ctx, label, command) end })
end

float_action("jjui_float", "Toggle Jujutsu UI Pane", { "jjui" })
float_action("lazygit_float", "Toggle Lazygit Pane", { "lazygit" })
float_action("scratch_float", "Toggle Scratch Pane", nil, "scratch")

rex.bind("cmd+ctrl+j", "jjui_float")
rex.bind("cmd+ctrl+g", "lazygit_float")

-- Swap
local function swap_pane(ctx, step)
  local _, layer, _, i = find_by_id(ctx.block_id)
  if not layer or layer.kind ~= "tiled" or #layer.blocks < 2 then return end
  local other = layer.blocks[(i - 1 + step) % #layer.blocks + 1]
  must("swap_blocks", rex.session.swap_blocks({ block_id = ctx.block_id, other_block_id = other.block_id }))
end

rex.action({ name = "pane_swap_next", title = "Swap Pane with Next", run = function(ctx) swap_pane(ctx, 1) end })
rex.action({
  name = "pane_swap_previous",
  title = "Swap Pane with Previous",
  run = function(ctx) swap_pane(ctx, -1) end,
})

rex.action({
  name = "pane_last",
  title = "Last Pane",
  run = function(ctx) must("focus_history.reverse", rex.call("focus_history.reverse", { session_id = ctx.session_id })) end,
})

-- Minimize and restore
local function minimize_pane(ctx)
  local _, layer = find_by_id(ctx.block_id)
  if not layer then return end
  if layer.kind == "tiled" then
    if #layer.blocks < 2 then
      must(
        "new_split",
        rex.session.new_split({
          anchor_id = ctx.block_id,
          direction = "horizontal",
          side = "after",
          layout = rex.layout.block({ flavor = shell, options = { cwd = cwd_of(ctx.block_id) } }),
        })
      )
    end
    must("float_block", rex.session.float_block({ block_id = ctx.block_id, bounds = float_bounds }))
    _, layer = find_by_id(ctx.block_id)
  end
  must("set_layer_state", rex.session.set_layer_state({ layer_id = layer.layer_id, state = "minimized" }))
end

rex.action({ name = "pane_minimize", title = "Minimize Pane", run = minimize_pane })

local urgency = { blocked = 1, error = 2, done = 3, idle = 4, working = 5 }
local least_urgent = 6

local function rank(record) return record and urgency[record.state] or least_urgent end

local function describe_pane(block)
  local id = block.block_id
  local status = rex.block.call(terminal, "program_status", { block_id = id })
  local record
  for _, r in ipairs(status and status.records or {}) do
    if rank(r) < rank(record) then record = r end
  end

  local title = rex.block.call(terminal, "title", { block_id = id })
  local proc = rex.block.call(terminal, "process", { block_id = id })
  local foreground = proc and proc.foreground or {}
  local program = foreground.argv0 and foreground.argv0:gsub("^%-", ""):match("[^/]+$")
  local item = {
    id = id,
    title = (title and title.title ~= "" and title.title) or program or block.label,
    subtitle = (record and record.msg) or foreground.cwd,
    detail = record and record.state,
    icon = "terminal",
  }
  return item, rank(record)
end

local function dock_beside(block_id, anchor_id)
  local size = rex.block.call(terminal, "size", { block_id = anchor_id })
  local wide = not size or size.columns * size.cell_width_px >= size.rows * size.cell_height_px
  must(
    "move_block",
    rex.session.move_block({
      block_id = block_id,
      anchor_block_id = anchor_id,
      direction = wide and "horizontal" or "vertical",
      side = "after",
    })
  )
  rex.session.focus_block({ block_id = block_id })
  return wide and "right" or "down"
end

local function restore_minimized(ctx, args)
  local _, current, window = find_by_id(ctx.block_id)
  if not window then return end

  local buckets, known, anchor = {}, {}, nil
  for _, layer in ipairs(window.layers) do
    if layer.kind == "tiled" then
      anchor = (current == layer and ctx.block_id) or (layer.blocks[1] and layer.blocks[1].block_id)
    elseif layer.state == "minimized" then
      for _, block in ipairs(layer.blocks) do
        if not float_labels[block.label] then
          local item, r = describe_pane(block)
          buckets[r] = buckets[r] or {}
          table.insert(buckets[r], item)
          known[item.id] = true
        end
      end
    end
  end

  local items = {}
  for r = 1, least_urgent do
    for _, item in ipairs(buckets[r] or {}) do
      table.insert(items, item)
    end
  end
  if #items == 0 then error("no minimized panes in this tab", 0) end
  if not anchor then error("no pane in this tab's layout to dock beside", 0) end

  local chosen = args.block_id
    or rex.ui.pick({ title = "Minimized panes", placeholder = "Filter panes", items = items })
  if chosen == nil then return end
  if not known[chosen] then error("not a minimized pane in this tab: " .. tostring(chosen), 0) end
  local toward = dock_beside(chosen, anchor)
  if not args.block_id and anchor == ctx.block_id then after_palette("pane.focus", { direction = toward }, true) end
end

rex.action({
  name = "pane_restore_minimized",
  title = "Restore Minimized Pane…",
  args = { block_id = "string?" },
  run = restore_minimized,
})

local function rotate_minimized(ctx, step)
  local _, current, window = find_by_id(ctx.block_id)
  if not current or current.kind ~= "tiled" then error("focus a pane in the layout to rotate", 0) end

  local queue = {}
  for _, layer in ipairs(window.layers) do
    local block = layer.blocks[1]
    if layer.state == "minimized" and block and not float_labels[block.label] then table.insert(queue, layer) end
  end
  if #queue == 0 then error("no minimized panes in this tab", 0) end

  local layer = step > 0 and queue[1] or queue[#queue]
  local incoming = layer.blocks[1].block_id
  must("swap_blocks", rex.session.swap_blocks({ block_id = ctx.block_id, other_block_id = incoming }))
  must("set_layer_state", rex.session.set_layer_state({ layer_id = layer.layer_id, state = "minimized" }))
  local reorder = step > 0 and rex.session.raise_layer or rex.session.lower_layer
  must("reorder layer", reorder({ layer_id = layer.layer_id }))
  rex.session.focus_block({ block_id = incoming })
end

rex.action({
  name = "pane_rotate_next",
  title = "Rotate In Next Minimized Pane",
  run = function(ctx) rotate_minimized(ctx, 1) end,
})
rex.action({
  name = "pane_rotate_previous",
  title = "Rotate In Previous Minimized Pane",
  run = function(ctx) rotate_minimized(ctx, -1) end,
})

-- Projects
local function load_projects()
  local ok, list = pcall(require, "projects")
  if not ok or type(list) ~= "table" then
    local problem = ok and "did not return a table" or tostring(list)
    rex.log("warn", "projects.lua: " .. problem)
    return {}, {}, problem
  end

  local projects, by_name = {}, {}
  for i, entry in ipairs(list) do
    if type(entry) ~= "table" or type(entry.name) ~= "string" or type(entry.path) ~= "string" then
      rex.log("warn", "projects.lua: entry " .. i .. " needs a string name and path")
    elseif by_name[entry.name] then
      rex.log("warn", "projects.lua: duplicate project " .. entry.name .. " skipped")
    else
      local project = { name = entry.name, path = entry.path }
      table.insert(projects, project)
      by_name[entry.name] = project
    end
  end
  return projects, by_name
end

local projects, project_by_name, projects_problem = load_projects()

local function locate(block_id, project)
  local listing = rex.block.call(terminal, "list_dir", { block_id = block_id, path = project.path })
  return listing and listing.status == "ok" and listing.path or nil
end

local function open_project(ctx, args)
  if projects_problem then error("projects.lua: " .. projects_problem, 0) end
  local view = must("view", rex.session.view({}))
  local tabs = {}
  for _, window in ipairs(view.windows) do
    tabs[window.label] = window.window_id
  end

  local name = args.name
  local picked = name == nil
  if picked then
    local rows = {}
    for _, project in ipairs(projects) do
      if locate(ctx.block_id, project) then
        table.insert(rows, {
          id = project.name,
          title = project.name,
          subtitle = project.path,
          icon = "folder",
          detail = tabs[project.name] and "open" or nil,
        })
      end
    end
    name = rex.ui.pick({ title = "Open project", placeholder = "Filter projects", items = rows })
    if name == nil then return end
  end

  local project = project_by_name[name]
  if not project then error("unknown project: " .. tostring(name), 0) end

  local window_id = tabs[name]
  local created = window_id == nil
  if not created then
    must("focus_window", rex.session.focus_window({ window_id = window_id }))
  else
    local dir = locate(ctx.block_id, project)
    if not dir then error("project " .. name .. " is not on this host", 0) end
    window_id = must(
      "new_window",
      rex.session.new_window({
        window_label = name,
        layout = rex.layout.block({ flavor = shell, options = { cwd = dir } }),
      })
    ).window_id
  end

  if picked then
    for index, window in ipairs(must("view", rex.session.view({})).windows) do
      if window.window_id == window_id then after_palette("client.tab.goto", { index = index }, created) end
    end
  end
end

rex.action({ name = "project_open", title = "Open Project…", args = { name = "string?" }, run = open_project })
rex.bind("cmd+o", "project_open")

-- tmux-style prefix
local prefix = "ctrl+space"
local function bind_prefix(key, action, args) rex.bind(prefix .. ">" .. key, action, args) end
local function bind_mode(mode, key, action, args) rex.bind(mode .. "/" .. key, action, args) end

bind_prefix("space", "pane.send_key", { key = prefix })

for direction, letter in pairs(vim_keys) do
  bind_prefix("ctrl+" .. letter, "pane.focus", { direction = direction })
end

bind_prefix(prefix, "pane.zoom")
bind_prefix("ctrl+s", "pane.split", { direction = "down" })
bind_prefix("ctrl+v", "pane.split", { direction = "right" })
bind_prefix("ctrl+x", "pane.close")
bind_prefix("ctrl+n", "client.tab.new")
bind_prefix("ctrl+t", "client.tab.new")
bind_prefix("shift+]", "client.tab.next")
bind_prefix("shift+[", "client.tab.previous")
bind_prefix(".", "client.tab.next")
bind_prefix(",", "client.tab.previous")
bind_prefix("shift+0", "session.next")
bind_prefix("shift+9", "session.previous")
bind_prefix("tab", "pane_last")
bind_prefix("shift+.", "pane_swap_next")
bind_prefix("shift+,", "pane_swap_previous")
bind_prefix("ctrl+p", "pane.paste")
bind_prefix("ctrl+m", "pane_minimize")
bind_prefix("shift+1", "pane.move_to_new_tab")
bind_prefix("shift+2", "pane.move_to_tab")
bind_prefix("ctrl+f", "scratch_float")
bind_prefix("ctrl+a", "client.sidebar.activity.toggle")
bind_prefix("shift+e>s", "session.rename")
bind_prefix("shift+e>t", "client.tab.rename")
bind_prefix("shift+e>p", "pane.rename")
bind_prefix("ctrl+w", "pane_restore_minimized")
bind_prefix("ctrl+d", "pane_rotate_next")
bind_prefix("shift+d", "pane_rotate_previous")
bind_prefix("shift+r", "client.config.reload")
bind_prefix("ctrl+e", "pane.balance")
bind_prefix("ctrl+g", "lazygit_float")
bind_prefix("ctrl+u", "jjui_float")
bind_prefix("ctrl+o", "project_open")
bind_prefix("[", "pane.copy_mode.enter")

for n = 1, 10 do
  bind_prefix(tostring(n % 10), "client.tab.goto", { index = n })
end

-- Resize Mode
rex.mode("resize", { exclusive = true })
bind_prefix("ctrl+r", "client.mode.enter", { name = "resize" })
for direction, letter in pairs(vim_keys) do
  for _, key in ipairs({ direction, letter }) do
    bind_mode("resize", key, "pane.resize", { direction = direction, amount = 5 })
  end
end
bind_mode("resize", "q", "client.mode.exit")

-- `-S` runs the session file as a script, so trust only mini.sessions' directory.
rex.set("resume.trust.nvim", {
  command = { "nvim", "-S", rex.match.under("~/.local/share/nvim/session") },
})
