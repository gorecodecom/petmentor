-- PetMentor - Main window: portrait frame with bottom tabs; the tab contents live in the other UI files.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L

local UI = PM.UI or {}
PM.UI = UI

local FRAME_W, FRAME_H = 940, 580
local PANEL_W, PANEL_H = 900, 482
local PORTRAIT_ICON = 132270
local TAB_ORDER = { "zone", "ability", "pet", "known", "options" }
local FRAME_TEMPLATES = { "PortraitFrameTemplate", "ButtonFrameTemplate", "BasicFrameTemplateWithInset" }

local state = UI.state
local frame, panels, tabButtons, tabTemplate

-- ---------------------------------------------------------------------------------------------------------------
-- Position

local function savePosition()
  local ok, point, _, relPoint, x, y = pcall(frame.GetPoint, frame, 1)
  if ok and point then PM.DB().ui.pos = { point = point, relPoint = relPoint, x = x, y = y } end
end

-- Centres the window and forgets the saved position, so it opens centred again.
function UI.CenterWindow()
  PM.DB().ui.pos = nil
  if not frame then return end
  frame:ClearAllPoints()
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  PM.Fire("UI_CHANGED")
end

local function restorePosition()
  local pos = PM.DB().ui.pos
  frame:ClearAllPoints()
  if type(pos) == "table" and type(pos.point) == "string" and type(pos.x) == "number" and type(pos.y) == "number" then
    local ok = pcall(frame.SetPoint, frame, pos.point, UIParent, type(pos.relPoint) == "string" and pos.relPoint or pos.point,
      pos.x, pos.y)
    if ok then return end
    frame:ClearAllPoints()
  end
  frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
end

-- ---------------------------------------------------------------------------------------------------------------
-- Frame

local function setTitleAndPortrait(f, templateUsed)
  local title = "PetMentor " .. PM.version
  if f.SetTitle then
    pcall(f.SetTitle, f, title)
  else
    local fs = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
    if not fs then
      fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
      fs:SetPoint("TOP", 0, -8)
    end
    fs:SetText(title)
  end
  if templateUsed == "PortraitFrameTemplate" or templateUsed == "ButtonFrameTemplate" then
    local done = f.SetPortraitToAsset and pcall(f.SetPortraitToAsset, f, PORTRAIT_ICON)
    if not done then
      local portrait = (f.PortraitContainer and f.PortraitContainer.portrait) or f.portrait
      if portrait and portrait.SetTexture then pcall(portrait.SetTexture, portrait, PORTRAIT_ICON) end
    end
  end
end

local function createFrame()
  local f, used
  for _, template in ipairs(FRAME_TEMPLATES) do
    local ok, created = pcall(CreateFrame, "Frame", "PetMentorFrame", UIParent, template)
    if ok and created then
      f, used = created, template
      break
    end
  end
  if not f then
    local ok, created = pcall(CreateFrame, "Frame", "PetMentorFrame", UIParent, "BackdropTemplate")
    f = ok and created or CreateFrame("Frame", "PetMentorFrame", UIParent)
    pcall(function()
      f:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 32, insets = { left = 8, right = 8, top = 8, bottom = 8 },
      })
    end)
    local close = UI.CreateFrame("Button", nil, f, { "UIPanelCloseButton" })
    close:SetPoint("TOPRIGHT", -4, -4)
    close:SetScript("OnClick", function() f:Hide() end)
  end
  f:SetSize(FRAME_W, FRAME_H)
  f:SetFrameStrata("HIGH")
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    -- PetMentorDB.ui.pos is the only saved position, not the client's layout cache
    pcall(self.SetUserPlaced, self, false)
    savePosition()
    PM.Fire("UI_CHANGED")
  end)
  setTitleAndPortrait(f, used)
  if UISpecialFrames then tinsert(UISpecialFrames, "PetMentorFrame") end
  return f
end

-- ---------------------------------------------------------------------------------------------------------------
-- Tabs

function UI.Refresh()
  if not frame or not frame:IsShown() then return end
  local tab = UI.tabs[state.tab]
  if tab and tab.refresh then PM.SafeCall(tab.refresh) end
end

local function markTab(name)
  local index
  for i, tab in ipairs(TAB_ORDER) do
    if tab == name then index = i end
  end
  if tabTemplate then
    pcall(PanelTemplates_SetTab, frame, index)
  end
  for _, tab in ipairs(TAB_ORDER) do
    local b = tabButtons[tab]
    if b and not tabTemplate then b:SetEnabled(tab ~= name) end
  end
end

local function selectTab(name)
  if not UI.tabs[name] then name = "zone" end
  state.tab = name
  for _, tab in ipairs(TAB_ORDER) do
    if panels[tab] then panels[tab]:SetShown(tab == name) end
  end
  markTab(name)
  UI.Refresh()
  PM.Fire("UI_CHANGED")
end

local function buildTabs()
  frame.Tabs = {}
  for i, name in ipairs(TAB_ORDER) do
    local def = UI.tabs[name]
    local label = L[def and def.label or ("tab_" .. name)]
    local b, template = UI.CreateFrame("Button", "PetMentorFrameTab" .. i, frame, { "PanelTabButtonTemplate" })
    if template then
      tabTemplate = true
      b:SetID(i)
      b:SetText(label)
      pcall(PanelTemplates_TabResize, b, 0)
    else
      b = UI.Button(frame, label, 110, 24)
    end
    b:SetScript("OnClick", function() PM.SafeCall(selectTab, name) end)
    if i == 1 then
      b:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 16, 2)
    else
      b:SetPoint("LEFT", tabButtons[TAB_ORDER[i - 1]], "RIGHT", template and -14 or 4, 0)
    end
    tabButtons[name] = b
    frame.Tabs[i] = b
  end
  if tabTemplate then pcall(PanelTemplates_SetNumTabs, frame, #TAB_ORDER) end
end

-- The one legend button of the window (top right, below the title bar); its tooltip is the legend of the active tab.
local function buildLegendButton()
  local b = UI.TextButton(frame, 22, "L", "PetMentorLegendButton")
  b:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -16, -32)
  b:SetFrameLevel((frame:GetFrameLevel() or 1) + 20)
  pcall(b.text.SetFontObject, b.text, "GameFontNormal")
  UI.Tooltip(b, function(tip) UI.FillLegend(tip, state.tab) end, "ANCHOR_LEFT")
  frame.legendButton = b

  local center = UI.TextButton(frame, 22, "+", "PetMentorCenterButton")
  center:SetPoint("RIGHT", b, "LEFT", -4, 0)
  center:SetFrameLevel((frame:GetFrameLevel() or 1) + 20)
  pcall(center.text.SetFontObject, center.text, "GameFontNormal")
  center:SetScript("OnClick", function() PM.SafeCall(UI.CenterWindow) end)
  UI.Tooltip(center, function(tip) tip:AddLine(L.center_window, 1, 1, 1) end, "ANCHOR_LEFT")
  frame.centerButton = center
end

local function build()
  frame = createFrame()
  buildLegendButton()
  panels, tabButtons = {}, {}
  buildTabs()
  for _, name in ipairs(TAB_ORDER) do
    local panel = CreateFrame("Frame", nil, frame)
    panel:SetSize(PANEL_W, PANEL_H)
    if frame.Inset then
      panel:SetPoint("TOPLEFT", frame.Inset, "TOPLEFT", 8, -6)
    else
      panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 20, -40)
    end
    panel:Hide()
    panels[name] = panel
    local def = UI.tabs[name]
    if def and def.build then PM.SafeCall(def.build, panel) end
  end
  frame:SetScript("OnShow", function()
    UI.Refresh()
    PM.Fire("UI_CHANGED")
  end)
  frame:SetScript("OnHide", function() PM.Fire("UI_CHANGED") end)
  frame:Hide()
end

-- Opens the window (creating it on first use). tab: "zone" | "ability" | "pet" | "known" | "options"; zoneKey optional.
-- A newly opened window goes to the saved position, or the screen centre when none is saved; opts.right places it to the
-- right of the centre instead (not saved), used next to the Beast Training window.
function UI.Open(tab, zoneKey, opts)
  if not frame then build() end
  if not frame:IsShown() then
    PM.Fire("UI_FRESH_OPEN")
    if opts and opts.right then
      frame:ClearAllPoints()
      frame:SetPoint("LEFT", UIParent, "CENTER", 10, 0)
    else
      restorePosition()
    end
  end
  frame:Show()
  selectTab(tab or state.tab)
  if zoneKey then UI.ShowZone(zoneKey) end
end

function UI.Toggle()
  if frame and frame:IsShown() then frame:Hide() else UI.Open() end
end

function UI.Hide()
  if frame then frame:Hide() end
end

function UI.IsShown()
  return frame ~= nil and frame:IsShown()
end

PM.On("KNOWLEDGE_CHANGED", function() UI.Refresh() end)
PM.On("COLLECTED_CHANGED", function() UI.Refresh() end)
