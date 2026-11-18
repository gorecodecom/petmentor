-- PetMentor - Automatic mode: tells a hunter which new pet ability ranks can be learned in the zone just entered.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L

local A = {}
PM.ZoneAlert = A

local DELAY = 2
local HIDE_AFTER = 20
local MAX_CHAT = 230
local MAX_BEASTS_PER_RANK = 3

local hintShown = false
local pending = false
local alertFrame
local hideToken = 0

-- Groups the new ranks of a zone result: list of { name, rank, petLevel, beasts = { names } } in ability order.
local function collect(result)
  local groups, order = {}, {}
  for _, row in ipairs(result.rows) do
    if (row.hasNew or row.hasMaybe) and not row.tooHigh then
      for _, t in ipairs(row.teaches or {}) do
        if t.status == "new" or t.status == "maybe_new" then
          local id = t.key .. ":" .. t.rank
          local g = groups[id]
          if not g then
            g = {
              id = id, name = t.name, rank = t.rank, petLevel = t.petLevel, beasts = {}, maybe = t.status == "maybe_new",
              icon = PM.AbilityIcon(t.key),
            }
            groups[id] = g
            order[#order + 1] = g
          end
          local tag = PM.UI.RarityTag(row)
          g.beasts[#g.beasts + 1] = tag and (row.name .. " " .. tag) or row.name
        end
      end
    end
  end
  table.sort(order, function(a, b)
    if a.name ~= b.name then return a.name < b.name end
    return a.rank < b.rank
  end)
  return order
end

local function iconText(g, size)
  if not g.icon then return "" end
  return string.format("|T%s:%d|t ", tostring(g.icon), size)
end

local function groupText(g, limit)
  local names = {}
  for i, n in ipairs(g.beasts) do
    if i > limit then
      names[#names + 1] = "..."
      break
    end
    names[#names + 1] = n
  end
  local text = string.format("%s %d (%s)", g.name, g.rank, table.concat(names, ", "))
  if g.maybe then text = text .. L.unconfirmed end
  return text
end

-- The set of alerted ability ranks as a sorted "key:rank|key:rank" string, and back to a set.
local function signature(groups)
  local ids = {}
  for _, g in ipairs(groups) do ids[#ids + 1] = g.id end
  table.sort(ids)
  return table.concat(ids, "|")
end

local function signatureSet(text)
  local set = {}
  if type(text) ~= "string" then return set end
  for id in text:gmatch("[^|]+") do set[id] = true end
  return set
end

-- Forgets which alerts were shown (learned-state reset button and /petmentor alert reset).
function A.ResetSeen()
  PM.CharDB().alertSeen = {}
end

local function createFrame()
  local f = CreateFrame("Frame", "PetMentorAlertFrame", UIParent, "BackdropTemplate")
  f:SetSize(380, 140)
  f:SetPoint("TOP", UIParent, "TOP", 0, -170)
  f:SetFrameStrata("DIALOG")
  f:SetBackdrop({
    bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
    edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
    tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 },
  })
  f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.title:SetPoint("TOPLEFT", 14, -12)
  f.title:SetPoint("TOPRIGHT", -30, -12)
  f.title:SetJustifyH("LEFT")
  f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  f.text:SetPoint("TOPLEFT", 14, -32)
  f.text:SetPoint("TOPRIGHT", -14, -32)
  f.text:SetJustifyH("LEFT")
  f.text:SetJustifyV("TOP")
  f.text:SetHeight(72)
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", -2, -2)
  f.open = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  f.open:SetSize(150, 22)
  f.open:SetPoint("BOTTOM", 0, 10)
  f.open:SetText(L.alert_open)
  f:Hide()
  return f
end

local function showFrame(zoneKey, zoneName, groups)
  if not alertFrame then alertFrame = createFrame() end
  alertFrame.title:SetText(string.format(L.alert_title, zoneName))
  local lines = {}
  for i, g in ipairs(groups) do
    if i > 6 then
      lines[#lines + 1] = "..."
      break
    end
    lines[#lines + 1] = string.format("%s|cff33ff33%s|r - %s %d", iconText(g, 14), groupText(g, MAX_BEASTS_PER_RANK),
      L.pet_level_short, g.petLevel)
  end
  local anyMaybe = false
  for _, g in ipairs(groups) do
    if g.maybe then anyMaybe = true end
  end
  if anyMaybe then lines[#lines + 1] = "|cffb4ff5a" .. L.unconfirmed_legend .. "|r" end
  alertFrame.text:SetText(table.concat(lines, "\n"))
  alertFrame.text:SetHeight(#lines * 15 + 4)
  alertFrame:SetHeight(#lines * 15 + 76)
  alertFrame.open:SetScript("OnClick", function()
    alertFrame:Hide()
    PM.UI.Open("zone", zoneKey)
  end)
  alertFrame:Show()
  hideToken = hideToken + 1
  local token = hideToken
  PM.After(HIDE_AFTER, function()
    if alertFrame and token == hideToken then alertFrame:Hide() end
  end)
end

local function chat(zoneName, groups)
  local parts, length = {}, 0
  local anyMaybe = false
  for i, g in ipairs(groups) do
    local part = iconText(g, 0) .. groupText(g, MAX_BEASTS_PER_RANK)
    if length + #part > MAX_CHAT and i > 1 then
      parts[#parts + 1] = "..."
      break
    end
    parts[#parts + 1] = part
    length = length + #part + 2
    if g.maybe then anyMaybe = true end
  end
  local text = table.concat(parts, ", ")
  if anyMaybe then text = text .. " (" .. L.unconfirmed_legend .. ")" end
  PM.Print(string.format(L.alert_chat, zoneName, text))
end

function A.Check()
  if not PM.IsHunter() or not PM.Setting("autoMode") then return end
  if PM.InCombat() then
    pending = true
    return
  end
  local zoneKey = PM.Search.CurrentZone()
  if not zoneKey then return end
  local petRef
  if PM.Setting("alertPetOnly") then
    petRef = PM.Pet.Reference()
    if not petRef then return end -- no pet out and none remembered: nothing is relevant
  end
  local result = PM.Search.ZoneQuery(zoneKey, { showAll = false, petRef = petRef })
  local groups = collect(result)
  if #groups == 0 then
    if not PM.Knowledge.HasState() and not hintShown then
      hintShown = true
      PM.Print(L.state_unknown_hint)
    end
    return
  end
  -- The chat line appears on every zone entry; the popup only when the set gained a rank that was not in the stored
  -- signature of this zone.
  if PM.Setting("alertChat") then chat(result.zoneName, groups) end
  local seen = PM.CharDB().alertSeen
  local previous = signatureSet(seen[zoneKey])
  local gained = false
  for _, g in ipairs(groups) do
    if not previous[g.id] then gained = true end
  end
  seen[zoneKey] = signature(groups)
  if gained and PM.Setting("alertFrame") then showFrame(zoneKey, result.zoneName, groups) end
end

local function schedule()
  PM.After(DELAY, A.Check)
end

PM.RegisterEvent("ZONE_CHANGED_NEW_AREA", schedule)
PM.On("PLAYER_LOGIN", function() PM.After(6, A.Check) end)
PM.RegisterEvent("PLAYER_REGEN_ENABLED", function()
  if pending then
    pending = false
    schedule()
  end
end)
