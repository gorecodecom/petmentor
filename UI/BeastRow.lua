-- PetMentor - Compact list row: icon with rarity border, name with rarity tag, sub line, ability icons or a badge.
-- Used by the zone list, the ability tab beast list and the search results.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L
local UI = PM.UI

local BR = {}
UI.BeastRow = BR

local MAX_ICONS = 4
local ICON = 20
local ICON_STEP = 24

-- Builds the widgets of a row frame once. opts.icons = true reserves room for the ability icons.
function BR.Build(row, opts)
  opts = opts or {}
  row.hl = UI.Solid(row, "HIGHLIGHT", 1, 1, 1, 0.08)
  row.hl:SetAllPoints()
  row.sel = UI.Solid(row, "BACKGROUND", 1, 0.82, 0, 0.14)
  row.sel:SetAllPoints()
  row.sel:Hide()
  row.selBorder = UI.Border(row, 1, "BORDER")
  row.selBorder:SetColor(1, 0.82, 0, 0.6)
  row.selBorder:SetShown(false)

  row.icon = UI.IconFrame(row, 32)
  row.icon:SetPoint("LEFT", 4, 0)
  row.reserve = opts.icons and (MAX_ICONS * ICON_STEP + 10) or 70
  row.name = UI.Text(row, "GameFontNormal")
  row.name:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 7, -1)
  row.name:SetWordWrap(false)
  row.tag = UI.Text(row, "GameFontNormalSmall")
  row.tag:SetPoint("LEFT", row.name, "RIGHT", 5, 0)
  row.sub = UI.Text(row, "GameFontHighlightSmall")
  row.sub:SetPoint("TOPLEFT", row.icon, "TOPRIGHT", 7, -17)
  row.sub:SetPoint("RIGHT", row, "RIGHT", -row.reserve, 0)
  row.sub:SetWordWrap(false)
  row.badge = UI.Text(row, "GameFontNormalSmall", 64, "RIGHT")
  row.badge:SetPoint("RIGHT", -6, 0)

  row.abIcons = {}
  for i = 1, MAX_ICONS do
    -- a button: its click opens the ability and does not reach the row (no selection)
    local ic = UI.IconFrame(row, ICON, true)
    ic:SetScript("OnClick", function(self)
      local t = self.teach
      if t then UI.ShowAbility(t.key, t.rank, self.beastId) end
    end)
    ic:SetPoint("RIGHT", row, "RIGHT", -6 - (MAX_ICONS - i) * ICON_STEP, 0)
    UI.Tooltip(ic, function(tip, self)
      local t = self.teach
      if not t then return end
      tip:AddLine(t.name .. " " .. string.format(L.rank_n, t.rank), 1, 1, 1)
      tip:AddLine(string.format(L.pet_level_n, t.petLevel), 0.8, 0.8, 0.8)
      if t.fromLevel then tip:AddLine(string.format(L.teach_from_level, t.fromLevel), 1, 0.82, 0) end
      local c = UI.StatusColor(t.status)
      tip:AddLine(UI.StatusLabel(t.status), c[1], c[2], c[3])
      tip:AddLine(L.link_hint, 0.6, 0.8, 1)
    end)
    ic:Hide()
    row.abIcons[i] = ic
  end
  row.more = UI.Text(row, "GameFontNormalSmall", 24, "RIGHT")
  row.more:SetPoint("RIGHT", row.abIcons[1], "LEFT", -2, 0)
end

-- spec = { icon, iconBorder, name, nameColor, tag, sub, teaches (list), beastId, badge, badgeColor, selected, tip (function) }
function BR.Fill(row, spec)
  row.icon:SetIcon(spec.icon)
  row.icon:SetTint(spec.iconBorder or { 0.3, 0.3, 0.3 })
  row.name:SetWidth(0)
  row.name:SetText(spec.name or "")
  local maxWidth = math.max(60, 330 - row.reserve - 60)
  row.name:SetWidth(math.min(row.name:GetStringWidth() + 1, maxWidth))
  UI.SetColor(row.name, spec.nameColor or UI.COLOR.normal)
  row.tag:SetText(spec.tag or "")
  row.sub:SetText(spec.sub or "")
  row.badge:SetText(spec.badge or "")
  if spec.badgeColor then UI.SetColor(row.badge, spec.badgeColor) end

  local teaches = spec.teaches or {}
  for i, ic in ipairs(row.abIcons) do
    local t = teaches[i]
    ic.teach = t
    ic.beastId = spec.beastId
    if t then
      ic:SetIcon(PM.AbilityIcon(t.key))
      local c = UI.StatusColor(t.status)
      ic:SetTint(c, t.status == "known")
      ic.rank:SetText(tostring(t.rank))
      UI.SetColor(ic.rank, c)
      ic:Show()
    else
      ic:Hide()
    end
  end
  if #teaches > MAX_ICONS then row.more:SetText("+" .. (#teaches - MAX_ICONS)) else row.more:SetText("") end

  row.sel:SetShown(spec.selected and true or false)
  row.selBorder:SetShown(spec.selected and true or false)
  row.tipFn = spec.tip
  if spec.tip then
    row:SetScript("OnEnter", function(self)
      if GameTooltip then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        PM.SafeCall(self.tipFn, GameTooltip)
        GameTooltip:Show()
      end
    end)
    row:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  else
    row:SetScript("OnEnter", nil)
    row:SetScript("OnLeave", nil)
  end
end

-- Name color by the best status of the taught ranks; beasts without teaching data stay neutral grey.
function BR.NameColor(beastRow)
  if not beastRow.best then return UI.COLOR.grey end
  return UI.StatusColor(beastRow.best)
end

-- Spec for a beast. opts.zones adds the zone names to the sub line, opts.icons shows the ability icons,
-- opts.focus = { key, rank, status } shows a status badge instead, opts.selected marks the row.
function BR.SpecFromBeast(beastRow, opts)
  opts = opts or {}
  local sub = UI.SubLine(beastRow)
  if opts.zones and beastRow.zoneNames then
    local zones = #beastRow.zoneNames > 0 and table.concat(beastRow.zoneNames, ", ") or L.zone_unknown
    sub = sub .. " · " .. zones
  end
  local spec = {
    icon = PM.FamilyIcon(beastRow.family) or "Interface\\Icons\\INV_Misc_QuestionMark",
    iconBorder = (beastRow.rare or beastRow.elite) and UI.BeastColor(beastRow) or nil,
    name = beastRow.name, nameColor = BR.NameColor(beastRow), tag = UI.RarityTag(beastRow), sub = sub,
    selected = opts.selected, beastId = beastRow.id,
    tip = function(tip) PM.Map.FillTooltip(tip, beastRow) end,
  }
  if opts.icons then spec.teaches = beastRow.teaches end
  if opts.focus then
    spec.badge = UI.StatusLabel(opts.focus.status)
    spec.badgeColor = UI.StatusColor(opts.focus.status)
    spec.nameColor = UI.StatusColor(opts.focus.status)
  end
  return spec
end
