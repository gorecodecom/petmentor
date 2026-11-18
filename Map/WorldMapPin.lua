-- PetMentor - World map pin mixin. Loaded before Map.xml, which instantiates it through the pin template.
-- The map canvas calls OnLoad and wires the mouse handlers (OnMouseEnter / OnMouseLeave) itself.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...

local base = MapCanvasPinMixin
local Pin = (base and CreateFromMixins) and CreateFromMixins(base) or {}
PetMentorWorldMapPinMixin = Pin

-- Idempotent: safe to run more than once.
function Pin:OnLoad()
  if self.petMentorLoaded then return end
  self.petMentorLoaded = true
  if self.UseFrameLevelType then pcall(self.UseFrameLevelType, self, "PIN_FRAME_LEVEL_AREA_POI") end
  if self.SetScalingLimits then pcall(self.SetScalingLimits, self, 1, 1.0, 1.2) end
end

function Pin:OnAcquired(info)
  self.info = info
  if base and base.OnAcquired then pcall(base.OnAcquired, self, info) end
  if PM.Map then PM.Map.StyleTexture(self.Icon, info.row) end
  self:SetPosition(info.x, info.y)
end

function Pin:OnReleased()
  self.info = nil
  if base and base.OnReleased then pcall(base.OnReleased, self) end
end

function Pin:OnMouseEnter()
  if not self.info or not PM.Map then return end
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  PM.Map.FillTooltip(GameTooltip, self.info.row)
  GameTooltip:Show()
end

function Pin:OnMouseLeave()
  GameTooltip:Hide()
end
