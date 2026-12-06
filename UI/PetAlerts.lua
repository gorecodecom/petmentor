-- PetMentor - Pet alerts: a reminder with a Feed button when the pet gets hungry, and an alert with a Target button for
-- rare tameable beasts. Both use the same small movable alert window.
-- The secure buttons follow the rules of the Pet tab: children of UIParent, never anchored to PetMentor frames, created,
-- configured, shown and hidden out of combat only (hidden on PLAYER_REGEN_DISABLED, which fires before the lockdown).
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L
local UI = PM.UI
local P = PM.Pet

local A = {}
PM.PetAlerts = A

local FRAME_W = 340
local BUTTON_W, BUTTON_H = 220, 24
local LINE_H = 14
local RECHECK_AFTER = 25 -- Feed Pet lasts about 20 s
local RARE_COOLDOWN = 600
local RARE_HIDE_AFTER = 30
local MAX_TEACH_LINES = 3

-- ---------------------------------------------------------------------------------------------------------------
-- Sounds (feature-detected, nothing happens when the client has no such sound)

local SOUNDS = {
  hunger = { "TELL_MESSAGE", "IG_QUEST_LIST_OPEN" },
  rare = { "RAID_WARNING", "UI_RAID_BOSS_WHISPER_WARNING" },
}

function A.PlaySound(kind)
  if not (PlaySound and SOUNDKIT) then return end
  for _, name in ipairs(SOUNDS[kind] or {}) do
    local id = SOUNDKIT[name]
    if id then
      pcall(PlaySound, id)
      return
    end
  end
end

-- ---------------------------------------------------------------------------------------------------------------
-- Generic action alert: title, text lines, close button and an optional secure macro button, movable, position saved
-- in PetMentorDB.ui[cfg.posKey]. spec = { title, text, lines, button = { text, macro } or nil, onClick, live }.

local function newAlert(cfg)
  local a = { cfg = cfg, token = 0 }

  function a:savePosition()
    local ok, point, _, relPoint, x, y = pcall(self.frame.GetPoint, self.frame, 1)
    if ok and point then PM.DB().ui[cfg.posKey] = { point = point, relPoint = relPoint, x = x, y = y } end
  end

  function a:restorePosition()
    local f, pos = self.frame, PM.DB().ui[cfg.posKey]
    f:ClearAllPoints()
    if type(pos) == "table" and type(pos.point) == "string" and type(pos.x) == "number" and type(pos.y) == "number" then
      local ok = pcall(f.SetPoint, f, pos.point, UIParent, type(pos.relPoint) == "string" and pos.relPoint or pos.point,
        pos.x, pos.y)
      if ok then return end
      f:ClearAllPoints()
    end
    f:SetPoint("TOP", UIParent, "TOP", 0, cfg.defaultY)
  end

  function a:create()
    local f = UI.CreateFrame("Frame", cfg.name, UIParent, { "BackdropTemplate" })
    f:SetSize(FRAME_W, 80)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    if f.SetBackdrop then
      f:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
        tile = true, tileSize = 32, edgeSize = 24, insets = { left = 6, right = 6, top = 6, bottom = 6 },
      })
    end
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOPLEFT", 14, -12)
    f.title:SetPoint("TOPRIGHT", -30, -12)
    f.title:SetJustifyH("LEFT")
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    f.text:SetPoint("TOPLEFT", 14, -32)
    f.text:SetPoint("TOPRIGHT", -14, -32)
    f.text:SetJustifyH("LEFT")
    f.text:SetJustifyV("TOP")
    local close = UI.CreateFrame("Button", nil, f, { "UIPanelCloseButton" })
    close:SetPoint("TOPRIGHT", -2, -2)
    close:SetScript("OnClick", function() self:Dismiss() end)
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(frame)
      frame:StopMovingOrSizing()
      pcall(frame.SetUserPlaced, frame, false)
      self:savePosition()
      self:Sync()
    end)
    f:Hide()
    self.frame = f
    self:restorePosition()
    return f
  end

  function a:createButton()
    local b = UI.SecureButton(cfg.buttonName, BUTTON_W, BUTTON_H)
    b:SetFrameStrata("FULLSCREEN_DIALOG")
    b:SetScript("PostClick", function(_, _, down)
      -- the click may arrive on the down and on the up event; act once the pair is complete
      if down ~= true then PM.SafeCall(self.OnButtonClick, self) end
    end)
    return b
  end

  function a:OnButtonClick()
    local spec = self.spec
    self:Hide()
    if spec and spec.onClick then spec.onClick() end
  end

  -- Places the button over the bottom of the frame with absolute UIParent coordinates of the frame's rect.
  function a:positionButton(b)
    local f = self.frame
    local left, top = f:GetLeft(), f:GetTop()
    local frameScale, uiScale = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
    if type(left) ~= "number" or type(top) ~= "number" or type(frameScale) ~= "number" or type(uiScale) ~= "number"
        or uiScale == 0 then
      return false
    end
    local ratio = frameScale / uiScale
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (left + (FRAME_W - BUTTON_W) / 2) * ratio,
      (top - self.height + BUTTON_H + 10) * ratio)
    return true
  end

  -- Brings the secure button in line with the shown spec. Does nothing in combat (re-run after combat).
  function a:Sync()
    if PM.InCombat() then
      self.pending = true
      return
    end
    self.pending = false
    local spec, f = self.spec, self.frame
    local want = spec and spec.button and f and f:IsShown()
    if not want then
      if self.button then self.button:Hide() end
      return
    end
    if not self.button then self.button = self:createButton() end
    local b = self.button
    if b.pmMacro ~= spec.button.macro then
      b.pmMacro = spec.button.macro
      b:SetAttribute("type", "macro")
      b:SetAttribute("macrotext", spec.button.macro)
    end
    UI.SetButtonLabel(b, spec.button.text)
    if self:positionButton(b) then b:Show() else b:Hide() end
  end

  -- Shows the alert out of combat. Returns false when it could not be shown (combat).
  function a:Show(spec)
    if PM.InCombat() then return false end
    local f = self.frame or self:create()
    self.spec = spec
    f.title:SetText(spec.title)
    f.text:SetText(spec.text)
    f.text:SetHeight(spec.lines * LINE_H + 4)
    self.height = 34 + spec.lines * LINE_H + 4 + (spec.button and (BUTTON_H + 14) or 8)
    f:SetHeight(self.height)
    f:Show()
    self:Sync()
    self.token = self.token + 1
    local token = self.token
    if cfg.hideAfter then
      PM.After(cfg.hideAfter, function()
        if token == self.token and self.spec then self:Hide() end
      end)
    end
    return true
  end

  function a:Hide()
    self.token = self.token + 1
    self.spec = nil
    if self.frame then self.frame:Hide() end
    if self.button and not PM.InCombat() then self.button:Hide() end
  end

  -- The close button: hides the alert and tells the owner.
  function a:Dismiss()
    self:Hide()
    if cfg.onDismiss then cfg.onDismiss() end
  end

  function a:IsShown()
    return self.spec ~= nil and self.frame ~= nil and self.frame:IsShown() and true or false
  end

  return a
end

-- ---------------------------------------------------------------------------------------------------------------
-- Hunger reminder

local H = { armed = true, pending = false, resume = false, fedToken = 0, guid = nil }
-- seconds after UNIT_PET at which the mood is read again: a newly tamed or summoned pet reports its happiness late
local PET_RECHECK = { 1, 3 }

local hungerAlert = newAlert({
  name = "PetMentorHungerAlert", buttonName = "PetMentorHungerAlertButton", posKey = "hungerAlertPos", defaultY = -260,
  onDismiss = function() H.pending, H.resume = false, false end,
})
A.hungerAlert = hungerAlert

local function petGuid()
  if not UnitGUID then return nil end
  local ok, guid = pcall(UnitGUID, "pet")
  guid = ok and PM.Clean(guid) or nil
  return type(guid) == "string" and guid or nil
end

local function petDead()
  if not UnitIsDead then return false end
  local ok, dead = pcall(UnitIsDead, "pet")
  return ok and PM.Clean(dead) and true or false
end

-- Pet and mood while it is alive and its happiness is readable, nil otherwise. The happiness power is preferred; where
-- the client returns it as a secret value (WoW Forever), the stable entry's happinessLevel (1-3) gives the zone.
local function petMood()
  local info = P.Info()
  local power = info.power
  if power then return { info = info, power = power, zone = P.HappinessZone(power.fraction) } end
  local level = info.happiness
  if type(level) == "number" and level >= 1 and level <= 3 then return { info = info, zone = math.floor(level) } end
  return nil
end

-- Zone at or below which the reminder fires: Unhappy, or Content as well (Content = normal damage, Happy = +25 %).
local function threshold()
  return PM.Setting("hungerContent") and 2 or 1
end

local function percent(power)
  return math.floor(power.fraction * 100 + 0.5)
end

local function hungerSpec(mood)
  local info = mood.info
  local food = P.FoodList(info, UI.petTab and UI.petTab.feedSel)
  local item = food.selected
  local lines = {
    string.format(L.pet_happiness, mood.power
      and string.format(L.pet_mood_bar, L["pet_happy_" .. mood.zone], percent(mood.power)) or L["pet_happy_" .. mood.zone]),
  }
  local noFood
  if not item then
    local diet = P.DietText(food.diet)
    noFood = string.format(L.hunger_no_food, diet ~= "" and diet or "?")
    lines[#lines + 1] = UI.Hex(UI.COLOR.unknown_state) .. noFood .. "|r"
  elseif mood.zone == 2 then
    lines[#lines + 1] = L.hunger_content_hint
  end
  local spec = {
    title = string.format(L.hunger_title, PM.Str(info.name or "?")), text = table.concat(lines, "\n"), lines = #lines,
    live = true, onClick = A.OnFeedClick, noFood = noFood,
  }
  if item then
    spec.button = { text = string.format(L.hunger_feed_button, item.name, item.count), macro = P.FeedMacro(item) }
  end
  return spec
end

local function showHunger(mood)
  local spec = hungerSpec(mood)
  if not hungerAlert:Show(spec) then return end
  H.pending = false
  -- a reminder that combat only interrupted comes back without a second chat line and sound
  local resumed = H.resume
  H.resume = false
  if resumed then return end
  local text = string.format(L.hunger_chat, PM.Str(mood.info.name or "?"), L["hunger_mood_" .. mood.zone])
  if spec.noFood then text = text .. " " .. spec.noFood end
  PM.Print(text)
  A.PlaySound("hunger")
end

-- Re-evaluates the pet's mood: one reminder per drop to the threshold, re-armed once the mood is above it again. In
-- combat the reminder is only remembered (Feed Pet cannot be used there) and shown after combat if the pet is still hungry.
function A.CheckHunger()
  if not PM.IsHunter() or not PM.Setting("hungerAlert") or not P.HasPet() or petDead() then
    H.armed, H.pending, H.resume, H.guid = true, false, false, nil
    hungerAlert:Hide()
    return
  end
  -- another pet (tamed, called from the stable) gets its own reminder, whatever the previous one's state was
  local guid = petGuid()
  if guid ~= H.guid then H.guid, H.armed = guid, true end
  local mood = petMood()
  if not mood then return end
  if mood.zone > threshold() then
    H.armed, H.pending, H.resume = true, false, false
    hungerAlert:Hide()
    return
  end
  if H.armed then
    H.armed, H.pending = false, true
  end
  if H.pending and not PM.InCombat() then showHunger(mood) end
end

-- After the Feed button was used: the reminder is gone, and shown again if the pet is still hungry once the effect ended.
function A.OnFeedClick()
  H.fedToken = H.fedToken + 1
  local token = H.fedToken
  PM.After(RECHECK_AFTER, function()
    if token ~= H.fedToken then return end
    H.armed = true
    A.CheckHunger()
  end)
end

local refreshQueued = false

-- Bags changed: update count and item of the shown reminder (out of combat).
local function refreshHunger()
  refreshQueued = false
  local spec = hungerAlert.spec
  if not (spec and spec.live) or PM.InCombat() then return end
  local mood = petMood()
  if mood and mood.zone <= threshold() then hungerAlert:Show(hungerSpec(mood)) end
end

local function requestHungerRefresh()
  if refreshQueued or not hungerAlert.spec then return end
  refreshQueued = true
  PM.After(0.3, refreshHunger)
end

-- Happiness events received for the pet since loading, by event name (for the debug dump).
local seen = {}

for _, event in ipairs({ "UNIT_HAPPINESS", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT" }) do
  -- the power events also fire for every focus tick; only happiness (or an event without a power type) matters
  PM.RegisterEvent(event, function(_, unit, powerType)
    if unit == "pet" and (powerType == nil or powerType == "HAPPINESS") then
      seen[event] = (seen[event] or 0) + 1
      A.CheckHunger()
    end
  end)
end

-- One line on the hunger reminder for the debug dump: mood as read, threshold, state and the events seen.
function A.HungerDebug()
  local mood = petMood()
  local events = {}
  for _, event in ipairs({ "UNIT_HAPPINESS", "UNIT_POWER_UPDATE", "UNIT_POWER_FREQUENT" }) do
    events[#events + 1] = event .. "=" .. (seen[event] or 0)
  end
  return string.format("hunger reminder: setting=%s content=%s mood=%s threshold=%d armed=%s pending=%s shown=%s guid=%s; events %s",
    PM.Str(PM.Setting("hungerAlert")), PM.Str(PM.Setting("hungerContent")),
    mood and (mood.power and string.format("zone %d (%d/%d)", mood.zone, mood.power.cur, mood.power.max)
      or string.format("zone %d (stable)", mood.zone)) or "unreadable",
    threshold(), PM.Str(H.armed), PM.Str(H.pending), PM.Str(hungerAlert:IsShown()), PM.Str(H.guid), table.concat(events, " "))
end
PM.RegisterEvent("UNIT_PET", function(_, unit)
  if unit ~= "player" then return end
  A.CheckHunger()
  for _, delay in ipairs(PET_RECHECK) do PM.After(delay, A.CheckHunger) end
end)
PM.RegisterEvent("PLAYER_ENTERING_WORLD", function() PM.After(3, A.CheckHunger) end)
PM.RegisterEvent("BAG_UPDATE", requestHungerRefresh)
PM.RegisterEvent("BAG_UPDATE_DELAYED", requestHungerRefresh)
PM.On("SETTINGS_CHANGED", function() A.CheckHunger() end)
PM.On("PLAYER_LOGIN", function() PM.After(5, A.CheckHunger) end)

-- ---------------------------------------------------------------------------------------------------------------
-- Teacher pet: the active pet carries ranks the hunter has not learned. One chat line per pet GUID and session, and one
-- line when everything it carried is learned.

local teacherAnnounced, teacherActive = {}, {}

function A.CheckTeacher()
  if not PM.Setting("teacherHint") or not PM.IsHunter() or not P.HasPet() then return end
  local guid = petGuid()
  if not guid then return end
  local list, judged = P.TeacherRanks()
  if #list > 0 then
    teacherActive[guid] = true
    if not teacherAnnounced[guid] then
      teacherAnnounced[guid] = true
      PM.Print(P.TeacherText(list))
    end
  elseif judged and teacherActive[guid] then
    teacherActive[guid] = nil
    PM.Print(string.format(L.teacher_done, PM.Str(P.Info().name or "?")))
    A.PlaySound("hunger")
  end
end

local function checkTeacherSoon()
  A.CheckTeacher()
  for _, delay in ipairs(PET_RECHECK) do PM.After(delay, A.CheckTeacher) end
end

PM.RegisterEvent("UNIT_PET", function(_, unit)
  if unit == "player" then checkTeacherSoon() end
end)
PM.On("KNOWLEDGE_CHANGED", function() A.CheckTeacher() end)
PM.On("PLAYER_LOGIN", function() PM.After(5, A.CheckTeacher) end)

-- ---------------------------------------------------------------------------------------------------------------
-- Rare tameable beasts

local rareAlert = newAlert({
  name = "PetMentorRareAlert", buttonName = "PetMentorRareAlertButton", posKey = "rareAlertPos", defaultY = -360,
  hideAfter = RARE_HIDE_AFTER,
})
A.rareAlert = rareAlert

local rareSeen = {}

-- Forgets which rare beasts were announced.
function A.ResetRare()
  rareSeen = {}
end

-- Name for a macro line: control characters (newlines would start a second macro line) and edge spaces removed.
function A.MacroName(name)
  if type(name) ~= "string" then return "" end
  name = name:gsub("%c", "")
  name = name:gsub("^%s+", ""):gsub("%s+$", "")
  return name
end

local function colored(color, text)
  return UI.Hex(color) .. text .. "|r"
end

-- Chat text, alert lines and macro of one rare beast. `unitName` is the name the unit shows (what /targetexact needs).
local function rareContent(beast, unitName)
  local entries, row = PM.Tooltip.Entries(beast)
  local name = PM.BeastName(beast)
  if type(unitName) == "string" and unitName ~= "" then name = unitName end
  local tag = UI.RarityTag(row) or colored(UI.COLOR.rare, L.rare)
  local teach = {}
  for i, e in ipairs(entries) do
    if i > MAX_TEACH_LINES then
      teach[#teach + 1] = "..."
      break
    end
    teach[#teach + 1] = colored(e.color,
      string.format(L.rare_teach_line, e.name, e.rank, string.format(L.pet_level_n, e.petLevel), e.label))
  end
  if #teach == 0 then teach[1] = row.teachesNothing and L.teaches_nothing or L.teaching_unknown end
  return { name = name, tag = tag, sub = UI.SubLine(row), teach = teach }
end

local function showRare(beast, unitName)
  local c = rareContent(beast, unitName)
  PM.Print(string.format(L.rare_chat, c.name .. " " .. c.tag, c.sub, table.concat(c.teach, "; ")))
  A.PlaySound("rare")
  if PM.InCombat() then return end
  local lines = { c.name .. " " .. c.tag, c.sub }
  for _, line in ipairs(c.teach) do lines[#lines + 1] = line end
  local macroName = A.MacroName(c.name)
  rareAlert:Show({
    title = L.rare_title, text = table.concat(lines, "\n"), lines = #lines,
    button = macroName ~= "" and { text = L.rare_target, macro = "/targetexact " .. macroName } or nil,
  })
end

local function unitValue(fn, unit)
  if not fn then return nil end
  local ok, value = pcall(fn, unit)
  if not ok then return nil end
  return PM.Clean(value)
end

-- Announces the unit when it is a living rare tameable beast that was not announced in the last ten minutes.
function A.CheckRare(unit)
  if type(unit) ~= "string" or not PM.Setting("rareAlert") or not PM.IsHunter() then return end
  local npcId = PM.NpcIdFromGuid(unitValue(UnitGUID, unit))
  local beast = npcId and PM.Search.BeastById(npcId)
  if not beast then return end
  local class = unitValue(UnitClassification, unit)
  if not (beast.rare or class == "rare" or class == "rareelite") then return end
  if unitValue(UnitIsDead, unit) then return end
  local now = time()
  if rareSeen[npcId] and now - rareSeen[npcId] < RARE_COOLDOWN then return end
  rareSeen[npcId] = now
  showRare(beast, unitValue(UnitName, unit))
end

PM.RegisterEvent("NAME_PLATE_UNIT_ADDED", function(_, unit) A.CheckRare(unit) end)
PM.RegisterEvent("UPDATE_MOUSEOVER_UNIT", function() A.CheckRare("mouseover") end)
PM.RegisterEvent("PLAYER_TARGET_CHANGED", function() A.CheckRare("target") end)

-- ---------------------------------------------------------------------------------------------------------------
-- Combat, preview

PM.RegisterEvent("PLAYER_REGEN_DISABLED", function()
  if hungerAlert.spec and hungerAlert.spec.live then H.pending, H.resume = true, true end
  hungerAlert:Hide()
  rareAlert:Hide()
end)
PM.RegisterEvent("PLAYER_REGEN_ENABLED", function()
  hungerAlert:Sync()
  rareAlert:Sync()
  A.CheckHunger()
end)

-- Shows an alert with sample data: "hunger" (the active pet shown as unhappy, or a sample pet) or "rare" (the first rare
-- beast of the data). Returns false with a localized reason when it cannot be shown.
function A.Preview(kind)
  if PM.InCombat() then return false, L.test_combat end
  if kind == "hunger" then
    local info = P.Info()
    if not info.exists then info.name, info.level = L.test_pet_name, 1 end
    local spec = hungerSpec({ info = info, power = { cur = 20, max = 100, fraction = 0.2 }, zone = 1 })
    spec.live = nil
    hungerAlert:Show(spec)
    return true
  elseif kind == "rare" then
    for _, beast in ipairs(PM.Data.Beasts or {}) do
      if beast.rare then
        showRare(beast)
        return true
      end
    end
  end
  return false, L.help_test
end
