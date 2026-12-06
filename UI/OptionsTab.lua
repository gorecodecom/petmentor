-- PetMentor - Options tab: settings, minimap button, maintenance buttons, version info.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L
local UI = PM.UI

local otab = { checks = {} }

local OPTION_LABELS = {
  autoMode = "opt_auto", alertChat = "opt_alert_chat", alertFrame = "opt_alert_frame", alertPetOnly = "opt_alert_pet", showAll = "opt_show_all",
  worldMapPins = "opt_worldmap", minimapPins = "opt_minimap", tomtom = "opt_tomtom", petTabOnTrainer = "opt_pet_tab", tooltipHint = "opt_tooltip_hint",
  hungerAlert = "opt_hunger", hungerContent = "opt_hunger_content", rareAlert = "opt_rare", teacherHint = "opt_teacher",
}
-- Settings fill two columns: the first ROWS rows on the left, the rest (and the minimap button) on the right.
local ROWS, ROW_H, COLUMN_X = 8, 28, 380

local function slot(index)
  if index <= ROWS then return 10, -10 - (index - 1) * ROW_H end
  return COLUMN_X, -10 - (index - ROWS - 1) * ROW_H
end

local function refresh()
  for key, cb in pairs(otab.checks) do cb:SetChecked(PM.Setting(key)) end
  otab.minimapButton:SetChecked(PM.MinimapButton and PM.MinimapButton.IsEnabled() or false)
  local meta = PM.Data.Meta or {}
  otab.info:SetText(string.format(L.options_info, PM.version, meta.build or "?", meta.generated or "?",
    PM.Collector.Count(), PM.svStatus.db, PM.svStatus.char))
end

local function build(panel)
  for index, key in ipairs(PM.SETTING_ORDER) do
    local cb = UI.Check(panel, L[OPTION_LABELS[key]], function(checked)
      PM.SetSetting(key, checked)
      if key == "showAll" then UI.Refresh() end
    end)
    cb:SetPoint("TOPLEFT", slot(index))
    otab.checks[key] = cb
  end
  otab.minimapButton = UI.Check(panel, L.opt_minimap_button, function(checked)
    if PM.MinimapButton then PM.MinimapButton.SetEnabled(checked) end
  end)
  otab.minimapButton:SetPoint("TOPLEFT", slot(#PM.SETTING_ORDER + 1))
  local y = -10 - ROWS * ROW_H - 16

  local clearCollected = UI.Button(panel, L.clear_collected, 220, 24, function()
    PM.Collector.Clear()
    PM.Print(L.collected_cleared)
    UI.Refresh()
  end)
  clearCollected:SetPoint("TOPLEFT", 10, y)
  local resetKnown = UI.Button(panel, L.reset_learned, 220, 24, function()
    PM.Knowledge.Reset()
    PM.Print(L.learned_reset)
    UI.Refresh()
  end)
  resetKnown:SetPoint("LEFT", clearCollected, "RIGHT", 8, 0)
  local clearMap = UI.Button(panel, L.clear_map, 160, 24, function()
    UI.state.mapZone = false
    PM.Map.Clear()
    UI.Refresh()
  end)
  clearMap:SetPoint("LEFT", resetKnown, "RIGHT", 8, 0)
  local debug = UI.Button(panel, L.debug_button, 220, 24, function() PM.Debug.Run("all") end)
  debug:SetPoint("TOPLEFT", 10, y - 32)

  otab.info = UI.Text(panel, "GameFontHighlightSmall", 560)
  otab.info:SetPoint("TOPLEFT", 10, y - 76)
  otab.info:SetHeight(100)
end

UI.RegisterTab("options", { label = "tab_options", build = build, refresh = refresh })
