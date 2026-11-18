-- PetMentor - Ability tab: ability list with filter, rank strip with the beasts teaching the rank, shared BeastDetail.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L
local UI = PM.UI
local S = PM.Search
local BR = UI.BeastRow

local LEFT_W = 196
local MID_X, MID_W = 206, 282
local MAX_RANKS = 10
local RANK_W, RANK_H = 26, 44

local state = UI.state
local atab = {}

-- ---------------------------------------------------------------------------------------------------------------
-- Ability list (left)

local function abilityEntries()
  local filterKeys
  local text = atab.filter and atab.filter:GetText() or ""
  if PM.Norm(text) ~= "" then
    filterKeys = {}
    for _, key in ipairs(S.FindAbility(text)) do filterKeys[key] = true end
    -- a plain substring of the beast-family-style names should still work: FindAbility is the single matcher
  end
  local wild, trainer = {}, {}
  for _, key in ipairs(S.AbilityList()) do
    if not filterKeys or filterKeys[key] then
      local o = S.AbilityOverview(key)
      if o.kind == "trainer" then trainer[#trainer + 1] = o else wild[#wild + 1] = o end
    end
  end
  local entries = {}
  if #wild > 0 then
    entries[#entries + 1] = { kind = "header", text = L.wild_abilities }
    for _, o in ipairs(wild) do entries[#entries + 1] = { kind = "ability", o = o } end
  end
  if #trainer > 0 then
    entries[#entries + 1] = { kind = "header", text = L.group_trainer }
    for _, o in ipairs(trainer) do entries[#entries + 1] = { kind = "ability", o = o } end
  end
  return entries
end

local function buildAbilityRow(row)
  row.hl = UI.Solid(row, "HIGHLIGHT", 1, 1, 1, 0.08)
  row.hl:SetAllPoints()
  row.sel = UI.Solid(row, "BACKGROUND", 1, 0.82, 0, 0.14)
  row.sel:SetAllPoints()
  row.icon = UI.IconFrame(row, 28)
  row.icon:SetPoint("LEFT", 4, 0)
  row.name = UI.Text(row, "GameFontNormal", LEFT_W - 90)
  row.name:SetPoint("TOPLEFT", 38, -4)
  row.name:SetWordWrap(false)
  row.sub = UI.Text(row, "GameFontHighlightSmall", LEFT_W - 90)
  row.sub:SetPoint("TOPLEFT", 38, -19)
  row.badge = UI.Text(row, "GameFontNormal", 32, "RIGHT")
  row.badge:SetPoint("RIGHT", -8, 0)
  row.header = UI.Text(row, "GameFontNormalSmall", LEFT_W - 20)
  row.header:SetPoint("LEFT", 6, -4)
  row:SetScript("OnClick", function(self)
    local data = self.pmData
    if data and data.kind == "ability" then PM.SafeCall(UI.ShowAbility, data.o.key, nil) end
  end)
end

local function initAbilityRow(row, data)
  local isHeader = data.kind == "header"
  row.icon:SetShown(not isHeader)
  row.name:SetShown(not isHeader)
  row.sub:SetShown(not isHeader)
  row.badge:SetShown(not isHeader)
  row.header:SetShown(isHeader)
  row.hl:SetShown(not isHeader)
  if isHeader then
    row.header:SetText(data.text)
    row.sel:Hide()
    return
  end
  local o = data.o
  row.icon:SetIcon(o.icon)
  row.icon:SetTint(o.kind == "trainer" and UI.COLOR.trainer or nil)
  row.name:SetText(o.name)
  row.sub:SetText(string.format(L.rank_progress, o.known, o.total))
  row.sel:SetShown(o.key == state.ability)
  if o.newCount > 0 then
    row.badge:SetText(tostring(o.newCount))
    UI.SetColor(row.badge, o.maybe and UI.COLOR.maybe_new or UI.COLOR.new)
  elseif o.unknown then
    row.badge:SetText("?")
    UI.SetColor(row.badge, UI.COLOR.unknown_state)
  else
    row.badge:SetText("")
  end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Rank strip (middle top)

local function buildRankButtons(panel)
  atab.rankButtons = {}
  for i = 1, MAX_RANKS do
    local b = CreateFrame("Button", nil, panel)
    b:SetSize(RANK_W, RANK_H)
    b:SetPoint("TOPLEFT", MID_X + (i - 1) * (RANK_W + 2), -2)
    b.bg = UI.Solid(b, "BACKGROUND", 0.08, 0.08, 0.1, 0.9)
    b.bg:SetAllPoints()
    b.sel = UI.Solid(b, "ARTWORK", 1, 0.82, 0, 0.25)
    b.sel:SetAllPoints()
    b.border = UI.Border(b, 1, "OVERLAY")
    b.hl = UI.Solid(b, "HIGHLIGHT", 1, 1, 1, 0.12)
    b.hl:SetAllPoints()
    b.top = UI.Text(b, "GameFontNormalSmall", RANK_W, "CENTER")
    b.top:SetPoint("TOP", 0, -5)
    b.bottom = UI.Text(b, "GameFontHighlightSmall", RANK_W, "CENTER")
    b.bottom:SetPoint("BOTTOM", 0, 5)
    b:SetScript("OnClick", function(self) PM.SafeCall(UI.ShowAbility, state.ability, self.rank) end)
    UI.Tooltip(b, function(tip, self)
      local info = self.info
      if not info then return end
      tip:AddLine(string.format("%s %s", atab.abilityName or "", string.format(L.rank_n, info.rank)), 1, 1, 1)
      tip:AddLine(string.format(L.pet_level_n, info.petLevel), 0.8, 0.8, 0.8)
      local c = UI.StatusColor(info.status)
      tip:AddLine(UI.StatusLabel(info.status), c[1], c[2], c[3])
    end, "ANCHOR_BOTTOM")
    b:Hide()
    atab.rankButtons[i] = b
  end
end

local function updateRankButtons(ranks)
  for i, b in ipairs(atab.rankButtons) do
    local info = ranks and ranks[i]
    b.info = info
    if info then
      b.rank = info.rank
      local c = UI.StatusColor(info.status)
      b.border:SetColor(c[1], c[2], c[3], info.rank == state.rank and 1 or 0.55)
      b.sel:SetShown(info.rank == state.rank)
      b.top:SetText("R" .. info.rank)
      UI.SetColor(b.top, c)
      b.bottom:SetText(tostring(info.petLevel))
      b:Show()
    else
      b:Hide()
    end
  end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Refresh

local function defaultRank(key)
  local o = S.AbilityOverview(key)
  return o and (o.nextRank or o.total) or 1
end

local function rankInfos(key)
  local list = {}
  for rank, info in ipairs(PM.Data.Abilities[key].ranks) do
    list[rank] = { rank = rank, petLevel = info.level, tp = info.tp, status = PM.Knowledge.Status(key, rank) }
  end
  return list
end

local function refreshBeasts()
  local key, rank = state.ability, state.rank
  local ab = key and PM.Data.Abilities[key]
  if not ab then
    atab.mid.trainer:Hide()
    atab.beastList.frame:Hide()
    atab.zoneDropdown.frame:Hide()
    atab.countLine:SetText(L.ability_prompt)
    updateRankButtons(nil)
    atab.detail:SetRow(nil)
    atab.detail.frame:Show()
    return
  end
  local abilityName = PM.AbilityName(key)
  local ranks = rankInfos(key)
  atab.abilityName = abilityName
  updateRankButtons(ranks)
  local current = ranks[rank]

  if ab.kind == "trainer" then
    atab.beastList.frame:Hide()
    atab.zoneDropdown.frame:Hide()
    atab.detail.frame:Hide()
    atab.empty:SetText("")
    atab.countLine:SetText(UI.Hex(UI.COLOR.trainer) .. L.trainer_label .. "|r")
    local lines = { L.ability_trainer_note }
    if current then
      local c = UI.StatusColor(current.status)
      local tp = current.tp and current.tp > 0 and string.format(", %d %s", current.tp, L.training_points) or ""
      lines[#lines + 1] = ""
      lines[#lines + 1] = string.format("%s%s %s%s|r", UI.Hex(c), abilityName, string.format(L.rank_n, current.rank),
        current.status == "maybe_new" and "*" or "")
      lines[#lines + 1] = string.format("%s%s|r, %s%s", UI.Hex(c), UI.StatusLabel(current.status),
        string.format(L.pet_level_n, current.petLevel), tp)
    end
    atab.mid.trainer:SetText(table.concat(lines, "\n"))
    atab.mid.trainer:Show()
    atab.entries = {}
    return
  end

  atab.mid.trainer:Hide()
  atab.detail.frame:Show()
  atab.beastList.frame:Show()
  local allRows = S.AbilityQuery(key, rank).rows
  -- zone filter: kept while that zone still has teachers for this ability and rank, else reset to all zones
  local zones, total = S.TeacherZones(key, rank, (S.CurrentZone()))
  local zoneStillValid = false
  for _, z in ipairs(zones) do
    if z.zoneKey == state.abZone then zoneStillValid = true end
  end
  if not zoneStillValid then state.abZone = nil end
  local items = { { value = "all", text = string.format("%s (%d)", L.zone_all, total) } }
  for _, z in ipairs(zones) do
    items[#items + 1] = {
      value = z.zoneKey, text = string.format("%s (%d)%s", z.name, z.count, z.current and (" - " .. L.zone_current_mark) or ""),
    }
  end
  atab.zoneDropdown:SetItems(items, state.abZone or "all")
  atab.zoneDropdown.frame:SetShown(#zones > 0)
  local rows = S.FilterByZone(allRows, state.abZone)
  local zoneEntry = state.abZone and S.ZoneEntry(state.abZone)
  atab.zoneMap = zoneEntry and zoneEntry.uiMapID or nil
  local entries = {}
  for _, row in ipairs(rows) do
    entries[#entries + 1] = { row = row, focus = { key = key, rank = rank, status = current and current.status or "unknown_state" } }
  end
  atab.entries = entries
  if state.abZone then
    atab.countLine:SetText(string.format(L.ability_beasts_filtered, #rows, #allRows))
  else
    atab.countLine:SetText(string.format(L.ability_beasts, #rows))
  end
  local selected
  for _, e in ipairs(entries) do
    if e.row.id == state.abBeast then selected = e end
  end
  if not selected then
    selected = entries[1]
    state.abBeast = selected and selected.row.id or nil
  end
  atab.beastList:SetData(entries, false)
  atab.empty:SetText(#entries == 0 and L.no_teachers or "")
  atab.detail:SetRow(selected and selected.row or nil, atab.zoneMap)
  if selected then atab.beastList:ScrollTo(selected) end
end

local function refresh()
  local entries = abilityEntries()
  atab.abilityList:SetData(entries, true)
  if state.ability and not state.rank then state.rank = defaultRank(state.ability) end
  refreshBeasts()
end

-- beastId optionally preselects a teaching beast in the list and the detail.
function UI.ShowAbility(key, rank, beastId)
  UI.Open("ability")
  if not (key and PM.Data.Abilities[key]) then return end
  if state.ability ~= key then state.abBeast = nil end
  if beastId then state.abBeast = beastId end
  state.ability = key
  state.rank = rank or defaultRank(key)
  UI.Refresh()
end

-- ---------------------------------------------------------------------------------------------------------------
-- Build

local function build(panel)
  local width, height = panel:GetWidth(), panel:GetHeight()
  if not width or width < 100 then width, height = 900, 484 end

  atab.filter = UI.SearchBox(panel, LEFT_W - 10, L.ability_filter_hint)
  atab.filter:SetPoint("TOPLEFT", 8, -4)
  atab.filter:HookScript("OnTextChanged", function(_, userInput)
    if userInput then PM.SafeCall(refresh) end
  end)

  atab.abilityList = UI.CreateList(panel, {
    extent = 36, build = buildAbilityRow, init = initAbilityRow,
  })
  atab.abilityList.frame:SetPoint("TOPLEFT", 4, -32)
  atab.abilityList.frame:SetSize(LEFT_W, height - 36)

  buildRankButtons(panel)
  atab.mid = {}
  atab.countLine = UI.Text(panel, "GameFontNormal", MID_W - 28)
  atab.countLine:SetPoint("TOPLEFT", MID_X, -54)
  atab.countLine:SetWordWrap(false)

  atab.beastList = UI.CreateList(panel, {
    extent = 42,
    build = function(row)
      BR.Build(row, { icons = false })
      row:SetScript("OnClick", function(self)
        local data = self.pmData
        if not data then return end
        state.abBeast = data.row.id
        atab.beastList:Update()
        atab.detail:SetRow(data.row, atab.zoneMap)
      end)
    end,
    init = function(row, data)
      BR.Fill(row, BR.SpecFromBeast(data.row, {
        zones = true, focus = data.focus, selected = data.row.id == state.abBeast,
      }))
    end,
  })
  atab.zoneDropdown = UI.Dropdown(panel, MID_W - 8, function(value)
    state.abZone = value ~= "all" and value or nil
    UI.Refresh()
  end)
  atab.zoneDropdown.frame:SetPoint("TOPLEFT", MID_X - (atab.zoneDropdown.kind == "legacy" and 16 or 0), -72)
  atab.beastList.frame:SetPoint("TOPLEFT", MID_X, -98)
  atab.beastList.frame:SetSize(MID_W, height - 102)
  atab.empty = UI.Text(panel, "GameFontHighlightSmall", MID_W - 20)
  atab.empty:SetPoint("TOPLEFT", MID_X + 8, -108)

  atab.mid.trainer = UI.Text(panel, "GameFontHighlightSmall", MID_W)
  atab.mid.trainer:SetPoint("TOPLEFT", MID_X, -78)
  atab.mid.trainer:Hide()

  local detailX = MID_X + MID_W + 12
  local detailW = width - detailX - 4
  atab.detail = UI.CreateBeastDetail(panel, detailW, 440)
  atab.detail.frame:SetPoint("TOPLEFT", detailX, -6)

end

UI.abilityTab = atab

UI.RegisterTab("ability", { label = "tab_ability", build = build, refresh = refresh })
