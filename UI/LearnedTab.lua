-- PetMentor - Learned-state tab: ability tiles with rank progress, coverage marker and manual marks, sources at the bottom.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L
local UI = PM.UI
local S = PM.Search

local COLUMNS = 4
local TILE_W, TILE_H, GAP = 214, 58, 4
local SOURCES_H = 96

local ltab = {}

local COVER_COLOR = { complete = UI.COLOR.new, partial = UI.COLOR.unknown_state, none = { 0.4, 0.4, 0.4 } }

local function buildTile(parent, index)
  local t = CreateFrame("Frame", nil, parent)
  t:SetSize(TILE_W, TILE_H)
  t:SetPoint("LEFT", (index - 1) * (TILE_W + GAP) + 2, 0)
  t.bg = UI.Solid(t, "BACKGROUND", 0.07, 0.07, 0.09, 0.9)
  t.bg:SetAllPoints()
  t.border = UI.Border(t, 1, "BORDER")
  t.border:SetColor(0.3, 0.3, 0.3, 1)
  t.icon = UI.IconFrame(t, 34)
  t.icon:SetPoint("LEFT", 6, 0)
  t.name = UI.Text(t, "GameFontNormal", TILE_W - 74)
  t.name:SetPoint("TOPLEFT", 46, -6)
  t.name:SetWordWrap(false)
  t.progress = UI.Text(t, "GameFontHighlightSmall", 100)
  t.progress:SetPoint("TOPLEFT", 46, -22)
  t.bar = UI.ProgressBar(t, TILE_W - 56, 6)
  t.bar:SetPoint("BOTTOMLEFT", 46, 7)
  t.cover = CreateFrame("Frame", nil, t)
  t.cover:SetSize(10, 10)
  t.cover:SetPoint("TOPRIGHT", -6, -6)
  t.cover.dot = UI.Solid(t.cover, "ARTWORK", 1, 1, 1, 1)
  t.cover.dot:SetAllPoints()
  UI.Tooltip(t.cover, function(tip)
    if not t.key then return end
    local level = PM.Knowledge.AbilityCoverage(t.key)
    local c = COVER_COLOR[level]
    tip:AddLine(string.format(L.cover_tip, L["cover_" .. level]), c[1], c[2], c[3])
  end)
  t.minus = UI.TextButton(t, 16, L.mark_minus)
  t.minus:SetPoint("BOTTOMRIGHT", -6, 14)
  t.plus = UI.TextButton(t, 16, L.mark_plus)
  t.plus:SetPoint("RIGHT", t.minus, "LEFT", -3, 0)
  t.reset = UI.TextButton(t, 16, "R")
  t.reset:SetPoint("RIGHT", t.plus, "LEFT", -3, 0)
  t.plus:SetScript("OnClick", function()
    if t.key then PM.SafeCall(PM.Knowledge.SetManual, t.key, PM.Knowledge.MaxRank(t.key) + 1, true) end
  end)
  t.minus:SetScript("OnClick", function()
    if t.key then PM.SafeCall(PM.Knowledge.SetManual, t.key, PM.Knowledge.MaxRank(t.key), false) end
  end)
  t.reset:SetScript("OnClick", function()
    if t.key then PM.SafeCall(PM.Knowledge.ClearManual, t.key) end
  end)
  UI.Tooltip(t.reset, function(tip) tip:AddLine(L.reset .. " (" .. L.manual .. ")", 1, 1, 1) end)
  return t
end

local function fillTile(t, key)
  if not key then
    t:Hide()
    return
  end
  t.key = key
  local o = S.AbilityOverview(key)
  t:Show()
  t.icon:SetIcon(o.icon)
  t.icon:SetTint(o.kind == "trainer" and UI.COLOR.trainer or nil, o.known == 0)
  t.name:SetText(o.name .. (PM.Knowledge.IsManual(key) and (" |cff80c0ff[" .. L.manual .. "]|r") or ""))
  t.progress:SetText(string.format(L.rank_progress, o.known, o.total))
  t.bar:SetFraction(o.total > 0 and o.known / o.total or 0)
  local c = o.known >= o.total and UI.COLOR.new or UI.COLOR.maybe_new
  t.bar:SetColor(c[1], c[2], c[3])
  local cc = COVER_COLOR[o.coverage] or COVER_COLOR.none
  t.cover.dot:SetColorTexture(cc[1], cc[2], cc[3], 1)
  t.plus:SetShown(o.known < o.total)
  t.minus:SetShown(o.known > 0)
  t.reset:SetShown(PM.Knowledge.IsManual(key))
end

local function sourceText()
  local lines = {}
  for _, s in ipairs(PM.Knowledge.Sources()) do
    local when = s.at and PM.FormatTime(s.at) or "-"
    lines[#lines + 1] = string.format("%s: %s %s, %d %s%s", PM.Knowledge.SourceLabel(s.source), L.last_read, when,
      s.count, L.entries, s.scope == "pet" and (" (" .. L.pet_only .. ")") or "")
  end
  if #lines == 0 then lines[1] = L.state_none end
  local cov = PM.Knowledge.Coverage()
  local line = string.format(L.coverage_line, L["cover_" .. cov.wild], L["cover_" .. cov.trainer])
  local uncovered = (cov.uncovered.wild or 0) + (cov.uncovered.trainer or 0)
  if uncovered > 0 and (cov.wild == "complete" or cov.trainer == "complete") then
    line = line .. " (" .. string.format(L.cover_uncovered, uncovered) .. ")"
  end
  lines[#lines + 1] = line
  return table.concat(lines, "\n")
end

local function refresh()
  ltab.hint:SetText(PM.Knowledge.HasState() and "" or (UI.Hex(UI.COLOR.unknown_state) .. L.state_unknown_hint .. "|r"))
  ltab.sources:SetText(sourceText())
  local keys = S.AbilityList()
  local rows = {}
  for i = 1, #keys, COLUMNS do
    local row = {}
    for c = 0, COLUMNS - 1 do row[c + 1] = keys[i + c] end
    rows[#rows + 1] = { keys = row }
  end
  ltab.list:SetData(rows, true)
end

local function build(panel)
  local width, height = panel:GetWidth(), panel:GetHeight()
  if not width or width < 100 then width, height = 900, 484 end

  ltab.hint = UI.Text(panel, "GameFontNormalSmall", width - 190)
  ltab.hint:SetPoint("TOPLEFT", 8, -8)
  ltab.hint:SetHeight(30)
  local rescan = UI.Button(panel, L.rescan, 140, 24, function()
    local report = PM.Knowledge.ScanAll()
    local ok = 0
    for _, r in ipairs(report) do
      if r.ok then ok = ok + 1 end
    end
    PM.Print(string.format(L.rescan_done, ok, #report))
    UI.Refresh()
  end)
  rescan:SetPoint("TOPRIGHT", -44, -4)

  ltab.list = UI.CreateList(panel, {
    extent = TILE_H + GAP,
    build = function(row)
      row.tiles = {}
      for i = 1, COLUMNS do row.tiles[i] = buildTile(row, i) end
    end,
    init = function(row, data)
      for i, tile in ipairs(row.tiles) do fillTile(tile, data.keys[i]) end
    end,
  })
  ltab.list.frame:SetPoint("TOPLEFT", 4, -40)
  ltab.list.frame:SetSize(width - 8, height - 40 - SOURCES_H - 8)

  ltab.sources = UI.Text(panel, "GameFontHighlightSmall", width - 20)
  ltab.sources:SetPoint("BOTTOMLEFT", 8, 6)
  ltab.sources:SetHeight(SOURCES_H)
  ltab.sources:SetJustifyV("BOTTOM")
  pcall(ltab.sources.SetSpacing, ltab.sources, 3)
end

UI.RegisterTab("known", { label = "tab_known", build = build, refresh = refresh })
