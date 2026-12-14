-- Per-chest window: mode selector and status.
-- Built in player.gui.relative. There is no relative anchor specific to infinity containers
-- (AUDIT section 2) and the API does not say whether their window is a container_gui or a
-- logistic_gui, so one frame is anchored on each: only the matching one is shown. If neither
-- shows in game, set USE_SCREEN_FALLBACK to true: one frame is then placed in
-- player.gui.screen and destroyed by on_gui_closed.
local registry = require("scripts.registry")
local logistics_reader = require("scripts.logistics_reader")

local M = {}

local USE_SCREEN_FALLBACK = false
local FRAME = "cli_frame"
-- Relative frames, one per candidate anchor.
local ANCHORS = {
  cli_frame = defines.relative_gui_type.container_gui,
  cli_frame_logistic = defines.relative_gui_type.logistic_gui,
}
local DROPDOWN = "cli_mode"
local STATUS = "cli_status"

local function anchor_names()
  local names = {}
  for name in pairs(prototypes.get_entity_filtered{{filter = "type", type = "infinity-container"}}) do
    names[#names + 1] = name
  end
  return names
end

local function root(player)
  return USE_SCREEN_FALLBACK and player.gui.screen or player.gui.relative
end

local function status_text(rec)
  local lines = {""}
  if rec.mode == "logistics" and not logistics_reader.available then
    lines[#lines + 1] = {"cli.status-logistics-unavailable"}
  elseif rec.managed then
    lines[#lines + 1] = {"cli.status-managed", rec.filter_count or 0}
  else
    lines[#lines + 1] = {"cli.status-idle"}
  end
  if rec.warning == "capacity" then
    lines[#lines + 1] = "\n"
    lines[#lines + 1] = {"cli.warning-capacity"}
  elseif rec.warning == "active-provider" then
    lines[#lines + 1] = "\n"
    lines[#lines + 1] = {"cli.warning-active-provider"}
  end
  return lines
end

local function mode_index(mode)
  for i, m in ipairs(registry.MODES) do
    if m == mode then return i end
  end
  return 1
end

local function frames(player)
  local parent = root(player)
  local list = {}
  if USE_SCREEN_FALLBACK then
    if parent[FRAME] then list[1] = parent[FRAME] end
  else
    for name in pairs(ANCHORS) do
      if parent[name] then list[#list + 1] = parent[name] end
    end
  end
  return list
end

function M.close(player)
  for _, frame in ipairs(frames(player)) do frame.destroy() end
  storage.player_gui[player.index] = nil
end

local function fill(frame, rec)
  frame.add{type = "label", caption = {"cli.gui-mode"}}
  frame.add{
    type = "drop-down", name = DROPDOWN,
    items = {{"cli.mode-auto"}, {"cli.mode-circuit"}, {"cli.mode-logistics"}, {"cli.mode-off"}},
    selected_index = mode_index(rec.mode),
  }
  frame.add{type = "label", name = STATUS, caption = status_text(rec)}
end

function M.open(player, entity)
  local rec = registry.add(entity)
  if not rec then return end
  M.close(player)
  local parent = root(player)
  if USE_SCREEN_FALLBACK then
    local frame = parent.add{type = "frame", name = FRAME, direction = "vertical", caption = {"cli.gui-title"}}
    frame.auto_center = true
    fill(frame, rec)
  else
    local names = anchor_names()
    for name, gui_type in pairs(ANCHORS) do
      local frame = parent.add{
        type = "frame", name = name, direction = "vertical", caption = {"cli.gui-title"},
        anchor = {gui = gui_type, position = defines.relative_gui_position.right, names = names},
      }
      fill(frame, rec)
    end
  end
  storage.player_gui[player.index] = {unit_number = entity.unit_number}
end

local function refresh(player, rec)
  for _, frame in ipairs(frames(player)) do
    frame[STATUS].caption = status_text(rec)
    frame[DROPDOWN].selected_index = mode_index(rec.mode)
  end
end

function M.on_opened(event)
  local entity = event.entity
  if event.gui_type ~= defines.gui_type.entity or not (entity and entity.valid) then return end
  if entity.type ~= "infinity-container" then return end
  M.open(game.get_player(event.player_index), entity)
end

function M.on_closed(event)
  local player = game.get_player(event.player_index)
  if not player then return end
  if storage.player_gui[event.player_index] then
    M.close(player)
  end
end

function M.on_selection_changed(event)
  local element = event.element
  if not (element and element.valid and element.name == DROPDOWN) then return end
  local player = game.get_player(event.player_index)
  local state = storage.player_gui[event.player_index]
  if not state then return end
  local rec = registry.get(state.unit_number)
  if not (rec and rec.entity.valid) then
    M.close(player)
    return
  end
  rec.mode = registry.MODES[element.selected_index] or "auto"
  registry.update_now(rec)
  refresh(player, rec)
end

return M
