-- PetMentor - Map selection and world map pins (data provider on the Blizzard world map).
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L

local M = {}
PM.Map = M

local TEMPLATE = "PetMentorWorldMapPinTemplate"
local MAX_POINTS_PER_BEAST = 15
local FALLBACK_ICON = "Interface\\Minimap\\Tracking\\Profession"

local selection -- { title = string, rows = { row, ... } }
local provider
local dirty = false

-- ---------------------------------------------------------------------------------------------------------------
-- Selection (shared by the world map and the minimap)

function M.SetSelection(title, rows)
  local usable = {}
  for _, row in ipairs(rows or {}) do
    if row.pinnable then usable[#usable + 1] = row end
  end
  selection = { title = title, rows = usable }
  M.Refresh()
end

function M.Clear()
  selection = nil
  M.Refresh()
end

-- Pins only this beast on the world map and opens the map on uiMapID. Returns true, or false and a reason.
function M.ShowOnWorldMap(row, uiMapID)
  if not row then return false, L.position_unknown end
  if PM.InCombat() then return false, L.worldmap_combat end
  M.SetSelection(row.name, { row })
  local opened = pcall(function()
    if not WorldMapFrame then error("no map") end
    if OpenWorldMap then
      OpenWorldMap(uiMapID)
    else
      if uiMapID and WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(uiMapID) end
      if ShowUIPanel then ShowUIPanel(WorldMapFrame) else WorldMapFrame:Show() end
    end
  end)
  if not opened then return false, L.worldmap_unavailable end
  return true
end

function M.GetSelection()
  return selection
end

function M.HasSelection()
  return selection ~= nil and #selection.rows > 0
end

-- Pinnable points of a row on one map: list of { x, y }, capped per beast.
function M.PointsOnMap(row, uiMapID)
  local points = {}
  for _, spot in ipairs(row.spots or {}) do
    if spot.pinnable and spot.uiMapID == uiMapID then
      for i = 1, #spot.pts - 1, 2 do
        if #points >= MAX_POINTS_PER_BEAST then return points end
        local x, y = spot.pts[i], spot.pts[i + 1]
        if type(x) == "number" and type(y) == "number" then points[#points + 1] = { x, y } end
      end
    end
  end
  return points
end

-- Map ids that carry at least one pin of the selection.
function M.SelectionMaps()
  local maps = {}
  if not selection then return maps end
  for _, row in ipairs(selection.rows) do
    for _, spot in ipairs(row.spots or {}) do
      if spot.pinnable then maps[spot.uiMapID] = true end
    end
  end
  return maps
end

-- ---------------------------------------------------------------------------------------------------------------
-- Look and tooltip

function M.StyleTexture(texture, row)
  if not texture then return end
  local path = row and PM.FamilyIcon(row.family) or nil
  texture:SetTexture(path or FALLBACK_ICON)
  texture:SetVertexColor(1, 1, 1, 1)
  if texture.GetTexture and texture:GetTexture() == nil then
    texture:SetColorTexture(1, 0.82, 0, 1)
  end
end

local STATUS_COLOR = {
  new = { 0.2, 1, 0.2 }, maybe_new = { 0.7, 1, 0.4 }, known = { 0.6, 0.6, 0.6 }, unknown_state = { 1, 0.82, 0 },
}

function M.FillTooltip(tooltip, row)
  if not row then return end
  local rarity = row.elite and (row.rare and L.rare_elite or L.elite) or (row.rare and L.rare or nil)
  if rarity then
    local c = row.elite and { 1, 0.82, 0 } or { 0.8, 0.8, 0.9 }
    tooltip:AddLine(row.name .. " - " .. rarity, c[1], c[2], c[3])
  else
    tooltip:AddLine(row.name, 1, 1, 1)
  end
  local level = row.minLevel and (row.maxLevel and row.maxLevel ~= row.minLevel
    and (row.minLevel .. "-" .. row.maxLevel) or tostring(row.minLevel)) or "?"
  tooltip:AddLine(string.format("%s %s - %s", L.level, level, row.familyName or "?"), 0.8, 0.8, 0.8)
  if row.teaches then
    for _, t in ipairs(row.teaches) do
      local c = STATUS_COLOR[t.status] or STATUS_COLOR.unknown_state
      tooltip:AddLine(string.format("%s %d (%s %d)", t.name, t.rank, L.pet_level_short, t.petLevel), c[1], c[2], c[3])
    end
    for _, t in ipairs(row.teaches) do
      if t.status == "maybe_new" then
        tooltip:AddLine(L.status_maybe_new, 0.7, 1, 0.4)
        break
      end
    end
  elseif not row.collected then
    tooltip:AddLine(L.teaching_unknown, 1, 0.82, 0)
  end
  if row.collected then tooltip:AddLine(L.collected, 0.5, 0.8, 1) end
  tooltip:AddLine(L.spawn_area_note, 0.7, 0.7, 0.7, true)
  local sources = PM.Data.Sources or {}
  local build = PM.Data.Meta and PM.Data.Meta.build or "?"
  if row.src and sources[row.src] then
    tooltip:AddLine(string.format(L.beast_source, sources[row.src].name, build), 0.5, 0.5, 0.5, true)
  end
  if row.teachSrc and sources[row.teachSrc] then
    tooltip:AddLine(string.format(L.teach_source, sources[row.teachSrc].name, build), 0.5, 0.5, 0.5, true)
  end
end

-- ---------------------------------------------------------------------------------------------------------------
-- World map data provider

local function refreshProvider()
  if provider and provider.GetMap and provider:GetMap() then
    provider:RefreshAllData()
  end
end

function M.Refresh()
  PM.SafeCall(refreshProvider)
  if M.UpdateMinimap then PM.SafeCall(M.UpdateMinimap, true) end
end

local function createProvider()
  local p = CreateFromMixins(MapCanvasDataProviderMixin)

  function p:RemoveAllData()
    self:GetMap():RemoveAllPinsByTemplate(TEMPLATE)
  end

  function p:RefreshAllData()
    if PM.InCombat() then
      dirty = true
      return
    end
    PM.SafeCall(function()
      self:RemoveAllData()
      if not PM.Setting("worldMapPins") or not selection then return end
      local map = self:GetMap()
      local mapID = map:GetMapID()
      if not mapID then return end
      for _, row in ipairs(selection.rows) do
        for _, point in ipairs(M.PointsOnMap(row, mapID)) do
          map:AcquirePin(TEMPLATE, { x = point[1], y = point[2], row = row })
        end
      end
    end)
  end

  function p:OnMapChanged()
    if PM.InCombat() then
      dirty = true
      return
    end
    self:RefreshAllData()
  end

  return p
end

local function register()
  if provider then return true end
  if not (WorldMapFrame and WorldMapFrame.AddDataProvider and MapCanvasDataProviderMixin
      and MapCanvasPinMixin and CreateFromMixins) then
    return false
  end
  if PM.InCombat() then return false end
  local ok, p = pcall(createProvider)
  if not ok then
    PM.ReportError(p, "map-provider")
    return false
  end
  local added, err = pcall(WorldMapFrame.AddDataProvider, WorldMapFrame, p)
  if not added then
    PM.ReportError(err, "map-provider-add")
    return false
  end
  provider = p
  return true
end

local function tryRegister()
  if not register() and PM.InCombat() then dirty = true end
end

PM.On("PLAYER_LOGIN", tryRegister)
PM.RegisterEvent("PLAYER_ENTERING_WORLD", tryRegister)
PM.RegisterEvent("ADDON_LOADED", function(_, name)
  if name == "Blizzard_WorldMap" or name == "Blizzard_MapCanvas" then tryRegister() end
end)
PM.RegisterEvent("PLAYER_REGEN_ENABLED", function()
  if dirty then
    dirty = false
    tryRegister()
    M.Refresh()
  end
end)
PM.On("SETTINGS_CHANGED", function(key)
  if key == "worldMapPins" or key == "minimapPins" then M.Refresh() end
end)
