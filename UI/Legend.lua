-- PetMentor - Legend of the active tab, shown by the one legend button of the main frame.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L
local UI = PM.UI

local STATUS_LINES = {
  { "new", "legend_new" }, { "maybe_new", "legend_star" }, { "known", "legend_known" }, { "unknown_state", "legend_unknown" },
}
local HAPPY_COLORS = { [3] = UI.COLOR.new, [2] = UI.COLOR.unknown_state, [1] = { 1, 0.25, 0.2 } }

function UI.FillLegend(tip, tab)
  tab = tab or UI.state.tab
  local tabName = L["tab_" .. tab] or tab
  tip:AddLine(string.format(L.legend_tab, tabName), 1, 0.82, 0)
  if tab == "zone" or tab == "ability" or tab == "pet" or tab == "known" then
    for _, line in ipairs(STATUS_LINES) do
      local c = UI.StatusColor(line[1])
      tip:AddLine(L[line[2]], c[1], c[2], c[3], true)
    end
  end
  if tab == "zone" or tab == "ability" then
    tip:AddLine(L.legend_rare, 0.85, 0.85, 0.95, true)
    tip:AddLine(L.legend_map, 0.8, 0.8, 0.8, true)
    tip:AddLine(L.legend_links, 0.6, 0.8, 1, true)
  end
  if tab == "known" then tip:AddLine(L.legend_coverage, 0.8, 0.8, 0.8, true) end
  if tab == "pet" then
    tip:AddLine(" ")
    UI.FillHappiness(tip)
    tip:AddLine(L.food_low_tip, 0.7, 0.7, 0.7, true)
  end
  tip:AddLine(" ")
  local meta = PM.Data.Meta or {}
  local names = {}
  for _, s in ipairs(PM.Knowledge.Sources()) do names[#names + 1] = PM.Knowledge.SourceLabel(s.source) end
  local stateText = #names > 0 and table.concat(names, ", ") or L.state_none
  tip:AddLine(string.format(L.status_line, meta.build or "?", stateText), 0.7, 0.7, 0.7, true)
  local srcs = PM.Data.Sources or {}
  if srcs[1] then tip:AddLine(string.format(L.beast_source, srcs[1].name, meta.build or "?"), 0.55, 0.55, 0.55, true) end
  if srcs[6] then tip:AddLine(string.format(L.teach_source, srcs[6].name, meta.build or "?"), 0.55, 0.55, 0.55, true) end
  if not PM.IsHunter() then tip:AddLine(L.not_hunter, 1, 0.5, 0.5, true) end
end

-- Happiness levels and their effects; also used by the tooltip of the mood line.
function UI.FillHappiness(tip)
  tip:AddLine(L.happy_title, 1, 0.82, 0, true)
  for level = 3, 1, -1 do
    local c = HAPPY_COLORS[level]
    tip:AddLine(L["happy_desc_" .. level], c[1], c[2], c[3], true)
  end
  tip:AddLine(L.happy_decay, 0.8, 0.8, 0.8, true)
end
