-- PetMentor - Mini zone map: draws the zone art from C_Map tiles with the known spawn spots of one beast and the
-- player position. Everything is feature-detected; without the map API a text is shown instead.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L
local UI = PM.UI

local MAX_TILES = 60
local MAX_DOTS = 200
local DOT = 6
local UPDATE_INTERVAL = 0.5

local function artLayer(mapID)
  if not (C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayerTextures) then return nil end
  local ok, layers = pcall(C_Map.GetMapArtLayers, mapID)
  if not ok or type(layers) ~= "table" then return nil end
  local layer = layers[1]
  if type(layer) ~= "table" then return nil end
  local lw, lh, tw, th = layer.layerWidth, layer.layerHeight, layer.tileWidth, layer.tileHeight
  if not (type(lw) == "number" and type(lh) == "number" and type(tw) == "number" and type(th) == "number") then return nil end
  if lw <= 0 or lh <= 0 or tw <= 0 or th <= 0 then return nil end
  local okTex, textures = pcall(C_Map.GetMapArtLayerTextures, mapID, 1)
  if not okTex or type(textures) ~= "table" or #textures == 0 then return nil end
  return { lw = lw, lh = lh, tw = tw, th = th, textures = textures }
end

local function playerPosition(mapID)
  if not (C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition) then return nil end
  local ok, best = pcall(C_Map.GetBestMapForUnit, "player")
  if not ok or best ~= mapID or PM.IsSecret(best) then return nil end
  local okPos, pos = pcall(C_Map.GetPlayerMapPosition, mapID, "player")
  if not okPos or not pos or not pos.GetXY then return nil end
  local x, y = pos:GetXY()
  if type(x) ~= "number" or type(y) ~= "number" or PM.IsSecret(x) or PM.IsSecret(y) then return nil end
  if x <= 0 and y <= 0 then return nil end
  return x, y
end

function UI.CreateMiniMap(parent, width, height)
  local m = { width = width, height = height, tiles = {}, dots = {}, maps = {}, index = 1 }
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(width, height)
  m.frame = f
  f.bg = UI.Solid(f, "BACKGROUND", 0.03, 0.03, 0.04, 1)
  f.bg:SetAllPoints()
  f.border = UI.Border(f, 1, "BORDER")
  f.border:SetColor(0.45, 0.4, 0.3, 1)

  m.canvas = CreateFrame("Frame", nil, f)
  pcall(m.canvas.SetClipsChildren, m.canvas, true)
  m.canvas:SetPoint("CENTER", f, "CENTER", 0, 0)
  m.tileHost = CreateFrame("Frame", nil, m.canvas)
  m.tileHost:SetPoint("TOPLEFT", m.canvas, "TOPLEFT", 0, 0)
  m.dotLayer = CreateFrame("Frame", nil, m.canvas)
  m.dotLayer:SetAllPoints(m.canvas)
  m.dotLayer:SetFrameLevel(m.canvas:GetFrameLevel() + 3)

  m.player = {
    outline = m.dotLayer:CreateTexture(nil, "OVERLAY", nil, 3),
    fill = m.dotLayer:CreateTexture(nil, "OVERLAY", nil, 4),
  }
  m.player.outline:SetColorTexture(0, 0, 0, 1)
  m.player.outline:SetSize(DOT + 6, DOT + 6)
  m.player.fill:SetColorTexture(0.2, 0.9, 1, 1)
  m.player.fill:SetSize(DOT + 2, DOT + 2)
  m.player.outline:Hide()
  m.player.fill:Hide()

  m.msg = UI.Text(f, "GameFontDisableSmall", width - 20, "CENTER")
  m.msg:SetPoint("CENTER", 0, 0)
  m.msg:SetWordWrap(true)

  UI.Tooltip(f, function(tip)
    tip:AddLine(L.spawn_areas, 1, 0.82, 0)
    tip:AddLine(L.spawn_area_note, 0.8, 0.8, 0.8, true)
    tip:AddLine("|cff33d9ff" .. L.you_are_here .. "|r")
  end, "ANCHOR_TOP")

  local function acquireTile(i)
    local t = m.tiles[i]
    if not t then
      t = m.tileHost:CreateTexture(nil, "ARTWORK")
      m.tiles[i] = t
    end
    return t
  end

  local function acquireDot(i)
    local d = m.dots[i]
    if not d then
      d = {
        outline = m.dotLayer:CreateTexture(nil, "OVERLAY", nil, 1),
        fill = m.dotLayer:CreateTexture(nil, "OVERLAY", nil, 2),
      }
      d.outline:SetColorTexture(0, 0, 0, 0.9)
      d.outline:SetSize(DOT + 2, DOT + 2)
      d.fill:SetSize(DOT, DOT)
      m.dots[i] = d
    end
    return d
  end

  local function hideFrom(list, first)
    for i = first, #list do
      local item = list[i]
      if item.Hide then
        item:Hide()
      else
        item.outline:Hide()
        item.fill:Hide()
      end
    end
  end

  local function showMessage(text)
    m.canvas:Hide()
    m.msg:SetText(text)
    m.msg:Show()
    m.drawn = nil
    m.player.outline:Hide()
    m.player.fill:Hide()
  end

  -- Maps of the row that carry pinnable spots: { { mapID, zone } }.
  function m:SetRow(row, preferredMapID)
    self.row = row
    self.maps = {}
    local seen = {}
    for _, spot in ipairs(row and row.spots or {}) do
      if spot.pinnable and not seen[spot.uiMapID] then
        seen[spot.uiMapID] = true
        self.maps[#self.maps + 1] = { mapID = spot.uiMapID, zone = spot.zone }
      end
    end
    self.index = 1
    for i, entry in ipairs(self.maps) do
      if entry.mapID == preferredMapID then self.index = i end
    end
    self:Render()
  end

  function m:Current()
    return self.maps[self.index]
  end

  function m:Next()
    if #self.maps < 2 then return end
    self.index = self.index % #self.maps + 1
    self:Render()
    if self.onChange then PM.SafeCall(self.onChange) end
  end

  function m:Render()
    local entry = self:Current()
    if not entry then
      local row = self.row
      local text = L.position_unknown
      if row and row.dungeonNames and #row.dungeonNames > 0 then
        local names = {}
        for _, z in ipairs(row.dungeonNames) do names[#names + 1] = PM.ZoneName(z) end
        text = string.format(L.in_dungeon, table.concat(names, ", "))
      end
      showMessage(text)
      return
    end
    local layer = artLayer(entry.mapID)
    if not layer then
      showMessage(L.map_unavailable)
      return
    end
    local cols = math.ceil(layer.lw / layer.tw)
    local rows = math.ceil(layer.lh / layer.th)
    local scale = math.min(self.width / layer.lw, self.height / layer.lh)
    local dw, dh = layer.lw * scale, layer.lh * scale
    self.msg:Hide()
    self.canvas:SetSize(dw, dh)
    self.canvas:Show()
    self.tileHost:SetSize(cols * layer.tw * scale, rows * layer.th * scale)
    local used = 0
    for r = 0, rows - 1 do
      for c = 0, cols - 1 do
        local file = layer.textures[r * cols + c + 1]
        if file and used < MAX_TILES then
          used = used + 1
          local t = acquireTile(used)
          t:ClearAllPoints()
          t:SetPoint("TOPLEFT", self.tileHost, "TOPLEFT", c * layer.tw * scale, -r * layer.th * scale)
          t:SetSize(layer.tw * scale + 0.5, layer.th * scale + 0.5)
          t:SetTexture(file)
          t:Show()
        end
      end
    end
    hideFrom(self.tiles, used + 1)

    local color = UI.BeastColor(self.row)
    if color == UI.COLOR.normal then color = { 1, 0.35, 0.25 } end
    local count = 0
    for _, spot in ipairs(self.row.spots or {}) do
      if spot.pinnable and spot.uiMapID == entry.mapID then
        for i = 1, #spot.pts - 1, 2 do
          local x, y = spot.pts[i], spot.pts[i + 1]
          if type(x) == "number" and type(y) == "number" and count < MAX_DOTS then
            count = count + 1
            local d = acquireDot(count)
            d.outline:ClearAllPoints()
            d.outline:SetPoint("CENTER", self.dotLayer, "TOPLEFT", x * dw, -y * dh)
            d.fill:ClearAllPoints()
            d.fill:SetPoint("CENTER", self.dotLayer, "TOPLEFT", x * dw, -y * dh)
            d.fill:SetColorTexture(color[1], color[2], color[3], 1)
            d.outline:Show()
            d.fill:Show()
          end
        end
      end
    end
    hideFrom(self.dots, count + 1)
    self.drawn = { mapID = entry.mapID, dw = dw, dh = dh }
    self:UpdatePlayer()
  end

  function m:UpdatePlayer()
    local drawn = self.drawn
    if not drawn then return end
    local x, y = playerPosition(drawn.mapID)
    if x then
      self.player.outline:ClearAllPoints()
      self.player.outline:SetPoint("CENTER", self.dotLayer, "TOPLEFT", x * drawn.dw, -y * drawn.dh)
      self.player.fill:ClearAllPoints()
      self.player.fill:SetPoint("CENTER", self.dotLayer, "TOPLEFT", x * drawn.dw, -y * drawn.dh)
      self.player.outline:Show()
      self.player.fill:Show()
    else
      self.player.outline:Hide()
      self.player.fill:Hide()
    end
  end

  local elapsed = 0
  f:SetScript("OnUpdate", function(_, dt)
    elapsed = elapsed + (dt or 0)
    if elapsed < UPDATE_INTERVAL then return end
    elapsed = 0
    if m.drawn and f:IsVisible() then PM.SafeCall(m.UpdatePlayer, m) end
  end)

  showMessage(L.position_unknown)
  return m
end
