-- PetMentor - BeastDetail: header, model preview, taught abilities and the mini zone map of one beast.
-- Shared by the Zone and the Ability tab.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L
local UI = PM.UI

local MODEL_W, MODEL_H = 130, 150
local TEACH_ROWS, TEACH_ROW_H = 5, 25
local MAP_W, MAP_H = 300, 190
local FALLBACK_ICON = "Interface\\Icons\\INV_Misc_QuestionMark"

-- true = a model is loaded, false = not (yet), nil = the client cannot tell.
local function modelLoaded(model)
  local answered = false
  for _, method in ipairs({ "GetModelFileID", "GetModelFileId", "GetModel" }) do
    local fn = model[method]
    if type(fn) == "function" then
      local ok, value = pcall(fn, model)
      if ok then
        answered = true
        if (type(value) == "number" and value ~= 0) or (type(value) == "string" and value ~= "") then return true end
      end
    end
  end
  if answered then return false end
  return nil
end

local function createModel(box)
  local ok, model = pcall(CreateFrame, "PlayerModel", nil, box)
  if not ok or not model then return nil end
  model:SetAllPoints(box)
  model:EnableMouse(true)
  pcall(model.EnableMouseWheel, model, true)
  model:SetScript("OnMouseDown", function(self)
    self.dragX = GetCursorPosition and GetCursorPosition() or 0
    self:SetScript("OnUpdate", function(s)
      local x = GetCursorPosition and GetCursorPosition() or 0
      s.facing = (s.facing or 0) + (x - (s.dragX or x)) * 0.012
      s.dragX = x
      pcall(s.SetFacing, s, s.facing)
    end)
  end)
  local function stopDrag(self) self:SetScript("OnUpdate", nil) end
  model:SetScript("OnMouseUp", stopDrag)
  model:SetScript("OnHide", stopDrag)
  model:SetScript("OnMouseWheel", function(self, delta)
    self.zoom = math.max(0.5, math.min(2.5, (self.zoom or 1) + (delta or 0) * 0.1))
    pcall(self.SetModelScale, self, self.zoom)
  end)
  return model
end

UI.CreateModel = createModel
UI.ModelLoaded = modelLoaded

function UI.CreateBeastDetail(parent, width, height)
  local d = { width = width, height = height, token = 0 }
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(width, height)
  d.frame = f
  local wide = width >= 560

  -- Header -------------------------------------------------------------------------------------------------------
  d.headIcon = UI.IconFrame(f, 38)
  d.headIcon:SetPoint("TOPLEFT", 0, 0)
  d.headIcon:EnableMouse(true)
  d.headIcon:SetScript("OnEnter", function(self)
    if d.row and GameTooltip then
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      PM.Map.FillTooltip(GameTooltip, d.row)
      GameTooltip:Show()
    end
  end)
  d.headIcon:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  d.name = UI.Text(f, "GameFontNormal", width - 48)
  d.name:SetPoint("TOPLEFT", 46, -2)
  d.name:SetWordWrap(false)
  d.sub = UI.Text(f, "GameFontHighlightSmall", width - 48)
  d.sub:SetPoint("TOPLEFT", 46, -21)
  d.sub:SetWordWrap(false)

  -- Model --------------------------------------------------------------------------------------------------------
  d.modelBox = CreateFrame("Frame", nil, f)
  d.modelBox:SetSize(MODEL_W, MODEL_H)
  d.modelBox:SetPoint("TOPLEFT", 0, -46)
  d.modelBox.bg = UI.Solid(d.modelBox, "BACKGROUND", 0.04, 0.04, 0.05, 1)
  d.modelBox.bg:SetAllPoints()
  d.modelBox.border = UI.Border(d.modelBox, 1, "BORDER")
  d.modelBox.border:SetColor(0.45, 0.4, 0.3, 1)
  d.familyIcon = d.modelBox:CreateTexture(nil, "ARTWORK")
  d.familyIcon:SetSize(80, 80)
  d.familyIcon:SetPoint("CENTER", 0, 0)
  d.familyIcon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  d.model = createModel(d.modelBox)

  -- Taught abilities ---------------------------------------------------------------------------------------------
  d.teachHeader = UI.Text(f, "GameFontNormalSmall", 200)
  d.teachHeader:SetPoint("TOPLEFT", MODEL_W + 12, -46)
  d.teachHeader:SetText(L.teaches_header)
  d.teachRows = {}
  for i = 1, TEACH_ROWS do
    local r = CreateFrame("Button", nil, f)
    r:SetSize(width - MODEL_W - 12, TEACH_ROW_H)
    r.hl = UI.Solid(r, "HIGHLIGHT", 1, 1, 1, 0.1)
    r.hl:SetAllPoints()
    r:SetScript("OnClick", function(self)
      local t = self.teach
      if t and d.row then UI.ShowAbility(t.key, t.rank, d.row.id) end
    end)
    r:SetPoint("TOPLEFT", MODEL_W + 12, -62 - (i - 1) * (TEACH_ROW_H + 3))
    r.icon = UI.IconFrame(r, 22)
    r.icon:SetPoint("LEFT", 0, 0)
    r.line1 = UI.Text(r, "GameFontHighlightSmall", width - MODEL_W - 46)
    r.line1:SetPoint("TOPLEFT", 28, -1)
    r.line1:SetWordWrap(false)
    r.line2 = UI.Text(r, "GameFontHighlightSmall", width - MODEL_W - 46)
    r.line2:SetPoint("TOPLEFT", 28, -13)
    r.line2:SetWordWrap(false)
    UI.Tooltip(r, function(tip)
      local t = r.teach
      if not t then return end
      tip:AddLine(string.format("%s %s", t.name, string.format(L.rank_n, t.rank)), 1, 1, 1)
      tip:AddLine(string.format(L.pet_level_n, t.petLevel), 0.8, 0.8, 0.8)
      if t.fromLevel then tip:AddLine(string.format(L.teach_from_level, t.fromLevel), 1, 0.82, 0) end
      local c = UI.StatusColor(t.status)
      tip:AddLine(UI.StatusLabel(t.status), c[1], c[2], c[3])
      tip:AddLine(L.link_hint, 0.6, 0.8, 1)
    end)
    r:Hide()
    d.teachRows[i] = r
  end
  d.teachNote = UI.Text(f, "GameFontHighlightSmall", width - MODEL_W - 12)
  d.teachNote:SetPoint("TOPLEFT", MODEL_W + 12, -64)

  -- Map ----------------------------------------------------------------------------------------------------------
  d.mapLabel = UI.Text(f, "GameFontNormalSmall", 160)
  d.mapLabel:SetPoint("TOPLEFT", 0, -206)
  d.mapLabel:SetText(L.spawn_areas)
  d.zoneButton = UI.Button(f, "", MAP_W - 150, 18, function() d.map:Next() end)
  d.zoneButton:SetPoint("TOPRIGHT", f, "TOPLEFT", MAP_W, -203)
  UI.Tooltip(d.zoneButton, function(tip) tip:AddLine(L.zone_switch_tip, 1, 1, 1) end)
  d.map = UI.CreateMiniMap(f, MAP_W, MAP_H)
  d.map.frame:SetPoint("TOPLEFT", 0, -224)
  d.map.onChange = function() d:UpdateMapControls() end

  -- Buttons ------------------------------------------------------------------------------------------------------
  d.worldButton = UI.Button(f, L.show_on_worldmap, wide and 190 or (MAP_W / 2 - 3), 22, function()
    local entry = d.map:Current()
    local ok, reason = PM.Map.ShowOnWorldMap(d.row, entry and entry.mapID)
    if not ok and reason then PM.Print(reason) end
  end)
  d.waypointButton = UI.Button(f, L.waypoint, wide and 190 or (MAP_W / 2 - 3), 22, function()
    local entry = d.map:Current()
    local ok, reason = PM.Map.Waypoint(d.row, entry and entry.mapID)
    if ok then PM.Print(string.format(L.waypoint_set, d.row.name)) else PM.Print(reason) end
  end)
  if wide then
    d.worldButton:SetPoint("TOPLEFT", MAP_W + 14, -224)
    d.waypointButton:SetPoint("TOPLEFT", MAP_W + 14, -252)
  else
    d.worldButton:SetPoint("TOPLEFT", 0, -416)
    d.waypointButton:SetPoint("LEFT", d.worldButton, "RIGHT", 6, 0)
  end

  d.empty = UI.Text(f, "GameFontDisableSmall", width - 20, "CENTER")
  d.empty:SetPoint("CENTER", 0, 0)
  d.empty:SetText(L.pick_beast_prompt)

  function d:UpdateMapControls()
    local entry = self.map:Current()
    local hasMap = entry ~= nil
    self.worldButton:SetEnabled(hasMap)
    self.waypointButton:SetEnabled(hasMap)
    if entry then
      self.zoneButton:SetText(PM.ZoneName(entry.zone))
      self.zoneButton:SetEnabled(#self.map.maps > 1)
      self.zoneButton:Show()
    else
      self.zoneButton:Hide()
    end
  end

  function d:SetContentShown(shown)
    for _, child in ipairs({ self.headIcon, self.name, self.sub, self.modelBox, self.teachHeader, self.mapLabel,
      self.map.frame, self.worldButton, self.waypointButton }) do
      child:SetShown(shown)
    end
    if not shown then
      self.zoneButton:Hide()
      self.teachNote:SetText("")
      for _, r in ipairs(self.teachRows) do r:Hide() end
    end
    self.empty:SetShown(not shown)
  end

  function d:LoadModel(row)
    self.token = self.token + 1
    local token = self.token
    local path = PM.FamilyIcon(row.family)
    self.familyIcon:SetTexture(path or FALLBACK_ICON)
    self.familyIcon:SetAlpha(1)
    self.familyIcon:Show()
    local model = self.model
    if not model then return end
    local ok = pcall(function()
      if model.ClearModel then model:ClearModel() end
      model.facing, model.zoom = 0, 1
      if model.SetModelScale then model:SetModelScale(1) end
      if model.SetFacing then model:SetFacing(0) end
      model:SetCreature(row.id)
    end)
    if not ok then
      model:Hide()
      return
    end
    model:Show()
    local function check(final)
      if token ~= self.token then return end
      local loaded = modelLoaded(model)
      if loaded == true then
        self.familyIcon:Hide()
      elseif loaded == nil then
        self.familyIcon:SetAlpha(0.35)
      elseif final then
        self.familyIcon:SetAlpha(1)
      end
    end
    PM.After(0.4, function() check(false) end)
    PM.After(1.2, function() check(true) end)
  end

  function d:SetRow(row, preferredMapID)
    self.row = row
    if not row then
      self.token = self.token + 1
      self:SetContentShown(false)
      return
    end
    self:SetContentShown(true)
    local color = UI.BeastColor(row)
    local tag = UI.RarityTag(row)
    local title = UI.Hex(color) .. row.name .. "|r"
    if tag then title = title .. "  " .. tag end
    if row.collected then title = title .. "  |cff80c0ff" .. L.collected .. "|r" end
    self.name:SetText(title)
    local sub = UI.SubLine(row)
    if row.tooHigh then sub = sub .. "  |cffff6060" .. string.format(L.cannot_tame_yet, row.tameLevel) .. "|r" end
    self.sub:SetText(sub)
    self.headIcon:SetIcon(PM.FamilyIcon(row.family) or FALLBACK_ICON)
    if row.rare or row.elite then
      self.headIcon:SetTint(UI.BeastColor(row))
    else
      self.headIcon:SetTint({ 0.3, 0.3, 0.3 })
    end

    if row.teaches then
      self.teachNote:SetText("")
      for i, r in ipairs(self.teachRows) do
        local t = row.teaches[i]
        r.teach = t
        if t then
          local c = UI.StatusColor(t.status)
          r.icon:SetIcon(PM.AbilityIcon(t.key))
          r.icon:SetTint(c, t.status == "known")
          r.line1:SetText(string.format("%s %s", t.name, string.format(L.rank_n, t.rank)))
          local from = t.fromLevel and ("  |cffffd100" .. string.format(L.teach_from_short, t.fromLevel) .. "|r") or ""
          r.line2:SetText(string.format("%s%s|r  |cffaaaaaa%s|r%s", UI.Hex(c), UI.StatusLabel(t.status),
            string.format(L.pet_level_n, t.petLevel), from))
          r:Show()
        else
          r:Hide()
        end
      end
    else
      for _, r in ipairs(self.teachRows) do r:Hide() end
      self.teachNote:SetText(UI.Hex(UI.COLOR.unknown_state) .. L.teaching_unknown .. "|r")
    end

    self:LoadModel(row)
    self.map:SetRow(row, preferredMapID)
    self:UpdateMapControls()
  end

  d:SetContentShown(false)
  return d
end
