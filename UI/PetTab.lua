-- PetMentor - Pet tab: the active pet and what it can be taught from the ranks the hunter knows.
-- Replaces the list of the Beast Training window, which also lists ranks the pet already has.
-- The only secure template used anywhere in PetMentor is the "open Beast Training" button of this tab: a child of
-- UIParent (never anchored to PetMentor frames), created, positioned, shown and hidden out of combat only.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L
local UI = PM.UI
local P = PM.Pet

local BEAST_TRAINING_SPELL = 5149
local HEADER_H = 146
local ROW_H = 40
local MOOD_W = 170
local HAPPY_COLOR = { [3] = UI.COLOR.new, [2] = UI.COLOR.unknown_state, [1] = { 1, 0.25, 0.2 } }

local ptab = { learnExpanded = {} }

-- ---------------------------------------------------------------------------------------------------------------
-- UI-only settings, tolerant of garbage: PetMentorDB.ui.petShowKnown / petOtherFamilies / petCollapsed

local function uiFlag(key)
  return PM.DB().ui[key] == true
end

local function setUiFlag(key, value)
  PM.DB().ui[key] = value and true or false
end

-- ---------------------------------------------------------------------------------------------------------------
-- Secure "open Beast Training" button (out of combat only)

local function openSpellAttribute()
  if C_Spell and C_Spell.GetSpellName then
    local ok, name = pcall(C_Spell.GetSpellName, BEAST_TRAINING_SPELL)
    if ok and type(name) == "string" and name ~= "" and not PM.IsSecret(name) then return name end
  end
  return BEAST_TRAINING_SPELL
end

-- Secure overlay buttons (open Beast Training, Feed). A protected frame makes every frame it is anchored to or parented
-- to protected, so each overlay is a child of UIParent, never anchored to (or by) PetMentor frames, positioned with
-- absolute coordinates over the panel, and created, configured, shown and hidden out of combat only.
local overlays = {}

local function newOverlay(name, width, height, dx, dy)
  local o = { name = name, width = width, height = height, dx = dx, dy = dy }
  overlays[#overlays + 1] = o

  function o:Create()
    return UI.SecureButton(self.name, self.width, self.height)
  end

  -- Places the button over the panel's top left + (dx, dy) using absolute UIParent coordinates of the panel's rect.
  function o:Position(b)
    local panel = ptab.panel
    local left, top = panel:GetLeft(), panel:GetTop()
    local panelScale, uiScale = panel:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(left) ~= "number" or type(top) ~= "number" or type(panelScale) ~= "number" or type(uiScale) ~= "number"
        or uiScale == 0 then
      return false
    end
    local ratio = panelScale / uiScale
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (left + self.dx) * ratio, (top + self.dy) * ratio)
    return true
  end

  -- want: show it; configure(button) sets text and attributes (only called out of combat).
  function o:Sync(want, configure)
    if PM.InCombat() then
      self.pending = true
      return
    end
    self.pending = false
    if not want then
      if self.button then self.button:Hide() end
      return
    end
    if not self.button then self.button = self:Create() end
    if configure then configure(self.button) end
    if self:Position(self.button) then self.button:Show() else self.button:Hide() end
  end

  return o
end

local openOverlay = newOverlay("PetMentorOpenTrainingButton", 220, 26, 540, -8)
local feedOverlay = newOverlay("PetMentorFeedButton", 220, 26, 540, -40)

local function configureOpen(b)
  if b.pmConfigured then return end
  b.pmConfigured = true
  b:SetText(L.pet_open_training)
  b:SetAttribute("type", "spell")
  b:SetAttribute("spell", openSpellAttribute())
end

local function configureFeed(b)
  local item = ptab.food and ptab.food.selected
  if not item then return end
  local macro = P.FeedMacro(item)
  if b.pmMacro ~= macro then
    b.pmMacro = macro
    b:SetAttribute("type", "macro")
    b:SetAttribute("macrotext", macro)
    UI.SetButtonLabel(b, string.format(L.food_feed, item.name))
  end
end

-- Brings every overlay in line with the window state. Does nothing in combat (re-run after combat).
local function syncOverlays()
  if PM.InCombat() then
    for _, o in ipairs(overlays) do o.pending = true end
    return
  end
  local visible = ptab.panel and UI.IsShown() and UI.state.tab == "pet" and ptab.data and ptab.data.info.exists
  openOverlay:Sync(visible and not P.IsWindowOpen(), configureOpen)
  local item = ptab.food and ptab.food.selected
  feedOverlay:Sync(visible and item ~= nil, configureFeed)
  if ptab.feedHint then ptab.feedHint:SetShown((visible and item == nil) and true or false) end
end

PM.On("UI_CHANGED", syncOverlays)
PM.RegisterEvent("PLAYER_REGEN_DISABLED", function()
  for _, o in ipairs(overlays) do
    if o.button and not PM.InCombat() then o.button:Hide() end
  end
end)
PM.RegisterEvent("PLAYER_REGEN_ENABLED", function()
  syncOverlays()
end)

-- ---------------------------------------------------------------------------------------------------------------
-- Header

local function xpText(info)
  if not (info.xp and info.xpMax) then return "" end
  if info.level and info.xpMax > info.xp then
    return string.format(L.pet_xp, info.xp, info.xpMax, info.xpMax - info.xp, info.level + 1)
  end
  return string.format(L.pet_xp_max, info.xp, info.xpMax)
end

local function loadModel(info)
  ptab.token = (ptab.token or 0) + 1
  local token = ptab.token
  local path = PM.FamilyIcon(info.familyKey)
  ptab.familyIcon:SetTexture(path or info.icon or "Interface\\Icons\\INV_Misc_QuestionMark")
  ptab.familyIcon:SetAlpha(1)
  ptab.familyIcon:Show()
  local model = ptab.model
  if not model then return end
  local ok = pcall(function()
    if model.ClearModel then model:ClearModel() end
    model:SetUnit("pet")
  end)
  if not ok then
    model:Hide()
    return
  end
  model:Show()
  PM.After(0.6, function()
    if token ~= ptab.token then return end
    local loaded = UI.ModelLoaded and UI.ModelLoaded(model)
    if loaded == true then
      ptab.familyIcon:Hide()
    elseif loaded == false and info.displayID and model.SetDisplayInfo then
      -- the unit model did not load: use the display id from the stable list
      pcall(function()
        model:ClearModel()
        model:SetDisplayInfo(info.displayID)
      end)
      PM.After(0.8, function()
        if token ~= ptab.token then return end
        if UI.ModelLoaded(model) == true then ptab.familyIcon:Hide() end
      end)
    elseif loaded == nil then
      ptab.familyIcon:SetAlpha(0.35)
    end
  end)
end

local function fillHeader(data)
  local info = data.info
  local hasPet = info.exists
  for _, w in ipairs({ ptab.modelBox, ptab.name, ptab.sub, ptab.xpBar, ptab.xpText, ptab.happy, ptab.moodHit, ptab.loyalty, ptab.tp,
    ptab.tpHit }) do
    w:SetShown(hasPet)
  end
  ptab.none:SetShown(not hasPet)
  if not hasPet then
    ptab.moodBar:Hide()
    ptab.none:SetText(PM.IsHunter() and L.pet_none or L.pet_not_hunter)
    local lines = {}
    for _, e in ipairs(P.StableEntries()) do
      if #lines >= 6 then break end
      lines[#lines + 1] = string.format("%s · %s", PM.Str(e.name or "?"),
        string.format(L.pet_level_line, PM.Str(e.level or "?"), PM.Str(e.familyName or "")))
    end
    ptab.stabled:SetText(#lines > 0 and (L.pet_stabled .. ":\n" .. table.concat(lines, "\n")) or "")
    return
  end
  ptab.stabled:SetText("")
  ptab.name:SetText(PM.Str(info.name or "?"))
  ptab.sub:SetText(string.format(L.pet_level_line, PM.Str(info.level or "?"), PM.Str(info.familyName or "")))
  if info.xp and info.xpMax and info.xpMax > 0 then
    ptab.xpBar:SetFraction(info.xp / info.xpMax)
    ptab.xpBar:SetColor(0.6, 0.3, 0.9)
  else
    ptab.xpBar:SetFraction(0)
  end
  ptab.xpText:SetText(xpText(info))
  local power = info.power
  local hv = info.happiness or (power and P.HappinessZone(power.fraction)) or nil
  local hc = HAPPY_COLOR[hv] or UI.COLOR.grey
  local label = hv and (UI.Hex(hc) .. L["pet_happy_" .. hv] .. "|r") or "?"
  if power then label = string.format(L.pet_mood_bar, label, math.floor(power.fraction * 100 + 0.5)) end
  ptab.happy:SetText(string.format(L.pet_happiness, label))
  ptab.moodBar:SetShown(power ~= nil)
  if power then
    local c = HAPPY_COLOR[P.HappinessZone(power.fraction)]
    ptab.moodFill:SetColorTexture(c[1], c[2], c[3], 1)
    ptab.moodFill:SetWidth(math.max(0.001, MOOD_W * power.fraction))
    ptab.moodFill:SetShown(power.fraction > 0)
  end
  ptab.loyalty:SetText(string.format(L.pet_loyalty, info.loyaltyName or (info.loyaltyLevel and tostring(info.loyaltyLevel)) or "?"))
  local tpText = L.pet_tp_unknown
  if info.tpFree then tpText = string.format(L.pet_tp_value, info.tpFree, info.tpTotal, info.tpSpent) end
  ptab.tp:SetText(string.format(L.pet_tp_label, tpText))
  ptab.tpRaw = { PM.Str(info.tpTotal or "?"), PM.Str(info.tpSpent or "?") }
  if not ptab.modelFor or ptab.modelFor ~= (info.name or "") .. (info.level or 0) then
    ptab.modelFor = (info.name or "") .. (info.level or 0)
    loadModel(info)
  end
end

-- ---------------------------------------------------------------------------------------------------------------
-- List

-- Section collapse state is saved in PetMentorDB.ui.petCollapsed[section] (tolerant of garbage).
local function collapsedTable()
  local ui = PM.DB().ui
  if type(ui.petCollapsed) ~= "table" then ui.petCollapsed = {} end
  return ui.petCollapsed
end

local function isCollapsed(section)
  return collapsedTable()[section] == true
end

local function toggleCollapsed(section)
  local t = collapsedTable()
  t[section] = not (t[section] == true) or nil
end

-- Filter text (ability or food name), accent and case insensitive.
local function passes(name)
  local text = ptab.filter and ptab.filter:GetText() or ""
  local q1, q2 = PM.NormVariants(text)
  if q1 == "" then return true end
  local n1, n2 = PM.NormVariants(name or "")
  return n1:find(q1, 1, true) ~= nil or n1:find(q2, 1, true) ~= nil or n2:find(q1, 1, true) ~= nil
    or n2:find(q2, 1, true) ~= nil
end

local function sectionHeader(section, count, textKey, color)
  local collapsed = isCollapsed(section)
  return {
    kind = "header", section = section, collapsible = true, collapsed = collapsed,
    text = string.format(L[textKey], count), color = color,
  }
end

local function buildEntries(data)
  local entries = {}
  local info = data.info

  if data.teacher and #data.teacher > 0 then
    entries[#entries + 1] = { kind = "text", text = UI.Hex(UI.COLOR.new) .. string.format(L.teacher_tab, P.TeacherRankList(data.teacher)) .. "|r" }
    entries[#entries + 1] = { kind = "text", text = UI.Hex(UI.COLOR.grey) .. L.teacher_tab_tip .. "|r" }
  end

  -- Teach: every rank the hunter knows and the pet could get, with its state inline
  local teach = {}
  for _, row in ipairs(data.teach) do
    if passes(row.name) then teach[#teach + 1] = row end
  end
  entries[#entries + 1] = sectionHeader("teach", #teach, "pet_sec_teach", UI.COLOR.new)
  if not isCollapsed("teach") then
    if not data.bookOk then
      entries[#entries + 1] = { kind = "text", text = UI.Hex(UI.COLOR.unknown_state) .. L.pet_book_unreadable .. "|r" }
    end
    if #teach == 0 and data.bookOk then entries[#entries + 1] = { kind = "text", text = L.pet_nothing } end
    for _, row in ipairs(teach) do entries[#entries + 1] = { kind = "row", row = row } end
  end

  -- Still to learn: ranks the family can learn that the hunter has not learned yet
  local learn = data.learn
  local shown = {}
  for _, entry in ipairs(learn.entries) do
    if passes(entry.name) then shown[#shown + 1] = entry end
  end
  entries[#entries + 1] = sectionHeader("learn", #shown, "pet_sec_learn", UI.COLOR.maybe_new)
  if not isCollapsed("learn") then
    if learn.unknownState then
      entries[#entries + 1] = { kind = "text", text = UI.Hex(UI.COLOR.unknown_state) .. L.learn_unknown_state .. "|r" }
    end
    for _, entry in ipairs(shown) do
      entries[#entries + 1] = { kind = "learn", entry = entry, rank = entry.ranks[1] }
      local more = #entry.ranks - 1
      if more > 0 then
        local expanded = ptab.learnExpanded[entry.key] == true
        entries[#entries + 1] = { kind = "learnmore", key = entry.key, count = more, expanded = expanded }
        if expanded then
          for i = 2, #entry.ranks do
            entries[#entries + 1] = { kind = "learn", entry = entry, rank = entry.ranks[i], further = true }
          end
        end
      end
    end
  end

  -- Recommended: the best next targets for this pet
  local recs = {}
  for _, rec in ipairs(data.recs or {}) do
    if passes(rec.name) then recs[#recs + 1] = rec end
  end
  entries[#entries + 1] = sectionHeader("recommend", #recs, "pet_sec_recommend", UI.COLOR.new)
  if not isCollapsed("recommend") then
    for _, rec in ipairs(recs) do entries[#entries + 1] = { kind = "recommend", rec = rec } end
  end

  -- Best zones: where the most new ranks for this pet can be had
  local zones = data.bestZones or {}
  if #zones > 0 then
    entries[#entries + 1] = sectionHeader("bestzones", #zones, "pet_sec_bestzones", UI.COLOR.new)
    if not isCollapsed("bestzones") then
      for _, zone in ipairs(zones) do entries[#entries + 1] = { kind = "bestzone", zone = zone } end
    end
  end

  -- Food
  local food = ptab.food
  if food then
    local items = {}
    for _, item in ipairs(food.items) do
      if passes(item.name) then items[#items + 1] = item end
    end
    entries[#entries + 1] = sectionHeader("food", #items, "food_section", UI.COLOR.trainer)
    if not isCollapsed("food") then
      local dietText = P.DietText(food.diet)
      if dietText ~= "" then entries[#entries + 1] = { kind = "text", text = string.format(L.food_diet, dietText) } end
      if #food.items == 0 then
        entries[#entries + 1] = { kind = "text", text = UI.Hex(UI.COLOR.unknown_state) .. L.food_none .. "|r" }
      end
      for _, item in ipairs(items) do entries[#entries + 1] = { kind = "food", item = item } end
    end
  end

  -- Known by the pet (checkbox)
  if uiFlag("petShowKnown") then
    local known = {}
    for _, row in ipairs(data.known) do
      if passes(row.name) then known[#known + 1] = row end
    end
    entries[#entries + 1] = sectionHeader("known", #known, "pet_sec_known", UI.COLOR.known)
    if not isCollapsed("known") then
      for _, row in ipairs(known) do entries[#entries + 1] = { kind = "row", row = row, known = true } end
    end
  end
  return entries
end

local function buildRow(row)
  row.hl = UI.Solid(row, "HIGHLIGHT", 1, 1, 1, 0.06)
  row.hl:SetAllPoints()
  row.icon = UI.IconFrame(row, 28)
  row.icon:SetPoint("LEFT", 8, 0)
  row.name = UI.Text(row, "GameFontNormal", 300)
  row.name:SetPoint("TOPLEFT", 46, -5)
  row.name:SetWordWrap(false)
  row.sub = UI.Text(row, "GameFontHighlightSmall", 380)
  row.sub:SetPoint("TOPLEFT", 46, -22)
  row.sub:SetWordWrap(false)
  row.cost = UI.Text(row, "GameFontHighlightSmall", 90)
  row.cost:SetPoint("LEFT", 450, 0)
  row.level = UI.Text(row, "GameFontHighlightSmall", 110)
  row.level:SetPoint("LEFT", 540, 0)
  row.headerText = UI.Text(row, "GameFontNormal", 600)
  row.headerText:SetPoint("LEFT", 10, 0)
  row.teach = UI.Button(row, L.pet_teach_button, 110, 22, function()
    local data = row.pmData
    if not (data and data.row) then return end
    local _, msg = P.Select(data.row.key, data.row.rank)
    PM.Print(msg)
  end)
  row.teach:SetPoint("RIGHT", -12, 0)
  row.find = UI.Button(row, L.learn_find, 110, 22, function()
    local data = row.pmData
    if not data then return end
    if data.kind == "learn" then
      local best = data.rank.summary and data.rank.summary.best
      UI.ShowAbility(data.entry.key, data.rank.rank, best and best.id or nil)
    elseif data.kind == "recommend" then
      UI.ShowAbility(data.rec.key, data.rec.rank, data.rec.beast.id)
    end
  end)
  row.find:SetPoint("RIGHT", -12, 0)
  row.sel = UI.Solid(row, "BACKGROUND", 1, 0.82, 0, 0.14)
  row.sel:SetAllPoints()
  row.sel:Hide()
  row:SetScript("OnClick", function(self)
    local data = self.pmData
    if not data then return end
    if data.kind == "header" and data.collapsible then
      toggleCollapsed(data.section)
      UI.Refresh()
    elseif data.kind == "learnmore" then
      ptab.learnExpanded[data.key] = not data.expanded or nil
      UI.Refresh()
    elseif data.kind == "recommend" then
      UI.ShowBeast(data.rec.beast)
    elseif data.kind == "bestzone" then
      UI.ShowZone(data.zone.zoneKey)
    elseif data.kind == "food" then
      ptab.feedSel = data.item.itemID
      UI.Refresh()
    end
  end)
  row:SetScript("OnEnter", function(self)
    local data = self.pmData
    if not (data and data.kind == "food" and GameTooltip) then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(data.item.name, 1, 1, 1)
    GameTooltip:AddLine(L.food_pick_tip, 0.8, 0.8, 0.8, true)
    if data.item.low then GameTooltip:AddLine(L.food_low_tip, 1, 0.82, 0, true) end
    GameTooltip:Show()
  end)
  row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
end

local STATE_COLOR = { ok = UI.COLOR.new, notlisted = UI.COLOR.unknown_state, level = UI.COLOR.unknown_state,
  tp = UI.COLOR.unknown_state, family = { 1, 0.35, 0.3 } }

local function initLearnRow(row, data)
  local entry, r = data.entry, data.rank
  row.teach:Hide()
  row.icon:SetIcon(entry.icon)
  row.icon:SetTint(entry.kind == "trainer" and UI.COLOR.trainer or UI.COLOR.maybe_new)
  row.name:SetText(string.format("%s %s", entry.name, string.format(L.rank_n, r.rank)))
  UI.SetColor(row.name, data.further and UI.COLOR.grey or UI.COLOR.normal)
  row.cost:SetText("")
  row.level:SetText(string.format(L.pet_level_req, tostring(r.level)))
  row.sub:SetWidth(490)
  local sub
  if entry.kind == "trainer" then
    sub = UI.Hex(UI.COLOR.trainer) .. L.trainer_label .. "|r"
  else
    local summary = r.summary
    if summary and summary.count > 0 and summary.best then
      local best = summary.best
      local tag = UI.RarityTag(best)
      sub = string.format(L.learn_teachers, summary.count) .. " · "
        .. string.format(L.learn_best, PM.BeastName(best) .. (tag and (" " .. tag) or ""), summary.zoneName or "?")
    else
      sub = UI.Hex(UI.COLOR.unknown_state) .. L.learn_no_source .. "|r"
    end
  end
  row.sub:SetText(sub)
  local canFind = entry.kind ~= "trainer" and r.summary and r.summary.count > 0
  row.find:SetShown(canFind and true or false)
end

local function initRecommendRow(row, data)
  local rec = data.rec
  row.teach:Hide()
  row.icon:SetIcon(rec.icon)
  row.icon:SetTint(rec.stretch and UI.COLOR.unknown_state or UI.COLOR.new)
  row.name:SetText(string.format("%s %s", rec.name, string.format(L.rank_n, rec.rank)))
  UI.SetColor(row.name, UI.COLOR.normal)
  row.cost:SetText("")
  row.level:SetText(string.format(L.pet_level_req, tostring(rec.level)))
  UI.SetColor(row.level, rec.stretch and UI.COLOR.unknown_state or UI.COLOR.normal)
  row.sub:SetWidth(490)
  local tag = UI.RarityTag(rec.beast)
  local sub = string.format(L.rec_where, PM.BeastName(rec.beast) .. (tag and (" " .. tag) or ""), rec.zoneName)
  if rec.stretch then sub = sub .. " · " .. UI.Hex(UI.COLOR.unknown_state) .. L.rec_stretch .. "|r" end
  row.sub:SetText(sub)
  row.find:Show()
end

local function initBestZoneRow(row, data)
  local zone = data.zone
  local parts = {}
  for _, item in ipairs(zone.items) do
    local text = string.format("%s %d", item.name, item.rank)
    parts[#parts + 1] = item.stretch and (UI.Hex(UI.COLOR.unknown_state) .. text .. "|r") or text
  end
  row.teach:Hide()
  row.icon:SetIcon(zone.items[1].icon)
  row.icon:SetTint(UI.COLOR.new)
  row.name:SetText(string.format("%s - %s", zone.zoneName,
    string.format(zone.count == 1 and L.bestzone_count_one or L.bestzone_count, zone.count)))
  UI.SetColor(row.name, UI.COLOR.normal)
  row.cost:SetText("")
  row.level:SetText("")
  row.sub:SetWidth(600)
  row.sub:SetText(table.concat(parts, ", "))
end

local function initRow(row, data)
  local isHeader = data.kind == "header" or data.kind == "text" or data.kind == "learnmore"
  row.sel:SetShown(data.kind == "food" and ptab.food and ptab.food.selected == data.item or false)
  row.icon:SetShown(not isHeader)
  row.name:SetShown(not isHeader)
  row.sub:SetShown(not isHeader)
  row.cost:SetShown(not isHeader)
  row.level:SetShown(not isHeader)
  row.headerText:SetShown(isHeader)
  row.find:Hide()
  if isHeader then
    row.teach:Hide()
    row.hl:SetShown((data.collapsible or data.kind == "learnmore") and true or false)
    local text = data.text
    if data.kind == "header" then
      text = (data.collapsed and "[+] " or "[-] ") .. text
      UI.SetColor(row.headerText, data.color or UI.COLOR.normal)
    elseif data.kind == "learnmore" then
      text = "      " .. (data.expanded and "[-] " or "[+] ") .. string.format(L.learn_more, data.count)
      UI.SetColor(row.headerText, UI.COLOR.grey)
    else
      UI.SetColor(row.headerText, UI.COLOR.normal)
    end
    row.headerText:SetText(text or "")
    return
  end
  row.hl:Show()
  row.sub:SetWidth(380)
  if data.kind == "learn" then
    initLearnRow(row, data)
    return
  end
  if data.kind == "recommend" then
    initRecommendRow(row, data)
    return
  end
  if data.kind == "bestzone" then
    initBestZoneRow(row, data)
    return
  end
  if data.kind == "food" then
    local item = data.item
    row.teach:Hide()
    row.icon:SetIcon(item.icon)
    row.icon:SetTint(item.low and UI.COLOR.unknown_state or UI.COLOR.new)
    row.name:SetText(string.format("%s x%d", item.name, item.count))
    UI.SetColor(row.name, item.low and UI.COLOR.grey or UI.COLOR.normal)
    row.sub:SetText(item.low and (UI.Hex(UI.COLOR.unknown_state) .. L.food_low .. "|r") or "")
    row.cost:SetText(item.level and string.format(L.food_ilvl, tostring(item.level)) or "")
    row.level:SetText("")
    return
  end
  local r = data.row
  local color = data.known and UI.COLOR.known or (STATE_COLOR[r.state] or UI.COLOR.unknown_state)
  row.icon:SetIcon(r.icon)
  row.icon:SetTint(color, data.known)
  local later = (not r.prominent and not data.known) and ("  |cff888888" .. L.pet_later .. "|r") or ""
  row.name:SetText(string.format("%s %s%s", r.name, string.format(L.rank_n, r.rank), later))
  UI.SetColor(row.name, r.prominent and UI.COLOR.normal or UI.COLOR.grey)
  row.sub:SetText(UI.Hex(color) .. r.reason .. "|r")
  row.cost:SetText(data.known and "" or string.format(L.pet_cost, r.costKnown and r.cost and tostring(r.cost) or "?"))
  row.level:SetText(data.known and "" or string.format(L.pet_level_req, r.level and tostring(r.level) or "?"))
  local canTeach = r.state == "ok" and r.inWindow and P.IsWindowOpen() and not PM.InCombat()
  row.teach:SetShown(canTeach and true or false)
end

-- ---------------------------------------------------------------------------------------------------------------
-- Refresh

local function refresh()
  local data = P.TeachList({ otherFamilies = uiFlag("petOtherFamilies") })
  data.learn = P.LearnList(data.info, { otherFamilies = uiFlag("petOtherFamilies") })
  if PM.Setting("teacherHint") then data.teacher = P.TeacherRanks() end
  if data.info.exists then
    local ref = P.Reference()
    local playerLevel = UnitLevel and UnitLevel("player") or nil
    if PM.IsSecret(playerLevel) or type(playerLevel) ~= "number" then playerLevel = nil end
    local zoneKey = PM.Search.CurrentZone()
    data.recs = PM.Search.Recommendations(ref, zoneKey, { petLevel = data.info.level, playerLevel = playerLevel })
    data.bestZones = PM.Search.BestZones(ref, { petLevel = data.info.level, playerLevel = playerLevel, zoneKey = zoneKey })
  end
  ptab.data = data
  ptab.food = data.info.exists and P.FoodList(data.info, ptab.feedSel) or nil
  ptab.showKnown:SetChecked(uiFlag("petShowKnown"))
  ptab.showOther:SetChecked(uiFlag("petOtherFamilies"))
  fillHeader(data)
  syncOverlays()

  -- fixed slots: A = open button (secure overlay) or the open-state text, B = feed button or its placeholder text,
  -- then a hint line of fixed height; nothing moves when the state changes
  local hasPet = data.info.exists
  ptab.openState:SetShown(hasPet and data.windowOpen and true or false)
  local hint = ""
  if hasPet then
    if data.windowOpen then
      if data.filterHidden then hint = UI.Hex(UI.COLOR.unknown_state) .. L.pet_filter_hint .. "|r" end
    else
      hint = UI.Hex(UI.COLOR.grey) .. L.pet_window_closed .. "|r"
    end
  end
  ptab.hint:SetText(hint)

  local entries = buildEntries(data)
  ptab.list.frame:SetShown(hasPet)
  ptab.filter:SetShown(hasPet)
  ptab.list:SetData(entries, true)
  ptab.entries = entries
end

local function build(panel)
  ptab.panel = panel
  ptab.modelBox = CreateFrame("Frame", nil, panel)
  ptab.modelBox:SetSize(120, 140)
  ptab.modelBox:SetPoint("TOPLEFT", 8, -6)
  ptab.modelBox.bg = UI.Solid(ptab.modelBox, "BACKGROUND", 0.04, 0.04, 0.05, 1)
  ptab.modelBox.bg:SetAllPoints()
  ptab.modelBox.border = UI.Border(ptab.modelBox, 1, "BORDER")
  ptab.modelBox.border:SetColor(0.45, 0.4, 0.3, 1)
  ptab.familyIcon = ptab.modelBox:CreateTexture(nil, "ARTWORK")
  ptab.familyIcon:SetSize(70, 70)
  ptab.familyIcon:SetPoint("CENTER", 0, 0)
  ptab.familyIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  ptab.model = UI.CreateModel and UI.CreateModel(ptab.modelBox) or nil

  ptab.name = UI.Text(panel, "GameFontNormal", 380)
  ptab.name:SetPoint("TOPLEFT", 146, -8)
  ptab.sub = UI.Text(panel, "GameFontHighlightSmall", 380)
  ptab.sub:SetPoint("TOPLEFT", 146, -28)
  ptab.xpBar = UI.ProgressBar(panel, 360, 12)
  ptab.xpBar:SetPoint("TOPLEFT", 146, -50)
  ptab.xpText = UI.Text(panel, "GameFontHighlightSmall", 380)
  ptab.xpText:SetPoint("TOPLEFT", 146, -66)
  ptab.happy = UI.Text(panel, "GameFontHighlightSmall", 190)
  ptab.happy:SetPoint("TOPLEFT", 146, -86)
  ptab.happy:SetWordWrap(false)
  -- raw happiness bar with three zones (Unhappy / Content / Happy) and ticks at 1/3 and 2/3
  ptab.moodBar = CreateFrame("Frame", nil, panel)
  ptab.moodBar:SetSize(MOOD_W, 10)
  ptab.moodBar:SetPoint("TOPLEFT", 342, -88)
  for i = 1, 3 do
    local zone = UI.Solid(ptab.moodBar, "BACKGROUND", HAPPY_COLOR[i][1], HAPPY_COLOR[i][2], HAPPY_COLOR[i][3], 0.25)
    zone:SetPoint("TOPLEFT", (i - 1) * MOOD_W / 3, 0)
    zone:SetSize(MOOD_W / 3, 10)
  end
  ptab.moodFill = UI.Solid(ptab.moodBar, "ARTWORK", 1, 1, 1, 1)
  ptab.moodFill:SetPoint("TOPLEFT", 0, -2)
  ptab.moodFill:SetHeight(6)
  for i = 1, 2 do
    local tick = UI.Solid(ptab.moodBar, "OVERLAY", 0, 0, 0, 0.9)
    tick:SetPoint("TOPLEFT", i * MOOD_W / 3 - 1, 0)
    tick:SetSize(2, 10)
  end
  ptab.moodBar.border = UI.Border(ptab.moodBar, 1, "OVERLAY")
  ptab.moodBar.border:SetColor(0.45, 0.4, 0.3, 1)
  ptab.moodHit = CreateFrame("Frame", nil, panel)
  ptab.moodHit:SetPoint("TOPLEFT", 146, -85)
  ptab.moodHit:SetSize(366, 14)
  UI.Tooltip(ptab.moodHit, UI.FillHappiness)
  ptab.feedHint = UI.Text(panel, "GameFontDisableSmall", 220, "CENTER")
  ptab.feedHint:SetPoint("TOPLEFT", 540, -40)
  ptab.feedHint:SetHeight(26)
  ptab.feedHint:SetJustifyV("MIDDLE")
  ptab.feedHint:SetText(L.food_feed_none)
  ptab.feedHint:Hide()
  ptab.loyalty = UI.Text(panel, "GameFontHighlightSmall", 380)
  ptab.loyalty:SetPoint("TOPLEFT", 146, -102)
  ptab.tp = UI.Text(panel, "GameFontHighlightSmall", 380)
  ptab.tp:SetPoint("TOPLEFT", 146, -118)
  ptab.tpHit = CreateFrame("Frame", nil, panel)
  ptab.tpHit:SetPoint("TOPLEFT", ptab.tp, "TOPLEFT", 0, 0)
  ptab.tpHit:SetSize(380, 14)
  UI.Tooltip(ptab.tpHit, function(tip)
    local raw = ptab.tpRaw or { "?", "?" }
    tip:AddLine(string.format(L.pet_tp_tip, raw[1], raw[2]), 1, 1, 1, true)
  end)

  ptab.none = UI.Text(panel, "GameFontNormal", 700)
  ptab.none:SetPoint("TOPLEFT", 12, -16)
  ptab.stabled = UI.Text(panel, "GameFontHighlightSmall", 700)
  ptab.stabled:SetPoint("TOPLEFT", 12, -50)

  -- slot A (open button overlay / this text), slot B (feed button overlay / feedHint), fixed hint line below
  ptab.openState = UI.Text(panel, "GameFontHighlightSmall", 330)
  ptab.openState:SetPoint("TOPLEFT", 540, -8)
  ptab.openState:SetHeight(26)
  ptab.openState:SetJustifyV("MIDDLE")
  ptab.openState:SetText(UI.Hex(UI.COLOR.new) .. L.pet_window_open .. "|r")
  ptab.openState:Hide()
  ptab.hint = UI.Text(panel, "GameFontHighlightSmall", 340)
  ptab.hint:SetPoint("TOPLEFT", 540, -72)
  ptab.hint:SetHeight(30)
  ptab.showKnown = UI.Check(panel, L.pet_show_known, function(checked)
    setUiFlag("petShowKnown", checked)
    UI.Refresh()
  end)
  ptab.showKnown:SetPoint("TOPLEFT", 536, -106)
  ptab.showOther = UI.Check(panel, L.pet_show_other, function(checked)
    setUiFlag("petOtherFamilies", checked)
    UI.Refresh()
  end)
  ptab.showOther:SetPoint("TOPLEFT", 536, -126)

  ptab.filter = UI.SearchBox(panel, 300, L.pet_filter_box)
  ptab.filter:SetPoint("TOPLEFT", 10, -HEADER_H)
  ptab.filter:HookScript("OnTextChanged", function(_, userInput)
    if userInput then PM.SafeCall(UI.Refresh) end
  end)
  ptab.list = UI.CreateList(panel, { extent = ROW_H, build = buildRow, init = initRow })
  ptab.list.frame:SetPoint("TOPLEFT", 4, -HEADER_H - 28)
  ptab.list.frame:SetSize(892, 482 - HEADER_H - 28 - 4)
end

UI.petTab = ptab

UI.RegisterTab("pet", { label = "tab_pet", build = build, refresh = refresh })
