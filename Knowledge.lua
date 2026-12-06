-- PetMentor - Knowledge: which pet ability ranks the hunter has already learned (Beast Training).
-- Several independent providers feed the per-character cache; the manual marks always win.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L

local K = {}
PM.Knowledge = K

-- Sources whose data describes the hunter himself; the pet spellbook only describes the pet that is out.
local HUNTER_SOURCE = { beasttraining = true, beastwindow = true, craft = true, trainer = true, playerbook = true }
local SCOPE = { beasttraining = "hunter", beastwindow = "hunter", craft = "hunter", petbook = "pet", playerbook = "hunter", trainer = "hunter" }
local SOURCE_ORDER = { "beasttraining", "beastwindow", "craft", "petbook", "playerbook", "trainer" }
-- What a source says about an ability kind: "complete" = a rank missing from it is not learned,
-- "partial" = a rank missing from it proves nothing. A record may also carry cover.abilities = { [key] = true },
-- the abilities for which the read is complete (per-ability coverage, used by the Beast Training provider).
local COVER = {
  beasttraining = {},
  beastwindow = { wild = "partial", trainer = "partial" },
  craft = { wild = "complete" },
  trainer = { trainer = "complete" },
  playerbook = { wild = "partial", trainer = "partial" },
  petbook = { wild = "partial", trainer = "partial" },
}
local MAX_UNMATCHED = 60
local BEAST_TRAINING_SPELL = 5149
-- C_Trainer.GetTrainerType() of the Beast Training window; every other value is an NPC trainer.
local BEAST_TRAINER_TYPE = 3
local TRAINER_CATEGORY = { used = true, available = true, unavailable = true, header = true }
-- Pet spells that are no abilities of Beast Training: normalized name prefixes (enUS and deDE) and spell ids.
local IGNORED_PET_NAMES = { "schnellererangriff", "fasterattack" }
local IGNORED_PET_IDS = { [1263107] = true }
local PET_COMMAND_SUBTEXT = { "begleiterbefehl", "begleiterhaltung", "petcommand", "petstance", "petaction" }
local PET_ACTION_ID_MIN = 100000000

K.SOURCE_ORDER = SOURCE_ORDER
K.sessionRead = {}
K.unmatched = {}
local unmatchedSet = {}

-- ---------------------------------------------------------------------------------------------------------------
-- Learn spells: Data/LearnSpells.lua is merged into the ability ranks (existing trainer ids are kept).

K.learnMismatches = {}

local function mergeLearnSpells()
  local abilities, learn = PM.Data.Abilities, PM.Data.LearnSpells
  if type(abilities) ~= "table" or type(learn) ~= "table" then return end
  for key, ranks in pairs(learn) do
    local ab = abilities[key]
    if ab then
      for rank, spellId in pairs(ranks) do
        local info = ab.ranks[rank]
        if info then
          if info.learnSpellId == nil then
            info.learnSpellId = spellId
          elseif info.learnSpellId ~= spellId then
            K.learnMismatches[#K.learnMismatches + 1] = string.format("%s r%d: %d vs %d", key, rank, info.learnSpellId, spellId)
          end
        end
      end
    end
  end
end
mergeLearnSpells()

-- True when every rank of the ability has a learn spell id (a read of the ability is then complete).
local function hasAllLearnIds(ab)
  for _, info in ipairs(ab.ranks) do
    if not info.learnSpellId then return false end
  end
  return #ab.ranks > 0
end

local function hasAnyLearnId(ab)
  for _, info in ipairs(ab.ranks) do
    if info.learnSpellId then return true end
  end
  return false
end

-- ---------------------------------------------------------------------------------------------------------------
-- Name matching: spell/ability names (client language, English, German) -> ability key

local nameIndex = {}

local function addName(name, key)
  if type(name) ~= "string" or name == "" then return end
  local a, b = PM.NormVariants(name)
  if a ~= "" then nameIndex[a] = key end
  if b ~= "" then nameIndex[b] = key end
end

local function clientSpellName(spellId)
  if not spellId then return nil end
  if C_Spell and C_Spell.GetSpellName then
    local ok, name = pcall(C_Spell.GetSpellName, spellId)
    if ok and type(name) == "string" and not PM.IsSecret(name) then return name end
  end
  return nil
end

local indexBuilt = false

function K.RebuildIndex()
  indexBuilt = true
  nameIndex = {}
  for key, ab in pairs(PM.Data.Abilities or {}) do
    addName(ab.en, key)
    addName(ab.de, key)
    for _, rank in ipairs(ab.ranks) do
      addName(clientSpellName(rank.petSpellId), key)
      addName(clientSpellName(rank.learnSpellId), key)
    end
  end
end

local function matchKey(name)
  if type(name) ~= "string" then return nil end
  if not indexBuilt then K.RebuildIndex() end
  local a, b = PM.NormVariants(name)
  local key = nameIndex[a] or nameIndex[b]
  if key then return key end
  local stripped = name:gsub("%s*%b()", "")
  if stripped ~= name then
    a, b = PM.NormVariants(stripped)
    return nameIndex[a] or nameIndex[b]
  end
  return nil
end
K.MatchKey = matchKey

local ROMAN = { I = 1, II = 2, III = 3, IV = 4, V = 5, VI = 6, VII = 7, VIII = 8, IX = 9, X = 10 }

-- "Rank 5", "Rang 5", "Stufe 5", "V" -> number
local function parseRank(text)
  if type(text) ~= "string" or text == "" then return nil end
  local digits = text:match("(%d+)")
  if digits then return tonumber(digits) end
  for token in text:gmatch("%a+") do
    if ROMAN[token] then return ROMAN[token] end
  end
  return nil
end
K.ParseRank = parseRank

local function noteUnmatched(source, name, sub)
  if type(name) ~= "string" or PM.IsSecret(name) then return end
  local id = source .. "|" .. name .. "|" .. tostring(sub)
  if unmatchedSet[id] or #K.unmatched >= MAX_UNMATCHED then return end
  unmatchedSet[id] = true
  K.unmatched[#K.unmatched + 1] = { source = source, name = name, sub = PM.Str(sub) }
end

local function record(result, key, rank)
  local ab = key and PM.Data.Abilities and PM.Data.Abilities[key]
  if not ab or type(rank) ~= "number" or rank < 1 or rank > #ab.ranks then return false end
  result[key] = result[key] or {}
  result[key][rank] = true
  return true
end

local function readSubtext(spellId, sub)
  if type(sub) == "string" and sub ~= "" then return sub end
  if spellId and C_Spell and C_Spell.GetSpellSubtext then
    local ok, text = pcall(C_Spell.GetSpellSubtext, spellId)
    if ok and type(text) == "string" then return text end
  end
  return nil
end

-- ---------------------------------------------------------------------------------------------------------------
-- Provider 0: Beast Training learn spells. Skill line 261 lists the hunter's learn spell for every rank, and
-- IsPlayerSpell(learnSpellId) is true for the ranks the hunter has learned (confirmed in game for pet trainer ranks).

-- true / false, or nil when the client does not answer usably (API missing, error, secret value).
local function probeSpell(spellId)
  local answered = false
  for _, fn in ipairs({ IsPlayerSpell or false, IsSpellKnown or false }) do
    if fn then
      local ok, known = pcall(fn, spellId)
      if ok and not PM.IsSecret(known) then
        if known then return true end
        answered = true
      end
    end
  end
  if answered then return false end
  return nil
end

function K.ScanBeastTraining()
  if not (IsPlayerSpell or IsSpellKnown) then return nil, "IsPlayerSpell missing" end
  local trained = probeSpell(BEAST_TRAINING_SPELL)
  if trained == nil then return nil, "spell state not readable" end
  if not trained then return nil, "Beast Training spell not known" end
  local result, covered, count = {}, {}, 0
  for key, ab in pairs(PM.Data.Abilities or {}) do
    if hasAnyLearnId(ab) then
      for rank, info in ipairs(ab.ranks) do
        if info.learnSpellId then
          local known = probeSpell(info.learnSpellId)
          if known == nil then return nil, "spell state not readable" end
          if known and record(result, key, rank) then count = count + 1 end
        end
      end
      if hasAllLearnIds(ab) then covered[key] = true end
    end
  end
  -- Every hunter with Beast Training knows Growl rank 1: a read without a single hit is not a working read.
  if count == 0 then return nil, "no learn spell reported as known" end
  return result, count, { abilities = covered }
end

-- ---------------------------------------------------------------------------------------------------------------
-- Provider 1: Beast Training craft window (what the hunter has learned)

local function isBeastTraining(text)
  if type(text) ~= "string" or PM.IsSecret(text) then return false end
  local n = PM.Norm(text)
  return n:find("beast", 1, true) ~= nil or n:find("wildtier", 1, true) ~= nil
end

function K.ScanCraft()
  if not (GetNumCrafts and GetCraftInfo) then return nil, "craft API missing" end
  local num = GetNumCrafts()
  if type(num) ~= "number" or num <= 0 then return nil, "craft window empty" end
  local line = GetCraftDisplaySkillLine and GetCraftDisplaySkillLine() or nil
  local title = GetCraftName and GetCraftName() or nil
  local detected = isBeastTraining(line) or isBeastTraining(title)
  local result, count, costRows = {}, 0, 0
  local pending = {}
  for i = 1, num do
    local name, sub, craftType, _, _, cost = GetCraftInfo(i)
    if craftType ~= "header" and type(name) == "string" and not PM.IsSecret(name) then
      if type(cost) == "number" then costRows = costRows + 1 end
      local key = matchKey(name)
      if key then
        pending[#pending + 1] = { key = key, rank = parseRank(sub) or parseRank(name), name = name, sub = sub }
      else
        noteUnmatched("craft", name, sub)
      end
    end
  end
  if not detected and costRows == 0 then return nil, "craft window is not Beast Training" end
  for _, p in ipairs(pending) do
    if record(result, p.key, p.rank) then count = count + 1 else noteUnmatched("craft", p.name, p.sub) end
  end
  if count == 0 then return nil, "no ability rows read" end
  return result, count
end

-- ---------------------------------------------------------------------------------------------------------------
-- Provider 2: pet spellbook (the pet that is currently out)

local function petBankInfo()
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Pet
  local modern = C_SpellBook and C_SpellBook.HasPetSpells and C_SpellBook.GetSpellBookItemInfo and bank ~= nil
  return modern and true or false, bank
end

local function isFutureSpell(itemType)
  local futureType = Enum and Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell
  return futureType ~= nil and itemType == futureType
end

function K.ReadPetItem(index)
  local modern, bank = petBankInfo()
  local name, sub, spellId, itemType
  if modern then
    local info = C_SpellBook.GetSpellBookItemInfo(index, bank)
    if type(info) == "table" then
      name, sub, spellId, itemType = info.name, info.subName, info.spellID or info.actionID, info.itemType
    end
    if not name and C_SpellBook.GetSpellBookItemName then
      name, sub = C_SpellBook.GetSpellBookItemName(index, bank)
    end
  elseif GetSpellBookItemName then
    name, sub = GetSpellBookItemName(index, "pet")
  end
  return name, sub, spellId, itemType
end

function K.PetSpellCount()
  local modern = petBankInfo()
  local num
  if modern then
    num = C_SpellBook.HasPetSpells()
  elseif HasPetSpells then
    num = HasPetSpells()
  else
    return nil
  end
  if type(num) == "number" then return num end
  if num then return 120 end
  return 0
end

-- Ranks the active pet knows according to its spellbook: { [key] = highest rank }, or nil when it cannot be read.
function K.PetKnownRanks()
  local num = K.PetSpellCount()
  if not num or num == 0 then return nil end
  local result = K.ScanPetBook()
  local known = {}
  if not result then return known end
  for key, set in pairs(result) do
    local best = 0
    for rank in pairs(set) do
      if rank > best then best = rank end
    end
    known[key] = best
  end
  return known
end

-- Returns "command" for pet commands and stances, "ignored" for known non-Beast-Training passives, otherwise nil.
function K.PetSpellSkipReason(name, sub, spellId)
  if type(spellId) == "number" and not PM.IsSecret(spellId) then
    if spellId >= PET_ACTION_ID_MIN then return "command" end
    if IGNORED_PET_IDS[spellId] then return "ignored" end
  end
  if type(sub) == "string" and not PM.IsSecret(sub) and sub ~= "" then
    local n = PM.Norm(sub)
    for _, token in ipairs(PET_COMMAND_SUBTEXT) do
      if n:find(token, 1, true) then return "command" end
    end
  end
  if type(name) == "string" and not PM.IsSecret(name) then
    local n = PM.Norm(name)
    for _, prefix in ipairs(IGNORED_PET_NAMES) do
      if n:sub(1, #prefix) == prefix then return "ignored" end
    end
  end
  return nil
end

function K.ScanPetBook()
  local num = K.PetSpellCount()
  if num == nil then return nil, "pet spellbook API missing" end
  if num == 0 then return nil, "no pet spells" end
  local result, count = {}, 0
  for i = 1, num do
    local name, sub, spellId, itemType = K.ReadPetItem(i)
    if name == nil then break end
    if not isFutureSpell(itemType) and not PM.IsSecret(name) and not K.PetSpellSkipReason(name, sub, spellId) then
      local key = matchKey(name)
      if key then
        if record(result, key, parseRank(readSubtext(spellId, sub))) then count = count + 1 end
      else
        noteUnmatched("petbook", name, sub)
      end
    end
  end
  if count == 0 then return nil, "no ability ranks read" end
  return result, count
end

-- ---------------------------------------------------------------------------------------------------------------
-- Provider 3: hunter spellbook, name matching only (the in-game dumps show no pet abilities there; kept as a cheap
-- fallback in case a client lists them)

function K.ReadPlayerItem(index)
  local bank = Enum and Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player
  local name, sub, spellId, itemType
  if C_SpellBook and C_SpellBook.GetSpellBookItemInfo and bank ~= nil then
    local info = C_SpellBook.GetSpellBookItemInfo(index, bank)
    if type(info) == "table" then
      name, sub, spellId, itemType = info.name, info.subName, info.spellID or info.actionID, info.itemType
    end
    if not name and C_SpellBook.GetSpellBookItemName then
      name, sub = C_SpellBook.GetSpellBookItemName(index, bank)
    end
  elseif GetSpellBookItemName then
    name, sub = GetSpellBookItemName(index, "spell")
  end
  return name, sub, spellId, itemType
end

-- Skill lines of the hunter spellbook as { name, first, last } index ranges.
function K.PlayerBookLines()
  local lines = {}
  if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and C_SpellBook.GetSpellBookSkillLineInfo then
    local n = C_SpellBook.GetNumSpellBookSkillLines() or 0
    for i = 1, n do
      local info = C_SpellBook.GetSpellBookSkillLineInfo(i)
      if type(info) == "table" and type(info.itemIndexOffset) == "number" then
        lines[#lines + 1] = {
          name = info.name, first = info.itemIndexOffset + 1,
          last = info.itemIndexOffset + (info.numSpellBookItems or 0),
        }
      end
    end
  end
  return lines
end

function K.ScanPlayerBook()
  local result, count = {}, 0
  local lines = K.PlayerBookLines()
  local ranges = {}
  if #lines > 0 then
    for _, l in ipairs(lines) do ranges[#ranges + 1] = { l.first, l.last } end
  elseif GetSpellBookItemName then
    ranges[1] = { 1, 400 }
  end
  for _, range in ipairs(ranges) do
    for i = range[1], range[2] do
      local name, sub, spellId, itemType = K.ReadPlayerItem(i)
      if name == nil then break end
      if not isFutureSpell(itemType) and not PM.IsSecret(name) then
        local key = matchKey(name)
        if key and record(result, key, parseRank(readSubtext(spellId, sub))) then count = count + 1 end
      end
    end
  end
  if count == 0 then return nil, "no ability ranks in the hunter spellbook" end
  return result, count
end

-- ---------------------------------------------------------------------------------------------------------------
-- Provider 4: pet trainer window

-- Splits the return values of GetTrainerServiceInfo into name, category and rank text without relying on the
-- position: the category is the first value equal to used/available/unavailable/header, the rank text the first
-- string like "Rang 2" / "Rank 2". Works for the Classic order (name, rank, category) and for the current one
-- (name, category, texture, level, rankText, ...).
function K.TrainerRowInfo(...)
  local name = (...)
  if type(name) ~= "string" or PM.IsSecret(name) then return nil end
  local category, rankText
  for i = 2, select("#", ...) do
    local value = select(i, ...)
    if type(value) == "string" and not PM.IsSecret(value) then
      if not category and TRAINER_CATEGORY[value] then
        category = value
      elseif not rankText and (value:match("%f[%a]Rang%s*%d+") or value:match("%f[%a]Rank%s*%d+")) then
        rankText = value
      end
    end
  end
  return name, category, rankText
end

-- ---------------------------------------------------------------------------------------------------------------
-- Provider 5: the Beast Training window. In this client it is a trainer window (trainer type 3) listing the ranks
-- the hunter knows that the pet's family can learn - including ranks the pet already has (client bug), so a row
-- is evidence for the hunter, never for the pet.

function K.TrainerType()
  if not (C_Trainer and C_Trainer.GetTrainerType) then return nil end
  local ok, value = pcall(C_Trainer.GetTrainerType)
  if ok and type(value) == "number" and not PM.IsSecret(value) then return value end
  return nil
end

function K.IsBeastWindow()
  return K.TrainerType() == BEAST_TRAINER_TYPE
end

local function numberOf(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, value = pcall(fn, ...)
  if ok and type(value) == "number" and not PM.IsSecret(value) then return value end
  return nil
end

-- Rows of the open trainer window: { index, name, key, rank, category, cost, level, petSpellId }, headers skipped.
-- key/rank are nil when the row is no known ability.
function K.BeastWindowRows()
  local rows = {}
  if not (GetNumTrainerServices and GetTrainerServiceInfo) then return rows end
  local num = GetNumTrainerServices()
  if type(num) ~= "number" then return rows end
  if not indexBuilt then K.RebuildIndex() end
  for i = 1, num do
    local name, category, rankText = K.TrainerRowInfo(GetTrainerServiceInfo(i))
    if name and category ~= "header" then
      local petSpellId
      if C_TooltipInfo and C_TooltipInfo.GetTrainerService then
        local ok, data = pcall(C_TooltipInfo.GetTrainerService, i)
        if ok and type(data) == "table" and type(data.id) == "number" and not PM.IsSecret(data.id) then petSpellId = data.id end
      end
      rows[#rows + 1] = {
        index = i, name = name, key = matchKey(name), rank = parseRank(rankText), category = category,
        cost = numberOf(GetTrainerServiceCost, i), level = numberOf(GetTrainerServiceLevelReq, i), petSpellId = petSpellId,
        rankText = rankText,
      }
    end
  end
  return rows
end

-- Index of the service row for an ability rank in the currently open window (never cached by the caller).
function K.FindService(key, rank)
  for _, row in ipairs(K.BeastWindowRows()) do
    if row.key == key and row.rank == rank then return row.index, row end
  end
  return nil
end

-- True when the "available" type filter of the open trainer window hides rows, nil when unknown.
function K.TrainerHidesAvailable()
  if type(GetTrainerServiceTypeFilter) ~= "function" then return nil end
  local ok, value = pcall(GetTrainerServiceTypeFilter, "available")
  if not ok or PM.IsSecret(value) then return nil end
  return value == false or value == 0
end

-- Account-wide cache of what the window showed: PetMentorDB.trainCost[key][rank] = { tp, level, petSpellId }.
function K.TrainCost()
  local db = PM.DB()
  if type(db.trainCost) ~= "table" then db.trainCost = {} end
  return db.trainCost
end

function K.CachedCost(key, rank)
  local byKey = K.TrainCost()[key]
  local entry = type(byKey) == "table" and byKey[rank]
  if type(entry) ~= "table" then return nil end
  return {
    tp = type(entry.tp) == "number" and entry.tp or nil,
    level = type(entry.level) == "number" and entry.level or nil,
    petSpellId = type(entry.petSpellId) == "number" and entry.petSpellId or nil,
  }
end

local function harvest(row)
  local cache = K.TrainCost()
  if type(cache[row.key]) ~= "table" then cache[row.key] = {} end
  local entry = cache[row.key][row.rank]
  if type(entry) ~= "table" then entry = {} end
  if row.cost then entry.tp = row.cost end
  if row.level then entry.level = row.level end
  if row.petSpellId then entry.petSpellId = row.petSpellId end
  cache[row.key][row.rank] = entry
end

function K.ScanBeastWindow()
  if not K.IsBeastWindow() then return nil, "not the Beast Training window" end
  local result, count = {}, 0
  for _, row in ipairs(K.BeastWindowRows()) do
    if row.key and row.rank and record(result, row.key, row.rank) then
      count = count + 1
      harvest(row)
    else
      noteUnmatched("beastwindow", row.name, row.rankText)
    end
  end
  if count == 0 then return nil, "no ability rows read" end
  return result, count
end

function K.ScanTrainer()
  if not (GetNumTrainerServices and GetTrainerServiceInfo) then return nil, "trainer API missing" end
  if K.IsBeastWindow() then return nil, "Beast Training window, not an NPC trainer" end
  local num = GetNumTrainerServices()
  if type(num) ~= "number" or num <= 0 then return nil, "trainer window empty" end
  local result, count, petTrainer = {}, 0, false
  for i = 1, num do
    local name, category, rankText = K.TrainerRowInfo(GetTrainerServiceInfo(i))
    if name then
      local key = matchKey(name)
      local ab = key and PM.Data.Abilities[key]
      if ab and ab.kind == "trainer" then
        petTrainer = true
        if category == "used" and record(result, key, parseRank(rankText)) then count = count + 1 end
      elseif category ~= "header" then
        noteUnmatched("trainer", name, rankText)
      end
    end
  end
  if not petTrainer then return nil, "trainer window is not the pet trainer" end
  return result, count
end

-- ---------------------------------------------------------------------------------------------------------------
-- Cache

local function validRecord(rec)
  if type(rec) ~= "table" or type(rec.ranks) ~= "table" then return false end
  return true
end

local function countRanks(ranks)
  local n = 0
  for _, set in pairs(ranks) do
    if type(set) == "table" then
      for _ in pairs(set) do n = n + 1 end
    end
  end
  return n
end

-- Automatic reads are merged into the stored record, so a smaller read (a filtered window) never lowers a known rank.
-- `replace` (Rescan) stores the read as it is.
local function store(source, ranks, cover, replace)
  local known = PM.CharDB().known
  local old = known[source]
  if not replace and validRecord(old) then
    for key, set in pairs(old.ranks) do
      if type(key) == "string" and type(set) == "table" then
        for rank, v in pairs(set) do
          if v == true and type(rank) == "number" then
            ranks[key] = ranks[key] or {}
            ranks[key][rank] = true
          end
        end
      end
    end
  end
  known[source] = { at = time(), ranks = ranks, count = countRanks(ranks), cover = cover or COVER[source] }
  K.sessionRead[source] = true
  PM.Fire("KNOWLEDGE_CHANGED", source)
end

local SCANNERS = {
  beasttraining = function() return K.ScanBeastTraining() end,
  craft = function() return K.ScanCraft() end,
  petbook = function() return K.ScanPetBook() end,
  playerbook = function() return K.ScanPlayerBook() end,
  trainer = function() return K.ScanTrainer() end,
  beastwindow = function() return K.ScanBeastWindow() end,
}

-- Reads one source now; `replace` overwrites its stored record instead of merging. Returns true when data was stored,
-- else false and a reason.
function K.Scan(source, replace)
  if not PM.IsHunter() then return false, "not a hunter" end
  local scanner = SCANNERS[source]
  if not scanner then return false, "unknown source" end
  if not indexBuilt then K.RebuildIndex() end
  local ok, ranks, info, cover = PM.SafeCall(scanner)
  if not ok then return false, "error" end
  if not ranks then return false, info end
  store(source, ranks, cover, replace)
  return true, info
end

-- Reads everything that can be read right now (used by "Rescan"). Each source that delivers data replaces its stored
-- record; sources that cannot be read now keep theirs. Returns a list of {source, ok, info}.
function K.ScanAll()
  local report = {}
  for _, source in ipairs(SOURCE_ORDER) do
    local ok, info = K.Scan(source, true)
    report[#report + 1] = { source = source, ok = ok, info = info }
  end
  return report
end

local scheduled = {}
local skippedInCombat = {}
local NOT_IN_COMBAT = { beasttraining = true, petbook = true, playerbook = true }

local function schedule(source, delay)
  if scheduled[source] then return end
  scheduled[source] = true
  PM.After(delay or 0.5, function()
    scheduled[source] = nil
    if NOT_IN_COMBAT[source] and PM.InCombat() then
      skippedInCombat[source] = true
      return
    end
    K.Scan(source)
  end)
end

PM.RegisterEvent("PLAYER_REGEN_ENABLED", function()
  for source in pairs(skippedInCombat) do
    skippedInCombat[source] = nil
    schedule(source, 1)
  end
end)

PM.RegisterEvent("CRAFT_SHOW", function() schedule("craft", 0.3) end)
PM.RegisterEvent("CRAFT_UPDATE", function() schedule("craft", 0.3) end)
PM.RegisterEvent("TRAINER_SHOW", function()
  schedule("trainer", 0.3)
  schedule("beastwindow", 0.3)
end)
PM.RegisterEvent("TRAINER_UPDATE", function()
  schedule("trainer", 0.3)
  schedule("beastwindow", 0.3)
end)

-- A rank learned in combat (a tamed beast uses it) is read after combat: schedule() defers these sources then.
PM.RegisterEvent("UNIT_PET", function(_, unit)
  if unit == "player" then schedule("petbook", 1) end
end)
PM.RegisterEvent("PET_BAR_UPDATE", function() schedule("petbook", 1) end)
PM.RegisterEvent("SPELLS_CHANGED", function()
  schedule("beasttraining", 1)
  schedule("playerbook", 1)
end)
PM.RegisterEvent("LEARNED_SPELL_IN_TAB", function()
  schedule("beasttraining", 1)
  schedule("playerbook", 1)
end)
PM.On("PLAYER_LOGIN", function()
  schedule("beasttraining", 3)
  schedule("petbook", 3)
  schedule("playerbook", 3)
end)

-- ---------------------------------------------------------------------------------------------------------------
-- Manual marks: [abilityKey] = { [rank] = true | false }

function K.SetManual(key, rank, value)
  local ab = PM.Data.Abilities and PM.Data.Abilities[key]
  if not ab or type(rank) ~= "number" or rank < 1 or rank > #ab.ranks then return false end
  local manual = PM.CharDB().manual
  if type(manual[key]) ~= "table" then manual[key] = {} end
  if value == nil then manual[key][rank] = nil else manual[key][rank] = value and true or false end
  if next(manual[key]) == nil then manual[key] = nil end
  PM.Fire("KNOWLEDGE_CHANGED", "manual")
  return true
end

function K.ClearManual(key)
  PM.CharDB().manual[key] = nil
  PM.Fire("KNOWLEDGE_CHANGED", "manual")
end

local function manualFor(key)
  local m = PM.CharDB().manual[key]
  if type(m) ~= "table" then return nil end
  return m
end

-- ---------------------------------------------------------------------------------------------------------------
-- Queries

local function validRecords()
  local list = {}
  local known = PM.CharDB().known
  for _, source in ipairs(SOURCE_ORDER) do
    local rec = known[source]
    if validRecord(rec) then list[#list + 1] = { source = source, rec = rec } end
  end
  return list
end

local function recCover(source, rec)
  if type(rec.cover) == "table" then return rec.cover end
  return COVER[source] or {}
end

local function maxOf(rec, key)
  local best = 0
  local set = rec.ranks[key]
  if type(set) == "table" then
    for rank, v in pairs(set) do
      if v == true and type(rank) == "number" and rank > best then best = rank end
    end
  end
  return best
end

-- What one record says about one ability: "complete" | "partial" | nil (nothing). Per-ability coverage
-- (cover.abilities) wins over the kind-level entries.
local function abilityLevel(cover, key, ab)
  if type(cover.abilities) == "table" then
    if cover.abilities[key] == true then return "complete" end
    if hasAnyLearnId(ab) then return "partial" end
  end
  local level = cover[ab.kind]
  if level == "complete" or level == "partial" then return level end
  return nil
end

-- Coverage of one ability over all hunter sources and the pet book: "complete" | "partial" | "none".
function K.AbilityCoverage(key)
  local ab = PM.Data.Abilities and PM.Data.Abilities[key]
  if not ab then return "none" end
  local best = "none"
  for _, item in ipairs(validRecords()) do
    local level = abilityLevel(recCover(item.source, item.rec), key, ab)
    if level == "complete" and HUNTER_SOURCE[item.source] then return "complete" end
    if level then best = "partial" end
  end
  return best
end

-- Per ability kind ("wild" | "trainer"): "complete" | "partial" | "none". Complete means every ability of the kind
-- that can be read (has learn spell ids or is covered by a complete source) is complete. uncovered[kind] counts the
-- abilities of the kind that are not complete.
function K.Coverage()
  local cov = { wild = "none", trainer = "none", uncovered = { wild = 0, trainer = 0 } }
  for _, kind in ipairs({ "wild", "trainer" }) do
    local considered, complete, any = 0, 0, false
    for key, ab in pairs(PM.Data.Abilities or {}) do
      if ab.kind == kind then
        local level = K.AbilityCoverage(key)
        if level ~= "complete" then cov.uncovered[kind] = cov.uncovered[kind] + 1 end
        if level == "complete" then
          considered = considered + 1
          complete = complete + 1
        elseif level == "partial" or hasAnyLearnId(ab) then
          considered = considered + 1
        end
        if level ~= "none" then any = true end
      end
    end
    if considered > 0 and complete == considered then
      cov[kind] = "complete"
    elseif any then
      cov[kind] = "partial"
    end
  end
  return cov
end

local function evidence(key)
  local ab = PM.Data.Abilities[key]
  local e = { hmax = 0, pmax = 0, complete = false, hunterRead = false, petRead = false }
  for _, item in ipairs(validRecords()) do
    local level = abilityLevel(recCover(item.source, item.rec), key, ab)
    local m = maxOf(item.rec, key)
    if HUNTER_SOURCE[item.source] then
      if level then e.hunterRead = true end
      if level == "complete" then e.complete = true end
      if m > e.hmax then e.hmax = m end
    elseif level then
      e.petRead = true
      if m > e.pmax then e.pmax = m end
    end
  end
  return e
end

-- hunterOnly: the pet spellbook is no evidence (what the hunter has learned, not what the pet carries).
local function sourceStatus(key, rank, hunterOnly)
  local e = evidence(key)
  if e.hmax >= rank then return "known" end
  if e.complete then return "new" end
  if hunterOnly then return e.hunterRead and "maybe_new" or "unknown_state" end
  if e.hunterRead then
    -- the pet spellbook only counts while no hunter source has data for this ability
    if e.hmax == 0 and e.pmax >= rank then return "known" end
    return "maybe_new"
  end
  if e.petRead then
    if e.pmax >= rank then return "known" end
    return "maybe_new"
  end
  return "unknown_state"
end

local function manualBounds(manual)
  local trueMax, falseMin = 0, nil
  for rank, v in pairs(manual) do
    if type(rank) == "number" then
      if v == true and rank > trueMax then trueMax = rank end
      if v == false and (not falseMin or rank < falseMin) then falseMin = rank end
    end
  end
  return trueMax, falseMin
end

-- True when at least one provider has produced data (this session or from the saved cache).
function K.HasState()
  return #validRecords() > 0
end

-- Highest rank considered known: sources first, manual "unknown" caps it, manual "known" raises it.
function K.MaxRank(key)
  if not (PM.Data.Abilities and PM.Data.Abilities[key]) then return 0 end
  local e = evidence(key)
  local best = e.hmax
  if best == 0 and not e.complete then best = e.pmax end
  local manual = manualFor(key)
  if manual then
    local trueMax, falseMin = manualBounds(manual)
    if falseMin and best >= falseMin then best = falseMin - 1 end
    if trueMax > best then best = trueMax end
  end
  return best
end

-- "known" | "new" (a complete source says it is missing) | "maybe_new" (only partial sources read, rank not found)
-- | "unknown_state" (nothing read for this ability and no manual mark covers the rank)
local function statusOf(key, rank, hunterOnly)
  local manual = manualFor(key)
  if manual then
    local trueMax, falseMin = manualBounds(manual)
    if trueMax >= rank then return "known" end
    if falseMin and rank >= falseMin then return "new" end
  end
  return sourceStatus(key, rank, hunterOnly)
end

function K.Status(key, rank)
  return statusOf(key, rank, false)
end

-- Like K.Status, but only what the hunter-side sources and manual marks say: a rank carried by the pet does not count as
-- learned. "unknown_state" while no hunter source covers the ability.
function K.HunterStatus(key, rank)
  return statusOf(key, rank, true)
end

function K.IsManual(key)
  return manualFor(key) ~= nil
end

-- For the UI: one entry per read source plus manual marks.
function K.Sources()
  local list = {}
  for _, item in ipairs(validRecords()) do
    local rec = item.rec
    list[#list + 1] = {
      source = item.source, scope = SCOPE[item.source], at = type(rec.at) == "number" and rec.at or nil,
      count = countRanks(rec.ranks), session = K.sessionRead[item.source] and true or false,
      cover = recCover(item.source, rec),
    }
  end
  local manualCount = 0
  for _, marks in pairs(PM.CharDB().manual) do
    if type(marks) == "table" then
      for _ in pairs(marks) do manualCount = manualCount + 1 end
    end
  end
  if manualCount > 0 then
    list[#list + 1] = { source = "manual", scope = "manual", count = manualCount, session = true, cover = {} }
  end
  return list
end

function K.Reset()
  PM.CharDB().known = {}
  PM.CharDB().alertSeen = {}
  K.sessionRead = {}
  PM.Fire("KNOWLEDGE_CHANGED", "reset")
end

function K.SourceLabel(source)
  return L["source_" .. source] or source
end
