-- PetMentor - Search: zone and ability queries over the static data, collected beasts and the learned state.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L

local S = {}
PM.Search = S

local ZONE_MAP_TYPE = (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3
local MAX_NAMES = 3000

-- ---------------------------------------------------------------------------------------------------------------
-- Display names

local abilityNames = {}

function PM.AbilityName(key)
  local cached = abilityNames[key]
  if cached then return cached end
  local ab = PM.Data.Abilities and PM.Data.Abilities[key]
  if not ab then return tostring(key) end
  local name
  local firstRank = ab.ranks[1]
  local spellId = firstRank and (firstRank.petSpellId or firstRank.learnSpellId)
  if spellId and C_Spell and C_Spell.GetSpellName then
    local ok, clientName = pcall(C_Spell.GetSpellName, spellId)
    if ok and type(clientName) == "string" and clientName ~= "" then name = clientName end
  end
  name = name or (PM.isDE and ab.de) or ab.en
  abilityNames[key] = name
  return name
end

function PM.AbilityIcon(key)
  local ab = PM.Data.Abilities and PM.Data.Abilities[key]
  return ab and ab.icon or nil
end

function PM.FamilyName(family)
  local fam = PM.Data.Families and PM.Data.Families[family]
  if PM.isDE and fam and fam.de then return fam.de end
  return tostring(family)
end

function PM.FamilyIcon(family)
  local fam = PM.Data.Families and PM.Data.Families[family]
  if fam and fam.icon then return "Interface\\Icons\\" .. fam.icon end
  return nil
end

function PM.BeastName(beast)
  local cache = PM.DB().names[PM.locale]
  if type(cache) == "table" and beast.id and type(cache[beast.id]) == "string" then return cache[beast.id] end
  if PM.isDE and beast.de then return beast.de end
  return beast.en or ("#" .. tostring(beast.id))
end

local function clientMapName(uiMapID)
  if not uiMapID or not (C_Map and C_Map.GetMapInfo) then return nil end
  local ok, info = pcall(C_Map.GetMapInfo, uiMapID)
  if ok and type(info) == "table" and type(info.name) == "string" and not PM.IsSecret(info.name) then
    return info.name
  end
  return nil
end

function PM.ZoneName(zoneKey)
  local z = PM.Data.Zones and PM.Data.Zones[zoneKey]
  if z then
    local client = clientMapName(z.uiMapID)
    if client then return client end
    if PM.isDE and z.de then return z.de end
  end
  return tostring(zoneKey)
end

function PM.SourceName(srcId)
  local src = PM.Data.Sources and PM.Data.Sources[srcId]
  if not src then return "?" end
  return src.name .. " (" .. src.licence:match("^[^ ]+") .. ")"
end

-- ---------------------------------------------------------------------------------------------------------------
-- Indexes

local zoneIndex, zoneByMap, beastsByZone, beastById, teacherIndex

local function addNames(set, name)
  if type(name) ~= "string" or name == "" then return end
  local a, b = PM.NormVariants(name)
  if a ~= "" then set[a] = true end
  if b ~= "" then set[b] = true end
end

local function collectedTable()
  return PM.DB().collected
end

local function buildZones()
  if zoneIndex then return end
  zoneIndex, zoneByMap = {}, {}
  for key, z in pairs(PM.Data.Zones or {}) do
    zoneIndex[key] = { key = key, uiMapID = z.uiMapID, de = z.de, dungeon = z.dungeon and true or false }
    if z.uiMapID then zoneByMap[z.uiMapID] = key end
  end
  for _, c in pairs(collectedTable()) do
    if type(c) == "table" and type(c.zone) == "string" and not zoneIndex[c.zone] then
      zoneIndex[c.zone] = { key = c.zone, uiMapID = tonumber(c.uiMapID), dungeon = false, collectedOnly = true }
    end
  end
  for key, e in pairs(zoneIndex) do
    e.names = {}
    addNames(e.names, key)
    addNames(e.names, e.de)
    addNames(e.names, clientMapName(e.uiMapID))
  end
end

local function buildBeasts()
  if beastsByZone then return end
  beastsByZone = {}
  for _, beast in ipairs(PM.Data.Beasts or {}) do
    for _, zone in ipairs(beast.zones) do
      local list = beastsByZone[zone]
      if not list then
        list = {}
        beastsByZone[zone] = list
      end
      list[#list + 1] = beast
    end
  end
end

-- Call after the collected data or the client names changed.
function S.Invalidate()
  zoneIndex, zoneByMap, beastsByZone, beastById, teacherIndex = nil, nil, nil, nil, nil
  abilityNames = {}
end

function S.ZoneEntry(zoneKey)
  buildZones()
  return zoneIndex[zoneKey]
end

function S.AllZones()
  buildZones()
  local list = {}
  for key in pairs(zoneIndex) do list[#list + 1] = key end
  table.sort(list)
  return list
end

-- ---------------------------------------------------------------------------------------------------------------
-- Collected beasts (seen in game, not in the data): shaped like data beasts

local function collectedBeasts()
  local list = {}
  local known = {}
  for _, b in ipairs(PM.Data.Beasts or {}) do known[b.id] = true end
  for id, c in pairs(collectedTable()) do
    if type(c) == "table" and type(id) == "number" and not known[id] then
      local level = tonumber(c.level)
      list[#list + 1] = {
        id = id, en = tostring(c.name or ("#" .. id)), family = c.family or "?", minLevel = level, maxLevel = level,
        zones = { c.zone or "?" }, collected = true, entry = c,
      }
    end
  end
  table.sort(list, function(a, b) return a.id < b.id end)
  return list
end

-- ---------------------------------------------------------------------------------------------------------------
-- Spots

local function splitZoneKey(zoneKey)
  local base, floor = zoneKey:match("^(.-)#(%d+)$")
  if base then return base, tonumber(floor) end
  return zoneKey, nil
end

-- All spawn areas of a beast: { zone = base zone, floor, uiMapID, pts (flat x,y list), dungeon, pinnable }.
-- zoneFilter limits the result to one base zone.
local function spotsFor(beast, zoneFilter)
  buildZones()
  local raw
  if beast.collected then
    local c = beast.entry
    if type(c.spots) == "table" and c.zone then
      local clean = {}
      for i = 1, #c.spots - 1, 2 do
        local x, y = c.spots[i], c.spots[i + 1]
        if type(x) == "number" and type(y) == "number" then
          clean[#clean + 1] = x
          clean[#clean + 1] = y
        end
      end
      if #clean >= 2 then raw = { [c.zone] = clean } end
    end
  else
    raw = PM.Data.Spots and PM.Data.Spots[beast.id]
  end
  local list = {}
  if not raw then return list end
  for zoneKey, pts in pairs(raw) do
    local base, floor = splitZoneKey(zoneKey)
    if not zoneFilter or base == zoneFilter then
      local ze = zoneIndex[base]
      local dungeon = floor ~= nil or (ze and ze.dungeon) or false
      local uiMapID = ze and ze.uiMapID
      if not uiMapID and beast.collected and not dungeon then uiMapID = tonumber(beast.entry.uiMapID) end
      list[#list + 1] = {
        zone = base, floor = floor, uiMapID = uiMapID, pts = pts, dungeon = dungeon and true or false,
        pinnable = (uiMapID ~= nil and not dungeon and #pts >= 2) and true or false,
      }
    end
  end
  table.sort(list, function(a, b)
    if a.zone ~= b.zone then return a.zone < b.zone end
    return (a.floor or 0) < (b.floor or 0)
  end)
  return list
end
S.SpotsFor = spotsFor

-- ---------------------------------------------------------------------------------------------------------------
-- Rows

local function playerLevel()
  if UnitLevel then
    local ok, level = pcall(UnitLevel, "player")
    if ok and type(level) == "number" and not PM.IsSecret(level) then return level end
  end
  return nil
end

-- Rank of a status for picking the most interesting one of several.
local STATUS_PRIORITY = { new = 4, maybe_new = 3, unknown_state = 2, known = 1 }

local function validTeaches(teaches)
  if type(teaches) ~= "table" then return false end
  for key, rank in pairs(teaches) do
    if type(key) ~= "string" or type(rank) ~= "number" then return false end
  end
  return true
end

-- What a beast teaches: { [abilityKey] = rank }, nil when unknown. What the game itself showed in the unit tooltip for
-- this npc id (PetMentorDB.observedTeach, filled by PM.Tooltip) replaces the client teaching table, which lists
-- abilities some beasts do not have in WoW Forever (Prairie Wolf Alpha: Furious Howl 1).
function S.Teaches(beast)
  local obs = PM.DB().observedTeach[beast.id]
  if type(obs) == "table" and validTeaches(obs.teaches) then return obs.teaches end
  return beast.teaches
end

local function sameTeaches(a, b)
  for key, rank in pairs(a) do
    if b[key] ~= rank then return false end
  end
  for key in pairs(b) do
    if a[key] == nil then return false end
  end
  return true
end

-- Stores what the game's unit tooltip showed for npcId ({ [abilityKey] = rank }, empty for none). Returns true when
-- this changed the stored observation.
function S.ObserveTeaches(npcId, teaches)
  if type(npcId) ~= "number" or not validTeaches(teaches) then return false end
  local store = PM.DB().observedTeach
  local old = store[npcId]
  if type(old) == "table" and validTeaches(old.teaches) and sameTeaches(old.teaches, teaches) then return false end
  store[npcId] = { teaches = teaches, at = time() }
  teacherIndex = nil
  PM.Fire("KNOWLEDGE_CHANGED", "observed")
  return true
end

local function makeRow(beast, zoneFilter, level, relevant)
  local row = {
    beast = beast, id = beast.id, name = PM.BeastName(beast), family = beast.family,
    familyName = PM.FamilyName(beast.family), minLevel = beast.minLevel, maxLevel = beast.maxLevel,
    rare = beast.rare, elite = beast.elite, collected = beast.collected, newInForever = beast.newInForever,
    src = beast.src, teachSrc = beast.teachSrc, hasNew = false, hasMaybe = false, hasUnknown = false,
    allKnown = false,
  }
  if beast.minLevel and level and beast.minLevel > level then
    row.tooHigh = true
    row.tameLevel = beast.minLevel
  end
  local taught = S.Teaches(beast)
  -- seen in game: the beast teaches no ability (as opposed to no teaching data)
  if taught and next(taught) == nil then row.teachesNothing = true end
  if taught then
    local teaches = {}
    for key, rank in pairs(taught) do
      local ab = PM.Data.Abilities[key]
      local rankInfo = ab and ab.ranks[rank]
      if rankInfo and (not relevant or relevant(key, rank)) then
        local status = PM.Knowledge.Status(key, rank)
        teaches[#teaches + 1] = {
          key = key, name = PM.AbilityName(key), rank = rank, petLevel = rankInfo.level, status = status,
        }
        if status == "new" then
          row.hasNew = true
        elseif status == "maybe_new" then
          row.hasMaybe = true
        elseif status == "unknown_state" then
          row.hasUnknown = true
        end
      end
    end
    table.sort(teaches, function(a, b)
      if a.name ~= b.name then return a.name < b.name end
      return a.rank < b.rank
    end)
    if #teaches == 0 and relevant then row.filteredOut = true end
    if #teaches > 0 then
      row.teaches = teaches
      row.allKnown = not row.hasNew and not row.hasMaybe and not row.hasUnknown
      for _, t in ipairs(teaches) do
        if not row.best or (STATUS_PRIORITY[t.status] or 0) > (STATUS_PRIORITY[row.best] or 0) then row.best = t.status end
      end
    end
  end
  row.spots = spotsFor(beast, zoneFilter)
  row.spotCount = 0
  row.dungeonNames = {}
  row.pinnable = false
  for _, spot in ipairs(row.spots) do
    row.spotCount = row.spotCount + math.floor(#spot.pts / 2)
    if spot.dungeon then row.dungeonNames[#row.dungeonNames + 1] = spot.zone end
    if spot.pinnable then row.pinnable = true end
  end
  return row
end

local function sortRows(rows)
  table.sort(rows, function(a, b)
    if a.hasNew ~= b.hasNew then return a.hasNew end
    if a.hasMaybe ~= b.hasMaybe then return a.hasMaybe end
    local la, lb = a.minLevel or 999, b.minLevel or 999
    if la ~= lb then return la < lb end
    return a.name < b.name
  end)
end

-- Pet trainer ability rows: ranks that are new or probably new (none while the learned state is unknown).
local function trainerRows(relevant)
  local rows = {}
  local keys = {}
  for key, ab in pairs(PM.Data.Abilities or {}) do
    if ab.kind == "trainer" then keys[#keys + 1] = key end
  end
  table.sort(keys, function(a, b) return PM.Data.Abilities[a].order < PM.Data.Abilities[b].order end)
  for _, key in ipairs(keys) do
    local ab = PM.Data.Abilities[key]
    local ranks = {}
    for rank, info in ipairs(ab.ranks) do
      local status = PM.Knowledge.Status(key, rank)
      if (status == "new" or status == "maybe_new") and (not relevant or relevant(key, rank)) then
        ranks[#ranks + 1] = { rank = rank, petLevel = info.level, tp = info.tp, status = status }
      end
    end
    if #ranks > 0 then rows[#rows + 1] = { key = key, name = PM.AbilityName(key), ranks = ranks } end
  end
  return rows
end

-- ---------------------------------------------------------------------------------------------------------------
-- Zone search

function S.FindZones(query)
  buildZones()
  local q1, q2 = PM.NormVariants(query)
  if q1 == "" then return {} end
  local exact, others = {}, {}
  for key, e in pairs(zoneIndex) do
    local best
    for n in pairs(e.names) do
      if n == q1 or n == q2 then
        best = 0
        break
      elseif n:sub(1, #q1) == q1 or n:sub(1, #q2) == q2 then
        best = math.min(best or 9, 1)
      elseif n:find(q1, 1, true) or n:find(q2, 1, true) then
        best = math.min(best or 9, 2)
      end
    end
    if best == 0 then
      exact[#exact + 1] = key
    elseif best then
      others[#others + 1] = { key = key, score = best }
    end
  end
  if #exact > 0 then
    table.sort(exact)
    return exact
  end
  table.sort(others, function(a, b)
    if a.score ~= b.score then return a.score < b.score end
    return a.key < b.key
  end)
  local result = {}
  for i, o in ipairs(others) do result[i] = o.key end
  return result
end

-- Current zone key (English data key) and the zone text the client reports.
function S.CurrentZone()
  buildZones()
  local text
  if GetRealZoneText then text = GetRealZoneText() end
  if (not text or text == "") and GetZoneText then text = GetZoneText() end
  if PM.IsSecret(text) then text = nil end
  if C_Map and C_Map.GetBestMapForUnit then
    local ok, mapID = pcall(C_Map.GetBestMapForUnit, "player")
    if ok and type(mapID) == "number" and not PM.IsSecret(mapID) then
      for _ = 1, 10 do
        if zoneByMap[mapID] then return zoneByMap[mapID], text, mapID end
        local okInfo, info = pcall(C_Map.GetMapInfo, mapID)
        if not okInfo or type(info) ~= "table" then break end
        if info.mapType == ZONE_MAP_TYPE then break end
        if not info.parentMapID or info.parentMapID == 0 then break end
        mapID = info.parentMapID
      end
    end
  end
  if text and text ~= "" then
    local found = S.FindZones(text)
    local q1 = PM.Norm(text)
    for _, key in ipairs(found) do
      local e = zoneIndex[key]
      if e.names[q1] then return key, text end
    end
  end
  return nil, text
end

-- opts.petRef = { familyKey, known = { [key] = rank } }: only ranks the pet's family can learn and the pet does not know.
-- opts.rareOnly: only rare beasts (rare and rare-elite).
-- opts.showAll: include every beast; otherwise only beasts with at least one new, probably new or state-unknown rank.
-- Beasts without teaching data are never dropped silently: result.noTeaching counts them in both modes.
function S.ZoneQuery(zoneKey, opts)
  buildZones()
  buildBeasts()
  opts = opts or {}
  local level = playerLevel()
  local relevant
  if opts.petRef then
    local ref = opts.petRef
    relevant = function(key, rank) return PM.Pet.RankRelevant(key, rank, ref) end
  end
  local entry = zoneIndex[zoneKey]
  local result = {
    kind = "zone", zone = zoneKey, zoneName = PM.ZoneName(zoneKey), uiMapID = entry and entry.uiMapID,
    dungeon = entry and entry.dungeon or false, rows = {}, total = 0, hidden = 0, noTeaching = 0, teachesNothing = 0,
    hasMaybe = false,
    stateKnown = PM.Knowledge.HasState(),
  }
  local beasts = {}
  for _, b in ipairs(beastsByZone[zoneKey] or {}) do beasts[#beasts + 1] = b end
  for _, b in ipairs(collectedBeasts()) do
    if b.zones[1] == zoneKey then beasts[#beasts + 1] = b end
  end
  for _, beast in ipairs(beasts) do
    if not opts.rareOnly or beast.rare then
      local row = makeRow(beast, zoneKey, level, relevant)
      if not row.filteredOut then
        result.total = result.total + 1
        if row.teachesNothing then
          result.teachesNothing = result.teachesNothing + 1
        elseif not row.teaches then
          result.noTeaching = result.noTeaching + 1
        end
        if row.hasMaybe then result.hasMaybe = true end
        if opts.showAll or row.hasNew or row.hasMaybe or row.hasUnknown then
          result.rows[#result.rows + 1] = row
        else
          result.hidden = result.hidden + 1
        end
      end
    end
  end
  sortRows(result.rows)
  result.trainer = trainerRows(relevant)
  local seen = {}
  result.newRanks, result.newBeasts = 0, 0
  for _, row in ipairs(result.rows) do
    if row.hasNew or row.hasMaybe then result.newBeasts = result.newBeasts + 1 end
    for _, t in ipairs(row.teaches or {}) do
      local id = t.key .. ":" .. t.rank
      if (t.status == "new" or t.status == "maybe_new") and not seen[id] then
        seen[id] = true
        result.newRanks = result.newRanks + 1
      end
    end
  end
  return result
end

-- ---------------------------------------------------------------------------------------------------------------
-- Beast search and the unified search (zones, beasts, abilities)

-- Beasts whose English, German or in-game name contains the query (accent and case insensitive), best matches first.
function S.FindBeasts(query, limit)
  local q1, q2 = PM.NormVariants(query)
  if #q1 < 2 then return {} end
  local cache = PM.DB().names[PM.locale]
  if type(cache) ~= "table" then cache = {} end
  local found = {}
  local function consider(beast)
    local names = {}
    addNames(names, beast.en)
    addNames(names, beast.de)
    addNames(names, cache[beast.id])
    local best
    for n in pairs(names) do
      if n == q1 or n == q2 then
        best = 0
        break
      elseif n:sub(1, #q1) == q1 or n:sub(1, #q2) == q2 then
        best = math.min(best or 9, 1)
      elseif n:find(q1, 1, true) or n:find(q2, 1, true) then
        best = math.min(best or 9, 2)
      end
    end
    if best then found[#found + 1] = { beast = beast, score = best, name = PM.BeastName(beast) } end
  end
  for _, beast in ipairs(PM.Data.Beasts or {}) do consider(beast) end
  for _, beast in ipairs(collectedBeasts()) do consider(beast) end
  table.sort(found, function(a, b)
    if a.score ~= b.score then return a.score < b.score end
    if a.name ~= b.name then return a.name < b.name end
    return a.beast.id < b.beast.id
  end)
  local list = {}
  for i, f in ipairs(found) do
    if limit and i > limit then break end
    list[i] = f.beast
  end
  return list, #found
end

-- A beast shaped like a zone-query row (all zones), with zoneNames for the sub line.
function S.BeastRow(beast)
  local row = makeRow(beast, nil, playerLevel())
  row.zoneNames = {}
  for _, z in ipairs(beast.zones or {}) do row.zoneNames[#row.zoneNames + 1] = PM.ZoneName(z) end
  return row
end

-- "Klaue 5" -> "Klaue", 5
local function splitRank(text)
  local name, rank = text:match("^(.-)%s+(%d+)$")
  if name then return name, tonumber(rank) end
  return text, nil
end

-- Result groups for one search text: { zones = { key }, beasts = { beast }, beastTotal, abilities = { { key, rank } } }.
function S.UnifiedSearch(query, beastLimit)
  query = type(query) == "string" and query or ""
  local result = { zones = S.FindZones(query), abilities = {}, query = query }
  result.beasts, result.beastTotal = S.FindBeasts(query, beastLimit or 8)
  local name, rank = splitRank(query)
  for _, key in ipairs(S.FindAbility(name)) do
    local r = rank
    if r and (r < 1 or r > S.MaxRank(key)) then r = nil end
    result.abilities[#result.abilities + 1] = { key = key, rank = r }
  end
  return result
end

-- ---------------------------------------------------------------------------------------------------------------
-- Ability search

local function abilityKeys()
  local wild, trainer = {}, {}
  for key, ab in pairs(PM.Data.Abilities or {}) do
    if ab.kind == "trainer" then trainer[#trainer + 1] = key else wild[#wild + 1] = key end
  end
  table.sort(wild, function(a, b) return PM.AbilityName(a) < PM.AbilityName(b) end)
  table.sort(trainer, function(a, b) return PM.Data.Abilities[a].order < PM.Data.Abilities[b].order end)
  return wild, trainer
end

-- Wild abilities (by name) followed by trainer abilities (in trainer order).
function S.AbilityList()
  local wild, trainer = abilityKeys()
  for _, key in ipairs(trainer) do wild[#wild + 1] = key end
  return wild
end

function S.FindAbility(query)
  local q1, q2 = PM.NormVariants(query)
  if q1 == "" then return {} end
  local exact, others = {}, {}
  for _, key in ipairs(S.AbilityList()) do
    local ab = PM.Data.Abilities[key]
    local names = {}
    addNames(names, ab.en)
    addNames(names, ab.de)
    addNames(names, PM.AbilityName(key))
    local best
    for n in pairs(names) do
      if n == q1 or n == q2 then
        best = 0
        break
      elseif n:find(q1, 1, true) or n:find(q2, 1, true) then
        best = 1
      end
    end
    if best == 0 then exact[#exact + 1] = key elseif best then others[#others + 1] = key end
  end
  if #exact > 0 then return exact end
  return others
end

-- One line per ability for the lists: known rank, number of new (or probably new) ranks, best status, next rank.
function S.AbilityOverview(key)
  local ab = PM.Data.Abilities and PM.Data.Abilities[key]
  if not ab then return nil end
  local o = {
    key = key, name = PM.AbilityName(key), icon = ab.icon, kind = ab.kind, total = #ab.ranks,
    known = PM.Knowledge.MaxRank(key), newCount = 0, maybe = false, unknown = false,
    coverage = PM.Knowledge.AbilityCoverage(key),
  }
  for rank = 1, #ab.ranks do
    local status = PM.Knowledge.Status(key, rank)
    if status == "new" or status == "maybe_new" then
      o.newCount = o.newCount + 1
      if status == "maybe_new" then o.maybe = true end
    elseif status == "unknown_state" then
      o.unknown = true
    end
    if not o.nextRank and status ~= "known" then o.nextRank = rank end
  end
  return o
end

-- Beast of the static data by npc id (nil for unknown ids).
function S.BeastById(npcId)
  if not beastById then
    beastById = {}
    for _, beast in ipairs(PM.Data.Beasts or {}) do beastById[beast.id] = beast end
  end
  return beastById[npcId]
end

-- Teaching beasts of the static data by ability and rank, built once: { [key] = { [rank] = { beast, ... } } }.
local function buildTeacherIndex()
  teacherIndex = {}
  for _, beast in ipairs(PM.Data.Beasts or {}) do
    for key, rank in pairs(S.Teaches(beast) or {}) do
      local byKey = teacherIndex[key]
      if not byKey then
        byKey = {}
        teacherIndex[key] = byKey
      end
      byKey[rank] = byKey[rank] or {}
      table.insert(byKey[rank], beast)
    end
  end
end

-- { count, best = beast with the lowest level (rare/elite win ties), zoneName } for one ability rank; count 0 when no
-- beast of the data teaches it.
function S.TeacherSummary(key, rank)
  if not teacherIndex then buildTeacherIndex() end
  local list = teacherIndex[key] and teacherIndex[key][rank] or {}
  local best
  for _, beast in ipairs(list) do
    local level, bestLevel = beast.minLevel or 999, best and (best.minLevel or 999)
    if not best or level < bestLevel
        or (level == bestLevel and ((beast.rare or beast.elite) and not (best.rare or best.elite))) then
      best = beast
    end
  end
  local summary = { count = #list, best = best }
  if best then summary.zoneName = best.zones and best.zones[1] and PM.ZoneName(best.zones[1]) or L.zone_unknown end
  return summary
end

-- Beasts of the data that teach this ability rank.
function S.TeachersOf(key, rank)
  if not teacherIndex then buildTeacherIndex() end
  return teacherIndex[key] and teacherIndex[key][rank] or {}
end

-- Zones where at least one teacher of the ability rank spawns: list of { zoneKey, name, count, current }, the current zone
-- first, then by name; count = teachers in that zone. Second result: number of teachers. currentZone may be nil.
function S.TeacherZones(key, rank, currentZone)
  local counts, total = {}, 0
  for _, beast in ipairs(S.TeachersOf(key, rank)) do
    total = total + 1
    local seen = {}
    for _, z in ipairs(beast.zones or {}) do
      if not seen[z] then
        seen[z] = true
        counts[z] = (counts[z] or 0) + 1
      end
    end
  end
  local list = {}
  for z, count in pairs(counts) do
    list[#list + 1] = { zoneKey = z, name = PM.ZoneName(z), count = count, current = z == currentZone }
  end
  table.sort(list, function(a, b)
    if a.current ~= b.current then return a.current end
    return a.name < b.name
  end)
  return list, total
end

-- Rows of an ability query limited to one zone (all rows when zoneKey is nil).
function S.FilterByZone(rows, zoneKey)
  if not zoneKey then return rows end
  local out = {}
  for _, row in ipairs(rows) do
    for _, z in ipairs(row.beast.zones or {}) do
      if z == zoneKey then
        out[#out + 1] = row
        break
      end
    end
  end
  return out
end

-- Continent map id of a zone key (nil when the map API or the zone's map id is missing).
local function continentOf(zoneKey)
  local ze = S.ZoneEntry(zoneKey)
  local mapID = ze and ze.uiMapID
  if not mapID or not (C_Map and C_Map.GetMapInfo) then return nil end
  local continentType = (Enum and Enum.UIMapType and Enum.UIMapType.Continent) or 2
  for _ = 1, 10 do
    local ok, info = pcall(C_Map.GetMapInfo, mapID)
    if not ok or type(info) ~= "table" then return nil end
    if info.mapType == continentType then return mapID end
    if not info.parentMapID or info.parentMapID == 0 then return nil end
    mapID = info.parentMapID
  end
  return nil
end

-- Best teaching beast of a rank for the player: tameable by the player, nearest zone tier (0 current zone, 1 same
-- continent, 2 elsewhere), then level closest to the player. Returns beast, zoneKey, tier, levelDiff or nil.
local function bestTeacher(key, rank, zoneKey, continent, getContinent, playerLevel)
  local best
  for _, beast in ipairs(S.TeachersOf(key, rank)) do
    if not (playerLevel and beast.minLevel and beast.minLevel > playerLevel) then
      local tier, zone = 3, nil
      for _, z in ipairs(beast.zones or {}) do
        local t = 2
        if z == zoneKey then
          t = 0
        elseif continent and getContinent(z) == continent then
          t = 1
        end
        if t < tier then tier, zone = t, z end
      end
      if tier == 3 then tier, zone = 2, beast.zones and beast.zones[1] or nil end
      local mid = ((beast.minLevel or 0) + (beast.maxLevel or beast.minLevel or 0)) / 2
      local diff = playerLevel and math.abs(mid - playerLevel) or 0
      local better = not best or tier < best.tier or (tier == best.tier and (diff < best.diff
        or (diff == best.diff and beast.id < best.beast.id)))
      if better then best = { beast = beast, zone = zone, tier = tier, diff = diff } end
    end
  end
  return best
end

-- The best next targets for a pet: per beast-taught ability the highest rank that is new for the hunter, relevant for the
-- pet (PM.Pet.RankRelevant), within the pet's level (+ levelSlack, marked stretch) and taught by a tameable beast; ranks
-- below that are superseded. Sorted by zone tier, then beast level distance to the player, then name.
-- opts: petLevel, playerLevel, levelSlack (5), limit (5), continentOf(zoneKey) (default via C_Map).
-- Returns list of { key, name, icon, rank, level, stretch, beast, zoneKey, zoneName, tier, diff }.
function S.Recommendations(petRef, zoneKey, opts)
  opts = opts or {}
  if not petRef then return {} end
  local limit = opts.limit or 5
  local slack = opts.levelSlack or 5
  local petLevel = opts.petLevel
  local level = opts.playerLevel or playerLevel()
  local cache = {}
  local base = opts.continentOf or continentOf
  local function getContinent(z)
    if cache[z] == nil then cache[z] = base(z) or false end
    return cache[z] or nil
  end
  local continent = zoneKey and getContinent(zoneKey) or nil
  local list = {}
  for key, ab in pairs(PM.Data.Abilities or {}) do
    if ab.kind == "wild" then
      local hunterMax = PM.Knowledge.MaxRank(key)
      for rank = #ab.ranks, hunterMax + 1, -1 do
        local status = PM.Knowledge.Status(key, rank)
        local need = ab.ranks[rank].level
        if (status == "new" or status == "maybe_new") and PM.Pet.RankRelevant(key, rank, petRef)
            and (not petLevel or need <= petLevel + slack) then
          local best = bestTeacher(key, rank, zoneKey, continent, getContinent, level)
          if best then
            list[#list + 1] = {
              key = key, name = PM.AbilityName(key), icon = ab.icon, rank = rank, level = need,
              stretch = petLevel ~= nil and need > petLevel, beast = best.beast, zoneKey = best.zone,
              zoneName = best.zone and PM.ZoneName(best.zone) or L.zone_unknown, tier = best.tier, diff = best.diff,
            }
            break
          end
        end
      end
    end
  end
  table.sort(list, function(a, b)
    if a.tier ~= b.tier then return a.tier < b.tier end
    if a.diff ~= b.diff then return a.diff < b.diff end
    if a.name ~= b.name then return a.name < b.name end
    return a.rank > b.rank
  end)
  for i = #list, limit + 1, -1 do list[i] = nil end
  return list
end

-- The zones where the most abilities can gain a new rank for the pet right now. Candidate ranks are filtered like in
-- S.Recommendations; per zone and ability only the highest rank taught there by a tameable beast counts. Dungeon zones are
-- skipped. Sorted by count, then zone tier (0 opts.zoneKey, 1 same continent, 2 elsewhere), then mean level distance of
-- the chosen beasts to the player, then zone name.
-- opts: petLevel, playerLevel, levelSlack (5), limit (3), zoneKey, continentOf(zoneKey) (default via C_Map).
-- Returns list of { zoneKey, zoneName, count, tier, items = { { key, name, icon, rank, stretch }, ... } } with items
-- sorted by name.
function S.BestZones(petRef, opts)
  opts = opts or {}
  if not petRef then return {} end
  local limit = opts.limit or 3
  local slack = opts.levelSlack or 5
  local petLevel = opts.petLevel
  local level = opts.playerLevel or playerLevel()
  local here = opts.zoneKey
  local base = opts.continentOf or continentOf
  local continent = here and base(here) or nil
  local zones = {}
  for key, ab in pairs(PM.Data.Abilities or {}) do
    if ab.kind == "wild" then
      local claimed = {}
      for rank = #ab.ranks, PM.Knowledge.MaxRank(key) + 1, -1 do
        local status = PM.Knowledge.Status(key, rank)
        local need = ab.ranks[rank].level
        if (status == "new" or status == "maybe_new") and PM.Pet.RankRelevant(key, rank, petRef)
            and (not petLevel or need <= petLevel + slack) then
          for _, beast in ipairs(S.TeachersOf(key, rank)) do
            if not (level and beast.minLevel and beast.minLevel > level) then
              local mid = ((beast.minLevel or 0) + (beast.maxLevel or beast.minLevel or 0)) / 2
              local diff = level and math.abs(mid - level) or 0
              for _, z in ipairs(beast.zones or {}) do
                local ze = S.ZoneEntry(z)
                if not (ze and ze.dungeon) then
                  local zone = zones[z]
                  if not zone then
                    zone = { zoneKey = z, zoneName = PM.ZoneName(z), count = 0, items = {} }
                    zones[z] = zone
                  end
                  local item = claimed[z]
                  if not item then
                    item = {
                      key = key, name = PM.AbilityName(key), icon = ab.icon, rank = rank,
                      stretch = petLevel ~= nil and need > petLevel, diff = diff,
                    }
                    claimed[z] = item
                    zone.items[#zone.items + 1] = item
                    zone.count = zone.count + 1
                  elseif item.rank == rank and diff < item.diff then
                    item.diff = diff
                  end
                end
              end
            end
          end
        end
      end
    end
  end
  local list = {}
  for _, zone in pairs(zones) do
    local sum = 0
    for _, item in ipairs(zone.items) do sum = sum + item.diff end
    zone.diff = sum / zone.count
    if zone.zoneKey == here then
      zone.tier = 0
    elseif continent and base(zone.zoneKey) == continent then
      zone.tier = 1
    else
      zone.tier = 2
    end
    table.sort(zone.items, function(a, b) return a.name < b.name end)
    list[#list + 1] = zone
  end
  table.sort(list, function(a, b)
    if a.count ~= b.count then return a.count > b.count end
    if a.tier ~= b.tier then return a.tier < b.tier end
    if a.diff ~= b.diff then return a.diff < b.diff end
    return a.zoneName < b.zoneName
  end)
  for i = #list, limit + 1, -1 do list[i] = nil end
  return list
end

function S.MaxRank(key)
  local ab = PM.Data.Abilities and PM.Data.Abilities[key]
  return ab and #ab.ranks or 0
end

-- rank nil = every rank. Trainer abilities have no beast list.
function S.AbilityQuery(key, rank)
  local ab = PM.Data.Abilities and PM.Data.Abilities[key]
  if not ab then return nil end
  local result = {
    kind = "ability", ability = key, abilityName = PM.AbilityName(key), rank = rank, rows = {},
    trainer = ab.kind == "trainer", stateKnown = PM.Knowledge.HasState(), ranks = {},
  }
  for r, info in ipairs(ab.ranks) do
    if not rank or rank == r then
      result.ranks[#result.ranks + 1] = {
        rank = r, petLevel = info.level, tp = info.tp, status = PM.Knowledge.Status(key, r),
      }
    end
  end
  if result.trainer then return result end
  local level = playerLevel()
  for _, beast in ipairs(PM.Data.Beasts or {}) do
    local taught = S.Teaches(beast)
    local r = taught and taught[key]
    if r and (not rank or rank == r) then
      local row = makeRow(beast, nil, level)
      row.focusKey, row.focusRank = key, r
      row.zoneNames = {}
      for _, z in ipairs(beast.zones) do row.zoneNames[#row.zoneNames + 1] = PM.ZoneName(z) end
      result.rows[#result.rows + 1] = row
    end
  end
  table.sort(result.rows, function(a, b)
    local la, lb = a.minLevel or 999, b.minLevel or 999
    if la ~= lb then return la < lb end
    if a.focusRank ~= b.focusRank then return a.focusRank < b.focusRank end
    return a.name < b.name
  end)
  return result
end

-- ---------------------------------------------------------------------------------------------------------------
-- Names seen in game (Collector)

function S.CacheName(npcId, name)
  local names = PM.DB().names
  local cache = names[PM.locale]
  if type(cache) ~= "table" then
    cache = {}
    names[PM.locale] = cache
  end
  if cache[npcId] == name then return false end
  if cache[npcId] == nil then
    local n = 0
    for _ in pairs(cache) do
      n = n + 1
      if n >= MAX_NAMES then return false end
    end
  end
  cache[npcId] = name
  return true
end
