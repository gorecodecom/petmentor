-- PetMentor - Core: namespace helpers, SavedVariables access, safe calls, event bus.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local ADDON, PM = ...
local L = PM.L

PM.ADDON = ADDON
PM.Data = PM.Data or {}

local function metadata(field)
  local fn = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  if fn then
    local ok, value = pcall(fn, ADDON, field)
    if ok then return value end
  end
end
PM.version = metadata("Version") or "1.1.0"

PM.DEFAULTS = {
  autoMode = true,
  alertChat = true,
  alertFrame = false,
  alertPetOnly = true,
  zonePetOnly = false,
  tooltipHint = true,
  showAll = false,
  rareOnly = false,
  petTabOnTrainer = true,
  minimapPins = true,
  worldMapPins = true,
  tomtom = false,
  hungerAlert = true,
  hungerContent = true,
  rareAlert = true,
  teacherHint = true,
}
PM.SETTING_ORDER = { "autoMode", "alertChat", "alertFrame", "alertPetOnly", "showAll", "worldMapPins", "minimapPins", "tomtom", "petTabOnTrainer", "tooltipHint",
  "hungerAlert", "hungerContent", "rareAlert", "teacherHint" }

-- Where each SavedVariable came from: "loaded", or "defaulted" when the client handed us nothing usable.
PM.svStatus = { db = "not checked", char = "not checked" }

-- ---------------------------------------------------------------------------------------------------------------
-- Printing and safe calls

function PM.Print(msg)
  local text = "|cff33ff99PetMentor|r: " .. tostring(msg)
  if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
    DEFAULT_CHAT_FRAME:AddMessage(text)
  else
    print(text)
  end
end

local warned = {}

function PM.ReportError(err, errKey)
  err = tostring(err)
  local k = errKey or err:sub(1, 120)
  if warned[k] then return end
  warned[k] = true
  PM.Print(L.error_short .. " " .. err:sub(1, 200))
end

local function finish(ok, ...)
  if not ok then PM.ReportError((...)) end
  return ok, ...
end

-- Calls fn in protected mode; an error is reported once per distinct message instead of raising a Lua error popup.
function PM.SafeCall(fn, ...)
  if type(fn) ~= "function" then return false end
  return finish(pcall(fn, ...))
end

function PM.After(seconds, fn)
  if C_Timer and C_Timer.After then
    C_Timer.After(seconds, function() PM.SafeCall(fn) end)
  end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Secret values (Midnight): treat as unknown.

function PM.IsSecret(value)
  if issecretvalue then
    local ok, secret = pcall(issecretvalue, value)
    return ok and secret and true or false
  end
  return false
end

function PM.Clean(value)
  if PM.IsSecret(value) then return nil end
  return value
end

-- tostring that never fails, also for secret values.
function PM.Str(value)
  if PM.IsSecret(value) then return "<secret>" end
  local ok, text = pcall(tostring, value)
  if ok then return text end
  return "<?>"
end

function PM.InCombat()
  return InCombatLockdown and InCombatLockdown() or false
end

function PM.IsHunter()
  if not UnitClass then return false end
  local ok, _, class = pcall(UnitClass, "player")
  return ok and class == "HUNTER"
end

-- npc id of a Creature or Vehicle guid, nil for anything else (players, pets, unreadable or secret guids).
function PM.NpcIdFromGuid(guid)
  if type(guid) ~= "string" or PM.IsSecret(guid) then return nil end
  local kind, _, _, _, _, npc = strsplit("-", guid)
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(npc)
end

function PM.FormatTime(ts)
  if type(ts) ~= "number" then return "-" end
  local ok, text = pcall(date, "%Y-%m-%d %H:%M", ts)
  return ok and text or "-"
end

-- ---------------------------------------------------------------------------------------------------------------
-- Text normalization for searching: lowercase, accents stripped, punctuation and spaces ignored.
-- Two variants because German umlauts are typed both ways (ae/a): NormVariants returns both.

local SIMPLE = {
  ["ä"] = "a", ["Ä"] = "a", ["ö"] = "o", ["Ö"] = "o", ["ü"] = "u", ["Ü"] = "u", ["ß"] = "ss",
  ["à"] = "a", ["á"] = "a", ["â"] = "a", ["ã"] = "a", ["å"] = "a", ["À"] = "a", ["Á"] = "a", ["Â"] = "a",
  ["è"] = "e", ["é"] = "e", ["ê"] = "e", ["ë"] = "e", ["È"] = "e", ["É"] = "e", ["Ê"] = "e", ["Ë"] = "e",
  ["ì"] = "i", ["í"] = "i", ["î"] = "i", ["ï"] = "i", ["Ì"] = "i", ["Í"] = "i", ["Î"] = "i", ["Ï"] = "i",
  ["ò"] = "o", ["ó"] = "o", ["ô"] = "o", ["õ"] = "o", ["Ò"] = "o", ["Ó"] = "o", ["Ô"] = "o",
  ["ù"] = "u", ["ú"] = "u", ["û"] = "u", ["Ù"] = "u", ["Ú"] = "u", ["Û"] = "u",
  ["ñ"] = "n", ["Ñ"] = "n", ["ç"] = "c", ["Ç"] = "c", ["ÿ"] = "y",
}
local EXPANDED = { ["ä"] = "ae", ["Ä"] = "ae", ["ö"] = "oe", ["Ö"] = "oe", ["ü"] = "ue", ["Ü"] = "ue" }

local function normalize(text, expand)
  if type(text) ~= "string" then return "" end
  text = text:gsub("\226\128[\152\153]", "") -- typographic apostrophes
  text = text:gsub("[\195][\128-\191]", function(ch)
    return (expand and EXPANDED[ch]) or SIMPLE[ch] or ch
  end)
  text = text:lower()
  text = text:gsub("[%s%p]", "")
  return text
end

function PM.Norm(text)
  return normalize(text, false)
end

function PM.NormVariants(text)
  return normalize(text, false), normalize(text, true)
end

-- ---------------------------------------------------------------------------------------------------------------
-- SavedVariables: every access goes through these tolerant accessors.

local function tableField(parent, key)
  local value = parent[key]
  if type(value) ~= "table" then
    value = {}
    parent[key] = value
  end
  return value
end

function PM.DB()
  local db = _G.PetMentorDB
  if type(db) ~= "table" then
    db = {}
    _G.PetMentorDB = db
    PM.svStatus.db = "defaulted"
  end
  tableField(db, "settings")
  tableField(db, "collected")
  tableField(db, "names")
  tableField(db, "debug")
  tableField(db, "ui")
  tableField(db, "migrations")
  tableField(db, "observedTeach")
  return db
end

function PM.CharDB()
  local db = _G.PetMentorCharDB
  if type(db) ~= "table" then
    db = {}
    _G.PetMentorCharDB = db
    PM.svStatus.char = "defaulted"
  end
  tableField(db, "known")
  tableField(db, "manual")
  tableField(db, "alertSeen")
  return db
end

function PM.Setting(key)
  local default = PM.DEFAULTS[key]
  local value = PM.DB().settings[key]
  if type(value) ~= type(default) then return default end
  return value
end

function PM.SetSetting(key, value)
  if PM.DEFAULTS[key] == nil then return end
  PM.DB().settings[key] = value and true or false
  PM.Fire("SETTINGS_CHANGED", key)
end

-- ---------------------------------------------------------------------------------------------------------------
-- Internal callbacks and the single event frame

local callbacks = {}

function PM.On(name, fn)
  local list = callbacks[name]
  if not list then
    list = {}
    callbacks[name] = list
  end
  list[#list + 1] = fn
end

function PM.Fire(name, ...)
  local list = callbacks[name]
  if not list then return end
  for i = 1, #list do PM.SafeCall(list[i], ...) end
end

local frame = CreateFrame("Frame")
local handlers = {}

function PM.RegisterEvent(event, fn)
  local list = handlers[event]
  if not list then
    list = {}
    handlers[event] = list
    pcall(frame.RegisterEvent, frame, event)
  end
  list[#list + 1] = fn
end

frame:SetScript("OnEvent", function(_, event, ...)
  local list = handlers[event]
  if not list then return end
  for i = 1, #list do PM.SafeCall(list[i], event, ...) end
end)

PM.RegisterEvent("ADDON_LOADED", function(_, name)
  if name ~= ADDON then return end
  PM.svStatus.db = type(_G.PetMentorDB) == "table" and "loaded" or "defaulted"
  PM.svStatus.char = type(_G.PetMentorCharDB) == "table" and "loaded" or "defaulted"
  local settings = PM.DB().settings
  -- one-time migration: the alert window became opt-in (its old default was on)
  local migrations = PM.DB().migrations
  if not migrations.alertFrameOff then
    migrations.alertFrameOff = true
    settings.alertFrame = false
  end
  for key, default in pairs(PM.DEFAULTS) do
    if type(settings[key]) ~= type(default) then settings[key] = default end
  end
  PM.CharDB()
  PM.loaded = true
  PM.Fire("ADDON_LOADED")
end)

-- The per-character file is keyed by name and realm, so a deleted and recreated character inherits the old one. The
-- player GUID identifies the character: data of another owner, or of an unknown one (saved before this check existed),
-- is dropped. Returns true when anything was dropped.
function PM.ClaimCharDB(guid)
  if type(guid) ~= "string" or guid == "" or PM.IsSecret(guid) then return false end
  local db = PM.CharDB()
  if db.owner == guid then return false end
  local stale = next(db.known) ~= nil or next(db.manual) ~= nil or db.lastPet ~= nil
  _G.PetMentorCharDB = { owner = guid }
  PM.CharDB()
  return stale
end

PM.RegisterEvent("PLAYER_LOGIN", function()
  if PM.ClaimCharDB(UnitGUID and UnitGUID("player")) then PM.Print(PM.L.chardb_reset) end
  PM.Fire("PLAYER_LOGIN")
end)
