-- PetMentor - Minimap pins: own pooled frames parented to the Minimap, positioned from player coordinates.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...

local M = PM.Map

local MAX_PINS = 40
local TICK = 0.2
local PIN_SIZE = 12

-- Visible radius in yards by minimap zoom level (0 = widest) when C_Minimap.GetViewRadius is missing.
local OUTDOOR_DIAMETER = { 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local INDOOR_DIAMETER = { 300, 240, 180, 120, 80, 50 }

local pool = {}
local ticker

local function minimapRadius()
  if C_Minimap and C_Minimap.GetViewRadius then
    local ok, radius = pcall(C_Minimap.GetViewRadius)
    if ok and type(radius) == "number" and radius > 0 and not PM.IsSecret(radius) then return radius end
  end
  local zoom = Minimap:GetZoom()
  local indoor = false
  if GetCVar then
    local cvar = tonumber(GetCVar("minimapZoom"))
    indoor = cvar ~= nil and cvar ~= zoom
  end
  local diameter = (indoor and INDOOR_DIAMETER or OUTDOOR_DIAMETER)[(zoom or 0) + 1]
  return (diameter or OUTDOOR_DIAMETER[1]) / 2
end

local function acquire(index)
  local pin = pool[index]
  if pin then return pin end
  pin = CreateFrame("Frame", nil, Minimap)
  pin:SetSize(PIN_SIZE, PIN_SIZE)
  pin:SetFrameStrata("MEDIUM")
  pin:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 5)
  pin.Icon = pin:CreateTexture(nil, "ARTWORK")
  pin.Icon:SetAllPoints()
  pin:EnableMouse(true)
  pin:SetScript("OnEnter", function(self)
    if not self.row then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    M.FillTooltip(GameTooltip, self.row)
    GameTooltip:Show()
  end)
  pin:SetScript("OnLeave", function() GameTooltip:Hide() end)
  pool[index] = pin
  return pin
end

local function hideAll(from)
  for i = from or 1, #pool do
    pool[i]:Hide()
    pool[i].row = nil
  end
end

local function playerPosition(mapID)
  local pos = C_Map.GetPlayerMapPosition(mapID, "player")
  if not pos or not pos.GetXY then return nil end
  local x, y = pos:GetXY()
  if type(x) ~= "number" or type(y) ~= "number" or PM.IsSecret(x) or PM.IsSecret(y) then return nil end
  return x, y
end

-- Zone map of the player, resolved again only when the best map changes.
local lastBest, lastZoneMap

local function playerZoneMap()
  local best = C_Map.GetBestMapForUnit("player")
  if type(best) ~= "number" or PM.IsSecret(best) then return nil end
  if best ~= lastBest then
    lastBest = best
    local _, _, zoneMap = PM.Search.CurrentZone()
    lastZoneMap = zoneMap
  end
  return lastZoneMap
end

local function update()
  if not PM.Setting("minimapPins") or not M.HasSelection() then
    hideAll()
    return
  end
  if PM.InCombat() or not Minimap or not Minimap:IsVisible() then
    hideAll()
    return
  end
  if (IsInInstance and IsInInstance())
      or not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition and C_Map.GetMapWorldSize) then
    hideAll()
    return
  end

  local mapID = playerZoneMap()
  local px, py
  if mapID then px, py = playerPosition(mapID) end
  if not px then
    hideAll()
    return
  end
  local width, height = C_Map.GetMapWorldSize(mapID)
  if type(width) ~= "number" or type(height) ~= "number" or width <= 0 or height <= 0 then
    hideAll()
    return
  end

  local rotate = GetCVar and GetCVar("rotateMinimap") == "1"
  local facing
  if rotate then
    facing = GetPlayerFacing and GetPlayerFacing()
    if type(facing) ~= "number" or PM.IsSecret(facing) then
      hideAll()
      return
    end
  end
  local cosF, sinF = 1, 0
  if facing then cosF, sinF = math.cos(facing), math.sin(facing) end

  local radius = minimapRadius()
  local halfW, halfH = Minimap:GetWidth() / 2, Minimap:GetHeight() / 2
  local candidates = {}
  for _, row in ipairs(M.GetSelection().rows) do
    for _, point in ipairs(M.PointsOnMap(row, mapID)) do
      local east = (point[1] - px) * width
      local north = -(point[2] - py) * height
      if rotate then
        east, north = east * cosF + north * sinF, -east * sinF + north * cosF
      end
      local dist = math.sqrt(east * east + north * north)
      if dist <= radius then
        candidates[#candidates + 1] = { dist = dist, east = east, north = north, row = row }
      end
    end
  end

  table.sort(candidates, function(a, b) return a.dist < b.dist end)
  local shown = math.min(#candidates, MAX_PINS)
  for i = 1, shown do
    local c = candidates[i]
    local pin = acquire(i)
    pin.row = c.row
    M.StyleTexture(pin.Icon, c.row)
    pin:ClearAllPoints()
    pin:SetPoint("CENTER", Minimap, "CENTER", c.east / radius * halfW, c.north / radius * halfH)
    pin:Show()
  end
  hideAll(shown + 1)
end

local function stopTicker()
  if ticker then
    ticker:Cancel()
    ticker = nil
  end
end

-- Starts or stops the ticker depending on selection and setting; "now" also redraws immediately.
function M.UpdateMinimap(now)
  local active = PM.Setting("minimapPins") and M.HasSelection()
  if not active then
    stopTicker()
    hideAll()
    return
  end
  if not ticker and C_Timer and C_Timer.NewTicker then
    ticker = C_Timer.NewTicker(TICK, function() PM.SafeCall(update) end)
  end
  if now then PM.SafeCall(update) end
end
