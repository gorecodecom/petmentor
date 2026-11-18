-- PetMentor - Minimap button: round 31px button on the minimap edge, draggable, plus the addon compartment entry.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L

local B = {}
PM.MinimapButton = B

local ICON = 132270
local DEFAULT_ANGLE = 200
local atan2 = math.atan2 or function(y, x) return math.atan(y, x) end

-- Quadrants (top right, top left, bottom right, bottom left) that are rounded; others are square corners.
local SHAPES = {
  ROUND = { true, true, true, true },
  SQUARE = { false, false, false, false },
  ["CORNER-TOPLEFT"] = { false, false, false, true },
  ["CORNER-TOPRIGHT"] = { false, false, true, false },
  ["CORNER-BOTTOMLEFT"] = { false, true, false, false },
  ["CORNER-BOTTOMRIGHT"] = { true, false, false, false },
  ["SIDE-LEFT"] = { false, true, false, true },
  ["SIDE-RIGHT"] = { true, false, true, false },
  ["SIDE-TOP"] = { false, false, true, true },
  ["SIDE-BOTTOM"] = { true, true, false, false },
  ["TRICORNER-TOPLEFT"] = { false, true, true, true },
  ["TRICORNER-TOPRIGHT"] = { true, false, true, true },
  ["TRICORNER-BOTTOMLEFT"] = { true, true, false, true },
  ["TRICORNER-BOTTOMRIGHT"] = { true, true, true, false },
}

local button

-- Saved settings, tolerant of garbage: { hide = false, angle = 200 }.
function B.Settings()
  local db = PM.DB()
  if type(db.minimapButton) ~= "table" then db.minimapButton = {} end
  local s = db.minimapButton
  if type(s.hide) ~= "boolean" then s.hide = false end
  if type(s.angle) ~= "number" then s.angle = DEFAULT_ANGLE end
  return s
end

function B.IsEnabled()
  return not B.Settings().hide
end

local function shapeQuadrants()
  local name = "ROUND"
  if GetMinimapShape then
    local ok, shape = pcall(GetMinimapShape)
    if ok and type(shape) == "string" then name = shape end
  end
  return SHAPES[name] or SHAPES.ROUND
end

-- Pure placement math: offset from the minimap center for an angle in degrees.
function B.Offset(angle, halfW, halfH, quadrants)
  local rad = math.rad(angle)
  local x, y = math.cos(rad), math.sin(rad)
  local q = 1
  if x < 0 then q = q + 1 end
  if y > 0 then q = q + 2 end
  local w, h = halfW + 5, halfH + 5
  if quadrants[q] then
    return x * w, y * h
  end
  local diagW = math.sqrt(2 * w * w) - 10
  local diagH = math.sqrt(2 * h * h) - 10
  return math.max(-w, math.min(x * diagW, w)), math.max(-h, math.min(y * diagH, h))
end

local function place()
  if not button or not Minimap then return end
  local x, y = B.Offset(B.Settings().angle, Minimap:GetWidth() / 2, Minimap:GetHeight() / 2, shapeQuadrants())
  button:ClearAllPoints()
  button:SetPoint("CENTER", Minimap, "CENTER", x, y)
end

local function onDragUpdate()
  if not (Minimap and GetCursorPosition) then return end
  local mx, my = Minimap:GetCenter()
  if not mx then return end
  local cx, cy = GetCursorPosition()
  local scale = Minimap:GetEffectiveScale()
  B.Settings().angle = math.deg(atan2(cy / scale - my, cx / scale - mx)) % 360
  place()
end

local function showTooltip(self)
  if not GameTooltip then return end
  GameTooltip:SetOwner(self, "ANCHOR_LEFT")
  GameTooltip:AddLine("PetMentor " .. PM.version, 1, 0.82, 0)
  GameTooltip:AddLine(L.minimap_tip_left, 1, 1, 1)
  GameTooltip:AddLine(L.minimap_tip_right, 1, 1, 1)
  GameTooltip:AddLine(L.minimap_tip_drag, 0.7, 0.7, 0.7)
  GameTooltip:Show()
end

local function create()
  if button or not Minimap then return end
  local b = CreateFrame("Button", "PetMentorMinimapButton", Minimap)
  b:SetSize(31, 31)
  b:SetFrameStrata("MEDIUM")
  b:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetMovable(false)

  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(20, 20)
  bg:SetPoint("TOPLEFT", 7, -5)
  bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  local icon = b:CreateTexture(nil, "ARTWORK")
  icon:SetSize(20, 20)
  icon:SetPoint("TOPLEFT", 7, -5)
  icon:SetTexture(ICON)
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local border = b:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT", 0, 0)
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  local highlight = b:CreateTexture(nil, "HIGHLIGHT")
  highlight:SetAllPoints()
  highlight:SetTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  highlight:SetBlendMode("ADD")

  b:SetScript("OnClick", function(_, mouseButton)
    PM.SafeCall(function()
      if mouseButton == "RightButton" then PM.UI.Open("options") else PM.UI.Toggle() end
    end)
  end)
  b:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function() PM.SafeCall(onDragUpdate) end)
    if GameTooltip then GameTooltip:Hide() end
  end)
  b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  b:SetScript("OnEnter", showTooltip)
  b:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  button = b
  place()
  b:SetShown(B.IsEnabled())
end

function B.SetEnabled(enabled)
  B.Settings().hide = not enabled
  create()
  if button then button:SetShown(enabled and true or false) end
end

function B.Frame()
  return button
end

PM.On("PLAYER_LOGIN", function() create() end)

-- Addon compartment entry (TOC: AddonCompartmentFunc); harmless when the client has no compartment.
function PetMentor_OnAddonCompartmentClick(_, mouseButton)
  PM.SafeCall(function()
    if mouseButton == "RightButton" then PM.UI.Open("options") else PM.UI.Toggle() end
  end)
end

function PetMentor_OnAddonCompartmentEnter(_, frame)
  if not (GameTooltip and frame) then return end
  PM.SafeCall(function()
    GameTooltip:SetOwner(frame, "ANCHOR_LEFT")
    GameTooltip:AddLine("PetMentor " .. PM.version, 1, 0.82, 0)
    GameTooltip:AddLine(L.minimap_tip_left, 1, 1, 1)
    GameTooltip:AddLine(L.minimap_tip_right, 1, 1, 1)
    GameTooltip:Show()
  end)
end

function PetMentor_OnAddonCompartmentLeave()
  if GameTooltip then GameTooltip:Hide() end
end
