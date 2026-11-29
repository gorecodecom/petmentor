-- PetMentor - Zone tab: unified search, compact beast list (master) and the shared BeastDetail or the pet trainer
-- table (detail).
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L
local UI = PM.UI
local S = PM.Search
local BR = UI.BeastRow

local LIST_W = 360
local LIST_TOP = 72
local TRAINER_ICON = 132270
local TRAINER_ROWS = 10

local state = UI.state
local ztab = {}

-- ---------------------------------------------------------------------------------------------------------------
-- Entries

local function entryKey(entry)
  if entry.kind == "beast" then return "b:" .. entry.row.id end
  if entry.nothing then return "summary-nothing" end
  return entry.kind
end

local function rowSpec(entry)
  local selected = entryKey(entry) == state.selKey
  if entry.kind == "beast" then
    return BR.SpecFromBeast(entry.row, { icons = true, selected = selected })
  elseif entry.kind == "trainer" then
    return {
      icon = TRAINER_ICON, iconBorder = UI.COLOR.trainer,
      name = string.format(L.trainer_row, #entry.trainer), nameColor = UI.COLOR.trainer, sub = L.trainer_label,
      selected = selected, tip = function(tip) tip:AddLine(L.trainer_row_tip, 1, 1, 1, true) end,
    }
  end
  if entry.nothing then
    return {
      icon = "Interface\\Icons\\INV_Misc_QuestionMark", name = string.format(L.teaches_nothing_row, entry.count),
      nameColor = UI.COLOR.grey, sub = L.no_teaching_tip, selected = false,
    }
  end
  return {
    icon = "Interface\\Icons\\INV_Misc_QuestionMark", name = string.format(L.no_teaching_row, entry.count),
    nameColor = UI.COLOR.unknown_state, sub = L.no_teaching_tip, selected = false,
  }
end

-- ---------------------------------------------------------------------------------------------------------------
-- Pet trainer table (detail variant)

local function buildTrainerPane(parent, width, height)
  local p = CreateFrame("Frame", nil, parent)
  p:SetSize(width, height)
  p.title = UI.Text(p, "GameFontNormal", width)
  p.title:SetPoint("TOPLEFT", 0, -2)
  p.title:SetText(L.trainer_table_title)
  p.note = UI.Text(p, "GameFontHighlightSmall", width)
  p.note:SetPoint("TOPLEFT", 0, -22)
  p.note:SetText(L.taught_by_trainers)
  local cols = { 28, 190, 290, 370, 450 }
  local heads = { L.col_ability, L.col_next, L.col_pet_level, L.col_known, L.training_points }
  p.heads = {}
  for i, text in ipairs(heads) do
    local h = UI.Text(p, "GameFontNormalSmall", 100)
    h:SetPoint("TOPLEFT", cols[i], -48)
    h:SetText(text)
    p.heads[i] = h
  end
  p.rows = {}
  for i = 1, TRAINER_ROWS do
    local r = CreateFrame("Frame", nil, p)
    r:SetSize(width, 26)
    r:SetPoint("TOPLEFT", 0, -66 - (i - 1) * 28)
    r.bg = UI.Solid(r, "BACKGROUND", 1, 1, 1, i % 2 == 0 and 0.04 or 0)
    r.bg:SetAllPoints()
    r.icon = UI.IconFrame(r, 22)
    r.icon:SetPoint("LEFT", 2, 0)
    r.name = UI.Text(r, "GameFontHighlightSmall", 160)
    r.name:SetPoint("LEFT", cols[1], 0)
    r.name:SetWordWrap(false)
    r.next = UI.Text(r, "GameFontHighlightSmall", 96)
    r.next:SetPoint("LEFT", cols[2], 0)
    r.level = UI.Text(r, "GameFontHighlightSmall", 76)
    r.level:SetPoint("LEFT", cols[3], 0)
    r.known = UI.Text(r, "GameFontHighlightSmall", 76)
    r.known:SetPoint("LEFT", cols[4], 0)
    r.tp = UI.Text(r, "GameFontHighlightSmall", 60)
    r.tp:SetPoint("LEFT", cols[5], 0)
    r:Hide()
    p.rows[i] = r
  end
  p.empty = UI.Text(p, "GameFontDisableSmall", width, "CENTER")
  p.empty:SetPoint("TOP", 0, -90)
  p.empty:SetText(L.trainer_none_new)
  p.legend = UI.Text(p, "GameFontDisableSmall", width)
  p.legend:SetPoint("BOTTOMLEFT", 0, 4)

  function p:SetTrainer(list)
    local maybe = false
    for i, r in ipairs(self.rows) do
      local t = list[i]
      if t then
        local first = t.ranks[1]
        local c = UI.StatusColor(first.status)
        r.icon:SetIcon(PM.AbilityIcon(t.key))
        r.icon:SetTint(c)
        r.name:SetText(t.name)
        local star = first.status == "maybe_new" and "*" or ""
        if first.status == "maybe_new" then maybe = true end
        r.next:SetText(UI.Hex(c) .. string.format(L.rank_n, first.rank) .. star .. "|r")
        r.level:SetText(tostring(first.petLevel))
        local known = PM.Knowledge.MaxRank(t.key)
        r.known:SetText(known > 0 and string.format(L.rank_n, known) or "-")
        r.tp:SetText(first.tp and first.tp > 0 and tostring(first.tp) or "-")
        r:Show()
      else
        r:Hide()
      end
    end
    self.empty:SetShown(#list == 0)
    self.legend:SetText(maybe and (UI.Hex(UI.COLOR.maybe_new) .. L.legend_star .. "|r") or "")
  end
  return p
end

-- ---------------------------------------------------------------------------------------------------------------
-- Selection and refresh

local function currentEntries()
  return ztab.entries or {}
end

local function findEntry(key)
  for _, e in ipairs(currentEntries()) do
    if entryKey(e) == key then return e end
  end
  return nil
end

local function showDetail()
  local key = state.selKey
  local entry = key and findEntry(key)
  if entry and entry.kind == "trainer" then
    ztab.detail.frame:Hide()
    ztab.trainer:SetTrainer(entry.trainer)
    ztab.trainer:Show()
    return
  end
  ztab.trainer:Hide()
  ztab.detail.frame:Show()
  if entry and entry.kind == "beast" then
    ztab.detail:SetRow(entry.row, ztab.mapPreference)
  elseif state.pinned and key == "b:" .. state.pinned.id then
    ztab.detail:SetRow(state.pinned, ztab.mapPreference)
  else
    ztab.detail:SetRow(nil)
  end
end

local function selectEntry(entry)
  state.selKey = entryKey(entry)
  state.pinned = nil
  ztab.mapPreference = nil
  ztab.list:Update()
  showDetail()
end

local function onRowClick(data)
  if data.kind == "summary" then
    PM.SetSetting("showAll", true)
    UI.Refresh()
    return
  end
  selectEntry(data)
end

local function summaryText(result)
  if not result.stateKnown then
    return string.format(L.zone_summary_unknown, result.zoneName, result.total)
  end
  if PM.Setting("showAll") then return string.format(L.zone_summary_all, result.zoneName, result.total) end
  return string.format(L.zone_summary, result.zoneName, result.newRanks, result.newBeasts)
end

local function refresh(retain)
  local zone = state.zone
  retain = retain and ztab.lastZone == zone
  ztab.lastZone = zone
  if not zone then
    ztab.header:SetText(L.zone_prompt)
    ztab.hint:SetText("")
    ztab.entries = {}
    ztab.list:SetData({}, false)
    ztab.empty:SetText("")
    showDetail()
    return
  end
  local petRef = PM.Setting("zonePetOnly") and PM.Pet.Reference() or nil
  local result = S.ZoneQuery(zone, { showAll = PM.Setting("showAll"), rareOnly = PM.Setting("rareOnly"), petRef = petRef })
  ztab.result = result
  local entries = {}
  for _, row in ipairs(result.rows) do entries[#entries + 1] = { kind = "beast", row = row } end
  if not PM.Setting("showAll") and result.noTeaching > 0 then
    entries[#entries + 1] = { kind = "summary", count = result.noTeaching }
  end
  if not PM.Setting("showAll") and result.teachesNothing > 0 then
    entries[#entries + 1] = { kind = "summary", count = result.teachesNothing, nothing = true }
  end
  if #result.trainer > 0 then entries[#entries + 1] = { kind = "trainer", trainer = result.trainer } end
  ztab.entries = entries

  ztab.header:SetText(summaryText(result))
  ztab.hint:SetText(result.stateKnown and "" or (UI.Hex(UI.COLOR.unknown_state) .. L.state_unknown_hint .. "|r"))
  local emptyText = ""
  if #result.rows == 0 then
    emptyText = L.zone_nothing_new
    if result.total == 0 then
      emptyText = L.zone_no_beasts
    elseif result.noTeaching > 0 then
      emptyText = L.zone_nothing_new_unknown
    end
  end
  ztab.empty:SetText(#entries <= 1 and emptyText or "")

  if state.pinned and not findEntry("b:" .. state.pinned.id) then
    -- a beast opened from the search stays in the detail even when the list filter hides it
    state.selKey = "b:" .. state.pinned.id
  elseif not (state.selKey and findEntry(state.selKey)) then
    state.selKey = nil
    for _, e in ipairs(entries) do
      if e.kind == "beast" then
        state.selKey = entryKey(e)
        break
      end
    end
    if not state.selKey and entries[1] then state.selKey = entryKey(entries[1]) end
  end
  ztab.list:SetData(entries, retain)
  showDetail()
  if state.selKey then
    local entry = findEntry(state.selKey)
    if entry then ztab.list:ScrollTo(entry) end
  end
  if state.mapZone then PM.Map.SetSelection(result.zoneName, result.rows) end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Public entry points used by the window, the commands and the other tabs

function UI.ShowZone(zoneKey, pinnedBeast)
  UI.Open("zone")
  ztab.mapPreference = nil
  state.zone = zoneKey
  state.selKey = nil
  state.pinned = pinnedBeast
  if pinnedBeast then state.selKey = "b:" .. pinnedBeast.id end
  ztab.search:SetText("")
  ztab.popup:Hide()
  UI.Refresh()
end

-- Opens the zone of the beast and shows the beast in the detail.
function UI.ShowBeast(beast)
  local zone = beast.zones and beast.zones[1]
  local row = S.BeastRow(beast)
  if zone then
    UI.ShowZone(zone, row)
    local spots = S.SpotsFor(beast, zone)
    ztab.mapPreference = spots[1] and spots[1].uiMapID or nil
    UI.Refresh()
  else
    UI.Open("zone")
    state.zone = nil
    state.pinned = row
    state.selKey = "b:" .. row.id
    UI.Refresh()
  end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Search

local function searchItems(result)
  local items = {}
  if #result.zones > 0 then
    items[#items + 1] = { header = true, text = L.group_zones }
    for i, key in ipairs(result.zones) do
      if i > 6 then break end
      items[#items + 1] = { text = PM.ZoneName(key), onClick = function() UI.ShowZone(key) end }
    end
  end
  if #result.beasts > 0 then
    items[#items + 1] = { header = true, text = L.group_beasts }
    for _, beast in ipairs(result.beasts) do
      local zones = {}
      for _, z in ipairs(beast.zones or {}) do zones[#zones + 1] = PM.ZoneName(z) end
      local tag = UI.RarityTag(beast)
      local text = string.format("%s%s  |cff999999%s · %s|r", PM.BeastName(beast), tag and (" " .. tag) or "",
        string.format(L.level_family, UI.LevelText(beast), PM.FamilyName(beast.family)),
        #zones > 0 and table.concat(zones, ", ") or L.zone_unknown)
      items[#items + 1] = { text = text, onClick = function() UI.ShowBeast(beast) end }
    end
    if result.beastTotal and result.beastTotal > #result.beasts then
      items[#items + 1] = { header = true, text = string.format(L.more_results, result.beastTotal - #result.beasts) }
    end
  end
  if #result.abilities > 0 then
    items[#items + 1] = { header = true, text = L.group_abilities }
    for i, a in ipairs(result.abilities) do
      if i > 6 then break end
      local name = PM.AbilityName(a.key)
      if a.rank then name = name .. " " .. string.format(L.rank_n, a.rank) end
      items[#items + 1] = { text = name, onClick = function() UI.ShowAbility(a.key, a.rank) end }
    end
  end
  return items
end

-- Count of selectable results and the activation of the only one.
local function activateOnly(result)
  local choices = {}
  for _, key in ipairs(result.zones) do choices[#choices + 1] = function() UI.ShowZone(key) end end
  for _, beast in ipairs(result.beasts) do choices[#choices + 1] = function() UI.ShowBeast(beast) end end
  for _, a in ipairs(result.abilities) do choices[#choices + 1] = function() UI.ShowAbility(a.key, a.rank) end end
  if #choices == 1 then
    choices[1]()
    return true
  end
  return false
end

local function runSearch(text, commit)
  text = text or ""
  if PM.Norm(text) == "" then
    ztab.popup:Hide()
    return
  end
  local result = S.UnifiedSearch(text, 8)
  local items = searchItems(result)
  if #items == 0 then
    if commit then
      ztab.header:SetText(L.no_results)
      ztab.entries = {}
      ztab.list:SetData({}, false)
    end
    ztab.popup:Hide()
    return
  end
  if commit and activateOnly(result) then return end
  ztab.popup:SetItems(items)
end

-- Used by /petmentor zone <text>.
function UI.SearchZoneText(text)
  UI.Open("zone")
  ztab.search:SetText(text)
  local result = S.UnifiedSearch(text, 8)
  if #result.zones == 1 then
    UI.ShowZone(result.zones[1])
  elseif #result.zones == 0 then
    runSearch(text, true)
  else
    ztab.popup:SetItems(searchItems(result))
  end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Build

local function build(panel)
  local width, height = panel:GetWidth(), panel:GetHeight()
  if not width or width < 100 then width, height = 900, 484 end

  ztab.search = UI.SearchBox(panel, 240, L.search_hint)
  ztab.search:SetPoint("TOPLEFT", 8, -4)
  ztab.search:SetScript("OnEnterPressed", function(self)
    self:ClearFocus()
    PM.SafeCall(runSearch, self:GetText(), true)
  end)
  local token = 0
  ztab.search:HookScript("OnTextChanged", function(self, userInput)
    if not userInput then return end
    token = token + 1
    local mine = token
    local text = self:GetText()
    PM.After(0.25, function()
      if mine == token and PM.Norm(text) ~= "" and #PM.Norm(text) >= 2 then runSearch(text, false)
      elseif mine == token then ztab.popup:Hide() end
    end)
  end)
  ztab.popup = UI.CandidatePopup(ztab.search, 380)

  local current = UI.Button(panel, L.current_zone, 120, 22, function()
    local key, text = S.CurrentZone()
    if key then
      UI.ShowZone(key)
    else
      ztab.header:SetText(string.format(L.zone_current_unknown, text or "?"))
    end
  end)
  current:SetPoint("LEFT", ztab.search, "RIGHT", 10, 0)

  ztab.showAll = UI.Check(panel, L.show_all, function(checked)
    PM.SetSetting("showAll", checked)
    UI.Refresh()
  end)
  ztab.showAll:SetPoint("LEFT", current, "RIGHT", 10, 0)
  ztab.rareOnly = UI.Check(panel, L.only_rare, function(checked)
    PM.SetSetting("rareOnly", checked)
    UI.Refresh()
  end)
  ztab.rareOnly:SetPoint("LEFT", ztab.showAll, "RIGHT", 78, 0)
  ztab.mapAll = UI.Check(panel, L.all_on_map, function(checked)
    state.mapZone = checked
    if checked then UI.Refresh() else PM.Map.Clear() end
  end)
  ztab.mapAll:SetPoint("LEFT", ztab.rareOnly, "RIGHT", 50, 0)
  ztab.petOnly = UI.Check(panel, L.pet_only_zone, function(checked)
    PM.SetSetting("zonePetOnly", checked)
    UI.Refresh()
  end)
  ztab.petOnly:SetPoint("LEFT", ztab.mapAll, "RIGHT", 100, 0)


  ztab.header = UI.Text(panel, "GameFontNormal", LIST_W)
  ztab.header:SetPoint("TOPLEFT", 8, -38)
  ztab.header:SetWordWrap(false)
  ztab.hint = UI.Text(panel, "GameFontNormalSmall", LIST_W)
  ztab.hint:SetPoint("TOPLEFT", 8, -54)
  ztab.hint:SetWordWrap(false)

  ztab.list = UI.CreateList(panel, {
    extent = 42,
    build = function(row)
      BR.Build(row, { icons = true })
      row:SetScript("OnClick", function(self) if self.pmData then PM.SafeCall(onRowClick, self.pmData) end end)
    end,
    init = function(row, data) BR.Fill(row, rowSpec(data)) end,
  })
  ztab.list.frame:SetPoint("TOPLEFT", 4, -LIST_TOP)
  ztab.list.frame:SetSize(LIST_W, height - LIST_TOP - 4)
  ztab.empty = UI.Text(panel, "GameFontHighlightSmall", LIST_W - 30, "LEFT")
  ztab.empty:SetPoint("TOPLEFT", 14, -LIST_TOP - 10)

  local detailX = LIST_W + 20
  local detailW = width - detailX - 4
  ztab.detail = UI.CreateBeastDetail(panel, detailW, 440)
  ztab.detail.frame:SetPoint("TOPLEFT", detailX, -38)
  ztab.trainer = buildTrainerPane(panel, detailW, 440)
  ztab.trainer:SetPoint("TOPLEFT", detailX, -38)
  ztab.trainer:Hide()
end

-- Every fresh open (window was hidden) starts on the current zone; explicit targets (zone, beast, alert) override it
-- afterwards. While the window stays open the user's choice is kept.
PM.On("UI_FRESH_OPEN", function()
  state.zone, state.pinned, state.selKey = S.CurrentZone(), nil, nil
  ztab.mapPreference = nil
  if ztab.search then
    ztab.search:SetText("")
    ztab.popup:Hide()
  end
end)

UI.zoneTab = ztab

UI.RegisterTab("zone", {
  label = "tab_zone",
  build = build,
  refresh = function()
    ztab.showAll:SetChecked(PM.Setting("showAll"))
    ztab.rareOnly:SetChecked(PM.Setting("rareOnly"))
    ztab.petOnly:SetChecked(PM.Setting("zonePetOnly"))
    ztab.mapAll:SetChecked(state.mapZone and true or false)
    refresh(true)
  end,
})
