-- PetMentor - /petmentor debug: collects what the client reports about every API PetMentor could read the learned
-- state from, into one copyable text. Nothing is changed in the game.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L

local D = {}
PM.Debug = D

local MAX_SNAPSHOT = 20000

local CANDIDATE_APIS = {
  "GetNumCrafts", "GetCraftInfo", "GetCraftDisplaySkillLine", "GetCraftName", "GetCraftItemLink",
  "C_SpellBook.HasPetSpells", "C_SpellBook.GetSpellBookItemInfo", "C_SpellBook.GetNumSpellBookSkillLines",
  "HasPetSpells", "GetSpellBookItemName", "IsPlayerSpell", "IsSpellKnown", "C_Spell.GetSpellSubtext",
  "GetNumTrainerServices", "GetTrainerServiceInfo", "C_StableInfo.GetActivePetList", "GetStablePetInfo",
  "C_Map.GetWorldPosFromMapPos", "C_Map.GetMapWorldSize", "C_Minimap.GetViewRadius", "UnitPosition",
  "issecretvalue",
}

local KEY_SPELLS = { { 5149, "Beast Training" }, { 1462, "Beast Lore" }, { 1515, "Tame Beast" } }

local function resolve(path)
  local obj = _G
  for part in path:gmatch("[^%.]+") do
    if type(obj) ~= "table" then return nil end
    obj = obj[part]
  end
  return obj
end

local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then
    local ok, name = pcall(C_Spell.GetSpellName, id)
    if ok and name then return PM.Str(name) end
  end
  return "?"
end

local function joinValues(...)
  local parts = {}
  for i = 1, select("#", ...) do parts[i] = PM.Str((select(i, ...))) end
  return table.concat(parts, " | ")
end

-- ---------------------------------------------------------------------------------------------------------------
-- Sections: each gets the line collector add(text)

local sections = {}

function sections.env(add)
  local version, build, _, toc = "?", "?", "?", "?"
  if GetBuildInfo then version, build, _, toc = GetBuildInfo() end
  add(string.format("PetMentor %s, Interface (toc) %s", PM.version, PM.Str(toc)))
  add(string.format("Client: %s build %s, locale %s", PM.Str(version), PM.Str(build), PM.locale))
  local class = UnitClass and select(2, UnitClass("player"))
  local faction = UnitFactionGroup and UnitFactionGroup("player")
  add(string.format("Character: class %s, level %s, faction %s", PM.Str(class), PM.Str(UnitLevel and UnitLevel("player")),
    PM.Str(faction)))
  add(string.format("Data build %s, generated %s", PM.Data.Meta and PM.Data.Meta.build or "?",
    PM.Data.Meta and PM.Data.Meta.generated or "?"))
  add(string.format("SavedVariables: account %s, character %s", PM.svStatus.db, PM.svStatus.char))
end

function sections.api(add)
  add("== " .. L.dbg_apis .. " ==")
  local parts = {}
  for _, path in ipairs(CANDIDATE_APIS) do
    parts[#parts + 1] = path .. "=" .. (resolve(path) ~= nil and "yes" or "NO")
  end
  add(table.concat(parts, "; "))
  add("== " .. L.dbg_spells .. " ==")
  for _, s in ipairs(KEY_SPELLS) do
    local known = IsPlayerSpell and PM.Str(IsPlayerSpell(s[1])) or "n/a"
    add(string.format("%d %s (client name: %s): IsPlayerSpell=%s", s[1], s[2], spellName(s[1]), known))
  end
end

-- Learn spells of every ability rank: IsPlayerSpell result per rank, like "Claw r1:2980=yes ...".
function sections.learn(add)
  add("== " .. L.dbg_learn .. " ==")
  local known = IsPlayerSpell and IsPlayerSpell(5149)
  add(string.format("Beast Training spell 5149 known: %s; merge mismatches: %d", PM.Str(known), #PM.Knowledge.learnMismatches))
  local keys = {}
  for key in pairs(PM.Data.Abilities) do keys[#keys + 1] = key end
  table.sort(keys, function(a, b)
    local aa, bb = PM.Data.Abilities[a], PM.Data.Abilities[b]
    if aa.kind ~= bb.kind then return aa.kind == "wild" end
    if aa.kind == "trainer" then return aa.order < bb.order end
    return a < b
  end)
  for _, key in ipairs(keys) do
    local ab = PM.Data.Abilities[key]
    local parts = {}
    for rank, r in ipairs(ab.ranks) do
      local state = "n/a"
      if r.learnSpellId == nil then
        state = "noid"
      elseif IsPlayerSpell then
        local ok, value = pcall(IsPlayerSpell, r.learnSpellId)
        state = ok and (PM.IsSecret(value) and "secret" or (value and "yes" or "no")) or "error"
      end
      parts[#parts + 1] = string.format("r%d:%s=%s", rank, PM.Str(r.learnSpellId or "-"), state)
    end
    local first = ab.ranks[1] and ab.ranks[1].learnSpellId
    add(string.format("%s [%s, client name %s] %s", key, ab.kind, first and spellName(first) or "-", table.concat(parts, " ")))
  end
end

function sections.craft(add)
  add("== " .. L.dbg_craft .. " ==")
  if not GetNumCrafts then
    add("GetNumCrafts missing")
    return
  end
  local num = GetNumCrafts()
  add(string.format("GetNumCrafts=%s, skill line=%s, name=%s", PM.Str(num),
    PM.Str(GetCraftDisplaySkillLine and GetCraftDisplaySkillLine()), PM.Str(GetCraftName and GetCraftName())))
  if type(num) ~= "number" or num == 0 then
    add(L.dbg_craft_closed)
    return
  end
  for i = 1, num do
    local name, sub, craftType, available, expanded, tp, req = GetCraftInfo(i)
    local link = GetCraftItemLink and GetCraftItemLink(i)
    add(string.format("%d | %s | %s | %s | avail %s | exp %s | tp %s | req %s | %s", i, PM.Str(name), PM.Str(sub),
      PM.Str(craftType), PM.Str(available), PM.Str(expanded), PM.Str(tp), PM.Str(req), PM.Str(link)))
  end
end

function sections.pet(add)
  add("== " .. L.dbg_pet .. " ==")
  local num = PM.Knowledge.PetSpellCount()
  add("pet spell count: " .. PM.Str(num))
  if not num or num == 0 then
    add(L.dbg_pet_none)
    return
  end
  for i = 1, num do
    local name, sub, spellId, itemType = PM.Knowledge.ReadPetItem(i)
    if name == nil then break end
    local subtext = "-"
    if spellId and C_Spell and C_Spell.GetSpellSubtext then
      local ok, text = pcall(C_Spell.GetSpellSubtext, spellId)
      subtext = ok and PM.Str(text) or "error"
    end
    local skip = PM.Knowledge.PetSpellSkipReason(name, sub ~= "" and sub or subtext, spellId)
    add(string.format("%d | %s | %s | type %s | id %s | subtext %s%s", i, PM.Str(name), PM.Str(sub), PM.Str(itemType),
      PM.Str(spellId), subtext, skip and (" | skipped: " .. skip) or ""))
  end
end

function sections.book(add)
  add("== " .. L.dbg_book .. " ==")
  local lines = PM.Knowledge.PlayerBookLines()
  local names = {}
  for _, l in ipairs(lines) do names[#names + 1] = string.format("%s (%d-%d)", PM.Str(l.name), l.first, l.last) end
  add("skill lines: " .. (#names > 0 and table.concat(names, "; ") or "none/API missing"))
  local total, matches = 0, {}
  local ranges = {}
  for _, l in ipairs(lines) do ranges[#ranges + 1] = { l.first, l.last } end
  if #ranges == 0 and GetSpellBookItemName then ranges[1] = { 1, 400 } end
  for _, range in ipairs(ranges) do
    for i = range[1], range[2] do
      local name, sub, spellId = PM.Knowledge.ReadPlayerItem(i)
      if name == nil then break end
      total = total + 1
      if not PM.IsSecret(name) and PM.Knowledge.MatchKey(name) then
        matches[#matches + 1] = string.format("%d | %s | %s | id %s", i, PM.Str(name), PM.Str(sub), PM.Str(spellId))
      end
    end
  end
  add(string.format("spellbook entries: %d, entries matching a pet ability name: %d", total, #matches))
  for _, m in ipairs(matches) do add(m) end
end

function sections.trainer(add)
  add("== " .. L.dbg_trainer .. " ==")
  do
    local frame = _G.ClassTrainerFrame
    local shown = "no frame"
    if type(frame) == "table" and frame.IsShown then
      local ok, value = pcall(frame.IsShown, frame)
      shown = ok and PM.Str(value) or "error"
    end
    local open = "?"
    if PM.Pet then
      local ok, value = pcall(PM.Pet.IsWindowOpen)
      open = ok and PM.Str(value) or "error"
    end
    add(string.format("PetMentor window state: windowOpen=%s, verified open=%s, ClassTrainerFrame shown=%s, last TRAINER_SHOW=%s, last close=%s (%s)",
      PM.Str(PM.Pet and PM.Pet.windowOpen), open, shown, PM.Pet and PM.Pet.lastShow and PM.FormatTime(PM.Pet.lastShow) or "-",
      PM.Pet and PM.Pet.lastClosed and PM.FormatTime(PM.Pet.lastClosed) or "-", PM.Str(PM.Pet and PM.Pet.lastClosedReason)))
  end
  if not (GetNumTrainerServices and GetTrainerServiceInfo) then
    add("trainer API missing")
    return
  end
  local num = GetNumTrainerServices()
  add("GetNumTrainerServices=" .. PM.Str(num))
  if type(num) ~= "number" or num == 0 then
    add(L.dbg_trainer_closed)
    return
  end
  if C_Trainer and C_Trainer.GetTrainerType then
    add("C_Trainer.GetTrainerType=" .. joinValues(pcall(C_Trainer.GetTrainerType)))
  end
  for i = 1, num do
    add(i .. " | " .. joinValues(GetTrainerServiceInfo(i)))
    -- Per-row details for the planned pet training tab; every call is optional and pcall-protected.
    local extra = {}
    local function probe(label, fn, ...)
      if type(fn) ~= "function" then return end
      local res = { pcall(fn, ...) }
      if res[1] then
        local parts = {}
        for j = 2, #res do parts[#parts + 1] = PM.Str(res[j]) end
        extra[#extra + 1] = label .. "=" .. table.concat(parts, "/")
      end
    end
    probe("cost", GetTrainerServiceCost, i)
    probe("lvl", GetTrainerServiceLevelReq, i)
    probe("skill", GetTrainerServiceSkillLine, i)
    probe("skillReq", GetTrainerServiceSkillReq, i)
    probe("abilReqs", GetTrainerServiceNumAbilityReq, i)
    probe("link", GetTrainerServiceItemLink, i)
    if C_TooltipInfo and C_TooltipInfo.GetTrainerService then
      local ok, data = pcall(C_TooltipInfo.GetTrainerService, i)
      if ok and type(data) == "table" then
        extra[#extra + 1] = "tipId=" .. PM.Str(data.id) .. " tipType=" .. PM.Str(data.type)
      end
    end
    local okDesc, desc = pcall(GetTrainerServiceDescription or function() end, i)
    if okDesc and type(desc) == "string" and not PM.IsSecret(desc) then
      extra[#extra + 1] = "desc=" .. desc:gsub("[\r\n]+", " "):sub(1, 80)
    end
    add("    " .. table.concat(extra, "; "))
  end
end

function sections.petinfo(add)
  add("== Pet ==")
  local function probe(label, fn, ...)
    if type(fn) ~= "function" then
      add(label .. ": missing")
      return
    end
    add(label .. ": " .. joinValues(pcall(fn, ...)))
  end
  probe("UnitName(pet)", UnitName, "pet")
  probe("UnitLevel(pet)", UnitLevel, "pet")
  probe("UnitCreatureFamily(pet)", UnitCreatureFamily, "pet")
  probe("GetPetExperience", GetPetExperience)
  probe("GetPetHappiness", GetPetHappiness)
  probe("GetPetLoyalty", GetPetLoyalty)
  probe("GetPetTrainingPoints", GetPetTrainingPoints)
  probe("C_PetInfo.GetPetTrainingPoints", C_PetInfo and C_PetInfo.GetPetTrainingPoints)
  probe("GetPetFoodTypes", GetPetFoodTypes)
  probe("HasPetUI", HasPetUI)
  local powerType = (Enum and Enum.PowerType and Enum.PowerType.Happiness) or 4
  probe("UnitPower(pet, happiness " .. powerType .. ")", UnitPower, "pet", powerType)
  probe("UnitPowerMax(pet, happiness " .. powerType .. ")", UnitPowerMax, "pet", powerType)
  if C_StableInfo and C_StableInfo.GetActivePetList then
    local ok, list = pcall(C_StableInfo.GetActivePetList)
    if ok and type(list) == "table" then
      for i, pet in ipairs(list) do
        if type(pet) == "table" and pet.slotID then
          probe("C_StableInfo.GetStablePetFoodTypes(" .. PM.Str(pet.slotID) .. ") [entry " .. i .. "]",
            C_StableInfo.GetStablePetFoodTypes, pet.slotID)
          local okFood, food = pcall(C_StableInfo.GetStablePetFoodTypes or function() end, pet.slotID)
          if okFood and type(food) == "table" then
            local parts = {}
            for k, v in pairs(food) do parts[#parts + 1] = PM.Str(k) .. "=" .. PM.Str(v) end
            table.sort(parts)
            add("  food types table: {" .. table.concat(parts, ", ") .. "}")
          end
        end
      end
    end
  end
  if PM.Pet then
    local ok, info = pcall(PM.Pet.Info)
    if ok and type(info) == "table" then
      local okDiet, diet = pcall(PM.Pet.Diet, info)
      if okDiet then
        add(string.format("PetMentor diet: family key %s, source %s, %s", PM.Str(info.familyKey), PM.Str(diet.source),
          PM.Pet.DietText(diet)))
      end
    end
  end
  if PM.PetAlerts and PM.PetAlerts.HungerDebug then
    local ok, line = pcall(PM.PetAlerts.HungerDebug)
    if ok then add(line) end
  end
end

-- Formats a value for the dump; tables are expanded up to a depth, number lists under "...bilit..." keys get spell names.
local function fmt(value, depth, key)
  if type(value) ~= "table" then
    if type(value) == "number" and type(key) == "string" and key:lower():find("abilit", 1, true) then
      return string.format("%s(%s)", PM.Str(value), spellName(value))
    end
    return PM.Str(value)
  end
  if depth <= 0 then return "{...}" end
  local keys = {}
  for k in pairs(value) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b)
    if type(a) == type(b) and (type(a) == "number" or type(a) == "string") then return a < b end
    return tostring(a) < tostring(b)
  end)
  local parts = {}
  for i, k in ipairs(keys) do
    if i > 40 then
      parts[#parts + 1] = "..."
      break
    end
    local childKey = type(k) == "string" and k or key
    local label = type(k) == "number" and "" or (PM.Str(k) .. "=")
    parts[#parts + 1] = label .. fmt(value[k], depth - 1, childKey)
  end
  return "{" .. table.concat(parts, ", ") .. "}"
end

function sections.stable(add)
  add("== " .. L.dbg_stable .. " ==")
  if C_StableInfo and C_StableInfo.GetActivePetList then
    local ok, list = pcall(C_StableInfo.GetActivePetList)
    if ok and type(list) == "table" then
      for i, pet in ipairs(list) do
        add(i .. " | " .. fmt(pet, 4))
      end
      add("entries: " .. #list)
    else
      add("GetActivePetList failed: " .. PM.Str(list))
    end
  else
    add("C_StableInfo.GetActivePetList missing")
  end
  if GetStablePetInfo then
    for i = 1, 5 do
      local ok, a, b, c, d, e = pcall(GetStablePetInfo, i)
      if ok and a then add("GetStablePetInfo(" .. i .. ") = " .. joinValues(a, b, c, d, e)) end
    end
  end
end

-- Scans _G for C_* namespaces and global functions whose names suggest craft, trainer, stable or pet ability APIs.
local API_PATTERNS = { "craft", "train", "stable", "petabilit", "beasttrain" }
local MAX_API_LINES = 150

local function apiMatch(name)
  local lower = name:lower()
  for _, p in ipairs(API_PATTERNS) do
    if lower:find(p, 1, true) then return true end
  end
  return false
end

function sections.apiscan(add)
  add("== " .. L.dbg_apiscan .. " ==")
  local found, namespaces = {}, 0
  local ok, err = pcall(function()
    for name, value in pairs(_G) do
      if type(name) == "string" then
        if type(value) == "function" and apiMatch(name) then
          found[#found + 1] = name .. "()"
        elseif type(value) == "table" and name:match("^C_") then
          namespaces = namespaces + 1
          if apiMatch(name) then found[#found + 1] = name .. " (namespace)" end
          local okMembers = pcall(function()
            for member, fn in pairs(value) do
              if type(member) == "string" and type(fn) == "function" and apiMatch(member) then
                found[#found + 1] = name .. "." .. member .. "()"
              end
            end
          end)
          if not okMembers then found[#found + 1] = name .. " (not readable)" end
        end
      end
    end
  end)
  if not ok then add("scan error: " .. PM.Str(err)) end
  table.sort(found)
  add(string.format("C_ namespaces scanned: %d, matches: %d", namespaces, #found))
  for i, line in ipairs(found) do
    if i > MAX_API_LINES then
      add("... (" .. (#found - MAX_API_LINES) .. " more)")
      break
    end
    add(line)
  end
end

function sections.map(add)
  add("== " .. L.dbg_map .. " ==")
  if not (C_Map and C_Map.GetBestMapForUnit) then
    add("C_Map missing")
    return
  end
  local mapID = C_Map.GetBestMapForUnit("player")
  local chain = {}
  for _ = 1, 10 do
    if not mapID or mapID == 0 then break end
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
    chain[#chain + 1] = string.format("%s (%s, type %s)", PM.Str(mapID), PM.Str(info and info.name), PM.Str(info and info.mapType))
    mapID = info and info.parentMapID
  end
  add("map chain: " .. (#chain > 0 and table.concat(chain, " -> ") or "none"))
  local best = C_Map.GetBestMapForUnit("player")
  if best and C_Map.GetPlayerMapPosition then
    local pos = C_Map.GetPlayerMapPosition(best, "player")
    if pos and pos.GetXY then
      add("player map position: " .. joinValues(pos:GetXY()))
    else
      add("player map position: nil")
    end
  end
  add(string.format("zone text: %s / %s; current zone key: %s", PM.Str(GetRealZoneText and GetRealZoneText()),
    PM.Str(GetZoneText and GetZoneText()), PM.Str((PM.Search.CurrentZone()))))
end

function sections.knowledge(add)
  add("== " .. L.dbg_knowledge .. " ==")
  local sources = PM.Knowledge.Sources()
  if #sources == 0 then add("no source read yet") end
  local cov = PM.Knowledge.Coverage()
  add(string.format("coverage: beast abilities %s (%d not complete), trainer abilities %s (%d not complete)", cov.wild,
    cov.uncovered.wild, cov.trainer, cov.uncovered.trainer))
  for _, s in ipairs(sources) do
    local perAbility = 0
    for _ in pairs(type(s.cover.abilities) == "table" and s.cover.abilities or {}) do perAbility = perAbility + 1 end
    add(string.format("%s: scope %s, %d entries, read %s (this session: %s), covers wild=%s trainer=%s complete abilities=%d",
      s.source, s.scope, s.count, PM.FormatTime(s.at), tostring(s.session), tostring(s.cover.wild),
      tostring(s.cover.trainer), perAbility))
  end
  for _, key in ipairs(PM.Search.AbilityList()) do
    local max = PM.Knowledge.MaxRank(key)
    if max > 0 or PM.Knowledge.IsManual(key) then
      add(string.format("max known rank %s = %d%s", key, max, PM.Knowledge.IsManual(key) and " (manual marks present)" or ""))
    end
  end
  add("unmatched names (" .. #PM.Knowledge.unmatched .. "):")
  for _, u in ipairs(PM.Knowledge.unmatched) do add(string.format("  %s | %s | %s", u.source, u.name, u.sub)) end
end

local PARTS = {
  all = { "env", "api", "learn", "craft", "pet", "petinfo", "book", "trainer", "stable", "map", "knowledge" },
  learn = { "env", "learn", "knowledge" },
  stable = { "env", "stable" },
  api = { "env", "apiscan" },
  craft = { "env", "craft", "knowledge" },
  pet = { "env", "petinfo", "pet", "knowledge" },
  book = { "env", "api", "book", "knowledge" },
  trainer = { "env", "petinfo", "trainer", "knowledge" },
  map = { "env", "map" },
}

-- ---------------------------------------------------------------------------------------------------------------
-- Window

local window

local function createWindow()
  local f = CreateFrame("Frame", "PetMentorDebugFrame", UIParent, "BackdropTemplate")
  f:SetSize(640, 460)
  f:SetPoint("CENTER")
  f:SetFrameStrata("DIALOG")
  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  f:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 32, insets = { left = 8, right = 8, top = 8, bottom = 8 },
  })
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.title:SetPoint("TOPLEFT", 18, -16)
  f.title:SetText("PetMentor - " .. L.dbg_title)
  f.hint = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  f.hint:SetPoint("TOPLEFT", 18, -38)
  f.hint:SetPoint("TOPRIGHT", -18, -38)
  f.hint:SetJustifyH("LEFT")
  f.hint:SetText(L.debug_copy_hint)
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -4, -4)
  local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 18, -84)
  scroll:SetPoint("BOTTOMRIGHT", -38, 18)
  local edit = CreateFrame("EditBox", nil, scroll)
  edit:SetMultiLine(true)
  edit:SetAutoFocus(false)
  edit:SetFontObject("ChatFontNormal")
  edit:SetWidth(570)
  edit:SetMaxLetters(0)
  edit:SetScript("OnEscapePressed", function() f:Hide() end)
  scroll:SetScrollChild(edit)
  f.edit = edit
  if UISpecialFrames then tinsert(UISpecialFrames, "PetMentorDebugFrame") end
  f:Hide()
  return f
end

local function show(text)
  if not window then window = createWindow() end
  window.edit:SetText(text)
  window:Show()
  window.edit:SetFocus()
  window.edit:HighlightText()
end

function D.Collect(part)
  local order = PARTS[part or "all"] or PARTS.all
  local lines = {
    "=== PetMentor debug dump (" .. (part or "all") .. ") ===",
    L.dbg_hint_first,
  }
  local function add(text) lines[#lines + 1] = text end
  for _, name in ipairs(order) do
    local ok, err = pcall(sections[name], add)
    if not ok then add("ERROR in section " .. name .. ": " .. PM.Str(err)) end
  end
  lines[#lines + 1] = "=== end ==="
  return table.concat(lines, "\n"), lines
end

function D.Run(part)
  if part and not PARTS[part] then part = "all" end
  local text, lines = D.Collect(part)
  local snapshot = text
  if #snapshot > MAX_SNAPSHOT then snapshot = snapshot:sub(1, MAX_SNAPSHOT) .. "\n[... truncated ...]" end
  PM.DB().debug = { at = time(), part = part or "all", text = snapshot }
  PM.Print(string.format(L.debug_summary, #lines, #PM.Knowledge.unmatched))
  if PM.InCombat() then
    PM.Print(L.debug_combat)
    return
  end
  show(text)
end
