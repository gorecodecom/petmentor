-- PetMentor - Unit tooltip hint: one line per ability rank a tameable beast teaches, colored by what it means for you.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L
local UI = PM.UI

local T = {}
PM.Tooltip = T

local MAX_LINES = 4
local NOT_FOR_PET_COLOR = { 0.55, 0.65, 0.85 }
local TOO_LOW_COLOR = { 0.6, 0.6, 0.6 }

-- npc id of a Creature or Vehicle guid, nil for anything else (players, pets, unreadable or secret guids).
local function npcIdFromGuid(guid)
  if type(guid) ~= "string" or PM.IsSecret(guid) then return nil end
  local kind, _, _, _, _, npc = strsplit("-", guid)
  if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
  return tonumber(npc)
end

-- Lines for the beast with this guid: list of { text, r, g, b }. Empty for non-hunters, when the setting is off, for
-- beasts that are not in the data or teach nothing known, and for unreadable guids. unitLevel (optional): the level of
-- the specimen; ranks above it are shown as "only from beast level N".
function T.Lines(guid, unitLevel)
  local lines = {}
  if not PM.Setting("tooltipHint") or not PM.IsHunter() then return lines end
  local npcId = npcIdFromGuid(guid)
  local beast = npcId and PM.Search.BeastById(npcId)
  if not beast or not beast.teaches then return lines end
  local row = PM.Search.BeastRow(beast, unitLevel)
  if not row.teaches then return lines end
  local ref = PM.Pet.Reference()
  for i, t in ipairs(row.teaches) do
    if #lines >= MAX_LINES then
      lines[#lines + 1] = { "...", 0.6, 0.6, 0.6 }
      break
    end
    local label, color = UI.StatusLabel(t.status), UI.StatusColor(t.status)
    if t.tooLow then
      label, color = string.format(L.tip_too_low, t.petLevel), TOO_LOW_COLOR
    elseif t.status ~= "known" and ref and not PM.Pet.RankRelevant(t.key, t.rank, ref) then
      label, color = L.tip_not_pet, NOT_FOR_PET_COLOR
    end
    lines[#lines + 1] = {
      string.format(L.tip_line, t.name, t.rank, string.format(L.pet_level_n, t.petLevel), label), color[1], color[2], color[3],
    }
  end
  return lines
end

-- Level of a unit, nil when unknown ("??" bosses report -1) or secret.
local function unitLevelOf(unit)
  if not (unit and UnitLevel) then return nil end
  local ok, level = pcall(UnitLevel, unit)
  if not ok or PM.IsSecret(level) or type(level) ~= "number" or level < 1 then return nil end
  return level
end

local function addLines(tooltip, guid, unit)
  local lines = T.Lines(guid, unitLevelOf(unit))
  if #lines == 0 then return end
  for _, line in ipairs(lines) do tooltip:AddLine(line[1], line[2], line[3], line[4]) end
  tooltip:Show()
end

-- Tooltip post call (TooltipDataProcessor): data.guid, or the guid of the unit the tooltip shows.
local function onUnitData(tooltip, data)
  if tooltip ~= GameTooltip then return end
  local guid = type(data) == "table" and data.guid or nil
  local unit
  if tooltip.GetUnit then _, unit = tooltip:GetUnit() end
  if not guid and unit and UnitGUID then guid = UnitGUID(unit) end
  addLines(tooltip, guid, unit)
end

-- Legacy script hook.
local function onTooltipSetUnit(tooltip)
  local _, unit = tooltip:GetUnit()
  if unit and UnitGUID then addLines(tooltip, UnitGUID(unit), unit) end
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
