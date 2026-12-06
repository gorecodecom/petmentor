-- PetMentor - Pet: the active pet (info from the pet APIs and the stable list), the list of ranks it can be taught
-- and the teaching call for the Beast Training window.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L
local K = PM.Knowledge

local P = {}
PM.Pet = P

local REFRESH_DELAY = 0.4

P.windowOpen = false

-- First return value of a protected call, or nil on error and for secret values.
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local res = { pcall(fn, ...) }
  if not res[1] then return nil end
  for i = 2, #res do
    if PM.IsSecret(res[i]) then res[i] = nil end
  end
  return res[2], res[3], res[4]
end

local function num(value)
  if type(value) == "number" then return value end
  return nil
end

-- Localized family name -> English data key.
local function familyKey(localized)
  if type(localized) ~= "string" or PM.IsSecret(localized) then return nil end
  local n = PM.Norm(localized)
  for key, fam in pairs(PM.Data.Families or {}) do
    if PM.Norm(key) == n or (fam.de and PM.Norm(fam.de) == n) then return key end
  end
  return nil
end

function P.HasPet()
  if not UnitExists then return false end
  local exists = call(UnitExists, "pet")
  return exists and true or false
end

-- Entries of the stable's active pet list (tables only).
function P.StableEntries()
  local list = {}
  if not (C_StableInfo and C_StableInfo.GetActivePetList) then return list end
  local pets = call(C_StableInfo.GetActivePetList)
  if type(pets) ~= "table" then return list end
  for _, entry in ipairs(pets) do
    if type(entry) == "table" then list[#list + 1] = entry end
  end
  return list
end

local function stableEntryFor(name, level)
  local best
  for _, entry in ipairs(P.StableEntries()) do
    if entry.name == name then
      if not best or entry.level == level then best = entry end
    end
  end
  return best
end

-- Everything the header needs. Missing APIs leave fields nil.
function P.Info()
  local info = { exists = P.HasPet() }
  if not info.exists then return info end
  info.name = call(UnitName, "pet")
  info.level = num(call(UnitLevel, "pet"))
  info.familyName = call(UnitCreatureFamily, "pet")
  info.familyKey = familyKey(info.familyName)
  local entry = info.name and stableEntryFor(info.name, info.level)
  info.stable = entry
  info.xp, info.xpMax = call(GetPetExperience)
  info.xp, info.xpMax = num(info.xp), num(info.xpMax)
  if not info.xp and entry then info.xp, info.xpMax = num(entry.experience), num(entry.experienceNeeded) end
  local total, spent
  if C_PetInfo and C_PetInfo.GetPetTrainingPoints then
    total, spent = call(C_PetInfo.GetPetTrainingPoints)
  elseif GetPetTrainingPoints then
    total, spent = call(GetPetTrainingPoints)
  end
  info.power = P.HappinessPower()
  info.tpTotal, info.tpSpent = num(total), num(spent)
  if info.tpTotal and info.tpSpent then info.tpFree = info.tpTotal - info.tpSpent end
  if entry then
    info.happiness = num(entry.happinessLevel)
    info.loyaltyName = type(entry.loyaltyName) == "string" and entry.loyaltyName or nil
    info.loyaltyLevel = num(entry.loyaltyLevel)
    info.displayID = num(entry.displayID)
    info.icon = entry.icon
    info.familyName = info.familyName or entry.familyName
    info.familyKey = info.familyKey or familyKey(entry.familyName)
    info.level = info.level or num(entry.level)
  end
  return info
end

-- Read-only check that the Beast Training window is really open: the Blizzard trainer frame when it exists,
-- otherwise the service list plus the trainer type. Does not trust the TRAINER_CLOSED event alone.
function P.IsWindowOpen()
  if not P.windowOpen then return false end
  local frame = _G.ClassTrainerFrame
  if type(frame) == "table" and frame.IsShown then
    local ok, shown = pcall(frame.IsShown, frame)
    if ok and not PM.IsSecret(shown) then return (shown and K.IsBeastWindow()) and true or false end
  end
  local n = GetNumTrainerServices and call(GetNumTrainerServices)
  return type(n) == "number" and n > 0 and K.IsBeastWindow()
end

-- Happiness power of the pet (raw value), nil when the client has no such power or hides it.
function P.HappinessPower()
  if not (UnitPower and UnitPowerMax) then return nil end
  local powerType = (Enum and Enum.PowerType and Enum.PowerType.Happiness) or 4
  local cur, max = num(call(UnitPower, "pet", powerType)), num(call(UnitPowerMax, "pet", powerType))
  if not cur or not max or max <= 0 then return nil end
  return { cur = cur, max = max, fraction = math.max(0, math.min(1, cur / max)) }
end

-- Classic zones: Unhappy below 1/3, Content below 2/3, Happy above (1 / 2 / 3 like the stable's happinessLevel).
function P.HappinessZone(fraction)
  if fraction < 1 / 3 then return 1 end
  if fraction < 2 / 3 then return 2 end
  return 3
end

local function allowedFamily(ab, key)
  if ab.kind == "trainer" then return true end
  for _, f in ipairs(ab.families or {}) do
    if f == key then return true end
  end
  return false
end

-- ---------------------------------------------------------------------------------------------------------------
-- Pet reference: the active pet, or the last one seen (stored per character), for "only what this pet can use"

local function lastPet()
  local t = PM.CharDB().lastPet
  if type(t) ~= "table" or type(t.familyKey) ~= "string" or type(t.known) ~= "table" then return nil end
  local known = {}
  for key, rank in pairs(t.known) do
    if type(key) == "string" and type(rank) == "number" then known[key] = rank end
  end
  return { familyKey = t.familyKey, known = known, name = type(t.name) == "string" and t.name or nil }
end

-- True when the pet's family can learn this rank and the pet does not know it (or a higher rank) yet.
function P.RankRelevant(key, rank, ref)
  local ab = PM.Data.Abilities and PM.Data.Abilities[key]
  if not ab or not ref then return false end
  if not allowedFamily(ab, ref.familyKey) then return false end
  return rank > ((ref.known and ref.known[key]) or 0)
end

-- Wild ranks the active pet's spellbook carries that the hunter has not learned (hunter status new or maybe_new):
-- { { key, name, rank }, ... } sorted by name and rank. The second result is false when this cannot be judged (no pet,
-- not a hunter, spellbook unreadable, learned state unknown for any wild ability the pet carries): "empty" then does not
-- mean "done".
function P.TeacherRanks()
  local list = {}
  if not PM.IsHunter() or not P.HasPet() or not K.HasState() or not K.PetKnownRanks() then return list, false end
  local book = K.ScanPetBook()
  if not book then return list, false end
  local sawWild, unknown = false, false
  for key, set in pairs(book) do
    local ab = PM.Data.Abilities and PM.Data.Abilities[key]
    if ab and ab.kind == "wild" then
      for rank in pairs(set) do
        local status = K.HunterStatus(key, rank)
        sawWild = true
        if status == "unknown_state" then unknown = true end
        if status == "new" or status == "maybe_new" then
          list[#list + 1] = { key = key, name = PM.AbilityName(key), rank = rank }
        end
      end
    end
  end
  table.sort(list, function(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return a.rank < b.rank
  end)
  return list, sawWild and not unknown
end

-- Hint sentence for a teacher list.
-- "Claw 5, Bite 3" for a teacher list.
function P.TeacherRankList(list)
  local parts = {}
  for _, t in ipairs(list) do parts[#parts + 1] = string.format("%s %d", t.name, t.rank) end
  return table.concat(parts, ", ")
end

function P.TeacherText(list)
  return string.format(#list == 1 and L.teacher_hint or L.teacher_hint_many, P.TeacherRankList(list))
end

-- { familyKey, known = { [key] = rank }, live, name } of the active pet; without a pet the last remembered one; nil when
-- there is none.
function P.Reference()
  local info = P.Info()
  if info.exists and info.familyKey then
    local known = K.PetKnownRanks()
    if not known then
      local last = lastPet()
      known = last and last.familyKey == info.familyKey and last.known or {}
    end
    return { familyKey = info.familyKey, known = known, live = true, name = info.name }
  end
  local last = lastPet()
  if last then
    last.live = false
    return last
  end
  return nil
end

-- Stores family and known ranks of the active pet in the character's SavedVariables (out of combat only).
function P.Remember()
  if PM.InCombat() or not P.HasPet() then return end
  local info = P.Info()
  if not info.familyKey then return end
  local known = K.PetKnownRanks()
  local previous = lastPet()
  if not known then known = previous and previous.familyKey == info.familyKey and previous.known or {} end
  PM.CharDB().lastPet = { familyKey = info.familyKey, known = known, name = info.name, at = time() }
end

local rememberPending = false

function P.RememberSoon()
  if rememberPending then return end
  rememberPending = true
  PM.After(1, function()
    rememberPending = false
    P.Remember()
  end)
end

-- Reason texts are built here so the UI only prints them.
local function classify(row, info)
  if not row.familyOk then
    row.state, row.reason = "family", L.pet_state_family
  elseif info.level and row.level and info.level < row.level then
    row.state, row.reason = "level", string.format(L.pet_state_level, row.level)
  elseif row.cost and info.tpFree and info.tpFree < row.cost then
    row.state, row.reason = "tp", string.format(L.pet_state_tp, row.cost, info.tpFree)
  else
    row.state, row.reason = "ok", L.pet_state_ok
  end
end

-- opts.otherFamilies: also list abilities the pet's family cannot learn (state "family").
-- Returns { info, teach = {rows of every rank to teach, each with its state and reason}, ok, blocked (the same rows split
-- by state), known = {rows}, bookOk, windowOpen, filterHidden }. State is "ok", "notlisted" (window open but the rank is not
-- listed), "level", "tp" or "family".
function P.TeachList(opts)
  opts = opts or {}
  local info = P.Info()
  local result = { info = info, teach = {}, ok = {}, blocked = {}, known = {}, bookOk = false, windowOpen = P.IsWindowOpen() }
  if not info.exists then return result end
  local petKnown = K.PetKnownRanks()
  result.bookOk = petKnown ~= nil
  petKnown = petKnown or {}
  local windowRows = {}
  if result.windowOpen then
    for _, row in ipairs(K.BeastWindowRows()) do
      if row.key and row.rank then windowRows[row.key .. ":" .. row.rank] = row end
    end
    result.filterHidden = K.TrainerHidesAvailable()
  end

  local keys = {}
  for key in pairs(PM.Data.Abilities or {}) do keys[#keys + 1] = key end
  table.sort(keys, function(a, b)
    local aa, bb = PM.Data.Abilities[a], PM.Data.Abilities[b]
    if aa.kind ~= bb.kind then return aa.kind == "wild" end
    return PM.AbilityName(a) < PM.AbilityName(b)
  end)

  for _, key in ipairs(keys) do
    local ab = PM.Data.Abilities[key]
    local familyOk = allowedFamily(ab, info.familyKey)
    if familyOk or opts.otherFamilies then
      local hunterMax = K.MaxRank(key)
      local petMax = petKnown[key] or 0
      for rank = 1, hunterMax do
        local r = ab.ranks[rank]
        if r and rank >= petMax then
          local win = windowRows[key .. ":" .. rank]
          local cached = K.CachedCost(key, rank)
          local row = {
            key = key, rank = rank, name = PM.AbilityName(key), icon = ab.icon, familyOk = familyOk,
            cost = (win and win.cost) or (cached and cached.tp) or (r.tp ~= nil and ab.kind == "trainer" and r.tp) or nil,
            costKnown = (win and win.cost ~= nil) or (cached ~= nil and cached.tp ~= nil) or (ab.kind == "trainer"),
            level = (win and win.level) or (cached and cached.level) or r.level,
            inWindow = win ~= nil, prominent = rank == petMax + 1,
          }
          if rank == petMax then
            row.state, row.reason = "known", L.pet_state_known
            result.known[#result.known + 1] = row
          else
            classify(row, info)
            if row.state == "ok" and result.windowOpen and not row.inWindow then
              row.state, row.reason = "notlisted", L.pet_state_notlisted
            end
            result.teach[#result.teach + 1] = row
            if row.state == "ok" then
              result.ok[#result.ok + 1] = row
            else
              result.blocked[#result.blocked + 1] = row
            end
          end
        end
      end
    end
  end
  return result
end

-- ---------------------------------------------------------------------------------------------------------------
-- Still to learn: ranks the pet's family can learn that the hunter has not learned yet

-- Returns { unknownState = bool, entries = { { key, name, icon, kind, ranks = { { rank, level, summary } } } } }.
-- The first rank of an entry is the next unlearned rank. summary is S.TeacherSummary for beast-taught abilities.
function P.LearnList(info, opts)
  opts = opts or {}
  local result = { entries = {}, unknownState = not K.HasState() }
  if not info.exists or result.unknownState then return result end
  local keys = {}
  for key in pairs(PM.Data.Abilities or {}) do keys[#keys + 1] = key end
  table.sort(keys, function(a, b)
    local aa, bb = PM.Data.Abilities[a], PM.Data.Abilities[b]
    if aa.kind ~= bb.kind then return aa.kind == "wild" end
    return PM.AbilityName(a) < PM.AbilityName(b)
  end)
  for _, key in ipairs(keys) do
    local ab = PM.Data.Abilities[key]
    if allowedFamily(ab, info.familyKey) or opts.otherFamilies then
      local hunterMax = K.MaxRank(key)
      if hunterMax < #ab.ranks then
        local entry = { key = key, name = PM.AbilityName(key), icon = ab.icon, kind = ab.kind, ranks = {} }
        for rank = hunterMax + 1, #ab.ranks do
          entry.ranks[#entry.ranks + 1] = {
            rank = rank, level = ab.ranks[rank].level, tp = ab.ranks[rank].tp,
            summary = ab.kind == "wild" and PM.Search.TeacherSummary(key, rank) or nil,
          }
        end
        result.entries[#result.entries + 1] = entry
      end
    end
  end
  return result
end

-- ---------------------------------------------------------------------------------------------------------------
-- Diet and food in the bags

-- Food types 1-8 (Meat ... Raw Fish); type t is bit 2^(t-1) of the family's PetFoodMask.
local FOOD_TYPES = 8
local FOOD_LOW_GAP = 10

function P.FoodTypeName(t)
  return L["food_type_" .. t]
end

local function maskTypes(mask)
  local types = {}
  for t = 1, FOOD_TYPES do
    if math.floor(mask / 2 ^ (t - 1)) % 2 == 1 then types[#types + 1] = t end
  end
  return types
end

local function foodTypeFromText(text)
  local n = PM.Norm(text)
  for t = 1, FOOD_TYPES do
    for _, locale in pairs(PM.Locales or {}) do
      if locale["food_type_" .. t] and PM.Norm(locale["food_type_" .. t]) == n then return t end
    end
  end
  return nil
end

-- { types = { food type }, source = "runtime" | "mask" | nil, words = { unrecognized runtime entries } }.
-- C_StableInfo.GetStablePetFoodTypes(slotID) wins when its entries can be mapped, else the family's mask.
function P.Diet(info)
  local diet = { types = {}, words = {} }
  if C_StableInfo and C_StableInfo.GetStablePetFoodTypes and info.stable and info.stable.slotID then
    local res = call(C_StableInfo.GetStablePetFoodTypes, info.stable.slotID)
    if type(res) == "table" then
      local seen = {}
      for _, entry in pairs(res) do
        local t
        if type(entry) == "number" and entry >= 1 and entry <= FOOD_TYPES then
          t = entry
        elseif type(entry) == "string" and not PM.IsSecret(entry) then
          t = foodTypeFromText(entry)
          if not t then diet.words[#diet.words + 1] = entry end
        end
        if t and not seen[t] then
          seen[t] = true
          diet.types[#diet.types + 1] = t
        end
      end
      table.sort(diet.types)
    end
  end
  if #diet.types > 0 then
    diet.source = "runtime"
    return diet
  end
  local masks = PM.Data.PetFood and PM.Data.PetFood.mask
  local mask = masks and info.familyKey and masks[info.familyKey]
  if type(mask) == "number" then
    diet.types = maskTypes(mask)
    diet.source = "mask"
  end
  return diet
end

function P.DietText(diet)
  local names = {}
  for _, t in ipairs(diet.types) do names[#names + 1] = P.FoodTypeName(t) end
  for _, w in ipairs(diet.words) do names[#names + 1] = w end
  return table.concat(names, ", ")
end

local function bagSlotItem(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    local ok, data = pcall(C_Container.GetContainerItemInfo, bag, slot)
    if ok and type(data) == "table" then
      return num(data.itemID), num(data.stackCount) or 1, data.iconFileID, type(data.itemName) == "string" and data.itemName or nil
    end
    return nil
  end
  if GetContainerItemInfo then
    local res = { pcall(GetContainerItemInfo, bag, slot) }
    if res[1] and type(res[2]) ~= "table" then return num(res[11]), num(res[3]) or 1, res[2], nil end
  end
  return nil
end

local function itemNameAndLevel(itemID)
  local getInfo = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not getInfo then return nil, nil end
  local res = { pcall(getInfo, itemID) }
  if not res[1] then return nil, nil end
  local name, level = res[2], res[5]
  if type(name) ~= "string" or PM.IsSecret(name) then name = nil end
  if type(level) ~= "number" or PM.IsSecret(level) then level = nil end
  return name, level
end

-- Food of the diet in bags 0-4, one entry per item id: { itemID, name, icon, count, level, bag, slot, low }.
-- Sorted by item level, highest first. `low` marks food far below the pet's level (Classic rule, unverified).
function P.FoodInBags(info, diet)
  local list = {}
  local items = PM.Data.PetFood and PM.Data.PetFood.items
  if not items or #diet.types == 0 then return list end
  local wanted = {}
  for _, t in ipairs(diet.types) do wanted[t] = true end
  local numSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  if not numSlots then return list end
  local byItem = {}
  for bag = 0, NUM_BAG_SLOTS or 4 do
    local slots = num(call(numSlots, bag)) or 0
    for slot = 1, slots do
      local itemID, count, icon, name = bagSlotItem(bag, slot)
      if itemID and wanted[items[itemID]] then
        local entry = byItem[itemID]
        if entry then
          entry.count = entry.count + count
        else
          local infoName, level = itemNameAndLevel(itemID)
          entry = { itemID = itemID, name = name or infoName or ("#" .. itemID), icon = icon, count = count, level = level,
            bag = bag, slot = slot }
          entry.low = level ~= nil and info.level ~= nil and info.level - level >= FOOD_LOW_GAP
          byItem[itemID] = entry
          list[#list + 1] = entry
        end
      end
    end
  end
  table.sort(list, function(a, b)
    if (a.level or -1) ~= (b.level or -1) then return (a.level or -1) > (b.level or -1) end
    return a.name < b.name
  end)
  return list
end

-- Diet, food list and the item the Feed button uses (preferredID when still in the bags, else the best non-low food).
function P.FoodList(info, preferredID)
  local diet = P.Diet(info)
  local items = P.FoodInBags(info, diet)
  local selected
  for _, item in ipairs(items) do
    if item.itemID == preferredID then selected = item end
  end
  if not selected then
    for _, item in ipairs(items) do
      if not item.low then
        selected = item
        break
      end
    end
    selected = selected or items[1]
  end
  return { diet = diet, items = items, selected = selected }
end

-- "/cast Feed Pet" followed by "/use <bag> <slot>" for the item.
function P.FeedMacro(item)
  local name = "Feed Pet"
  if C_Spell and C_Spell.GetSpellName then
    local n = call(C_Spell.GetSpellName, 6991)
    if type(n) == "string" and n ~= "" then name = n end
  end
  return string.format("/cast %s\n/use %d %d", name, item.bag, item.slot)
end

-- ---------------------------------------------------------------------------------------------------------------
-- Teaching

-- The game blocks BuyTrainerService from addons in the Beast Training window, and selecting a row through Blizzard's
-- trainer code would taint its Train button. PetMentor therefore never touches that window: it only reads which list
-- button shows the service and lays its own click-through marker over it; the player clicks the row and Train.
local marker, marked
local MARK_INTERVAL = 0.2

-- The visible list button of the open trainer window that shows service `index`, or nil (scrolled away or unknown).
local function serviceButton(index)
  local frame = _G.ClassTrainerFrame
  local box = type(frame) == "table" and frame.ScrollBox
  if type(box) ~= "table" or type(box.FindFrameByPredicate) ~= "function" then return nil end
  local ok, button = pcall(box.FindFrameByPredicate, box, function(button, data)
    if data == nil and type(button) == "table" and button.GetElementData then data = button:GetElementData() end
    return type(data) == "table" and data.skillIndex == index
  end)
  if not ok or type(button) ~= "table" or not button.IsVisible then return nil end
  local okShown, shown = pcall(button.IsVisible, button)
  if not okShown or PM.IsSecret(shown) or not shown then return nil end
  return button
end

local function placeMarker()
  if not marked or not P.windowOpen then
    marked = nil
    marker:Hide()
    return
  end
  local button = serviceButton(marked.index)
  marker:ClearAllPoints()
  if button then
    marker:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
    marker:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)
    marker.glow:Show()
  else
    marker.glow:Hide()
  end
end

local function ensureMarker()
  if marker then return marker end
  marker = CreateFrame("Frame", nil, UIParent)
  marker:SetFrameStrata("DIALOG")
  marker:EnableMouse(false)
  marker.glow = marker:CreateTexture(nil, "OVERLAY")
  marker.glow:SetAllPoints()
  marker.glow:SetTexture("Interface\\Buttons\\UI-Listbox-Highlight2")
  marker.glow:SetBlendMode("ADD")
  marker.glow:SetVertexColor(1, 0.82, 0, 0.8)
  local elapsed = 0
  marker:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + (dt or 0)
    if elapsed < MARK_INTERVAL then return end
    elapsed = 0
    PM.SafeCall(placeMarker)
  end)
  marker:Hide()
  return marker
end

-- The service index currently marked, or nil.
function P.MarkedIndex()
  return marked and marked.index or nil
end

function P.ClearMark()
  marked = nil
  if marker then marker:Hide() end
end

-- Re-resolves the marked rank after the window's list changed; clears the mark once the rank is gone (taught).
function P.RefreshMark()
  if not marked then return end
  local index = P.windowOpen and K.FindService(marked.key, marked.rank)
  if not index then
    P.ClearMark()
    return
  end
  marked.index = index
end

-- Marks rank `rank` of ability `key` in the open Beast Training window for the player to select and train there.
-- The service row is looked up by name and rank at click time. Returns true and a localized hint, or false and a
-- localized reason.
function P.Select(key, rank)
  if PM.InCombat() then return false, L.pet_teach_combat end
  if not P.IsWindowOpen() then return false, L.pet_teach_closed end
  local index, row = K.FindService(key, rank)
  if not index then return false, L.pet_teach_missing end
  local info = P.Info()
  if info.level and row.level and info.level < row.level then
    return false, string.format(L.pet_state_level, row.level)
  end
  if info.tpFree and row.cost and info.tpFree < row.cost then
    return false, string.format(L.pet_state_tp, row.cost, info.tpFree)
  end
  marked = { key = key, rank = rank, index = index }
  ensureMarker():Show()
  placeMarker()
  local train = type(TRAIN) == "string" and TRAIN or L.pet_train_fallback
  local fmt = serviceButton(index) and L.pet_select_marked or L.pet_select_scroll
  return true, string.format(fmt, PM.AbilityName(key), rank, train)
end

-- ---------------------------------------------------------------------------------------------------------------
-- Refresh and events

local pending, dirty = false, false

function P.RequestRefresh()
  if pending then return end
  pending = true
  PM.After(REFRESH_DELAY, function()
    pending = false
    if PM.InCombat() then
      dirty = true
      return
    end
    local UI = PM.UI
    if UI and UI.IsShown() and UI.state.tab == "pet" then UI.Refresh() end
  end)
end

local polling = false

function P.CloseWindow(reason)
  P.windowOpen = false
  P.ClearMark()
  P.lastClosed, P.lastClosedReason = time(), reason
  PM.Fire("UI_CHANGED")
  P.RequestRefresh()
end

-- While the window is believed open, checks once a second that it really is (TRAINER_CLOSED may not arrive).
local function poll()
  polling = false
  if not P.windowOpen then return end
  if not P.IsWindowOpen() then
    P.CloseWindow("poll")
    return
  end
  P.StartPoll()
end

function P.StartPoll()
  if polling then return end
  polling = true
  PM.After(1, poll)
end

local function onTrainerShow()
  if K.IsBeastWindow() then
    P.windowOpen = true
    P.lastShow = time()
    P.StartPoll()
    if PM.Setting("petTabOnTrainer") and PM.IsHunter() and PM.UI then PM.UI.Open("pet") end
    PM.Fire("UI_CHANGED")
    P.RequestRefresh()
  end
end

PM.RegisterEvent("TRAINER_SHOW", function()
  onTrainerShow()
  -- the trainer type may not be answered yet in the same frame
  PM.After(0.3, function()
    if not P.windowOpen then onTrainerShow() end
  end)
end)
PM.RegisterEvent("TRAINER_CLOSED", function() P.CloseWindow("event") end)
for _, event in ipairs({ "UNIT_PET", "PET_BAR_UPDATE", "UNIT_PET_EXPERIENCE", "PET_UI_UPDATE", "TRAINER_UPDATE", "SPELLS_CHANGED",
  "BAG_UPDATE_DELAYED" }) do
  PM.RegisterEvent(event, function()
    P.RequestRefresh()
    if event == "TRAINER_UPDATE" then PM.SafeCall(P.RefreshMark) end
    if event == "UNIT_PET" or event == "PET_BAR_UPDATE" or event == "SPELLS_CHANGED" then P.RememberSoon() end
  end)
end
PM.On("PLAYER_LOGIN", function() PM.After(4, P.Remember) end)
for _, event in ipairs({ "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT" }) do
  PM.RegisterEvent(event, function(_, unit)
    if unit == "pet" then P.RequestRefresh() end
  end)
end
PM.RegisterEvent("PLAYER_REGEN_ENABLED", function()
  if dirty then
    dirty = false
    P.RequestRefresh()
  end
end)
