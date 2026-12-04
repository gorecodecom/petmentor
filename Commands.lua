-- PetMentor - Slash command /petmentor.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L

local handlers = {}

local function splitRank(text)
  local name, rank = text:match("^(.-)%s+(%d+)$")
  if name then return name, tonumber(rank) end
  return text, nil
end

local function findAbility(text)
  local found = PM.Search.FindAbility(text)
  if #found == 0 then
    PM.Print(string.format(L.ability_not_found, text))
    return nil
  end
  if #found > 1 then
    local names = {}
    for i, key in ipairs(found) do
      if i > 8 then break end
      names[#names + 1] = PM.AbilityName(key)
    end
    PM.Print(string.format(L.ability_ambiguous, table.concat(names, ", ")))
  end
  return found[1]
end

local function help()
  PM.Print(L.help_title)
  for _, line in ipairs({ "help_toggle", "help_zone", "help_ability", "help_here", "help_auto", "help_config",
    "help_debug", "help_known", "help_mark", "help_unmark", "help_map", "help_minimap", "help_pet", "help_alert", "help_test", "help_help" }) do
    print("  " .. L[line])
  end
end

function handlers.zone(rest)
  PM.UI.Open("zone")
  if rest ~= "" then PM.UI.SearchZoneText(rest) end
end

function handlers.ability(rest)
  if rest == "" then
    PM.UI.Open("ability")
    return
  end
  local name, rank = splitRank(rest)
  local key = findAbility(name)
  if not key then return end
  if rank and (rank < 1 or rank > PM.Search.MaxRank(key)) then rank = nil end
  PM.UI.ShowAbility(key, rank)
end

function handlers.here()
  local key, text = PM.Search.CurrentZone()
  if not key then
    PM.Print(string.format(L.zone_current_unknown, text or "?"))
    return
  end
  PM.UI.Open("zone", key)
end

function handlers.auto(rest)
  local arg = rest:lower()
  if arg == "on" then
    PM.SetSetting("autoMode", true)
  elseif arg == "off" then
    PM.SetSetting("autoMode", false)
  else
    PM.Print(L.help_auto)
    return
  end
  PM.Print(string.format(L.auto_state, PM.Setting("autoMode") and L.on or L.off))
end

function handlers.config()
  PM.UI.Open("options")
end

function handlers.debug(rest)
  PM.Debug.Run(rest ~= "" and rest:lower() or "all")
end

function handlers.known()
  local sources = PM.Knowledge.Sources()
  if #sources == 0 then PM.Print(L.state_unknown_hint) end
  for _, s in ipairs(sources) do
    PM.Print(string.format("%s: %s %s, %d %s", PM.Knowledge.SourceLabel(s.source), L.last_read, PM.FormatTime(s.at),
      s.count, L.entries))
  end
  for _, key in ipairs(PM.Search.AbilityList()) do
    local max = PM.Knowledge.MaxRank(key)
    if max > 0 then PM.Print(string.format("  %s: %d / %d", PM.AbilityName(key), max, PM.Search.MaxRank(key))) end
  end
end

local function mark(rest, value)
  local name, rank = splitRank(rest)
  if not rank then
    help()
    return
  end
  local key = findAbility(name)
  if not key then return end
  if PM.Knowledge.SetManual(key, rank, value) then
    PM.Print(string.format(value and L.marked_known or L.marked_unknown, PM.AbilityName(key), rank))
  else
    PM.Print(string.format(L.rank_invalid, PM.AbilityName(key), PM.Search.MaxRank(key)))
  end
end

function handlers.mark(rest) mark(rest, true) end
function handlers.unmark(rest) mark(rest, false) end

function handlers.map(rest)
  if rest:lower() == "clear" then
    PM.Map.Clear()
    PM.Print(L.map_cleared)
  else
    help()
  end
end

function handlers.minimap(rest)
  local arg = rest:lower()
  if arg == "on" then
    PM.MinimapButton.SetEnabled(true)
  elseif arg == "off" then
    PM.MinimapButton.SetEnabled(false)
  else
    PM.Print(L.help_minimap)
    return
  end
  PM.Print(string.format(L.minimap_state, PM.MinimapButton.IsEnabled() and L.on or L.off))
end

function handlers.alert(rest)
  if rest:lower() == "reset" then
    PM.ZoneAlert.ResetSeen()
    PM.Print(L.alert_reset_done)
  else
    PM.Print(L.help_alert)
  end
end

function handlers.test(rest)
  local ok, reason = PM.PetAlerts.Preview(rest:lower())
  if not ok then PM.Print(reason) end
end

function handlers.pet()
  PM.UI.Open("pet")
end

function handlers.help() help() end

local function dispatch(msg)
  msg = msg or ""
  local cmd, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
  cmd = (cmd or ""):lower()
  if cmd == "" then
    PM.UI.Toggle()
    return
  end
  local handler = handlers[cmd]
  if handler then
    handler(rest or "")
  else
    help()
  end
end

SLASH_PETMENTOR1 = "/petmentor"
SlashCmdList["PETMENTOR"] = function(msg) PM.SafeCall(dispatch, msg) end
