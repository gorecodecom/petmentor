-- PetMentor - Waypoints: TomTom when present and enabled, otherwise the built-in user waypoint.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L

local M = PM.Map

local function tomTomAvailable()
  return PM.Setting("tomtom") and TomTom and type(TomTom.AddWaypoint) == "function"
end

local function playerOnMap(mapID)
  if not (C_Map and C_Map.GetPlayerMapPosition) then return nil end
  local ok, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
  if not ok then return nil end
  if not pos or not pos.GetXY then return nil end
  local x, y = pos:GetXY()
  if type(x) ~= "number" or type(y) ~= "number" or PM.IsSecret(x) or PM.IsSecret(y) then return nil end
  return x, y
end

-- Nearest pinnable spot of the row to the player (first spot when the player is on another map).
-- mapFilter limits the choice to one map.
local function chooseSpot(row, mapFilter)
  local best, bestDist
  local first
  for _, spot in ipairs(row.spots or {}) do
    if spot.pinnable and (not mapFilter or spot.uiMapID == mapFilter) then
      local px, py = playerOnMap(spot.uiMapID)
      for i = 1, #spot.pts - 1, 2 do
        local x, y = spot.pts[i], spot.pts[i + 1]
        first = first or { mapID = spot.uiMapID, x = x, y = y }
        if px then
          local d = (x - px) ^ 2 + (y - py) ^ 2
          if not bestDist or d < bestDist then
            bestDist = d
            best = { mapID = spot.uiMapID, x = x, y = y }
          end
        end
      end
    end
  end
  return best or first
end

-- Returns true on success, otherwise false and a localized reason. uiMapID optionally limits the spot to one map.
function M.Waypoint(row, uiMapID)
  local spot = row and chooseSpot(row, uiMapID)
  if not spot then return false, L.position_unknown end
  local title = row.name
  if tomTomAvailable() then
    local ok, err = pcall(TomTom.AddWaypoint, TomTom, spot.mapID, spot.x, spot.y,
      { title = title, persistent = false, minimap = true, world = true })
    if ok then return true end
    PM.ReportError(err, "tomtom")
  end
  if C_Map and C_Map.CanSetUserWaypointOnMap and C_Map.SetUserWaypoint and UiMapPoint
      and C_Map.CanSetUserWaypointOnMap(spot.mapID) then
    local ok, err = pcall(function()
      C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(spot.mapID, spot.x, spot.y))
      if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    end)
    if ok then return true end
    PM.ReportError(err, "waypoint")
  end
  return false, L.waypoint_unavailable
end
