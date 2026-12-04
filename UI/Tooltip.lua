-- PetMentor - Unit tooltip hint: one line per ability rank a tameable beast teaches, colored by what it means for you.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L
local UI = PM.UI

local T = {}
PM.Tooltip = T

local MAX_LINES = 4
local NOT_FOR_PET_COLOR = { 0.55, 0.65, 0.85 }

-- Taught ranks of a beast as { name, rank, petLevel, label, color } entries (label and color: what the rank means for you
-- and your pet), plus the beast's row. Empty entries for beasts without known teaching data.
function T.Entries(beast)
  local entries = {}
  if not beast then return entries end
  local row = PM.Search.BeastRow(beast)
  if not PM.Search.Teaches(beast) or not row.teaches then return entries, row end
  local ref = PM.Pet.Reference()
  for _, t in ipairs(row.teaches) do
    local label, color = UI.StatusLabel(t.status), UI.StatusColor(t.status)
    if t.status ~= "known" and ref and not PM.Pet.RankRelevant(t.key, t.rank, ref) then
      label, color = L.tip_not_pet, NOT_FOR_PET_COLOR
    end
    entries[#entries + 1] = { name = t.name, rank = t.rank, petLevel = t.petLevel, label = label, color = color }
  end
  return entries, row
end

-- Lines for the beast with this guid: list of { text, r, g, b }. Empty for non-hunters, when the setting is off, for
-- beasts that are not in the data or teach nothing known, and for unreadable guids.
function T.Lines(guid)
  local lines = {}
  if not PM.Setting("tooltipHint") or not PM.IsHunter() then return lines end
  local npcId = PM.NpcIdFromGuid(guid)
  for _, e in ipairs(T.Entries(npcId and PM.Search.BeastById(npcId))) do
    if #lines >= MAX_LINES then
      lines[#lines + 1] = { "...", 0.6, 0.6, 0.6 }
      break
    end
    lines[#lines + 1] = {
      string.format(L.tip_line, e.name, e.rank, string.format(L.pet_level_n, e.petLevel), e.label), e.color[1], e.color[2], e.color[3],
    }
  end
  return lines
end

-- Tooltip text without colour codes, textures and atlases, trimmed.
local function plain(text)
  text = text:gsub("|T.-|t", ""):gsub("|A.-|a", ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Reads the game's own tameable block of a shown unit tooltip: a "<label>: <family>" line, then one line per ability with
-- an icon ("|T..|t Bite 2 |T..|t"). Returns { [abilityKey] = rank } (empty when the block lists none), or nil when the
-- tooltip has no such block for this family.
function T.ReadNative(tooltip, familyName)
  local name = tooltip.GetName and tooltip:GetName()
  local count = tooltip.NumLines and tooltip:NumLines()
  if type(name) ~= "string" or type(count) ~= "number" or type(familyName) ~= "string" then return nil end
  local family, found, teaches = PM.Norm(familyName), false, {}
  for i = 2, count do
    local fs = _G[name .. "TextLeft" .. i]
    local raw = fs and fs.GetText and fs:GetText()
    if type(raw) == "string" and not PM.IsSecret(raw) then
      local text = plain(raw)
      if not found then
        local value = text:match("^[^:]+:%s*(.-)$")
        found = value ~= nil and PM.Norm(value) == family
      elseif raw:find("|T", 1, true) or raw:find("|A", 1, true) then
        local abilityName, rank = text:gsub("[^%w%)]+$", ""):match("^(.-)%s+(%d+)$")
        local key = abilityName and PM.Knowledge.MatchKey(abilityName)
        if key then teaches[key] = tonumber(rank) end
      end
    end
  end
  return found and teaches or nil
end

-- Remembers what the game's tooltip says this beast teaches (see PM.Search.ObserveTeaches).
local function observe(tooltip, guid)
  local npcId = PM.NpcIdFromGuid(guid)
  local beast = npcId and PM.Search.BeastById(npcId)
  if not beast then return end
  local teaches = T.ReadNative(tooltip, PM.FamilyName(beast.family))
  if teaches then PM.Search.ObserveTeaches(npcId, teaches) end
end

local function addLines(tooltip, guid)
  observe(tooltip, guid)
  local lines = T.Lines(guid)
  if #lines == 0 then return end
  for _, line in ipairs(lines) do tooltip:AddLine(line[1], line[2], line[3], line[4]) end
  tooltip:Show()
end

-- Tooltip post call (TooltipDataProcessor): data.guid, or the guid of the unit the tooltip shows.
local function onUnitData(tooltip, data)
  if tooltip ~= GameTooltip then return end
  local guid = type(data) == "table" and data.guid or nil
  if not guid and tooltip.GetUnit then
    local _, unit = tooltip:GetUnit()
    if unit and UnitGUID then guid = UnitGUID(unit) end
  end
  addLines(tooltip, guid)
end

-- Legacy script hook.
local function onTooltipSetUnit(tooltip)
  local _, unit = tooltip:GetUnit()
  if unit and UnitGUID then addLines(tooltip, UnitGUID(unit)) end
end

local installed = false

-- Hooks the unit tooltip once: TooltipDataProcessor when available, otherwise GameTooltip's OnTooltipSetUnit.
function T.Install()
  if installed then return true end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType
      and Enum.TooltipDataType.Unit then
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, function(tooltip, data)
      PM.SafeCall(onUnitData, tooltip, data)
    end)
    installed = true
  elseif GameTooltip and GameTooltip.HookScript then
    GameTooltip:HookScript("OnTooltipSetUnit", function(tooltip) PM.SafeCall(onTooltipSetUnit, tooltip) end)
    installed = true
  end
  return installed
end

PM.On("PLAYER_LOGIN", function() T.Install() end)
