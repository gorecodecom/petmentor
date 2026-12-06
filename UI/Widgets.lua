-- PetMentor - UI widgets shared by all tabs: feature-detected templates, lists, icons, search box, tooltips.
-- Every template or modern API is optional; a missing one falls back to plain frames and never breaks loading.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L

local UI = PM.UI or {}
PM.UI = UI

UI.ROW_TEMPLATE = "PetMentorRowTemplate"

-- ---------------------------------------------------------------------------------------------------------------
-- Colors and status helpers

UI.COLOR = {
  new = { 0.2, 1, 0.2 },
  maybe_new = { 0.7, 1, 0.4 },
  known = { 0.6, 0.6, 0.6 },
  unknown_state = { 1, 0.82, 0 },
  elite = { 1, 0.82, 0 },
  rare = { 0.8, 0.8, 0.9 },
  normal = { 1, 1, 1 },
  trainer = { 0.25, 0.75, 1 },
  grey = { 0.65, 0.65, 0.65 },
}

local STATUS_TEXT = { new = "status_new", maybe_new = "status_maybe", known = "status_known", unknown_state = "status_unknown" }

function UI.StatusColor(status)
  return UI.COLOR[status] or UI.COLOR.unknown_state
end

function UI.StatusLabel(status)
  return L[STATUS_TEXT[status] or "status_unknown"]
end

local function hex(c)
  return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255 + 0.5), math.floor(c[2] * 255 + 0.5),
    math.floor(c[3] * 255 + 0.5))
end
UI.Hex = hex

function UI.StatusHex(status)
  return hex(UI.StatusColor(status))
end

-- Quality color of a beast name: elite gold, rare silver.
function UI.BeastColor(row)
  if row and row.elite then return UI.COLOR.elite end
  if row and row.rare then return UI.COLOR.rare end
  return UI.COLOR.normal
end

function UI.LevelText(row)
  if not row.minLevel then return "?" end
  if row.maxLevel and row.maxLevel ~= row.minLevel then return row.minLevel .. "-" .. row.maxLevel end
  return tostring(row.minLevel)
end

-- Colored rarity tag ("Rare", "Elite", "Rare Elite") or nil for a normal beast.
function UI.RarityTag(row)
  if not row then return nil end
  if row.rare and row.elite then return hex(UI.COLOR.elite) .. L.rare_elite .. "|r" end
  if row.elite then return hex(UI.COLOR.elite) .. L.elite .. "|r" end
  if row.rare then return hex(UI.COLOR.rare) .. L.rare .. "|r" end
  return nil
end

-- "Level 6-7 · Boar"
function UI.SubLine(row)
  return string.format(L.level_family, UI.LevelText(row), row.familyName or "?")
end

-- ---------------------------------------------------------------------------------------------------------------
-- Frame creation with template fallbacks

-- Tries each template in turn (nil = plain frame last) and returns the frame and the template that worked.
function UI.CreateFrame(frameType, name, parent, templates)
  for _, template in ipairs(templates or {}) do
    local ok, frame = pcall(CreateFrame, frameType, name, parent, template)
    if ok and frame then return frame, template end
  end
  return CreateFrame(frameType, name, parent), nil
end

function UI.Text(parent, font, width, justify)
  local fs
  local ok = pcall(function() fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall") end)
  if not ok or not fs then
    fs = parent:CreateFontString(nil, "OVERLAY")
    if GameFontNormal then fs:SetFontObject(GameFontNormal) end
  end
  if width then fs:SetWidth(width) end
  fs:SetJustifyH(justify or "LEFT")
  fs:SetJustifyV("TOP")
  return fs
end

function UI.SetColor(fs, c)
  if c then fs:SetTextColor(c[1], c[2], c[3]) end
end

function UI.Solid(parent, layer, r, g, b, a)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND")
  t:SetColorTexture(r, g, b, a or 1)
  return t
end

-- Thin colored border drawn with four textures; returns an object with :SetColor(r, g, b, a).
function UI.Border(parent, thickness, layer)
  thickness = thickness or 1
  local b = { parts = {} }
  local function edge(p1, p2, w, h)
    local t = parent:CreateTexture(nil, layer or "OVERLAY")
    t:SetColorTexture(1, 1, 1, 1)
    t:SetPoint(p1, parent, p1)
    t:SetPoint(p2, parent, p2)
    if w then t:SetWidth(w) end
    if h then t:SetHeight(h) end
    b.parts[#b.parts + 1] = t
  end
  edge("TOPLEFT", "TOPRIGHT", nil, thickness)
  edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, thickness)
  edge("TOPLEFT", "BOTTOMLEFT", thickness, nil)
  edge("TOPRIGHT", "BOTTOMRIGHT", thickness, nil)
  function b:SetColor(r, g, bl, a)
    if type(r) == "table" then r, g, bl, a = r[1], r[2], r[3], g end
    for _, t in ipairs(self.parts) do t:SetVertexColor(r, g, bl, a or 1) end
  end
  function b:SetShown(shown)
    for _, t in ipairs(self.parts) do
      if shown then t:Show() else t:Hide() end
    end
  end
  return b
end

function UI.Button(parent, text, width, height, onClick)
  local b, template = UI.CreateFrame("Button", nil, parent, { "UIPanelButtonTemplate" })
  b:SetSize(width or 100, height or 22)
  if not template then
    b:SetNormalFontObject("GameFontNormal")
    b:SetHighlightFontObject("GameFontHighlight")
    b.fallbackBg = UI.Solid(b, "BACKGROUND", 0.15, 0.15, 0.18, 0.9)
    b.fallbackBg:SetAllPoints()
    b.fallbackHl = UI.Solid(b, "HIGHLIGHT", 1, 1, 1, 0.12)
    b.fallbackHl:SetAllPoints()
  end
  b:SetText(text or "")
  if onClick then b:SetScript("OnClick", function() PM.SafeCall(onClick) end) end
  return b
end

-- Secure action button, hidden. A protected frame makes every frame it is parented to or anchored to protected, so it is a
-- child of UIParent; callers never anchor anything to it or it to PetMentor frames, and create, configure, show and hide it
-- out of combat only.
function UI.SecureButton(name, width, height)
  local b, template = UI.CreateFrame("Button", name, UIParent,
    { "UIPanelButtonTemplate, SecureActionButtonTemplate", "SecureActionButtonTemplate" })
  b:SetSize(width, height)
  b:SetFrameStrata("DIALOG")
  b:SetToplevel(true)
  if template ~= "UIPanelButtonTemplate, SecureActionButtonTemplate" then
    b:SetNormalFontObject("GameFontNormal")
    b.bg = UI.Solid(b, "BACKGROUND", 0.15, 0.15, 0.18, 0.9)
    b.bg:SetAllPoints()
  end
  pcall(b.RegisterForClicks, b, "AnyUp", "AnyDown")
  b:HookScript("OnEnter", function(self)
    local fs = self:GetFontString()
    if not (GameTooltip and self.pmFullText and fs and fs.IsTruncated and fs:IsTruncated()) then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(self.pmFullText, 1, 0.82, 0)
    GameTooltip:Show()
  end)
  b:HookScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
  b:Hide()
  return b
end

-- Sets a button label that stays inside the button: one line, cut with "..." when too long. The full text is shown
-- in a tooltip on hover when it was cut.
function UI.SetButtonLabel(b, text)
  b:SetText(text)
  b.pmFullText = text
  local fs = b:GetFontString()
  if not fs then return end
  local width = b:GetWidth()
  if type(width) == "number" and width > 20 then fs:SetWidth(width - 20) end
  fs:SetWordWrap(false)
  if fs.SetMaxLines then fs:SetMaxLines(1) end
end

-- Check button with a label to its right. Returns the button (:SetChecked / :GetChecked work for both variants).
function UI.Check(parent, text, onToggle)
  local cb, template = UI.CreateFrame("CheckButton", nil, parent, { "UICheckButtonTemplate", "ChatConfigCheckButtonTemplate" })
  cb:SetSize(24, 24)
  if not template then
    cb.box = UI.Solid(cb, "BACKGROUND", 0.1, 0.1, 0.12, 1)
    cb.box:SetPoint("TOPLEFT", 4, -4)
    cb.box:SetPoint("BOTTOMRIGHT", -4, 4)
    cb.mark = UI.Solid(cb, "ARTWORK", 1, 0.82, 0, 1)
    cb.mark:SetPoint("TOPLEFT", 7, -7)
    cb.mark:SetPoint("BOTTOMRIGHT", -7, 7)
    cb.mark:Hide()
    cb.fallbackChecked = false
    function cb:SetChecked(value)
      self.fallbackChecked = value and true or false
      self.mark:SetShown(self.fallbackChecked)
    end
    function cb:GetChecked() return self.fallbackChecked end
    cb:SetScript("OnClick", function(self)
      self:SetChecked(not self.fallbackChecked)
      PM.SafeCall(onToggle, self.fallbackChecked)
    end)
  else
    cb:SetScript("OnClick", function(self) PM.SafeCall(onToggle, self:GetChecked() and true or false) end)
  end
  cb.label = UI.Text(parent, "GameFontHighlightSmall")
  cb.label:SetPoint("LEFT", cb, "RIGHT", 2, 0)
  cb.label:SetText(text or "")
  return cb
end

-- Sets a tooltip filled by fill(GameTooltip). Optional anchor, default ANCHOR_RIGHT.
function UI.Tooltip(frame, fill, anchor)
  frame:EnableMouse(true)
  frame:SetScript("OnEnter", function(self)
    if not GameTooltip then return end
    GameTooltip:SetOwner(self, anchor or "ANCHOR_RIGHT")
    PM.SafeCall(fill, GameTooltip, self)
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function()
    if GameTooltip then GameTooltip:Hide() end
  end)
end

-- Square icon with colored border and an optional rank number in the corner. Child frame: no click handling.
function UI.IconFrame(parent, size, clickable)
  local f = CreateFrame(clickable and "Button" or "Frame", nil, parent)
  f:SetSize(size, size)
  f.tex = f:CreateTexture(nil, "ARTWORK")
  f.tex:SetPoint("TOPLEFT", 1, -1)
  f.tex:SetPoint("BOTTOMRIGHT", -1, 1)
  f.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  f.border = UI.Border(f, 1, "OVERLAY")
  f.border:SetColor(0.3, 0.3, 0.3, 1)
  f.rank = UI.Text(f, _G.NumberFontNormalSmall and "NumberFontNormalSmall" or "GameFontHighlightSmall", nil, "RIGHT")
  f.rank:SetPoint("BOTTOMRIGHT", 1, 1)
  f.rank:SetText("")
  if not clickable then pcall(f.SetPropagateMouseClicks, f, true) end
  function f:SetIcon(texture)
    if texture then
      self.tex:SetTexture(texture)
      self.tex:SetVertexColor(1, 1, 1, 1)
    else
      self.tex:SetColorTexture(0.2, 0.2, 0.2, 1)
    end
  end
  function f:SetTint(color, desaturate)
    if color then self.border:SetColor(color[1], color[2], color[3], 1) end
    if self.tex.SetDesaturated then self.tex:SetDesaturated(desaturate and true or false) end
  end
  return f
end

-- Small bordered square button with a text, used for the info icon and similar.
function UI.TextButton(parent, size, text, name)
  local b = CreateFrame("Button", name, parent)
  b:SetSize(size, size)
  b.bg = UI.Solid(b, "BACKGROUND", 0.1, 0.1, 0.12, 0.9)
  b.bg:SetAllPoints()
  b.border = UI.Border(b, 1, "OVERLAY")
  b.border:SetColor(0.6, 0.5, 0.2, 1)
  b.text = UI.Text(b, "GameFontNormalSmall", nil, "CENTER")
  b.text:SetPoint("CENTER", 0, 0)
  b.text:SetText(text or "")
  return b
end

-- Thin progress bar: :SetFraction(0..1), :SetColor(r, g, b).
function UI.ProgressBar(parent, width, height)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetSize(width, height)
  bar.bg = UI.Solid(bar, "BACKGROUND", 0.05, 0.05, 0.07, 0.9)
  bar.bg:SetAllPoints()
  bar.fill = UI.Solid(bar, "ARTWORK", 0.2, 1, 0.2, 1)
  bar.fill:SetPoint("TOPLEFT", 0, 0)
  bar.fill:SetPoint("BOTTOMLEFT", 0, 0)
  bar.width = width
  function bar:SetFraction(f)
    f = math.max(0, math.min(1, f or 0))
    self.fill:SetWidth(math.max(0.001, self.width * f))
    self.fill:SetShown(f > 0)
  end
  function bar:SetColor(r, g, b) self.fill:SetColorTexture(r, g, b, 1) end
  return bar
end

-- ---------------------------------------------------------------------------------------------------------------
-- Lists: modern scroll box when available, otherwise a plain scroll frame with pooled rows.
-- opts = { extent = number, build = function(row) (once per frame), init = function(row, data) (on every show) }
-- list.frame is the container to anchor. Methods: SetData(array, retain), Update(), ForEachRow(fn), ScrollTo(data).

local function buildModernList(list, opts)
  if not (CreateScrollBoxListLinearView and CreateDataProvider and ScrollUtil and ScrollUtil.InitScrollBoxListWithScrollBar) then
    return false
  end
  local box, bar
  local ok = pcall(function()
    box = CreateFrame("Frame", nil, list.frame, "WowScrollBoxList")
    bar = CreateFrame("EventFrame", nil, list.frame, "MinimalScrollBar")
    box:SetPoint("TOPLEFT", 0, 0)
    box:SetPoint("BOTTOMRIGHT", -14, 0)
    bar:SetPoint("TOPRIGHT", 0, -2)
    bar:SetPoint("BOTTOMRIGHT", 0, 2)
    local view = CreateScrollBoxListLinearView()
    view:SetElementExtent(opts.extent)
    view:SetElementInitializer(UI.ROW_TEMPLATE, function(frame, data)
      if not frame.pmBuilt then
        frame.pmBuilt = true
        opts.build(frame)
      end
      frame.pmData = data
      opts.init(frame, data)
    end)
    ScrollUtil.InitScrollBoxListWithScrollBar(box, bar, view)
  end)
  if not ok then
    if box then box:Hide() end
    if bar then bar:Hide() end
    return false
  end
  list.box = box

  function list:SetData(array, retain)
    local provider = CreateDataProvider()
    for _, item in ipairs(array) do provider:Insert(item) end
    box:SetDataProvider(provider, retain and true or false)
  end

  function list:ForEachRow(fn)
    pcall(box.ForEachFrame, box, function(frame)
      if frame.pmData then fn(frame, frame.pmData) end
    end)
  end

  function list:Update()
    self:ForEachRow(function(frame, data) opts.init(frame, data) end)
  end

  function list:ScrollTo(data)
    pcall(box.ScrollToElementData, box, data)
  end
  return true
end

local function buildFallbackList(list, opts)
  local scroll = UI.CreateFrame("ScrollFrame", nil, list.frame, { "UIPanelScrollFrameTemplate" })
  scroll:SetPoint("TOPLEFT", 0, 0)
  scroll:SetPoint("BOTTOMRIGHT", -24, 0)
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(1, 1)
  scroll:SetScrollChild(content)
  scroll:SetScript("OnSizeChanged", function(_, width) if width and width > 1 then content:SetWidth(width) end end)
  list.rows = {}
  list.count = 0

  local function acquire(i)
    local row = list.rows[i]
    if row then return row end
    local created
    for _, template in ipairs({ UI.ROW_TEMPLATE }) do
      local ok, frame = pcall(CreateFrame, "Button", nil, content, template)
      if ok and frame then created = frame break end
    end
    row = created or CreateFrame("Button", nil, content)
    opts.build(row)
    row.pmBuilt = true
    list.rows[i] = row
    return row
  end

  function list:SetData(array, retain)
    local width = scroll:GetWidth()
    if width and width > 1 then content:SetWidth(width) end
    for i, item in ipairs(array) do
      local row = acquire(i)
      row:ClearAllPoints()
      row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -(i - 1) * opts.extent)
      row:SetPoint("TOPRIGHT", content, "TOPRIGHT", 0, -(i - 1) * opts.extent)
      row:SetHeight(opts.extent)
      row.pmData = item
      opts.init(row, item)
      row:Show()
    end
    for i = #array + 1, #list.rows do
      list.rows[i]:Hide()
      list.rows[i].pmData = nil
    end
    list.count = #array
    content:SetHeight(math.max(1, #array * opts.extent))
    if not retain then scroll:SetVerticalScroll(0) end
  end

  function list:ForEachRow(fn)
    for i = 1, list.count do
      local row = list.rows[i]
      if row and row.pmData then fn(row, row.pmData) end
    end
  end

  function list:Update()
    self:ForEachRow(function(row, data) opts.init(row, data) end)
  end

  function list:ScrollTo(data)
    for i = 1, list.count do
      if list.rows[i].pmData == data then
        pcall(scroll.SetVerticalScroll, scroll, math.max(0, (i - 1) * opts.extent - opts.extent))
        return
      end
    end
  end
end

function UI.CreateList(parent, opts)
  local list = {}
  list.frame = CreateFrame("Frame", nil, parent)
  if not buildModernList(list, opts) then buildFallbackList(list, opts) end
  return list
end

-- ---------------------------------------------------------------------------------------------------------------
-- Dropdown: modern DropdownButton with SetupMenu, else UIDropDownMenu, else a button that cycles through the items.
-- dd.frame is the widget. dd:SetItems({ { value, text } ... }, selectedValue) and dd.onSelect(value).

local dropdownCount = 0

function UI.Dropdown(parent, width, onSelect)
  local dd = { items = {}, selected = nil, onSelect = onSelect }

  local function choose(value)
    dd.selected = value
    dd:Update()
    if dd.onSelect then PM.SafeCall(dd.onSelect, value) end
  end

  local function selectedText()
    for _, item in ipairs(dd.items) do
      if item.value == dd.selected then return item.text end
    end
    return dd.items[1] and dd.items[1].text or ""
  end

  local ok, frame = pcall(CreateFrame, "DropdownButton", nil, parent, "WowStyle1DropdownTemplate")
  if ok and frame and frame.SetupMenu then
    dd.kind = "modern"
    dd.frame = frame
    frame:SetWidth(width)
    frame:SetupMenu(function(_, root)
      for _, item in ipairs(dd.items) do
        root:CreateRadio(item.text, function() return dd.selected == item.value end, function() choose(item.value) end)
      end
    end)
    function dd:Update()
      pcall(frame.GenerateMenu, frame)
      pcall(frame.SetDefaultText, frame, selectedText())
    end
  else
    if ok and frame then frame:Hide() end
    dropdownCount = dropdownCount + 1
    local legacy
    if UIDropDownMenu_Initialize and UIDropDownMenu_AddButton and UIDropDownMenu_CreateInfo then
      local created, f = pcall(CreateFrame, "Frame", "PetMentorDropdown" .. dropdownCount, parent, "UIDropDownMenuTemplate")
      if created and f then legacy = f end
    end
    if legacy then
      dd.kind = "legacy"
      dd.frame = legacy
      pcall(UIDropDownMenu_SetWidth, legacy, width - 30)
      UIDropDownMenu_Initialize(legacy, function(_, level)
        for _, item in ipairs(dd.items) do
          local info = UIDropDownMenu_CreateInfo()
          info.text = item.text
          info.checked = dd.selected == item.value
          info.func = function() choose(item.value) end
          UIDropDownMenu_AddButton(info, level)
        end
      end)
      function dd:Update()
        pcall(UIDropDownMenu_SetText, legacy, selectedText())
      end
    else
      dd.kind = "button"
      dd.frame = UI.Button(parent, "", width, 22, function()
        local index = 0
        for i, item in ipairs(dd.items) do
          if item.value == dd.selected then index = i end
        end
        local nextItem = dd.items[index % #dd.items + 1]
        if nextItem then choose(nextItem.value) end
      end)
      function dd:Update()
        dd.frame:SetText(selectedText())
      end
    end
  end

  function dd:SetItems(items, selected)
    self.items = items
    self.selected = selected
    self:Update()
  end
  return dd
end

-- ---------------------------------------------------------------------------------------------------------------
-- Search box with a candidate popup

function UI.SearchBox(parent, width, placeholder)
  local box = UI.CreateFrame("EditBox", nil, parent, { "SearchBoxTemplate", "InputBoxTemplate" })
  box:SetSize(width, 22)
  box:SetAutoFocus(false)
  if box.Instructions and box.Instructions.SetText then box.Instructions:SetText(placeholder or "") end
  box:HookScript("OnEscapePressed", function(self) self:ClearFocus() end)
  return box
end

-- Popup list of clickable entries below an anchor frame. popup:SetItems({ { text = , onClick = } ... }).
function UI.CandidatePopup(anchor, width)
  local popup = CreateFrame("Frame", nil, anchor)
  popup:SetFrameStrata("DIALOG")
  popup:SetSize(width, 20)
  popup:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  popup.bg = UI.Solid(popup, "BACKGROUND", 0.04, 0.04, 0.06, 0.97)
  popup.bg:SetAllPoints()
  popup.border = UI.Border(popup, 1, "BORDER")
  popup.border:SetColor(0.5, 0.45, 0.3, 1)
  popup.buttons = {}
  popup:Hide()

  -- items: { text, onClick } entries; { text, header = true } entries are non-clickable group labels.
  function popup:SetItems(items)
    local max = 24
    local count = math.min(#items, max)
    for i = 1, count do
      local b = self.buttons[i]
      if not b then
        b = CreateFrame("Button", nil, self)
        b:SetHeight(20)
        b.hl = UI.Solid(b, "HIGHLIGHT", 1, 1, 1, 0.12)
        b.hl:SetAllPoints()
        b.label = UI.Text(b, "GameFontHighlightSmall", width - 16)
        b.label:SetPoint("LEFT", 8, 0)
        b.label:SetWordWrap(false)
        b:SetPoint("TOPLEFT", self, "TOPLEFT", 1, -((i - 1) * 20 + 1))
        b:SetPoint("TOPRIGHT", self, "TOPRIGHT", -1, -((i - 1) * 20 + 1))
        self.buttons[i] = b
      end
      local item = items[i]
      b.label:SetText(item.text)
      if item.header then
        b.hl:Hide()
        b.label:SetTextColor(1, 0.82, 0)
        b.label:SetPoint("LEFT", 4, 0)
        b:SetScript("OnClick", nil)
      else
        b.hl:Show()
        b.label:SetTextColor(1, 1, 1)
        b.label:SetPoint("LEFT", 12, 0)
        local onClick = item.onClick
        b:SetScript("OnClick", function()
          self:Hide()
          PM.SafeCall(onClick)
        end)
      end
      b:Show()
    end
    for i = count + 1, #self.buttons do self.buttons[i]:Hide() end
    self:SetHeight(count * 20 + 2)
    self:SetShown(count > 0)
  end
  return popup
end

-- ---------------------------------------------------------------------------------------------------------------
-- Tabs register themselves; MainFrame builds them in its own order.

UI.tabs = UI.tabs or {}

-- def = { build = function(panel), refresh = function(), label = locale key }
function UI.RegisterTab(name, def)
  UI.tabs[name] = def
end

UI.state = UI.state or { tab = "zone" }
