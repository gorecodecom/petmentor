-- PetMentor - Collector: remembers beast names (per client locale) and tameable beasts that are missing from the data.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...

local C = {}
PM.Collector = C

local MAX_SPOTS = 20 -- coordinates (x,y pairs) kept per collected beast
local MAX_COLLECTED = 500
local SIGHTING_INTERVAL = 30

local namesSeen = {}
local lastSighting = {}

local function npcIdFromGuid(guid)
  if type(guid) ~= "string" or PM.IsSecret(guid) then return nil end
  local kind, _, _, _, _, npc = strsplit("-", guid)
  if kind ~= "Creature" and kind ~= "Vignette" then return nil end
  return tonumber(npc)
end

local function isBeastType(creatureType)
  if type(creatureType) ~= "string" then return false end
  local n = PM.Norm(creatureType)
  return n:find("beast", 1, true) ~= nil or n:find("wildtier", 1, true) ~= nil
end

-- Localized family name -> English data key (tameable families only).
local function familyKey(localized)
  if type(localized) ~= "string" or PM.IsSecret(localized) then return nil end
  local n = PM.Norm(localized)
  for key, fam in pairs(PM.Data.Families or {}) do
    if PM.Norm(key) == n or (fam.de and PM.Norm(fam.de) == n) then return key end
  end
  return nil
end

local function knownBeast(npcId)
  if not C.byId then
    C.byId = {}
    for _, b in ipairs(PM.Data.Beasts or {}) do C.byId[b.id] = b end
  end
  return C.byId[npcId]
end

local function playerSpot()
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
  local mapID = C_Map.GetBestMapForUnit("player")
  if type(mapID) ~= "number" or PM.IsSecret(mapID) then return nil end
  local pos = C_Map.GetPlayerMapPosition(mapID, "player")
  if not pos or not pos.GetXY then return nil end
  local x, y = pos:GetXY()
  if type(x) ~= "number" or type(y) ~= "number" or PM.IsSecret(x) or PM.IsSecret(y) then return nil end
  return mapID, math.floor(x * 1000 + 0.5) / 1000, math.floor(y * 1000 + 0.5) / 1000
end

local function addSpot(entry, x, y)
  local spots = entry.spots
  if type(spots) ~= "table" then
    spots = {}
    entry.spots = spots
  end
  local valid = true
  for i = 1, #spots do
    if type(spots[i]) ~= "number" then valid = false end
  end
  if not valid or #spots % 2 == 1 then
    spots = {}
    entry.spots = spots
  end
  for i = 1, #spots, 2 do
    if math.abs(spots[i] - x) < 0.01 and math.abs(spots[i + 1] - y) < 0.01 then return end
  end
  if #spots >= MAX_SPOTS then return end
  spots[#spots + 1] = x
  spots[#spots + 1] = y
end

local function collect(unit, npcId, name, familyText)
  local collected = PM.DB().collected
  local now = lastSighting[npcId]
  local t = time()
  if now and t - now < SIGHTING_INTERVAL then return end
  lastSighting[npcId] = t

  local entry = collected[npcId]
  if type(entry) ~= "table" then
    local count = 0
    for _ in pairs(collected) do count = count + 1 end
    if count >= MAX_COLLECTED then return end
    entry = { name = name, family = familyKey(familyText), firstSeen = t }
    collected[npcId] = entry
  end
  entry.lastSeen = t
  entry.name = name
  entry.family = entry.family or familyKey(familyText)
  local level = UnitLevel and UnitLevel(unit)
  if type(level) == "number" and not PM.IsSecret(level) and level > 0 then entry.level = level end

  local zoneKey, zoneText = PM.Search.CurrentZone()
  entry.zone = zoneKey or zoneText or entry.zone
  local mapID, x, y = playerSpot()
  if mapID then
    entry.uiMapID = mapID
    addSpot(entry, x, y)
  end
  PM.Search.Invalidate()
  PM.Fire("COLLECTED_CHANGED")
end

function C.Handle(unit)
  if PM.InCombat() then return end
  if not unit or not UnitExists or not UnitExists(unit) then return end
  -- a secret answer counts as "skip"
  local isPlayer = UnitIsPlayer and UnitIsPlayer(unit)
  if PM.IsSecret(isPlayer) or isPlayer then return end
  local controlled = UnitPlayerControlled and UnitPlayerControlled(unit)
  if PM.IsSecret(controlled) or controlled then return end
  local family = UnitCreatureFamily and UnitCreatureFamily(unit)
  local creatureType = UnitCreatureType and UnitCreatureType(unit)
  if PM.IsSecret(family) then family = nil end
  if PM.IsSecret(creatureType) then creatureType = nil end
  if not family and not isBeastType(creatureType) then return end

  local npcId = npcIdFromGuid(UnitGUID and UnitGUID(unit))
  local name = UnitName and UnitName(unit)
  if not npcId or type(name) ~= "string" or name == "" or PM.IsSecret(name) then return end

  local known = knownBeast(npcId)
  if known then
    if not namesSeen[npcId] then
      namesSeen[npcId] = true
      PM.Search.CacheName(npcId, name)
    end
    return
  end
  if isBeastType(creatureType) and familyKey(family) then
    PM.Search.CacheName(npcId, name)
    collect(unit, npcId, name, family)
  end
end

function C.Count()
  local n = 0
  for _ in pairs(PM.DB().collected) do n = n + 1 end
  return n
end

function C.Clear()
  PM.DB().collected = {}
  lastSighting = {}
  PM.Search.Invalidate()
  PM.Fire("COLLECTED_CHANGED")
end

local function onTarget() C.Handle("target") end
local function onMouseover() C.Handle("mouseover") end

PM.RegisterEvent("PLAYER_TARGET_CHANGED", onTarget)
PM.RegisterEvent("UPDATE_MOUSEOVER_UNIT", onMouseover)
