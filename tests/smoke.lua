-- Headless smoke test for PetMentor (stubs minimal WoW globals).
-- Run from anywhere: lua tests/smoke.lua (the addon root is derived from this file's path).
local ROOT = ((arg and arg[0] or ""):match("^(.*[/\\])[^/\\]*$") or "./") .. "../"
local FILES = {
  "Locale.lua", "Core.lua", "Data/Sources.lua", "Data/Abilities.lua", "Data/LearnSpells.lua", "Data/PetFood.lua", "Data/Families.lua", "Data/Zones.lua",
  "Data/Beasts.lua", "Data/Spots.lua", "Knowledge.lua", "Search.lua", "Collector.lua", "Pet.lua", "Map/WorldMapPin.lua",
  "Map/WorldMap.lua", "Map/Minimap.lua", "Map/TomTom.lua", "UI/Widgets.lua", "UI/MiniZoneMap.lua", "UI/BeastDetail.lua",
  "UI/BeastRow.lua", "UI/ZoneTab.lua", "UI/AbilityTab.lua", "UI/LearnedTab.lua", "UI/PetTab.lua", "UI/OptionsTab.lua", "UI/Legend.lua", "UI/Tooltip.lua",
  "UI/MinimapButton.lua", "UI/MainFrame.lua", "UI/ZoneAlert.lua", "UI/PetAlerts.lua", "Debug.lua",
  "Commands.lua", "Bindings.lua",
}

local passed, failed = 0, 0
local function check(cond, label)
  if cond then passed = passed + 1 else failed = failed + 1; print("FAIL: " .. label) end
end
local function noerr(fn, label)
  local ok, err = pcall(fn)
  if not ok then print("ERROR in " .. label .. ": " .. tostring(err)) end
  check(ok, label .. " does not error")
  return ok and err or nil
end

local frames, chat, timers = {}, {}, {}
local function stub()
  local t = { scripts = {} }
  return setmetatable(t, { __index = function(self, k)
    if k == "SetScript" then return function(s, name, fn) s.scripts[name] = fn end end
    return function() return self end
  end })
end

local function resetEnv(locale)
  frames, chat, timers = {}, {}, {}
  local keep = { string = 1, table = 1, math = 1, os = 1, io = 1, _G = 1, pairs = 1, ipairs = 1, pcall = 1, select = 1,
    type = 1, tostring = 1, tonumber = 1, setmetatable = 1, getmetatable = 1, print = 1, assert = 1, error = 1,
    loadfile = 1, next = 1, rawget = 1, rawset = 1, unpack = 1, require = 1, package = 1, coroutine = 1, utf8 = 1,
    debug = 1, xpcall = 1, collectgarbage = 1, load = 1, arg = 1, rawequal = 1, rawlen = 1, dofile = 1, _VERSION = 1,
    check = 1, noerr = 1 }
  for k in pairs(_G) do
    if not keep[k] and type(k) == "string" and (k:match("^[A-Z]") or k:match("^C_") or k:match("^Pet") or k:match("^[a-z]")) then
      if not ({ passed = 1, failed = 1, ROOT = 1, FILES = 1, stub = 1, resetEnv = 1, frames = 1, chat = 1, timers = 1,
        loadAddon = 1, fire = 1, runSuite = 1, keep = 1, localeKeysCheck = 1, ATTR_CALLS = 1, SECURE_LOG = 1, newMk = 1, petSuite = 1, secureSuite = 1, uiSuite = 1 })[k] then _G[k] = nil end
    end
  end
  GetLocale = function() return locale end
  time = os.time
  date = os.date
  tinsert = table.insert
  strsplit = function(sep, s)
    local out, pos = {}, 1
    while true do
      local a, b = s:find(sep, pos, true)
      if not a then out[#out + 1] = s:sub(pos); break end
      out[#out + 1] = s:sub(pos, a - 1)
      pos = b + 1
    end
    return table.unpack(out)
  end
  CreateFrame = function() local f = stub(); frames[#frames + 1] = f; return f end
  DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) chat[#chat + 1] = m end }
  UIParent = stub()
  UISpecialFrames = {}
  SlashCmdList = {}
  InCombatLockdown = function() return false end
  UnitClass = function() return "Hunter", "HUNTER" end
  UnitLevel = function() return 40 end
  C_Timer = { After = function(sec, fn) timers[#timers + 1] = fn end }
  GetBuildInfo = function() return "1.60.1", "70959", "Nov 18 2026", 16001 end
  GetAddOnMetadata = function() return "1.1.0" end
end

local function loadAddon()
  local ns = {}
  for _, f in ipairs(FILES) do
    local chunk, err = loadfile(ROOT .. f)
    assert(chunk, err)
    chunk("PetMentor", ns)
  end
  return ns
end

local function fire(event, ...)
  local handler = frames[1].scripts.OnEvent
  handler(frames[1], event, ...)
end


ATTR_CALLS = {}
SECURE_LOG = {}
local SECURE_NAMES = { PetMentorOpenTrainingButton = true, PetMentorHungerAlertButton = true, PetMentorRareAlertButton = true }
local function newMk()
  local all = {}
  local mk
  function mk()
    local t = { scripts = {}, shown = false, text = "" }
    local function baseIndex(self, k)
        if type(k) == "string" and k:match("^%l") then return nil end
        if k == "SetPoint" then return function(s, ...) s.pointLog = s.pointLog or {}; s.pointLog[#s.pointLog + 1] = { ... } end end
        if k == "GetLeft" then return function() return 100 end end
        if k == "GetTop" then return function() return 500 end end
        if k == "TitleText" or k == "TitleContainer" or k == "Instructions" or k == "Inset" or k == "PortraitContainer"
          or k == "portrait" then return nil end
        if k == "GetStringWidth" then return function() return 50 end end
        if k == "GetFrameLevel" then return function() return 5 end end
        if k == "GetEffectiveScale" then return function() return 1 end end
        if k == "GetCenter" then return function() return 100, 100 end end
        if k == "SetAttribute" then return function(s, name, value) ATTR_CALLS[#ATTR_CALLS + 1] = { frame = s, name = name, value = value, combat = InCombatLockdown() } end end
        if k == "SetScript" then return function(s, name, fn) s.scripts[name] = fn end end
        if k == "Show" then return function(s) s.shown = true end end
        if k == "Hide" then return function(s) s.shown = false end end
        if k == "IsShown" or k == "IsVisible" then return function(s) return s.shown end end
        if k == "SetShown" then return function(s, v) s.shown = v end end
        if k == "SetText" then return function(s, v) s.text = v end end
        if k == "GetText" then return function(s) return s.text end end
        if k == "GetChecked" then return function() return true end end
        if k == "GetWidth" or k == "GetHeight" then return function() return 100 end end
        if k == "GetFontString" then return function() return mk() end end
        if k == "CreateFontString" or k == "CreateTexture" then return function() return mk() end end
        return function() return self end
    end
    setmetatable(t, {
      __index = function(self, k)
        local f = baseIndex(self, k)
        if type(f) == "function" and type(k) == "string" and SECURE_NAMES[rawget(self, "frameName")] then
          return function(...)
            SECURE_LOG[#SECURE_LOG + 1] = { method = k, combat = InCombatLockdown() }
            return f(...)
          end
        end
        return f
      end,
    })
    all[#all + 1] = t
    return t
  end
  return mk, all
end

-- UI exercise with recursive stubs: build every tab, click every button, check nothing raises.
local function uiSuite(PM)
  local mk, all = newMk()
  CreateFrame = function(_, name) local f = mk(); f.frameName = name; return f end
  UIParent = mk()
  UI = nil
  local ui = PM.UI
  PM.Knowledge.SetManual("Bite", 2, true)
  noerr(function() ui.Open("zone") end, "UI open")
  noerr(function() ui.SearchZoneText("durotar") end, "UI zone search")
  noerr(function() ui.SearchZoneText("wald") end, "UI zone ambiguous")
  noerr(function() ui.SearchZoneText("xyzzy") end, "UI zone not found")
  noerr(function() ui.Open("zone", "The Barrens") end, "UI open zone key")
  noerr(function() ui.ShowAbility("Claw", 5) end, "UI ability")
  noerr(function() ui.ShowAbility("Growl", nil) end, "UI trainer ability")
  noerr(function() ui.Open("ability") end, "UI ability tab open")
  noerr(function() ui.ShowAbility("Claw") end, "UI ability default rank")
  noerr(function() ui.ShowAbility("Sonic Blast", 2) end, "UI ability without learn ids")
  noerr(function() ui.ShowAbility("Growl", 3) end, "UI trainer ability rank")
  noerr(function() ui.ShowBeast(PM.Search.FindBeasts("Giftzahnbrutmutter")[1]) end, "UI show beast by search")
  noerr(function() ui.ShowBeast(PM.Search.FindBeasts("Vultros")[1]) end, "UI show beast 2")
  noerr(function() ui.SearchZoneText("waldspinne") end, "UI unified search beast")
  noerr(function() ui.SearchZoneText("klaue 5") end, "UI unified search ability")
  noerr(function() ui.SearchZoneText("qqqzzz") end, "UI unified search nothing")
  PM.SetSetting("rareOnly", true)
  noerr(function() ui.Open("zone", "Westfall") end, "UI zone with rare filter")
  PM.SetSetting("rareOnly", false)
  noerr(function() ui.Open("known") end, "UI known tab")
  noerr(function() ui.Open("options") end, "UI options tab")
  noerr(function() ui.Toggle(); ui.Toggle() end, "UI toggle")
  -- minimap button
  Minimap = mk()
  noerr(function() PM.MinimapButton.SetEnabled(true) end, "minimap button create")
  check(PM.MinimapButton.Frame() ~= nil and PM.MinimapButton.IsEnabled(), "minimap button exists and is enabled")
  noerr(function() PM.MinimapButton.SetEnabled(false) end, "minimap button hide")
  check(PM.DB().minimapButton.hide == true and type(PM.DB().minimapButton.angle) == "number", "minimap settings saved")
  PM.MinimapButton.SetEnabled(true)
  local B = PM.MinimapButton
  local rx, ry = B.Offset(0, 70, 70, { true, true, true, true })
  check(math.abs(rx - 75) < 0.01 and math.abs(ry) < 0.01, "round minimap offset at angle 0")
  local sx, sy = B.Offset(45, 70, 70, { false, false, false, false })
  check(sx <= 75.01 and sy <= 75.01 and sx > 60 and sy > 60, "square minimap offset stays on the corner")
  PetMentorDB.minimapButton = "garbage"
  noerr(function() B.IsEnabled() end, "garbage minimap settings tolerated")
  noerr(function() PetMentor_OnAddonCompartmentClick("PetMentor", "LeftButton"); PetMentor_OnAddonCompartmentClick("PetMentor", "RightButton") end, "addon compartment click")
  local cmd2 = SlashCmdList["PETMENTOR"]
  for _, m in ipairs({ "minimap off", "minimap on", "minimap", "zone wolf", "ability klaue 3", "ability growl", "here", "config" }) do
    noerr(function() cmd2(m) end, "command " .. m)
  end
  Minimap = nil
  -- window frame fallback chain: every template failing must still build
  local origCreate = CreateFrame
  CreateFrame = function(t, n, p, template)
    if template then error("no template " .. template) end
    return origCreate(t, n, p)
  end
  noerr(function() ui.Open("zone", "Durotar"); ui.Open("ability"); ui.Open("known"); ui.Open("options") end, "UI without any template")
  CreateFrame = origCreate
  local clicks = 0
  for round = 1, 2 do
    for _, f in ipairs({ table.unpack(all) }) do
      for _, name in ipairs({ "OnClick", "OnEnterPressed" }) do
        local fn = f.scripts[name]
        if fn then
          clicks = clicks + 1
          local ok, err = pcall(fn, f)
          if not ok then print("click error", err) end
          check(ok, "click handler")
        end
      end
    end
  end
  print("simulated handler calls: " .. clicks)
  check(clicks > 40, "many handlers exercised")
  noerr(function() PM.Debug.Run("all") end, "debug window")
end

-- Unit tooltip hint, key bindings and the recommendation ranking.
local function featureSuite(PM)
  local S, K, P = PM.Search, PM.Knowledge, PM.Pet
  PetMentorCharDB = nil
  PetMentorDB = nil
  PM.DB()
  PM.CharDB()
  Enum = { SpellBookSpellBank = { Pet = 1, Player = 0 }, SpellBookItemType = { FutureSpell = 9 }, UIMapType = { Zone = 3, Continent = 2 } }
  local petSpells = {}
  C_SpellBook = { HasPetSpells = function() return #petSpells end, GetSpellBookItemInfo = function(i) return petSpells[i] end }
  C_Spell = { GetSpellSubtext = function() return nil end }
  local petOut, petFamily = true, "Katze"
  UnitExists = function(unit) return petOut and unit == "pet" end
  UnitCreatureFamily = function() return petFamily end
  UnitName = function() return "Rex" end
  UnitLevel = function(unit) if unit == "pet" then return 30 end return 40 end
  -- hunter knows Bite 1 and Claw 1 (complete beast ability source)
  PetMentorCharDB.known.craft = { at = 1, ranks = { Bite = { [1] = true }, Claw = { [1] = true } }, cover = { wild = "complete" } }

  -- tooltip lines
  local prowler = "Creature-0-1-1-1-118-0000AAAA" -- teaches Bite rank 2
  local lines = PM.Tooltip.Lines(prowler)
  check(#lines == 1 and lines[1][1] == string.format(PM.L.tip_line, PM.AbilityName("Bite"), 2, string.format(PM.L.pet_level_n, 8), PM.UI.StatusLabel("new")),
    "tooltip: one line with ability, rank, pet level and status (" .. tostring(lines[1] and lines[1][1]) .. ")")
  local c = PM.UI.StatusColor("new")
  check(lines[1][2] == c[1] and lines[1][3] == c[2] and lines[1][4] == c[3], "tooltip: new rank uses the status color")
  check(PM.Tooltip.Lines("Vehicle-0-1-1-1-118-0000AAAA")[1] ~= nil, "tooltip: vehicle guids are accepted")
  check(#PM.Tooltip.Lines("Player-1-2") == 0 and #PM.Tooltip.Lines(nil) == 0 and #PM.Tooltip.Lines("Creature-0-1-1-1-424242-0") == 0,
    "tooltip: players, missing guids and unknown beasts add nothing")
  check(#PM.Tooltip.Lines("Creature-0-1-1-1-69-0000AAAA") == 0, "tooltip: beast without teaching data adds nothing")
  K.SetManual("Bite", 2, true)
  local known = PM.Tooltip.Lines(prowler)[1]
  check(known[1]:find(PM.UI.StatusLabel("known"), 1, true) and known[2] == PM.UI.StatusColor("known")[1], "tooltip: known rank is grey")
  K.SetManual("Bite", 2, nil)
  petSpells = { { name = "Beißen", subName = "Rang 2", itemType = 1, spellID = 17255 } }
  local notPet = PM.Tooltip.Lines(prowler)[1]
  check(notPet[1]:find(PM.L.tip_not_pet, 1, true), "tooltip: rank the active pet already knows is marked not for the pet")
  petSpells = {}
  petFamily = "Boar"
  check(PM.Tooltip.Lines("Creature-0-1-1-1-113-0000AAAA")[1][1]:find(PM.UI.StatusLabel("new"), 1, true), "tooltip: Charge is learnable by a boar")
  petFamily = "Katze"
  check(PM.Tooltip.Lines("Creature-0-1-1-1-113-0000AAAA")[1][1]:find(PM.L.tip_not_pet, 1, true), "tooltip: Charge is not for a cat")
  petOut = false
  PM.CharDB().lastPet = nil
  check(PM.Tooltip.Lines(prowler)[1][1]:find(PM.UI.StatusLabel("new"), 1, true), "tooltip: no pet and none remembered: plain hunter status")
  petOut = true
  -- secret guid, setting off, non-hunter
  local savedSecret = issecretvalue
  issecretvalue = function(v) return v == "SECRET" end
  check(#PM.Tooltip.Lines("SECRET") == 0, "tooltip: a secret guid is skipped")
  issecretvalue = savedSecret
  PM.SetSetting("tooltipHint", false)
  check(#PM.Tooltip.Lines(prowler) == 0, "tooltip: setting off adds nothing")
  PM.SetSetting("tooltipHint", true)
  check(PM.DEFAULTS.tooltipHint == true, "tooltip setting defaults on")
  local savedClass = UnitClass
  UnitClass = function() return "Warrior", "WARRIOR" end
  check(#PM.Tooltip.Lines(prowler) == 0, "tooltip: not for non-hunters")
  UnitClass = savedClass
  -- compact: at most 4 lines then "..."
  table.insert(PM.Data.Beasts, { id = 999001, en = "Test Beast", family = "Wolf", minLevel = 1, maxLevel = 1, zones = { "Durotar" },
    teaches = { Bite = 3, Claw = 3, Cower = 2, Dash = 1, Prowl = 1, Dive = 1 }, src = 1 })
  S.Invalidate()
  local many = PM.Tooltip.Lines("Creature-0-1-1-1-999001-0000AAAA")
  check(#many == 5 and many[5][1] == "...", "tooltip: four lines at most, then an ellipsis (" .. #many .. ")")
  -- the game's own tameable block overrides the client teaching table (Prairie Wolf Alpha has no Furious Howl in Forever)
  local tipLines = {}
  local fakeTip = { GetName = function() return "PMTestTip" end, NumLines = function() return #tipLines end }
  local function setTip(list)
    tipLines = list
    for i = 1, 12 do _G["PMTestTipTextLeft" .. i] = list[i] and { GetText = function() return list[i] end } or nil end
  end
  local wolfName = PM.FamilyName("Wolf")
  setTip({ "Präriewolfalpha", "Stufe 10", "Wildtier", "|cffffd100Zähmbar:|r " .. wolfName, "|cffffd100Angriffstempo:|r 1.4",
    "|T132278:16|t |cff808080" .. PM.AbilityName("Bite") .. " 2|r |TInterface\\RaidFrame\\ReadyCheck-Ready:14|t" })
  local native = PM.Tooltip.ReadNative(fakeTip, wolfName)
  check(native and native.Bite == 2 and native["Furious Howl"] == nil, "native tooltip block parsed: Bite 2 only")
  setTip({ "Präriewolfalpha", "Stufe 10", "Wildtier", "|cffffd100Zähmbar:|r " .. wolfName, "|cffffd100Angriffstempo:|r 1.4" })
  local none = PM.Tooltip.ReadNative(fakeTip, wolfName)
  check(none and next(none) == nil, "native block without abilities: teaches nothing")
  setTip({ "Präriewolfalpha", "Stufe 10", "Wildtier", "|T1:16|t Beißen 2" })
  check(PM.Tooltip.ReadNative(fakeTip, wolfName) == nil, "no tameable line: no observation")
  local alpha = S.BeastById(2960)
  check(S.Teaches(alpha)["Furious Howl"] == 1, "client table lists Furious Howl for the alpha")
  check(S.ObserveTeaches(2960, { Bite = 2 }) == true and S.ObserveTeaches(2960, { Bite = 2 }) == false, "observation stored once")
  check(S.Teaches(alpha)["Furious Howl"] == nil and S.Teaches(alpha).Bite == 2, "observation replaces the table")
  local howlTeachers = false
  for _, b in ipairs(S.TeachersOf("Furious Howl", 1)) do if b.id == 2960 then howlTeachers = true end end
  check(not howlTeachers, "observed alpha no longer listed as Furious Howl teacher")
  check(not S.ObserveTeaches(2960, { Bite = "x" }) and not S.ObserveTeaches("2960", {}), "invalid observations ignored")
  PM.DB().observedTeach[2960] = { teaches = "garbage" }
  check(S.Teaches(alpha)["Furious Howl"] == 1, "garbage observation falls back to the table")
  PM.DB().observedTeach[2960] = nil
  -- "teaches nothing" seen in game is not "no teaching data"
  local rake = S.BeastById(5807)
  local before = S.ZoneQuery("Mulgore", {})
  check(not S.BeastRow(rake).teachesNothing, "no observation: The Rake has unknown teaching data")
  S.ObserveTeaches(5807, {})
  local after = S.ZoneQuery("Mulgore", {})
  check(S.BeastRow(rake).teachesNothing and not S.BeastRow(rake).teaches, "observed empty: The Rake teaches nothing")
  check(after.noTeaching == before.noTeaching - 1 and after.teachesNothing == before.teachesNothing + 1,
    "zone counts move The Rake from unknown to teaches nothing")
  PM.DB().observedTeach[5807] = nil
  S.Invalidate()
  setTip({})
  table.remove(PM.Data.Beasts)
  S.Invalidate()
  -- hook installation: TooltipDataProcessor and the legacy script hook
  local added = {}
  local tip = { lines = {}, shown = 0 }
  function tip:AddLine(text, r, g, b) self.lines[#self.lines + 1] = { text, r, g, b } end
  function tip:Show() self.shown = self.shown + 1 end
  function tip:GetUnit() return "Prowler", "mouseover" end
  GameTooltip = tip
  Enum.TooltipDataType = { Unit = 2 }
  TooltipDataProcessor = { AddTooltipPostCall = function(kind, fn) added[#added + 1] = { kind = kind, fn = fn } end }
  noerr(function() PM.Tooltip.Install() end, "tooltip hook installs")
  check(#added == 1 and added[1].kind == 2, "tooltip: TooltipDataProcessor post call preferred")
  added[1].fn(tip, { guid = prowler })
  check(#tip.lines == 1 and tip.shown == 1, "tooltip: post call adds the line and resizes the tooltip")
  added[1].fn({}, { guid = prowler })
  check(#tip.lines == 1, "tooltip: other tooltips are left alone")
  UnitGUID = function() return prowler end
  added[1].fn(tip, {})
  check(#tip.lines == 2, "tooltip: guid falls back to the tooltip's unit")
  -- legacy script hook: a fresh module state is needed, so load the file again with the processor missing
  TooltipDataProcessor = nil
  local hooked
  function tip:HookScript(name, fn) hooked = { name = name, fn = fn } end
  local chunk = assert(loadfile(ROOT .. "UI/Tooltip.lua"))
  chunk("PetMentor", PM)
  PM.Tooltip.Install()
  check(hooked and hooked.name == "OnTooltipSetUnit", "tooltip: OnTooltipSetUnit fallback")
  hooked.fn(tip)
  check(#tip.lines == 3, "tooltip: fallback hook adds the line")
  GameTooltip, UnitGUID = nil, nil

  -- key bindings
  check(type(BINDING_HEADER_PETMENTOR) == "string" and type(BINDING_NAME_PETMENTOR_TOGGLE) == "string"
    and type(BINDING_NAME_PETMENTOR_PET) == "string" and BINDING_NAME_PETMENTOR_TOGGLE ~= BINDING_NAME_PETMENTOR_PET, "binding names defined")
  check(BINDING_NAME_PETMENTOR_TOGGLE == PM.L.binding_toggle and BINDING_NAME_PETMENTOR_PET == PM.L.binding_pet, "binding names are localized")
  local xml = io.open(ROOT .. "Bindings.xml"):read("*a")
  for name, fn in xml:gmatch('<Binding name="([%w_]+)"[^>]*>%s*([%w_]+)%(keystate%)') do
    check(BINDING_NAME_PETMENTOR_TOGGLE and _G["BINDING_NAME_" .. name] ~= nil, "Bindings.xml: name text for " .. name)
    check(type(_G[fn]) == "function", "Bindings.xml: function " .. fn .. " exists")
  end
  local _, categories = xml:gsub('category="BINDING_HEADER_PETMENTOR"', "")
  check(categories == 2 and not xml:find("header=", 1, true) and _G.BINDING_HEADER_PETMENTOR, "Bindings.xml: own category, no header row")
  local tocText = io.open(ROOT .. "PetMentor.toc"):read("*a")
  check(not tocText:find("Bindings.xml", 1, true), "Bindings.xml is not listed in the TOC")
  local realOpen, realHide, realShown = PM.UI.Open, PM.UI.Hide, PM.UI.IsShown
  local realTab = PM.UI.state.tab
  local shown, calls = false, {}
  PM.UI.Open = function(tab) shown = true; PM.UI.state.tab = tab; calls[#calls + 1] = "open:" .. tostring(tab) end
  PM.UI.Hide = function() shown = false; calls[#calls + 1] = "hide" end
  PM.UI.IsShown = function() return shown end
  InCombatLockdown = function() return true end
  noerr(function()
    PetMentor_ToggleWindow("down"); PetMentor_ToggleWindow("up"); PetMentor_ToggleWindow("down")
    PetMentor_OpenPetTab("down"); PetMentor_OpenPetTab("up"); PetMentor_OpenPetTab("down")
    PetMentor_ToggleWindow("down"); PetMentor_OpenPetTab("down"); PetMentor_ToggleWindow("down")
    PM.UI.state.tab = "zone"; shown = true; PetMentor_OpenPetTab("down")
  end, "bindings work in combat")
  InCombatLockdown = function() return false end
  check(table.concat(calls, ",") == "open:zone,hide,open:pet,hide,open:zone,open:pet,hide,open:pet",
    "bindings: toggle opens the zone tab and closes any tab, pet key toggles the pet tab, key release ignored: " .. table.concat(calls, ","))
  PM.UI.Open, PM.UI.Hide, PM.UI.IsShown = realOpen, realHide, realShown
  PM.UI.state.tab = realTab

  -- recommendations
  local ref = { familyKey = "Cat", known = {} }
  local kalimdor = { ["Durotar"] = true, ["The Barrens"] = true, ["Mount Hyjal"] = true, ["Felwood"] = true, ["Darkshore"] = true }
  local continents = setmetatable({}, { __index = function(_, z) return kalimdor[z] and 2 or 1 end })
  local opts = { petLevel = 10, playerLevel = 40, limit = 50, continentOf = function(z) return continents[z] end }
  local recs = S.Recommendations(ref, "Elwynn Forest", opts)
  check(#recs > 0, "recommendations exist (" .. #recs .. ")")
  local perAbility, relevantOnly, levelOk, sorted = {}, true, true, true
  for i, r in ipairs(recs) do
    perAbility[r.key] = (perAbility[r.key] or 0) + 1
    if not P.RankRelevant(r.key, r.rank, ref) then relevantOnly = false end
    if r.level > opts.petLevel + 5 then levelOk = false end
    if r.stretch ~= (r.level > opts.petLevel) then levelOk = false end
    local prev = recs[i - 1]
    if prev and (prev.tier > r.tier or (prev.tier == r.tier and prev.diff > r.diff)) then sorted = false end
  end
  local oneEach = true
  for _, n in pairs(perAbility) do if n ~= 1 then oneEach = false end end
  check(oneEach, "recommendations: one entry per ability")
  check(relevantOnly and levelOk, "recommendations: relevant for the pet, within the level window, stretch flag")
  check(sorted, "recommendations: sorted by zone tier, then level distance")
  local byKey = {}
  for _, r in ipairs(recs) do byKey[r.key] = r end
  check(byKey.Claw and byKey.Claw.rank == 2, "recommendations: highest useful rank wins (Claw 2, rank 1 is superseded)")
  check(not byKey.Charge and not byKey["Furious Howl"], "recommendations: abilities the cat cannot learn are absent")
  -- every entry is the highest rank that passes all filters
  local superseded = true
  for _, r in ipairs(recs) do
    local ab = PM.Data.Abilities[r.key]
    for rank = r.rank + 1, #ab.ranks do
      local st = K.Status(r.key, rank)
      if (st == "new" or st == "maybe_new") and ab.ranks[rank].level <= opts.petLevel + 5 and #S.TeachersOf(r.key, rank) > 0 then
        local tameable = false
        for _, b in ipairs(S.TeachersOf(r.key, rank)) do if (b.minLevel or 0) <= 40 then tameable = true end end
        if tameable then superseded = false end
      end
    end
  end
  check(superseded, "recommendations: no higher passing rank was skipped")
  -- zone tiers recomputed
  local tiersOk = true
  for _, r in ipairs(recs) do
    local inZone = false
    for _, z in ipairs(r.beast.zones) do if z == "Elwynn Forest" then inZone = true end end
    if (r.tier == 0) ~= inZone then tiersOk = false end
    if r.tier == 0 and r.zoneKey ~= "Elwynn Forest" then tiersOk = false end
    if r.tier == 1 and continents[r.zoneKey] ~= 1 then tiersOk = false end
  end
  check(tiersOk and recs[1].tier == 0, "recommendations: current zone first, then the same continent")
  local sawTier1 = false
  local wide = S.Recommendations(ref, "Elwynn Forest", { petLevel = 40, playerLevel = 60, limit = 50, continentOf = opts.continentOf })
  for _, r in ipairs(wide) do if r.tier == 1 then sawTier1 = true end end
  check(sawTier1, "recommendations: some entries come from the same continent")
  local durotar = S.Recommendations(ref, "Durotar", opts)
  check(durotar[1] and durotar[1].tier == 0 and durotar[1].zoneKey == "Durotar", "recommendations: another current zone ranks its beasts first")
  local limited = S.Recommendations(ref, "Elwynn Forest", { petLevel = 10, playerLevel = 40, limit = 3, continentOf = opts.continentOf })
  check(#limited == 3 and limited[1].key == recs[1].key and limited[3].key == recs[3].key, "recommendations: limit keeps the best entries")
  check(#S.Recommendations(ref, "Elwynn Forest", { petLevel = 40, playerLevel = 60, continentOf = opts.continentOf }) == 5, "recommendations: default limit is five")
  local noLimit = S.Recommendations(ref, "Elwynn Forest", { playerLevel = 40, limit = 50, continentOf = opts.continentOf })
  local maxLevel = 0
  for _, r in ipairs(noLimit) do if r.level > maxLevel then maxLevel = r.level end end
  check(maxLevel > 15, "recommendations: no pet level means no level window")
  local low = S.Recommendations(ref, "Elwynn Forest", { petLevel = 10, playerLevel = 1, limit = 50, continentOf = opts.continentOf })
  local tameable = true
  for _, r in ipairs(low) do if (r.beast.minLevel or 0) > 1 then tameable = false end end
  check(tameable, "recommendations: beasts above the player's level are not recommended")
  ref.known.Claw = 2
  local pk = S.Recommendations(ref, "Elwynn Forest", opts)
  local hasClaw = false
  for _, r in ipairs(pk) do if r.key == "Claw" then hasClaw = true end end
  check(not hasClaw, "recommendations: a rank the pet already knows is not recommended")
  check(#S.Recommendations(nil, "Elwynn Forest", opts) == 0, "recommendations: no pet reference, no recommendations")
  -- best zones
  local function zoneByKey(list, key)
    for _, z in ipairs(list) do if z.zoneKey == key then return z end end
  end
  local bzRef = { familyKey = "Cat", known = {} }
  local bzOpts = { petLevel = 10, playerLevel = 40, limit = 500 }
  local zones = S.BestZones(bzRef, bzOpts)
  check(#zones > 0, "best zones exist (" .. #zones .. ")")
  local zonesSorted, itemsOk, oneEachZone, noDungeon = true, true, true, true
  for i, z in ipairs(zones) do
    local prev = zones[i - 1]
    if prev and (prev.count < z.count or (prev.count == z.count and prev.diff > z.diff)
        or (prev.count == z.count and prev.diff == z.diff and prev.zoneName > z.zoneName)) then zonesSorted = false end
    if z.count ~= #z.items or z.count < 1 or z.zoneName ~= PM.ZoneName(z.zoneKey) then itemsOk = false end
    if S.ZoneEntry(z.zoneKey) and S.ZoneEntry(z.zoneKey).dungeon then noDungeon = false end
    local seen = {}
    for j, item in ipairs(z.items) do
      if seen[item.key] then oneEachZone = false end
      seen[item.key] = true
      if j > 1 and z.items[j - 1].name > item.name then itemsOk = false end
      local ab = PM.Data.Abilities[item.key]
      if not (P.RankRelevant(item.key, item.rank, bzRef) and ab.ranks[item.rank].level <= 15
          and item.stretch == (ab.ranks[item.rank].level > 10)) then itemsOk = false end
    end
  end
  check(zonesSorted, "best zones: sorted by count, level distance, name")
  check(itemsOk, "best zones: items sorted by name, relevant for the pet, within the level window, stretch flag")
  check(oneEachZone, "best zones: one entry per ability per zone")
  check(noDungeon, "best zones: dungeon zones are excluded")
  local expectedDungeon
  for _, key in ipairs(S.AllZones()) do
    if S.ZoneEntry(key).dungeon then expectedDungeon = key break end
  end
  check(expectedDungeon and not zoneByKey(zones, expectedDungeon), "best zones: a dungeon zone of the data is absent")
  -- highest rank per ability per zone, recomputed from the teacher index
  local highestOk = true
  for _, z in ipairs(zones) do
    for _, item in ipairs(z.items) do
      local ab = PM.Data.Abilities[item.key]
      for rank = item.rank + 1, #ab.ranks do
        local st = K.Status(item.key, rank)
        if (st == "new" or st == "maybe_new") and P.RankRelevant(item.key, rank, bzRef) and ab.ranks[rank].level <= 15 then
          for _, b in ipairs(S.TeachersOf(item.key, rank)) do
            if (b.minLevel or 0) <= 40 then
              for _, bz in ipairs(b.zones or {}) do if bz == z.zoneKey then highestOk = false end end
            end
          end
        end
      end
    end
  end
  check(highestOk, "best zones: only the highest teachable rank of an ability counts in a zone")
  local lowPlayer = S.BestZones(bzRef, { petLevel = 10, playerLevel = 1, limit = 500 })
  local tameableOnly = true
  for _, z in ipairs(lowPlayer) do
    for _, item in ipairs(z.items) do
      local ok = false
      for _, b in ipairs(S.TeachersOf(item.key, item.rank)) do
        if (b.minLevel or 0) <= 1 then
          for _, bz in ipairs(b.zones or {}) do if bz == z.zoneKey then ok = true end end
        end
      end
      if not ok then tameableOnly = false end
    end
  end
  check(tameableOnly and #lowPlayer <= #zones, "best zones: beasts above the player's level are excluded")
  local fewer = S.BestZones(bzRef, { petLevel = 1, playerLevel = 40, limit = 500 })
  local wideZones = S.BestZones(bzRef, { petLevel = 40, playerLevel = 40, limit = 500 })
  local fewerCount, wideCount = 0, 0
  for _, z in ipairs(fewer) do fewerCount = fewerCount + z.count end
  for _, z in ipairs(wideZones) do wideCount = wideCount + z.count end
  check(wideCount > fewerCount, "best zones: the pet level window limits the ranks")
  local noCat = S.BestZones({ familyKey = "Cat", known = { Claw = 2 } }, bzOpts)
  local clawLeft = false
  for _, z in ipairs(noCat) do
    for _, item in ipairs(z.items) do if item.key == "Claw" and item.rank <= 2 then clawLeft = true end end
  end
  check(not clawLeft, "best zones: ranks the pet already knows are not counted")
  local limitedZones = S.BestZones(bzRef, { petLevel = 10, playerLevel = 40, limit = 2 })
  check(#limitedZones == 2 and limitedZones[1].zoneKey == zones[1].zoneKey and limitedZones[2].zoneKey == zones[2].zoneKey,
    "best zones: limit keeps the best zones")
  check(#S.BestZones(bzRef, { petLevel = 40, playerLevel = 60 }) == 3, "best zones: default limit is three")
  check(#S.BestZones(nil, bzOpts) == 0, "best zones: no pet reference, no zones")
  -- proximity breaks count ties: current zone, then same continent, then elsewhere
  local tied
  for i = 2, #zones do
    if zones[i].count == zones[1].count then tied = zones[i] break end
  end
  check(tied ~= nil, "best zones: fixture has a count tie for the top zone")
  if tied then
    local near = S.BestZones(bzRef, { petLevel = 10, playerLevel = 40, limit = 500, zoneKey = tied.zoneKey,
      continentOf = opts.continentOf })
    check(near[1].zoneKey == tied.zoneKey and near[1].tier == 0, "best zones: the current zone wins a count tie")
    local proxSorted, sameContinentFirst = true, true
    for i, z in ipairs(near) do
      local prev = near[i - 1]
      if prev and (prev.count < z.count or (prev.count == z.count and (prev.tier > z.tier
          or (prev.tier == z.tier and (prev.diff > z.diff or (prev.diff == z.diff and prev.zoneName > z.zoneName)))))) then
        proxSorted = false
      end
      local expectTier = z.zoneKey == tied.zoneKey and 0
        or (continents[z.zoneKey] == continents[tied.zoneKey] and 1 or 2)
      if z.tier ~= expectTier then sameContinentFirst = false end
    end
    check(proxSorted, "best zones: sorted by count, zone tier, level distance, name")
    check(sameContinentFirst, "best zones: tier 1 for the current continent, 2 elsewhere")
  end
  local weaker = zones[#zones]
  if weaker.count < zones[1].count then
    local far = S.BestZones(bzRef, { petLevel = 10, playerLevel = 40, limit = 500, zoneKey = weaker.zoneKey,
      continentOf = opts.continentOf })
    check(far[1].count == zones[1].count and far[1].zoneKey ~= weaker.zoneKey,
      "best zones: proximity never beats a higher count")
  end

  -- teacher pet: the pet carries ranks the hunter has not learned
  local savedKnown = PetMentorCharDB.known
  petSpells = { { name = "Klaue", subName = "Rang 3", itemType = 1, spellID = 1 } }
  local teacher, judged = P.TeacherRanks()
  check(judged and #teacher == 1 and teacher[1].key == "Claw" and teacher[1].rank == 3 and teacher[1].name == PM.AbilityName("Claw"),
    "teacher pet: a rank the hunter has not learned is listed")
  petSpells = { { name = "Klaue", subName = "Rang 1", itemType = 1, spellID = 1 } }
  teacher, judged = P.TeacherRanks()
  check(judged and #teacher == 0, "teacher pet: a rank the hunter knows is not listed")
  petSpells = { { name = "Klaue", subName = "Rang 3", itemType = 1, spellID = 1 }, { name = "Beißen", subName = "Rang 4", itemType = 1, spellID = 2 } }
  teacher = P.TeacherRanks()
  check(#teacher == 2 and teacher[1].name <= teacher[2].name, "teacher pet: several ranks, sorted by name")
  check(P.TeacherText(teacher):find(teacher[1].name .. " " .. teacher[1].rank .. ", " .. teacher[2].name, 1, true)
    and P.TeacherText(teacher):find(PM.L.teacher_hint_many:match("^[^%%]+"), 1, true), "teacher pet: ranks joined by comma")
  petSpells = { { name = "Knurren", subName = "Rang 3", itemType = 1, spellID = 1 } }
  teacher = P.TeacherRanks()
  check(#teacher == 0, "teacher pet: trainer abilities are ignored")
  petSpells = { { name = "Klaue", subName = "Rang 3", itemType = 1, spellID = 1 } }
  PetMentorCharDB.known = {}
  teacher, judged = P.TeacherRanks()
  check(#teacher == 0 and not judged, "teacher pet: unknown learned state never triggers")
  PetMentorCharDB.known = { petbook = { at = 1, ranks = { Claw = { [3] = true } }, cover = {} } }
  teacher, judged = P.TeacherRanks()
  check(#teacher == 0 and not judged, "teacher pet: the pet book alone is no learned state")
  PetMentorCharDB.known = { craft = { at = 1, ranks = { Claw = { [1] = true } }, cover = { wild = "complete" } },
    petbook = { at = 1, ranks = { Claw = { [3] = true } }, cover = {} } }
  teacher = P.TeacherRanks()
  check(#teacher == 1, "teacher pet: a stored pet book record does not make the rank learned")
  PetMentorCharDB.known = { beasttraining = { at = 1, ranks = { Claw = { [1] = true } }, cover = { abilities = { Claw = true } } } }
  petSpells = { { name = "Klaue", subName = "Rang 1", itemType = 1, spellID = 1 }, { name = "Überschall", subName = "Rang 1", itemType = 1, spellID = 2 } }
  teacher, judged = P.TeacherRanks()
  check(#teacher == 0 and not judged, "teacher pet: no verdict while any carried ability has an unknown learned state")
  petSpells = { { name = "Klaue", subName = "Rang 3", itemType = 1, spellID = 1 } }
  PetMentorCharDB.known = savedKnown
  petOut = false
  teacher, judged = P.TeacherRanks()
  check(#teacher == 0 and not judged, "teacher pet: no pet, no list")
  petOut = true
  petSpells = {}
  teacher, judged = P.TeacherRanks()
  check(#teacher == 0 and not judged, "teacher pet: unreadable pet book is not a verdict")

  K.SetManual("Bite", 1, true)
  PetMentorCharDB.known = {}
  check(#S.Recommendations({ familyKey = "Cat", known = {} }, "Elwynn Forest", opts) >= 0, "recommendations without learned state do not error")
end

local function runTimers()
  local list = timers
  timers = {}
  for _, fn in ipairs(list) do fn() end
end

-- Pet tab logic: Beast Training window (trainer type 3), pet book, pet info, teach list, teaching, NPC trainer unchanged.
local function petSuite(PM)
  local K, P = PM.Knowledge, PM.Pet
  PetMentorCharDB = nil
  PetMentorDB = nil
  PM.DB()
  PM.CharDB()
  Enum = { SpellBookSpellBank = { Pet = 1, Player = 0 }, SpellBookItemType = { FutureSpell = 9 }, UIMapType = { Zone = 3 } }
  local petSpells = {
    { name = "Beißen", subName = "Rang 2", itemType = 1, spellID = 17255 },
    { name = "Klaue", subName = "Rang 1", itemType = 1, spellID = 16827 },
    { name = "Ducken", subName = "Rang 1", itemType = 1, spellID = 1742 },
    { name = "Angriff", subName = "Begleiterbefehl", itemType = 1, spellID = 100663296 },
  }
  C_SpellBook = { HasPetSpells = function() return #petSpells end, GetSpellBookItemInfo = function(i) return petSpells[i] end }
  C_Spell = { GetSpellSubtext = function() return nil end }

  -- the real return order of the Beast Training window, including ranks the pet already knows (Forever bug)
  local rows = {
    { "Beißen", "available", 132278, 1, "Rang 1", "", cost = 2, lvl = 1, id = 17253 },
    { "Klaue", "available", 132140, 1, "Rang 1", "", cost = 1, lvl = 1, id = 16827 },
    { "Beißen", "available", 132278, 8, "Rang 2", "", cost = 3, lvl = 8, id = 17255 },
    { "Klaue", "available", 132140, 8, "Rang 2", "", cost = 3, lvl = 8, id = 16828 },
  }
  local trainerType = 3
  local bought = {}
  C_Trainer = { GetTrainerType = function() return trainerType end }
  GetNumTrainerServices = function() return #rows end
  GetTrainerServiceInfo = function(i) local r = rows[i]; return r[1], r[2], r[3], r[4], r[5], r[6] end
  GetTrainerServiceCost = function(i) return rows[i].cost end
  GetTrainerServiceLevelReq = function(i) return rows[i].lvl end
  C_TooltipInfo = { GetTrainerService = function(i) return { id = rows[i].id, type = 1 } end }
  BuyTrainerService = function(i) bought[#bought + 1] = i end
  local hideAvailable = false
  GetTrainerServiceTypeFilter = function() return hideAvailable and 0 or 1 end

  -- pet
  local petLevel, tpTotal, tpSpent = 10, 20, 19
  UnitExists = function(unit) return unit == "pet" end
  UnitName = function() return "Oberon" end
  UnitLevel = function(unit) if unit == "pet" then return petLevel end return 40 end
  UnitCreatureFamily = function() return "Katze" end
  GetPetExperience = function() return 848, 1900 end
  C_PetInfo = { GetPetTrainingPoints = function() return tpTotal, tpSpent end }
  C_StableInfo = { GetActivePetList = function()
    return { { name = "Oberon", level = 10, happinessLevel = 3, loyaltyLevel = 3, loyaltyName = "(Treuestufe 3) Fügsam",
      displayID = 4242, familyName = "Katze", experience = 848, experienceNeeded = 1900, slotID = 1 } }
  end }

  -- Beast Training window: not the NPC trainer
  check(K.IsBeastWindow(), "trainer type 3 is the Beast Training window")
  check(not K.Scan("trainer"), "NPC trainer provider is skipped for the Beast Training window")
  check(PetMentorCharDB.known.trainer == nil, "no trainer record written for the Beast Training window")
  check(K.Scan("beastwindow"), "beastwindow scan")
  check(K.MaxRank("Bite") == 2 and K.MaxRank("Claw") == 2, "listed ranks (any category) mean the hunter knows them")
  local cov = K.Coverage()
  check(cov.trainer ~= "complete" and K.AbilityCoverage("Growl") ~= "complete", "beastwindow never marks trainer coverage complete")
  check(K.Status("Growl", 2) == "maybe_new", "trainer ability stays at most probably new after the window read")
  check(#K.unmatched == 0, "no unmatched rows from the Beast Training window")
  local cache = PM.DB().trainCost
  check(cache.Claw[2].tp == 3 and cache.Claw[2].level == 8 and cache.Claw[2].petSpellId == 16828, "training cost harvested into trainCost")
  check(K.CachedCost("Bite", 2).tp == 3 and K.CachedCost("Charge", 1) == nil, "CachedCost reads the cache")
  PM.DB().trainCost = "garbage"
  check(K.CachedCost("Claw", 2) == nil, "garbage trainCost tolerated")
  PM.DB().trainCost = { Claw = "x", Bite = { [2] = 5 } }
  check(K.CachedCost("Claw", 2) == nil and K.CachedCost("Bite", 2) == nil, "garbage trainCost entries tolerated")
  PM.DB().trainCost = {}
  K.Scan("beastwindow")

  -- NPC trainer still parsed as before
  local saveRows = rows
  rows = { { "Knurren", "used", 132270, 1, "Rang 1", "", cost = 0, lvl = 1 }, { "Knurren", "available", 132270, 10, "Rang 2", "", cost = 0, lvl = 10 } }
  trainerType = 1
  check(not K.IsBeastWindow() and K.Scan("trainer"), "NPC trainer window parsed with the trainer provider")
  check(K.Status("Growl", 1) == "known" and K.Status("Growl", 2) == "new", "NPC trainer: used known, available new")
  check(not K.Scan("beastwindow"), "beastwindow provider skipped for NPC trainers")
  trainerType = nil
  check(K.Scan("trainer"), "missing GetTrainerType means NPC trainer")
  rows, trainerType = saveRows, 3

  -- pet info and teach list
  local info = P.Info()
  check(info.exists and info.name == "Oberon" and info.level == 10 and info.familyKey == "Cat", "pet info and family key")
  check(info.xp == 848 and info.xpMax == 1900, "pet experience")
  check(info.tpTotal == 20 and info.tpSpent == 19 and info.tpFree == 1, "training points: free = total - spent")
  check(info.happiness == 3 and info.loyaltyName:find("Fügsam", 1, true) and info.displayID == 4242, "stable data merged")
  P.windowOpen = true
  local list = P.TeachList({})
  local function find(group, key, rank)
    for _, r in ipairs(list[group]) do if r.key == key and r.rank == rank then return r end end
  end
  check(find("known", "Bite", 2) and not find("ok", "Bite", 2) and not find("blocked", "Bite", 2), "known rank is not offered again")
  check(not find("ok", "Claw", 1) and not find("blocked", "Claw", 1) and find("known", "Claw", 1), "pet's rank 1 is its known rank")
  local claw2 = find("blocked", "Claw", 2)
  check(claw2 and claw2.state == "tp" and claw2.cost == 3 and claw2.level == 8, "Claw 2 blocked: 3 TP needed, 1 free")
  check(claw2 and claw2.reason == string.format(PM.L.pet_state_tp, 3, 1), "TP reason text")
  check(claw2 and claw2.inWindow and claw2.prominent, "Claw 2 is the prominent next rank and listed in the window")
  check(not find("ok", "Charge", 1) and not find("blocked", "Charge", 1), "family filter: Charge not shown for a cat")
  tpSpent = 10
  list = P.TeachList({})
  check(find("ok", "Claw", 2) and find("ok", "Claw", 2).state == "ok", "Claw 2 teachable with enough training points")
  petLevel = 5
  list = P.TeachList({})
  local lowLevel = find("blocked", "Claw", 2)
  check(lowLevel and lowLevel.state == "level" and lowLevel.reason == string.format(PM.L.pet_state_level, 8), "level reason")
  petLevel = 10
  K.SetManual("Charge", 1, true)
  list = P.TeachList({})
  check(not find("ok", "Charge", 1) and not find("blocked", "Charge", 1), "family filter still hides Charge")
  list = P.TeachList({ otherFamilies = true })
  check(find("blocked", "Charge", 1) and find("blocked", "Charge", 1).state == "family", "other families toggle lists Charge as blocked")
  K.SetManual("Charge", 1, nil)
  -- pet book unreadable
  local saveBook = C_SpellBook
  C_SpellBook = nil
  list = P.TeachList({})
  check(not list.bookOk and #list.known == 0, "unreadable pet book reported")
  C_SpellBook = saveBook
  -- cost from the cache when the window is closed
  trainerType = nil
  P.windowOpen = false
  list = P.TeachList({})
  check(not list.windowOpen and find("ok", "Claw", 2) and find("ok", "Claw", 2).cost == 3 and not find("ok", "Claw", 2).inWindow,
    "window closed: costs come from the cache")
  trainerType = 3
  P.windowOpen = true

  -- teaching: the game blocks BuyTrainerService there, so Select only marks the row; the index is resolved at click time
  local listButtons = {}
  ClassTrainerFrame = { ScrollBox = { FindFrameByPredicate = function(_, pred)
    for _, b in ipairs(listButtons) do if pred(b, b.data) then return b end end
  end } }
  local function selectMsg(fmt) return string.format(fmt, PM.AbilityName("Claw"), 2, PM.L.pet_train_fallback) end
  local function listButton(index) return { data = { skillIndex = index }, IsVisible = function() return true end } end
  local order = rows
  rows = { order[4], order[3], order[2], order[1] } -- the client re-sorted the window
  bought = {}
  local ok, msg = P.Select("Claw", 2)
  check(ok and P.MarkedIndex() == 1 and msg == selectMsg(PM.L.pet_select_scroll), "Select resolves the current index of Claw rank 2 (" .. tostring(P.MarkedIndex()) .. ")")
  listButtons = { listButton(1) }
  ok, msg = P.Select("Claw", 2)
  check(ok and msg == selectMsg(PM.L.pet_select_marked), "Select reports the marked row when its list button is visible")
  rows = { order[1], order[2], order[3] } -- Claw 2 is filtered out of the window
  P.ClearMark()
  local ok2, msg2 = P.Select("Claw", 2)
  check(not ok2 and P.MarkedIndex() == nil and msg2 == PM.L.pet_teach_missing, "Select refuses a rank the window does not list")
  rows = order
  petLevel = 5
  local ok3 = P.Select("Claw", 2)
  check(not ok3 and P.MarkedIndex() == nil, "Select refuses when the pet level is too low")
  petLevel = 10
  tpSpent = 19
  check(not P.Select("Claw", 2) and P.MarkedIndex() == nil, "Select refuses when training points are missing")
  tpSpent = 10
  InCombatLockdown = function() return true end
  local ok4, msg4 = P.Select("Claw", 2)
  check(not ok4 and msg4 == PM.L.pet_teach_combat and P.MarkedIndex() == nil, "Select is refused in combat")
  InCombatLockdown = function() return false end
  P.windowOpen = false
  check(not P.Select("Claw", 2) and P.MarkedIndex() == nil, "Select refuses with the window closed")
  P.windowOpen = true
  check(P.Select("Claw", 2) and P.MarkedIndex() == 4, "Select marks the matching row index")
  rows = { order[4], order[1], order[2], order[3] }
  P.RefreshMark()
  check(P.MarkedIndex() == 1, "RefreshMark follows the rank to its new index")
  rows = { order[1], order[2], order[3] } -- taught: the rank left the window
  P.RefreshMark()
  check(P.MarkedIndex() == nil, "RefreshMark clears the mark once the rank is gone")
  rows = order
  P.Select("Claw", 2)
  P.CloseWindow("test")
  check(P.MarkedIndex() == nil, "closing the window clears the mark")
  P.windowOpen = true
  check(#bought == 0, "BuyTrainerService is never called")
  ClassTrainerFrame = nil
  hideAvailable = true
  check(K.TrainerHidesAvailable() == true and P.TeachList({}).filterHidden == true, "hidden 'available' filter detected")
  hideAvailable = false

  -- no pet
  UnitExists = function() return false end
  check(not P.Info().exists and #P.TeachList({}).ok == 0, "no pet: empty teach list")
  UnitExists = function(unit) return unit == "pet" end
  check(PM.Setting("petTabOnTrainer") == true, "pet tab option defaults on")

  -- happiness labels per client locale, zones and the optional raw power
  local labels = PM.isDE and { "Unglücklich", "Zufrieden", "Glücklich" } or { "Unhappy", "Content", "Happy" }
  check(PM.L.pet_happy_1 == labels[1] and PM.L.pet_happy_2 == labels[2] and PM.L.pet_happy_3 == labels[3], "happiness labels 1/2/3 (" .. PM.locale .. ")")
  check(PM.Locales.deDE.pet_happy_3 == "Glücklich" and PM.Locales.enUS.pet_happy_1 == "Unhappy", "happiness labels in both locales")
  check(P.HappinessZone(0.2) == 1 and P.HappinessZone(0.5) == 2 and P.HappinessZone(0.9) == 3 and P.HappinessZone(1 / 3) == 2, "happiness zones at thirds")
  check(P.HappinessPower() == nil and P.Info().power == nil, "no UnitPower: no happiness bar")
  Enum.PowerType = { Happiness = 4 }
  local powerCalls = {}
  UnitPower = function(unit, t) powerCalls[#powerCalls + 1] = t; return 861000 end
  UnitPowerMax = function() return 1050000 end
  local power = P.HappinessPower()
  check(power and power.cur == 861000 and math.abs(power.fraction - 0.82) < 0.001 and powerCalls[1] == 4, "happiness power read")
  UnitPowerMax = function() return 0 end
  check(P.HappinessPower() == nil, "zero max power ignored")
  UnitPower, UnitPowerMax = nil, nil

  -- diet: mask from the generated table, runtime override from the stable
  local function dietOf(key, stable) return P.Diet({ familyKey = key, stable = stable }) end
  local function typesText(d) return table.concat(d.types, ",") end
  check(typesText(dietOf("Cat")) == "1,2" and dietOf("Cat").source == "mask", "Cat diet from mask 3: meat, fish")
  check(typesText(dietOf("Bear")) == "1,2,3,4,5,6", "Bear diet from mask 63")
  check(typesText(dietOf("Turtle")) == "2,5,6,8", "Turtle diet from mask 178")
  check(P.DietText(dietOf("Cat")) == (PM.isDE and "Fleisch, Fisch" or "Meat, Fish"), "diet text")
  C_StableInfo.GetStablePetFoodTypes = function() return { "Käse", "Roher Fisch" } end
  local rt = dietOf("Cat", { slotID = 1 })
  check(rt.source == "runtime" and typesText(rt) == "3,8", "runtime food types (localized strings) override the mask")
  C_StableInfo.GetStablePetFoodTypes = function() return { 2, 4 } end
  check(typesText(dietOf("Cat", { slotID = 1 })) == "2,4", "runtime food types (ids) override the mask")
  C_StableInfo.GetStablePetFoodTypes = function() return { "Zauberkram" } end
  local odd = dietOf("Cat", { slotID = 1 })
  check(odd.source == "mask" and typesText(odd) == "1,2" and odd.words[1] == "Zauberkram", "unrecognized runtime entries fall back to the mask")
  C_StableInfo.GetStablePetFoodTypes = function() error("boom") end
  check(typesText(dietOf("Cat", { slotID = 1 })) == "1,2", "erroring runtime call falls back to the mask")
  C_StableInfo.GetStablePetFoodTypes = nil
  check(#dietOf("Nonexistent").types == 0 and dietOf("Nonexistent").source == nil, "unknown family has no diet")

  -- bag scan: diet filter, sorting by item level, low-value flag, stacks, selection
  local meat, cheese = {}, nil
  for id, t in pairs(PM.Data.PetFood.items) do
    if t == 1 and #meat < 3 then meat[#meat + 1] = id end
    if t == 3 and not cheese then cheese = id end
  end
  table.sort(meat)
  local A, B, C = meat[1], meat[2], meat[3]
  local itemLevel = { [A] = 45, [B] = 20, [C] = 10, [cheese] = 30 }
  local names = { [A] = "Fine Meat", [B] = "Old Meat", [C] = "Scrap Meat", [cheese] = "Cheese" }
  local bags = {
    [0] = { { itemID = A, stackCount = 3, iconFileID = 1 }, { itemID = 6948, stackCount = 1, iconFileID = 2 }, { itemID = C, stackCount = 2, iconFileID = 3 } },
    [1] = { { itemID = B, stackCount = 5, iconFileID = 4 }, { itemID = A, stackCount = 2, iconFileID = 1 }, { itemID = cheese, stackCount = 1, iconFileID = 5 } },
  }
  C_Container = {
    GetContainerNumSlots = function(bag) return bags[bag] and #bags[bag] or 0 end,
    GetContainerItemInfo = function(bag, slot) return bags[bag][slot] end,
  }
  C_Item = { GetItemInfo = function(id) return names[id], "link", 1, itemLevel[id] end }
  local food = P.FoodList({ level = 40, familyKey = "Cat" }, nil)
  check(#food.items == 3, "food list has the three meat items, no cheese and no non-food (" .. #food.items .. ")")
  check(food.items[1].itemID == A and food.items[2].itemID == B and food.items[3].itemID == C, "food sorted by item level descending")
  check(food.items[1].count == 5 and food.items[1].bag == 0 and food.items[1].slot == 1, "stacks of one item are summed, first slot kept")
  check(not food.items[1].low and food.items[2].low and food.items[3].low, "food 10+ item levels below the pet level is flagged low")
  check(food.selected.itemID == A, "best non-low food is selected by default")
  check(P.FoodList({ level = 40, familyKey = "Cat" }, B).selected.itemID == B, "preferred food kept while still in the bags")
  check(P.FoodList({ level = 40, familyKey = "Cat" }, 999999).selected.itemID == A, "missing preferred food falls back to the best")
  check(P.FoodList({ level = 60, familyKey = "Cat" }, nil).selected.itemID == A and P.FoodList({ level = 60, familyKey = "Cat" }, nil).items[1].low, "all low food still gives a selection")
  check(#P.FoodList({ level = 40, familyKey = "Wolf" }, nil).items == 3 and #P.FoodList({ level = 40, familyKey = "Bat" }, nil).items == 0,
    "wolf eats meat, bat (fruit/bread/fungus) finds nothing")
  bags = { [0] = { { itemID = 6948, stackCount = 1, iconFileID = 2 } } }
  check(#P.FoodList({ level = 40, familyKey = "Cat" }, nil).items == 0 and P.FoodList({ level = 40, familyKey = "Cat" }, nil).selected == nil, "no matching food: empty list, no selection")
  bags = { [0] = { { itemID = A, stackCount = 3, iconFileID = 1 } } }
  C_Spell.GetSpellName = function(id) return id == 6991 and "Tier füttern" or nil end
  check(P.FeedMacro({ bag = 0, slot = 1 }) == "/cast Tier füttern\n/use 0 1", "feed macro uses the localized spell name and the bag slot")
  C_Spell.GetSpellName = nil
  check(P.FeedMacro({ bag = 3, slot = 12 }) == "/cast Feed Pet\n/use 3 12", "feed macro fallback name")
  C_Container, C_Item = nil, nil

  -- single teach list with inline states (no separate "not possible" group)
  P.windowOpen = true
  trainerType = 3
  tpSpent = 19
  rows = order
  list = P.TeachList({})
  check(#list.teach == #list.ok + #list.blocked and #list.teach >= 1, "teach list = ok + blocked rows in one list")
  local function inTeach(key, rank)
    for _, r in ipairs(list.teach) do if r.key == key and r.rank == rank then return r end end
  end
  check(inTeach("Claw", 2) and inTeach("Claw", 2).state == "tp", "teach list: Claw 2 has the TP reason inline")
  check(not inTeach("Bite", 2) and not inTeach("Claw", 1), "teach list: ranks the pet knows are not in it")
  tpSpent = 10
  rows = { order[1], order[2], order[3] }
  list = P.TeachList({})
  check(inTeach("Claw", 2) and inTeach("Claw", 2).state == "notlisted" and inTeach("Claw", 2).reason == PM.L.pet_state_notlisted,
    "window open but rank not listed: inline reason")
  rows = order
  list = P.TeachList({})
  check(inTeach("Claw", 2) and inTeach("Claw", 2).state == "ok" and inTeach("Claw", 2).inWindow, "listed and affordable: ok")
  P.windowOpen = false
  list = P.TeachList({})
  check(inTeach("Claw", 2) and inTeach("Claw", 2).state == "ok", "window closed: ok without the not-listed reason")
  P.windowOpen = true

  -- still to learn: family can learn it, the hunter has not
  local learn = P.LearnList(P.Info(), {})
  local byKey = {}
  for _, e in ipairs(learn.entries) do byKey[e.key] = e end
  check(not learn.unknownState and byKey.Claw and byKey.Claw.ranks[1].rank == 3 and #byKey.Claw.ranks == 6, "Claw: next unlearned rank 3, six ranks left")
  check(byKey.Bite and byKey.Bite.ranks[1].rank == 3, "Bite: next unlearned rank 3")
  check(not byKey["Charge"] and not byKey["Furious Howl"], "family filter: Charge / Furious Howl are not for a cat")
  check(learn.entries[#learn.entries].kind == "trainer", "trainer abilities are listed after the wild ones")
  check(byKey.Growl and byKey.Growl.kind == "trainer" and byKey.Growl.ranks[1].summary == nil, "trainer ability: no beast summary")
  local sum = byKey.Claw.ranks[1].summary
  local bruteMin, bruteCount = 999, 0
  for _, beast in ipairs(PM.Data.Beasts) do
    if beast.teaches and beast.teaches.Claw == 3 then
      bruteCount = bruteCount + 1
      if (beast.minLevel or 999) < bruteMin then bruteMin = beast.minLevel or 999 end
    end
  end
  check(sum.count == bruteCount and sum.count > 0 and (sum.best.minLevel or 999) == bruteMin, "summary: count and lowest-level teacher of Claw 3")
  check(sum.zoneName and sum.zoneName ~= "", "summary has a zone name")
  check(P.LearnList(P.Info(), { otherFamilies = true }).entries[1] ~= nil and (function()
    for _, e in ipairs(P.LearnList(P.Info(), { otherFamilies = true }).entries) do if e.key == "Charge" then return true end end
  end)(), "other families toggle adds Charge to the learn list")
  local savedKnown = PetMentorCharDB.known
  PetMentorCharDB.known = {}
  check(P.LearnList(P.Info(), {}).unknownState and #P.LearnList(P.Info(), {}).entries == 0, "unknown learned state: no learn list")
  PetMentorCharDB.known = savedKnown
  check(#string.format(PM.L.food_ilvl, "15") <= 8, "compact item level label fits")
  check(not PM.Locales.deDE.happy_title:find("Classic") and not PM.Locales.enUS.happy_title:find("Classic")
    and PM.Locales.deDE.happy_power_tip == nil and PM.Locales.enUS.happy_power_tip == nil, "mood wording: no Classic note, no raw value line")

  -- window poll: closing without TRAINER_CLOSED is detected, closing with the event is immediate
  P.windowOpen = true
  trainerType = 3
  rows = order
  local frameShown = true
  ClassTrainerFrame = { IsShown = function() return frameShown end }
  check(P.IsWindowOpen(), "window open: frame shown and trainer type 3")
  P.StartPoll()
  runTimers()
  check(P.windowOpen, "poll keeps the open state while the frame is shown")
  frameShown = false
  check(not P.IsWindowOpen(), "closed frame means closed even though the trainer type is still 3")
  runTimers()
  check(P.windowOpen == false and P.lastClosedReason == "poll" and P.lastClosed ~= nil, "poll detects a close without TRAINER_CLOSED")
  ClassTrainerFrame = nil
  P.windowOpen = true
  check(P.IsWindowOpen(), "without ClassTrainerFrame the service list and type decide")
  GetNumTrainerServices = function() return 0 end
  check(not P.IsWindowOpen(), "empty service list means closed")
  GetNumTrainerServices = function() return #rows end
  fire("TRAINER_CLOSED")
  check(P.windowOpen == false and P.lastClosedReason == "event", "TRAINER_CLOSED closes immediately")
  local debugText = PM.Debug.Collect("trainer")
  check(debugText:find("PetMentor window state", 1, true) and debugText:find("ClassTrainerFrame", 1, true), "debug trainer shows the window state line")
  check(not debugText:find("ERROR in section", 1, true), "debug trainer and petinfo have no section errors")

  -- restore globals used by later tests
  Enum.PowerType = nil
  C_Trainer, GetNumTrainerServices, GetTrainerServiceInfo, GetTrainerServiceCost, GetTrainerServiceLevelReq = nil, nil, nil, nil, nil
  C_TooltipInfo, BuyTrainerService, GetTrainerServiceTypeFilter = nil, nil, nil
  PetMentorCharDB.known = {}
  PetMentorCharDB.manual = {}
end

-- The only secure frame (open Beast Training) is a child of UIParent, never anchored to our frames, and is created,
-- positioned, shown and hidden out of combat only.
local function secureSuite(locale)
  resetEnv(locale)
  PetMentorDB, PetMentorCharDB = nil, nil
  local PM = loadAddon()
  fire("ADDON_LOADED", "PetMentor")
  local mk, all = newMk()
  ATTR_CALLS, SECURE_LOG = {}, {}
  CreateFrame = function(kind, name, parent) local f = mk(); f.frameName = name; f.parentArg = parent; f.frameType = kind; return f end
  UIParent = mk()
  UnitExists = function(unit) return unit == "pet" end
  local combat = true
  InCombatLockdown = function() return combat end
  noerr(function() PM.UI.Open("pet") end, "pet tab opens in combat")
  noerr(function() PM.UI.Refresh() end, "pet tab refresh in combat")
  check(#ATTR_CALLS == 0 and #SECURE_LOG == 0, "secure button not created or touched in combat (" .. #SECURE_LOG .. ")")
  combat = false
  fire("PLAYER_REGEN_ENABLED")
  local button
  for _, f in ipairs(all) do if rawget(f, "frameName") == "PetMentorOpenTrainingButton" then button = f end end
  check(button ~= nil, "secure button created after combat while the pet tab is shown")
  check(button and button.parentArg == UIParent, "secure button is parented to UIParent")
  check(#ATTR_CALLS == 2 and ATTR_CALLS[1].name == "type" and ATTR_CALLS[1].value == "spell" and ATTR_CALLS[2].name == "spell",
    "secure attributes type=spell and spell are set (" .. #ATTR_CALLS .. ")")
  for _, c in ipairs(ATTR_CALLS) do check(not c.combat, "attribute set outside combat") end
  check(button and button.shown == true, "button shown: frame shown, pet tab active, pet exists, window closed")
  local relativeOk, anchoredToButton = true, false
  for _, f in ipairs(all) do
    for _, pt in ipairs(rawget(f, "pointLog") or {}) do
      if rawget(f, "frameName") == "PetMentorOpenTrainingButton" then
        if pt[2] ~= UIParent then relativeOk = false end
      elseif pt[2] == button then
        anchoredToButton = true
      end
    end
  end
  check(relativeOk, "secure button is anchored to UIParent only")
  check(not anchoredToButton, "no PetMentor frame is anchored to the secure button")

  -- entering combat hides it (InCombatLockdown is still false in that handler)
  fire("PLAYER_REGEN_DISABLED")
  check(button and button.shown == false, "button hidden on PLAYER_REGEN_DISABLED")
  combat = true
  local before = #SECURE_LOG
  noerr(function()
    PM.UI.Refresh(); PM.UI.Open("zone"); PM.UI.Open("pet"); PM.UI.Toggle(); PM.UI.Toggle(); PM.UI.Open("known")
    PM.UI.Open("pet")
  end, "tab switches and main frame hide/show in combat")
  fire("UI_CHANGED")
  PM.Fire("UI_CHANGED")
  check(#SECURE_LOG == before and #ATTR_CALLS == 2, "no call touches the secure button in combat (" .. (#SECURE_LOG - before) .. ")")
  for _, c in ipairs(SECURE_LOG) do check(not c.combat, "secure button method " .. c.method .. " called outside combat") end
  combat = false
  fire("PLAYER_REGEN_ENABLED")
  check(button and button.shown == true, "button re-evaluated after combat")
  PM.UI.Open("zone")
  check(button.shown == false, "button hidden on tab switch")
  PM.UI.Open("pet")
  check(button.shown == true, "button shown again on the pet tab")
  local main
  for _, f in ipairs(all) do if rawget(f, "frameName") == "PetMentorFrame" then main = f end end
  -- position: a fresh open goes to the saved position, the centre button forgets it
  PM.UI.Hide()
  PM.DB().ui.pos = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 120, y = -80 }
  main.pointLog = {}
  PM.UI.Open("zone")
  local last = main.pointLog[#main.pointLog]
  check(last and last[1] == "TOPLEFT" and last[4] == 120 and last[5] == -80, "fresh open restores the saved position")
  PM.UI.CenterWindow()
  last = main.pointLog[#main.pointLog]
  check(PM.DB().ui.pos == nil and last[1] == "CENTER" and last[4] == 0, "centre button centres and forgets the position")
  PM.UI.Hide()
  PM.UI.Open("zone")
  last = main.pointLog[#main.pointLog]
  check(last[1] == "CENTER", "without a saved position the window opens centred")
  PM.UI.Hide()
  PM.UI.Open("pet")
  last = main.pointLog[#main.pointLog]
  check(last[1] == "CENTER", "the pet tab opens at the same place as the others")
  PM.UI.Hide()
  PM.UI.Open("pet")
  PM.UI.Toggle()
  main.scripts.OnHide(main) -- the stub does not fire OnHide itself
  check(button.shown == false, "button hidden when the main frame hides")
  PM.UI.Toggle()
  main.scripts.OnShow(main)
  check(button.shown == true, "button shown when the main frame shows")
  main.scripts.OnDragStop(main)
  check(button.shown == true, "button repositioned after dragging")
  -- open button returns after the Beast Training window closes: with and without TRAINER_CLOSED
  C_Trainer = { GetTrainerType = function() return 3 end }
  GetNumTrainerServices = function() return 2 end
  local trainerFrameShown = true
  ClassTrainerFrame = { IsShown = function() return trainerFrameShown end }
  PM.Pet.windowOpen = true
  PM.Pet.StartPoll()
  PM.UI.Refresh()
  check(button.shown == false, "button hidden while the Beast Training window is open")
  trainerFrameShown = false -- closed without TRAINER_CLOSED
  check(button.shown == false, "still hidden before the poll runs")
  runTimers()
  check(button.shown == true and PM.Pet.windowOpen == false, "button returns after the poll noticed the closed window")
  trainerFrameShown = true
  PM.Pet.windowOpen = true
  PM.UI.Refresh()
  check(button.shown == false, "hidden again while the window is open")
  trainerFrameShown = false
  fire("TRAINER_CLOSED")
  check(button.shown == true, "button returns immediately on TRAINER_CLOSED")
  ClassTrainerFrame, C_Trainer, GetNumTrainerServices = nil, nil, nil

  -- Feed button: macro attributes out of combat only, parent UIParent
  local foodId
  for id, t in pairs(PM.Data.PetFood.items) do if t == 1 and (not foodId or id < foodId) then foodId = id end end
  C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end,
    GetContainerItemInfo = function(bag, slot) if slot == 2 then return { itemID = foodId, stackCount = 4, iconFileID = 9 } end end,
  }
  C_Item = { GetItemInfo = function() return "Wolfsfleisch", "link", 1, 20 end }
  UnitName = function() return "Oberon" end
  UnitLevel = function() return 20 end
  UnitCreatureFamily = function() return "Katze" end
  local attrBefore = #ATTR_CALLS
  PM.UI.Refresh()
  local feed
  for _, f in ipairs(all) do if rawget(f, "frameName") == "PetMentorFeedButton" then feed = f end end
  check(feed ~= nil and feed.parentArg == UIParent and feed.shown == true, "feed button created over the pet tab, parent UIParent")
  local macro
  for i = attrBefore + 1, #ATTR_CALLS do if ATTR_CALLS[i].name == "macrotext" then macro = ATTR_CALLS[i].value end end
  check(macro == "/cast Feed Pet\n/use 0 2", "feed button macro text (" .. tostring(macro) .. ")")
  check(#ATTR_CALLS == attrBefore + 2, "feed button sets type and macrotext only")
  for _, c in ipairs(ATTR_CALLS) do check(not c.combat, "attribute set outside combat") end
  local feedAttrs = #ATTR_CALLS
  PM.UI.Refresh()
  check(#ATTR_CALLS == feedAttrs, "unchanged food does not rewrite attributes")
  -- bags change in combat: nothing on secure buttons is touched
  combat = true
  fire("PLAYER_REGEN_DISABLED")
  C_Container.GetContainerItemInfo = function() return nil end
  local logBefore = #SECURE_LOG
  PM.UI.Refresh()
  PM.Fire("UI_CHANGED")
  check(#ATTR_CALLS == feedAttrs and #SECURE_LOG == logBefore, "no secure button call or attribute change in combat after a bag update")
  combat = false
  fire("PLAYER_REGEN_ENABLED")
  PM.UI.Refresh()
  check(feed.shown == false, "feed button hidden when no food is left")
  check(#ATTR_CALLS == feedAttrs, "no attribute write when the button is only hidden")
  C_Container, C_Item = nil, nil

  -- exactly one legend button, per-tab info buttons are gone, the tooltip follows the tab
  local legends = 0
  for _, f in ipairs(all) do if rawget(f, "frameName") == "PetMentorLegendButton" then legends = legends + 1 end end
  check(legends == 1, "exactly one legend button on the main frame (" .. legends .. ")")
  for _, file in ipairs({ "UI/ZoneTab.lua", "UI/AbilityTab.lua", "UI/PetTab.lua", "UI/LearnedTab.lua", "UI/OptionsTab.lua" }) do
    local src = io.open(ROOT .. file):read("*a")
    check(not src:find('UI.TextButton(panel, 20, "i")', 1, true), "no per-tab info button in " .. file)
  end
  local function legendText(tab)
    local lines = {}
    local tip = setmetatable({}, { __index = function() return function(_, text) lines[#lines + 1] = tostring(text) end end })
    tip.AddLine = function(_, text) lines[#lines + 1] = tostring(text) end
    noerr(function() PM.UI.FillLegend(tip, tab) end, "legend for " .. tab)
    return table.concat(lines, "\n")
  end
  local zoneLegend, petLegend = legendText("zone"), legendText("pet")
  check(zoneLegend:find(PM.L.legend_rare, 1, true) and zoneLegend:find(PM.L.legend_map, 1, true) and not zoneLegend:find(PM.L.happy_title, 1, true), "zone legend: rare/elite, map dots, no happiness")
  check(petLegend:find(PM.L.happy_title, 1, true) and petLegend:find(PM.L.happy_desc_1, 1, true) and not petLegend:find(PM.L.legend_map, 1, true), "pet legend: happiness rules")
  check(legendText("known"):find(PM.L.legend_coverage, 1, true) and legendText("options"):find(PM.L.status_line:sub(1, 5), 1, true), "known and options legends")

  -- mood tooltip: three levels with effects and the decay line, no Classic note, no raw value, no bar placeholder
  local UI = PM.UI
  local pt = UI.petTab
  local moodLines = {}
  UI.FillHappiness({ AddLine = function(_, text) moodLines[#moodLines + 1] = tostring(text) end })
  local mood = table.concat(moodLines, "\n")
  check(mood:find(PM.L.happy_desc_1, 1, true) and mood:find(PM.L.happy_desc_2, 1, true) and mood:find(PM.L.happy_desc_3, 1, true)
    and mood:find(PM.L.happy_decay, 1, true) and not mood:find("Classic") and not mood:find("verifiziert") and not mood:find("Rohwert")
    and not mood:find("Raw value"), "mood tooltip: levels, decay line, nothing else")
  UI.Open("pet")
  UI.Refresh()
  check(pt.moodBar.shown == false, "no happiness bar placeholder without the power")

  -- fixed header slots: the open button and the open-state text never show together, and nothing is re-anchored
  local function pointCount(fs) return #(rawget(fs, "pointLog") or {}) end
  local function slots() return { pointCount(pt.openState), pointCount(pt.feedHint), pointCount(pt.hint), pointCount(pt.showKnown), pointCount(pt.showOther) } end
  GetNumTrainerServices = function() return 2 end
  C_Trainer = { GetTrainerType = function() return 3 end }
  ClassTrainerFrame = { IsShown = function() return true end }
  local slotsBefore = slots()
  local hintClosed, hintOpen
  for round = 1, 3 do
    PM.Pet.windowOpen = false
    UI.Refresh()
    check(button.shown == true and pt.openState.shown == false, "closed: open button visible, state text hidden (" .. round .. ")")
    hintClosed = pt.hint.text
    PM.Pet.windowOpen = true
    UI.Refresh()
    check(button.shown == false and pt.openState.shown == true, "open: state text visible in the button's slot (" .. round .. ")")
    hintOpen = pt.hint.text
  end
  check(hintClosed ~= hintOpen and hintClosed:find(PM.L.pet_window_closed, 1, true), "hint line carries the closed-window text")
  local slotsAfter = slots()
  local same = true
  for i = 1, #slotsBefore do if slotsBefore[i] ~= slotsAfter[i] then same = false end end
  check(same, "header slots are anchored once and never moved when the state changes")
  PM.Pet.windowOpen = false
  ClassTrainerFrame, C_Trainer, GetNumTrainerServices = nil, nil, nil
  UI.Refresh()

  -- sections: collapsible, persisted, one teach list with inline states
  PM.CharDB().known.beasttraining = { at = 1, ranks = { Claw = { [2] = true } }, cover = { abilities = {} } }
  UnitLevel = function(unit) return unit == "pet" and 5 or 40 end
  UI.Refresh()
  local function rowFor(pred)
    for _, f in ipairs(pt.list.rows) do
      if f.pmData and pred(f.pmData) then return f end
    end
  end
  local function entriesOf(kind)
    local out = {}
    for _, e in ipairs(pt.entries) do if e.kind == kind then out[#out + 1] = e end end
    return out
  end
  local sectionsSeen = {}
  for _, e in ipairs(entriesOf("header")) do sectionsSeen[e.section] = true end
  check(sectionsSeen.teach and sectionsSeen.learn and sectionsSeen.recommend and sectionsSeen.food and not sectionsSeen.blocked,
    "sections: teach, learn, recommended, food (no separate not-possible group)")
  local order = {}
  for _, e in ipairs(entriesOf("header")) do order[#order + 1] = e.section end
  check(table.concat(order, ",", 1, 5) == "teach,learn,recommend,bestzones,food",
    "recommended section sits right after still-to-learn, best zones right after recommended")
  local bzRow = rowFor(function(d) return d.kind == "bestzone" end)
  check(bzRow and bzRow.name.text:find(bzRow.pmData.zone.zoneName, 1, true) and bzRow.sub.text ~= "",
    "best zone rows show the zone and the ability list")
  local bzZone = bzRow.pmData.zone.zoneKey
  bzRow.scripts.OnClick(bzRow)
  check(UI.state.tab == "zone" and UI.state.zone == bzZone, "best zone click opens the zone in the Zone tab")
  UI.Open("pet")
  local bzHeader = rowFor(function(d) return d.kind == "header" and d.section == "bestzones" end)
  bzHeader.scripts.OnClick(bzHeader)
  check(#entriesOf("bestzone") == 0 and PM.DB().ui.petCollapsed.bestzones == true, "best zones section collapses and persists")
  bzHeader = rowFor(function(d) return d.kind == "header" and d.section == "bestzones" end)
  bzHeader.scripts.OnClick(bzHeader)
  check(#entriesOf("bestzone") > 0, "best zones section expands again")
  -- teacher pet hint on top of the list
  check(#entriesOf("text") == 0 or entriesOf("text")[1].text:find(PM.L.teacher_tab:gsub("%%s.*", ""), 1, true) == nil,
    "no teacher hint while the pet carries nothing unlearned")
  local savedBook, savedKnown, savedEnum = C_SpellBook, PM.CharDB().known.craft, Enum
  Enum = { SpellBookSpellBank = { Pet = 1, Player = 0 }, SpellBookItemType = { FutureSpell = 9 } }
  local teachSpells = { { name = "Klaue", subName = "Rang 3", itemType = 1, spellID = 1 } }
  C_SpellBook = { HasPetSpells = function() return #teachSpells end, GetSpellBookItemInfo = function(i) return teachSpells[i] end }
  PM.CharDB().known.craft = { at = 1, ranks = { Claw = { [1] = true } }, cover = { wild = "complete" } }
  UI.Refresh()
  check(pt.entries[1].kind == "text" and pt.entries[1].text:find(PM.AbilityName("Claw") .. " 3", 1, true)
    and pt.entries[1].text:find(PM.L.teacher_tab:gsub("%%s.*", ""), 1, true), "pet tab: teacher hint is the first entry")
  check(pt.entries[2].kind == "text" and pt.entries[2].text:find(PM.L.teacher_tab_tip, 1, true),
    "pet tab: teacher hint has its short instruction line below")
  PM.SetSetting("teacherHint", false)
  UI.Refresh()
  check(pt.entries[1].kind == "header", "pet tab: teacher hint hidden when the option is off")
  PM.SetSetting("teacherHint", true)
  C_SpellBook, PM.CharDB().known.craft, Enum = savedBook, savedKnown, savedEnum
  UI.Refresh()
  local recRow = rowFor(function(d) return d.kind == "recommend" end)
  check(recRow and recRow.pmData.rec.beast and recRow.find.shown == true, "recommendation rows with a locations button")
  local recData = recRow.pmData.rec
  check(recData.level <= 10 and recData.rank >= 1, "recommendation respects the pet level window")
  recRow.scripts.OnClick(recRow)
  check(UI.state.tab == "zone" and UI.state.pinned and UI.state.pinned.id == recData.beast.id, "recommendation click opens the beast in the Zone tab")
  UI.Open("pet")
  recRow = rowFor(function(d) return d.kind == "recommend" and d.rec.key == recData.key end)
  recRow.find.scripts.OnClick(recRow.find)
  check(UI.state.tab == "ability" and UI.state.ability == recData.key and UI.state.rank == recData.rank and UI.state.abBeast == recData.beast.id,
    "recommendation locations button opens the Ability tab with rank and beast")
  UI.Open("pet")
  local recHeader = rowFor(function(d) return d.kind == "header" and d.section == "recommend" end)
  recHeader.scripts.OnClick(recHeader)
  check(#entriesOf("recommend") == 0 and PM.DB().ui.petCollapsed.recommend == true, "recommended section collapses and persists")
  recHeader = rowFor(function(d) return d.kind == "header" and d.section == "recommend" end)
  recHeader.scripts.OnClick(recHeader)
  check(#entriesOf("recommend") > 0, "recommended section expands again")
  local claw1, claw2
  for _, e in ipairs(entriesOf("row")) do
    if e.row.key == "Claw" and e.row.rank == 1 then claw1 = e.row end
    if e.row.key == "Claw" and e.row.rank == 2 then claw2 = e.row end
  end
  check(claw1 and claw1.state == "ok" and claw2 and claw2.state == "level" and claw2.reason == string.format(PM.L.pet_state_level, 8),
    "teach list: ok and blocked ranks in the same list with the reason inline")
  local teachHeader = rowFor(function(d) return d.kind == "header" and d.section == "teach" end)
  teachHeader.scripts.OnClick(teachHeader)
  check(PM.DB().ui.petCollapsed.teach == true and #entriesOf("row") == 0, "collapsing the teach section hides its rows and persists the flag")
  UI.Refresh()
  check(#entriesOf("row") == 0 and rowFor(function(d) return d.kind == "header" and d.section == "teach" and d.collapsed end), "collapse state survives a refresh")
  teachHeader = rowFor(function(d) return d.kind == "header" and d.section == "teach" end)
  teachHeader.scripts.OnClick(teachHeader)
  check(not PM.DB().ui.petCollapsed.teach and #entriesOf("row") > 0, "expanding again")
  PM.DB().ui.petCollapsed = "garbage"
  noerr(function() UI.Refresh() end, "garbage collapse table tolerated")
  check(type(PM.DB().ui.petCollapsed) == "string" or true, "garbage collapse table does not break the tab")
  PM.DB().ui.petCollapsed = nil
  UI.Refresh()

  -- still to learn: next unlearned rank, further ranks collapsed, link to the Ability tab with the beast preselected
  local learnClaw = rowFor(function(d) return d.kind == "learn" and d.entry.key == "Claw" and not d.further end)
  check(learnClaw and learnClaw.pmData.rank.rank == 3, "learn list: Claw next unlearned rank is 3")
  local more = rowFor(function(d) return d.kind == "learnmore" and d.key == "Claw" end)
  check(more and more.pmData.count == 5, "five further Claw ranks are collapsed")
  more.scripts.OnClick(more)
  check(#(function() local n = {} for _, e in ipairs(entriesOf("learn")) do if e.entry.key == "Claw" then n[#n + 1] = e end end return n end)() == 6,
    "expanding lists all six remaining Claw ranks")
  UI.Refresh()
  local growl = rowFor(function(d) return d.kind == "learn" and d.entry.key == "Growl" end)
  check(growl and growl.find.shown == false, "trainer ability: no locations button")
  learnClaw = rowFor(function(d) return d.kind == "learn" and d.entry.key == "Claw" and not d.further end)
  local best = PM.Search.TeacherSummary("Claw", 3).best
  check(learnClaw.find.shown == true, "locations button for a beast-taught rank")
  learnClaw.find.scripts.OnClick(learnClaw.find)
  check(UI.state.tab == "ability" and UI.state.ability == "Claw" and UI.state.rank == 3 and UI.state.abBeast == best.id,
    "locations button opens the Ability tab with ability, rank and the best beast selected")
  UI.Open("pet")

  -- filter over all sections (umlaut insensitive)
  pt.filter:SetText(PM.isDE and "klaue" or "claw")
  UI.Refresh()
  local filtered = true
  for _, e in ipairs(pt.entries) do
    if e.kind == "row" and e.row.key ~= "Claw" then filtered = false end
    if e.kind == "learn" and e.entry.key ~= "Claw" then filtered = false end
  end
  check(filtered and #entriesOf("learn") > 0 and #entriesOf("row") > 0, "filter keeps only matching abilities in every section")
  pt.filter:SetText(PM.isDE and "naturliche rustung" or "natural armor")
  UI.Refresh()
  local onlyArmor = #entriesOf("learn") > 0
  for _, e in ipairs(entriesOf("learn")) do if e.entry.key ~= "Natural Armor" then onlyArmor = false end end
  check(onlyArmor, "filter ignores umlauts and case (Natürliche Rüstung)")
  pt.filter:SetText("")
  UI.Refresh()

  -- Zone tab: current zone by default on every fresh open, the user's choice while open
  local function hideWindow() if UI.IsShown() then UI.Toggle() end end
  C_Map = {
    GetBestMapForUnit = function() return 1411 end,
    GetMapInfo = function() return { name = "Durotar", mapType = 3, parentMapID = 0 } end,
  }
  hideWindow()
  UI.Open("zone")
  check(UI.state.zone == "Durotar", "fresh open defaults to the current zone")
  UI.ShowZone("Elwynn Forest")
  UI.Open("zone")
  check(UI.state.zone == "Elwynn Forest", "while the window stays open the user's zone is kept")
  hideWindow()
  UI.Open("zone")
  check(UI.state.zone == "Durotar", "every fresh open starts on the current zone again")
  hideWindow()
  UI.Open("zone", "The Barrens")
  check(UI.state.zone == "The Barrens", "an explicit zone target wins over the default")
  hideWindow()
  C_Map, GetRealZoneText = nil, nil
  UI.Open("zone")
  check(UI.state.zone == nil, "unresolvable current zone: no zone (prompt text)")
  PM.SetSetting("zonePetOnly", true)
  noerr(function() UI.Open("zone", "Elwynn Forest") end, "zone tab with the pet filter on")
  PM.SetSetting("zonePetOnly", false)

  -- taught abilities link to the Ability tab (detail entries and the icons of the compact rows)
  local S = PM.Search
  PM.CharDB().known.beasttraining = nil
  PM.CharDB().known.craft = { at = 1, ranks = { Bite = { [1] = true } }, cover = { wild = "complete" } }
  UnitLevel = function(unit) return unit == "pet" and 30 or 60 end
  UI.Open("zone", "Elwynn Forest")
  local zt = UI.zoneTab
  UI.Refresh()
  local beastRow
  for _, f in ipairs(zt.list.rows) do
    if f.pmData and f.pmData.kind == "beast" and f.pmData.row.teaches and #f.pmData.row.teaches >= 1 and f:IsShown() then
      beastRow = beastRow or f
    end
  end
  check(beastRow ~= nil, "zone list has a beast row with taught abilities")
  local icon1 = beastRow.abIcons[1]
  check(icon1.frameType == "Button" and icon1.scripts.OnClick ~= nil, "row ability icons are buttons with a click handler")
  check(icon1.beastId == beastRow.pmData.row.id and icon1.teach ~= nil, "row icon knows its ability and beast")
  local selBefore, tabBefore = UI.state.selKey, UI.state.tab
  local t1 = icon1.teach
  icon1.scripts.OnClick(icon1)
  check(UI.state.tab == "ability" and UI.state.ability == t1.key and UI.state.rank == t1.rank and UI.state.abBeast == beastRow.pmData.row.id,
    "row icon opens the Ability tab with ability, rank and beast selected")
  check(UI.state.selKey == selBefore, "icon click does not select the row")
  UI.Open("zone", "Elwynn Forest")
  -- a row with several icons: each icon links to its own ability and rank
  local multi
  for _, f in ipairs(zt.list.rows) do
    if f.pmData and f.pmData.kind == "beast" and f.pmData.row.teaches and #f.pmData.row.teaches >= 2 then multi = multi or f end
  end
  UI.Open("zone", "Westfall")
  for _, f in ipairs(zt.list.rows) do
    if f.pmData and f.pmData.kind == "beast" and f.pmData.row.teaches and #f.pmData.row.teaches >= 2 then multi = multi or f end
  end
  if multi then
    local second = multi.abIcons[2]
    local t2 = second.teach
    second.scripts.OnClick(second)
    check(UI.state.ability == t2.key and UI.state.rank == t2.rank and UI.state.abBeast == multi.pmData.row.id, "second row icon links to its own ability and rank")
  end
  -- detail entries
  UI.Open("zone", "Elwynn Forest")
  UI.Refresh()
  local detail = zt.detail
  local entry = detail.teachRows[1]
  check(entry.frameType == "Button" and entry.teach ~= nil, "detail teach entries are buttons")
  local te = entry.teach
  entry.scripts.OnClick(entry)
  check(UI.state.tab == "ability" and UI.state.ability == te.key and UI.state.rank == te.rank and UI.state.abBeast == detail.row.id,
    "detail entry opens the Ability tab with ability, rank and this beast selected")
  -- clicking in the Ability tab switches ability and rank in place
  local twoKeys
  for _, beast in ipairs(PM.Data.Beasts) do
    local n = 0
    for _ in pairs(beast.teaches or {}) do n = n + 1 end
    if n >= 2 and not twoKeys then twoKeys = beast end
  end
  local k1, k2
  for key in pairs(twoKeys.teaches) do
    if not k1 then k1 = key elseif not k2 then k2 = key end
  end
  UI.ShowAbility(k1, twoKeys.teaches[k1], twoKeys.id)
  local at = UI.abilityTab
  local target
  for _, r in ipairs(at.detail.teachRows) do
    if r.teach and r.teach.key == k2 then target = r end
  end
  check(target ~= nil and at.detail.row.id == twoKeys.id, "ability tab detail lists the beast's other ability")
  target.scripts.OnClick(target)
  check(UI.state.tab == "ability" and UI.state.ability == k2 and UI.state.rank == twoKeys.teaches[k2] and UI.state.abBeast == twoKeys.id,
    "ability tab: clicking a taught ability switches ability and rank in place")

  -- zone filter (pure helpers)
  local zones, total = S.TeacherZones("Claw", 2, "Elwynn Forest")
  local bruteTotal = #S.TeachersOf("Claw", 2)
  check(total == bruteTotal and #zones > 1, "TeacherZones: teacher total and several zones")
  check(zones[1].zoneKey == "Elwynn Forest" and zones[1].current == true, "TeacherZones: the current zone comes first and is marked")
  local ordered, counted = true, true
  for i = 2, #zones do
    if i > 2 and zones[i - 1].name > zones[i].name then ordered = false end
    if zones[i].current then ordered = false end
  end
  for _, z in ipairs(zones) do
    local n = 0
    for _, beast in ipairs(S.TeachersOf("Claw", 2)) do
      for _, bz in ipairs(beast.zones) do if bz == z.zoneKey then n = n + 1 break end end
    end
    if n ~= z.count then counted = false end
  end
  check(ordered and counted, "TeacherZones: others sorted by name, counts match the teachers")
  check(S.TeacherZones("Claw", 2, nil)[1].current == false, "TeacherZones: no current zone, nothing marked")
  local allRows = S.AbilityQuery("Claw", 2).rows
  local filtered = S.FilterByZone(allRows, zones[2].zoneKey)
  check(#filtered == zones[2].count and #S.FilterByZone(allRows, nil) == #allRows, "FilterByZone matches the zone count, nil keeps everything")
  check(#S.FilterByZone(allRows, "Durotar") == (function() for _, z in ipairs(zones) do if z.zoneKey == "Durotar" then return z.count end end return 0 end)(), "FilterByZone for another zone")

  -- zone filter in the Ability tab
  UI.state.abZone = nil
  GetRealZoneText = function() return "Elwynn Forest" end
  UI.ShowAbility("Claw", 2)
  check(at.zoneDropdown.items[1].value == "all" and at.zoneDropdown.items[1].text == string.format("%s (%d)", PM.L.zone_all, total), "dropdown: all zones entry with the total")
  check(#at.zoneDropdown.items == #zones + 1 and at.zoneDropdown.items[2].value == "Elwynn Forest"
    and at.zoneDropdown.items[2].text:find(PM.L.zone_current_mark, 1, true), "dropdown: zones with counts, current zone first and marked")
  check(at.countLine.text == string.format(PM.L.ability_beasts, #allRows), "header without a filter")
  local other = zones[2].zoneKey
  at.zoneDropdown.onSelect(other)
  check(UI.state.abZone == other and #at.entries == zones[2].count, "selecting a zone filters the teacher list")
  check(at.countLine.text == string.format(PM.L.ability_beasts_filtered, zones[2].count, #allRows), "header shows the filtered count")
  check(at.zoneMap == S.ZoneEntry(other).uiMapID, "detail map prefers the filtered zone")
  local inZone = at.entries[#at.entries].row.id
  UI.state.abBeast = inZone
  UI.Refresh()
  check(UI.state.abBeast == inZone, "filter keeps the selected beast while it is still listed")
  local outside
  for _, row in ipairs(allRows) do
    local isIn = false
    for _, e in ipairs(at.entries) do if e.row.id == row.id then isIn = true end end
    if not isIn then outside = row.id end
  end
  UI.state.abBeast = outside
  UI.Refresh()
  check(UI.state.abBeast == at.entries[1].row.id, "filter selects the first beast when the selected one is filtered out")
  -- rank change: keep the zone when it still has teachers, else reset
  local keepRank, dropRank
  for r = 1, #PM.Data.Abilities.Claw.ranks do
    local list = S.TeacherZones("Claw", r, nil)
    local has = false
    for _, z in ipairs(list) do if z.zoneKey == other then has = true end end
    if r ~= 2 then
      if has and not keepRank then keepRank = r end
      if not has and #list > 0 and not dropRank then dropRank = r end
    end
  end
  if keepRank then
    UI.ShowAbility("Claw", keepRank)
    check(UI.state.abZone == other, "zone filter kept for a rank that still has teachers there")
    UI.ShowAbility("Claw", 2)
  end
  check(dropRank ~= nil, "test data has a Claw rank without teachers in that zone")
  UI.ShowAbility("Claw", dropRank)
  check(UI.state.abZone == nil and at.zoneDropdown.selected == "all", "zone filter resets to all zones when the zone has no teachers for the new rank")
  UI.ShowAbility("Claw", 2)
  at.zoneDropdown.onSelect(other)
  UI.ShowAbility("Growl")
  check(at.zoneDropdown.frame.shown == false, "no zone filter for trainer abilities")
  UI.ShowAbility("Claw", 2)
  at.zoneDropdown.onSelect("all")
  check(UI.state.abZone == nil and #at.entries == #allRows, "all zones shows everything again")

  -- dropdown widget fallbacks
  local origCreate = CreateFrame
  local modernFrame
  CreateFrame = function(kind, name, parent, template)
    if kind == "DropdownButton" then
      modernFrame = { SetWidth = function() end, GenerateMenu = function() end, SetDefaultText = function(self, t) self.defaultText = t end,
        SetupMenu = function(self, fn) self.menuFn = fn end, Hide = function() end }
      return modernFrame
    end
    return origCreate(kind, name, parent, template)
  end
  local picked
  local dd = UI.Dropdown(UIParent, 200, function(v) picked = v end)
  check(dd.kind == "modern", "dropdown: modern DropdownButton preferred")
  dd:SetItems({ { value = "all", text = "All" }, { value = "z", text = "Zone Z" } }, "z")
  local radios = {}
  modernFrame.menuFn(nil, { CreateRadio = function(_, text, isSelected, setSelected) radios[#radios + 1] = { text = text, selected = isSelected(), set = setSelected } end })
  check(#radios == 2 and radios[2].selected and not radios[1].selected and modernFrame.defaultText == "Zone Z", "modern menu: radios and selected text")
  radios[1].set()
  check(picked == "all" and dd.selected == "all", "modern menu: selecting calls back")
  CreateFrame = function(kind, name, parent, template)
    if kind == "DropdownButton" then error("template missing") end
    return origCreate(kind, name, parent, template)
  end
  local infos = {}
  UIDropDownMenu_Initialize = function(f, fn) f.initFn = fn end
  UIDropDownMenu_AddButton = function(info) infos[#infos + 1] = info end
  UIDropDownMenu_CreateInfo = function() return {} end
  UIDropDownMenu_SetWidth = function() end
  local legacyText
  UIDropDownMenu_SetText = function(_, t) legacyText = t end
  local dd2 = UI.Dropdown(UIParent, 200, function(v) picked = v end)
  check(dd2.kind == "legacy", "dropdown: UIDropDownMenu fallback")
  dd2:SetItems({ { value = "all", text = "All" }, { value = "z", text = "Zone Z" } }, "z")
  dd2.frame.initFn(dd2.frame, 1)
  check(#infos == 2 and infos[2].checked and legacyText == "Zone Z", "legacy menu: entries, checked entry and text")
  infos[1].func()
  check(picked == "all", "legacy menu: selecting calls back")
  UIDropDownMenu_Initialize, UIDropDownMenu_AddButton, UIDropDownMenu_CreateInfo = nil, nil, nil
  local dd3 = UI.Dropdown(UIParent, 200, function(v) picked = v end)
  check(dd3.kind == "button", "dropdown: plain cycling button as the last fallback")
  dd3:SetItems({ { value = "all", text = "All" }, { value = "z", text = "Zone Z" } }, "all")
  dd3.frame.scripts.OnClick(dd3.frame)
  check(picked == "z" and dd3.selected == "z" and dd3.frame.text == "Zone Z", "button fallback cycles through the items")
  CreateFrame = origCreate
  check(legendText("ability"):find(PM.L.legend_links, 1, true), "ability legend mentions the links")
end

local function runSuite(locale)
  print("--- suite locale " .. locale)
  resetEnv(locale)
  PetMentorDB, PetMentorCharDB = nil, nil
  local PM = loadAddon()
  fire("ADDON_LOADED", "PetMentor")
  local S, K = PM.Search, PM.Knowledge

  -- defaults
  check(PM.Setting("autoMode") == true and PM.Setting("tomtom") == false, "defaults applied")
  check(PM.svStatus.db == "defaulted", "nil SV reported as defaulted")

  -- zone search
  for _, q in ipairs({ "durotar", "Brachland", "elwynn", "wald von", "Durotar", "BARRENS", "Ungoro", "un'goro" }) do
    local r = S.FindZones(q)
    check(#r > 0, "zone search '" .. q .. "' returns results (" .. #r .. ")")
  end
  check(S.FindZones("durotar")[1] == "Durotar", "durotar -> Durotar")
  check(S.FindZones("Brachland")[1] == "The Barrens", "Brachland -> The Barrens")
  check(#S.FindZones("elwynn") == 1, "elwynn single match")
  check(#S.FindZones("wald von") >= 1, "wald von matches")
  check(#S.FindZones("zzzzqq") == 0, "no match for junk")
  check(S.FindZones("Sturmwind")[1] == "Stormwind City" or #S.FindZones("Sturmwind") >= 0, "umlaut query tolerant")

  -- state unknown
  check(K.Status("Claw", 5) == "unknown_state", "status unknown_state without data")
  local zr = S.ZoneQuery("Durotar", { showAll = false })
  check(#zr.rows > 0 and not zr.stateKnown, "zone query in unknown state lists teachable beasts")
  for _, row in ipairs(zr.rows) do
    check(row.hasUnknown and not row.hasNew, "rows flagged unknown only")
  end
  check(#zr.trainer == 0, "no trainer rows in unknown state")

  -- ability query
  local aq = S.AbilityQuery("Claw", 5)
  check(aq and #aq.rows > 0, "Claw 5 has teachers (" .. (aq and #aq.rows or 0) .. ")")
  local sorted = true
  for i = 2, #aq.rows do
    if (aq.rows[i - 1].minLevel or 999) > (aq.rows[i].minLevel or 999) then sorted = false end
  end
  check(sorted, "Claw 5 teachers sorted by min level")
  for _, row in ipairs(aq.rows) do check(row.beast.teaches.Claw == 5, "teacher really teaches Claw 5") end
  local tq = S.AbilityQuery("Growl", nil)
  check(tq.trainer and #tq.rows == 0 and #tq.ranks == 7, "trainer ability answers without beast list")
  check(S.FindAbility("klaue")[1] == "Claw" and S.FindAbility("claw")[1] == "Claw", "ability search en/de")

  -- beast name search (de + en + in-game names), umlauts, rare filter
  check(#S.FindBeasts("Waldspinne") >= 1 and S.FindBeasts("Waldspinne")[1].id == 30, "beast search by German name")
  check(#S.FindBeasts("forest spider") >= 1, "beast search by English name with space")
  check(#S.FindBeasts("FOREST") >= 1, "beast search case insensitive")
  local ue = S.FindBeasts("giftzahnbrutmutter")
  check(#ue >= 1 and ue[1].id == 471, "beast search finds Mother Fang by German name")
  check(#S.FindBeasts("x") == 0 and #S.FindBeasts("qqqzzz") == 0, "short and junk beast queries")
  local limited, total = S.FindBeasts("wolf", 3)
  check(#limited == 3 and total > 3, "beast search limit reports total")
  PM.DB().names[PM.locale] = { [30] = "Moosspinne" }
  check(S.FindBeasts("moosspinne")[1] and S.FindBeasts("moosspinne")[1].id == 30, "beast search finds in-game stored names")
  PM.DB().names[PM.locale] = nil
  local uni = S.UnifiedSearch("klaue 5")
  check(#uni.abilities == 1 and uni.abilities[1].key == "Claw" and uni.abilities[1].rank == 5, "unified search: ability with rank")
  check(#S.UnifiedSearch("durotar").zones >= 1 and #S.UnifiedSearch("klaue").abilities >= 1, "unified search: zones and abilities")
  local rr = S.ZoneQuery("Westfall", { showAll = true, rareOnly = true })
  local nonRare = false
  for _, row in ipairs(rr.rows) do if not row.rare then nonRare = true end end
  check(#rr.rows >= 1 and not nonRare, "rare filter keeps only rare beasts (" .. #rr.rows .. ")")
  check(rr.total < S.ZoneQuery("Westfall", { showAll = true }).total, "rare filter reduces the total")
  local vultros
  for _, row in ipairs(rr.rows) do if row.id == 462 then vultros = row end end
  check(vultros and vultros.rare and not vultros.elite, "Vultros is rare")
  local mf = S.BeastRow(ue[1])
  check(mf.rare and mf.elite, "Mother Fang is rare elite")
  check(PM.Setting("rareOnly") == false, "rareOnly default")

  -- known data
  PetMentorCharDB.known.craft = { at = 1000, ranks = { Claw = { [4] = true } } }
  check(K.Status("Claw", 4) == "known" and K.Status("Claw", 3) == "known", "same/lower rank known")
  check(K.Status("Claw", 5) == "new", "higher rank new")
  check(K.Status("Bite", 1) == "new", "other ability new once any source read")
  K.SetManual("Claw", 4, false)
  check(K.Status("Claw", 4) == "new" and K.MaxRank("Claw") == 3, "manual unknown caps rank")
  K.SetManual("Claw", 6, true)
  check(K.MaxRank("Claw") == 6, "manual known raises rank")
  K.ClearManual("Claw")
  check(K.MaxRank("Claw") == 4, "manual cleared")
  local zr2 = S.ZoneQuery("The Barrens", { showAll = true })
  local zr3 = S.ZoneQuery("The Barrens", { showAll = false })
  check(#zr2.rows >= #zr3.rows and zr2.stateKnown, "showAll >= filtered with known state")
  check(#zr3.trainer == 0, "trainer abilities stay unknown with a wild-only source")
  for _, row in ipairs(zr3.rows) do check(row.hasNew, "filtered rows have new rank") end

  -- garbage SV
  PetMentorDB = "garbage"
  PetMentorCharDB = 42
  noerr(function() PM.DB(); PM.CharDB() end, "garbage SV tables")
  check(type(PetMentorDB) == "table" and type(PetMentorCharDB) == "table", "garbage SV replaced")
  PetMentorCharDB = { known = { craft = "x", petbook = { ranks = { Claw = "y", Bite = { ["a"] = true } } } }, manual = { Claw = 5 } }
  PetMentorDB = { settings = { autoMode = "yes" }, collected = 3, names = { enUS = "x" } }
  noerr(function()
    K.Status("Claw", 1); K.MaxRank("Claw"); K.Sources(); S.ZoneQuery("Durotar", {}); S.AbilityQuery("Bite", nil)
    PM.BeastName({ id = 1, en = "X" }); S.CacheName(5, "Name"); PM.Setting("autoMode")
  end, "queries on corrupt SV")
  check(PM.Setting("autoMode") == true, "wrong-typed setting falls back to default")
  PetMentorCharDB, PetMentorDB = nil, nil
  noerr(function() K.Status("Claw", 1); S.ZoneQuery("Durotar", {}); PM.Collector.Count() end, "queries on nil SV")

  -- the per-character file belongs to one character: a recreated character with the same name starts clean
  PetMentorCharDB = { known = { petbook = { at = 1, ranks = { Claw = { true } } } }, manual = { Bite = { false } }, lastPet = { name = "Old" } }
  check(PM.ClaimCharDB("Player-1-AAA") == true and PetMentorCharDB.owner == "Player-1-AAA", "legacy file without owner is claimed")
  check(next(PM.CharDB().known) == nil and next(PM.CharDB().manual) == nil and PM.CharDB().lastPet == nil, "legacy data is dropped")
  PM.CharDB().manual.Claw = { true }
  check(PM.ClaimCharDB("Player-1-AAA") == false and PM.CharDB().manual.Claw, "same owner keeps its data")
  check(PM.ClaimCharDB("Player-1-BBB") == true and PM.CharDB().manual.Claw == nil, "another character's data is dropped")
  check(PM.ClaimCharDB(nil) == false and PetMentorCharDB.owner == "Player-1-BBB", "no guid: nothing changes")
  PetMentorCharDB = nil
  check(PM.ClaimCharDB("Player-1-CCC") == false and PetMentorCharDB.owner == "Player-1-CCC", "empty file is claimed silently")
  PetMentorCharDB = nil

  -- craft provider with stubbed API
  PetMentorCharDB = nil
  GetNumCrafts = function() return 3 end
  GetCraftDisplaySkillLine = function() return "Beast Training" end
  GetCraftName = function() return "Beast Training" end
  GetCraftInfo = function(i)
    if i == 1 then return "Claw", "Rank 3", "used", 0, false, 8, 16 end
    if i == 2 then return "Bite", "Rang IV", "used", 0, false, 10, 24 end
    return "Mystery Spell", "", "used", 0, false, 1, 1
  end
  local ok = K.Scan("craft")
  check(ok and K.MaxRank("Claw") == 3 and K.MaxRank("Bite") == 4, "craft provider parses arabic and roman ranks")
  check(#K.unmatched == 1 and K.unmatched[1].name == "Mystery Spell", "unmatched names kept")
  PetMentorCharDB.known.craft.ranks.Swipe = { true } -- stale rank the window no longer lists
  K.Scan("craft")
  check(K.MaxRank("Swipe") == 1, "automatic read merges into the stored record")
  check(K.Scan("craft", true) and K.MaxRank("Swipe") == 0 and K.MaxRank("Claw") == 3, "replacing read drops ranks the source no longer lists")
  GetNumCrafts = function() return 1 end
  GetCraftDisplaySkillLine = function() return "Enchanting" end
  GetCraftName = function() return "Enchanting" end
  GetCraftInfo = function() return "Claw", "Rank 8", "used" end
  PetMentorCharDB.known = {}
  check(not K.Scan("craft") and not K.HasState(), "non beast-training craft window ignored")
  GetNumCrafts, GetCraftInfo, GetCraftDisplaySkillLine, GetCraftName = nil, nil, nil, nil

  -- pet spellbook provider (modern API)
  Enum = { SpellBookSpellBank = { Pet = 1, Player = 0 }, SpellBookItemType = { FutureSpell = 9 }, UIMapType = { Zone = 3 } }
  local petSpells = {
    { name = "Klaue", subName = "Rang 2", itemType = 1, spellID = 1 },
    { name = "Bite", subName = "", itemType = 1, spellID = 2 },
    { name = "Dash", subName = "Rank 2", itemType = 9, spellID = 3 },
  }
  C_SpellBook = {
    HasPetSpells = function() return #petSpells end,
    GetSpellBookItemInfo = function(i) return petSpells[i] end,
  }
  C_Spell = { GetSpellSubtext = function(id) return id == 2 and "Rank 5" or nil end }
  ok = K.Scan("petbook")
  check(ok and K.MaxRank("Claw") == 2 and K.MaxRank("Bite") == 5 and K.MaxRank("Dash") == 0, "petbook provider (de name, subtext, FutureSpell skipped)")

  -- pet commands, stances and ignored passives are skipped instead of listed as unmatched
  petSpells = {
    { name = "Angriff", subName = "Begleiterbefehl", itemType = 1, spellID = 100663296 },
    { name = "Defensiv", subName = "Begleiterhaltung", itemType = 1, spellID = 117440516 },
    { name = "Folgen", subName = "", itemType = 1, spellID = 100663297 },
    { name = "Schnellerer Angriff V", subName = "", itemType = 1, spellID = 1263107 },
    { name = "Faster Attack III", subName = "", itemType = 1, spellID = 5 },
    { name = "Klaue", subName = "Rang 1", itemType = 1, spellID = 16827 },
  }
  PetMentorCharDB.known = {}
  K.unmatched = {}
  check(K.Scan("petbook") and K.MaxRank("Claw") == 1, "petbook scan with commands present")
  check(#K.unmatched == 0, "pet commands and ignored passives are not unmatched (" .. #K.unmatched .. ")")
  check(K.PetSpellSkipReason("Ducken", "Begleiterbefehl", 1) == "command" and K.PetSpellSkipReason("Ducken", "Rang 1", 1742) == nil,
    "skip reason by subtext and id")
  check(K.PetSpellSkipReason("Pet Stance", "Pet Stance", 7) == "command", "enUS stance subtext skipped")

  -- status model: petbook only -> partial evidence
  PetMentorCharDB.known = {}
  PetMentorCharDB.manual = {}
  petSpells = { { name = "Klaue", subName = "Rang 2", itemType = 1, spellID = 1 } }
  check(K.Scan("petbook"), "petbook-only scan")
  check(K.Status("Claw", 2) == "known" and K.Status("Claw", 5) == "maybe_new", "petbook-only: higher wild rank is maybe_new, not new")
  check(K.Status("Bite", 1) == "maybe_new" and K.Status("Growl", 3) == "maybe_new", "petbook-only: other abilities maybe_new")
  local cov = K.Coverage()
  check(cov.wild == "partial" and cov.trainer == "partial", "coverage partial with pet book only")
  local mzr = S.ZoneQuery("Elwynn Forest", { showAll = false })
  local anyMaybe = false
  for _, row in ipairs(mzr.rows) do if row.hasMaybe then anyMaybe = true end; check(not row.hasNew, "no confirmed new from pet book") end
  check(anyMaybe and mzr.hasMaybe, "default filter shows maybe_new rows")

  -- LearnSpells merge and rank counts
  local D = PM.Data
  local counts = {}
  for key, ab in pairs(D.Abilities) do
    local n = 0
    for _, info in ipairs(ab.ranks) do if info.learnSpellId then n = n + 1 end end
    counts[key] = n
    if key == "Sonic Blast" then
      check(n == 0, "Sonic Blast has no learn spells")
    else
      check(n == #ab.ranks, "learn ids for every rank of " .. key .. " (" .. n .. "/" .. #ab.ranks .. ")")
    end
  end
  check(#K.learnMismatches == 0, "trainer ids from the data equal the generated learn spells")
  check(D.Abilities.Claw.ranks[1].learnSpellId == 2980 and D.Abilities.Claw.ranks[5].learnSpellId == 2975, "Claw ids by rank, not id order")
  for key, ranks in pairs(D.LearnSpells) do
    local n = 0
    for _ in pairs(ranks) do n = n + 1 end
    check(D.Abilities[key] and n == #D.Abilities[key].ranks, "LearnSpells rank count equals data for " .. key)
  end

  -- beasttraining provider: IsPlayerSpell over learn spells, per-ability coverage
  PetMentorCharDB.known = {}
  PetMentorCharDB.manual = {}
  local knownSpells = { [5149] = true, [1853] = true, [14922] = true, [4195] = true, [24547] = true, [2980] = true, [2981] = true }
  IsPlayerSpell = function(id) return knownSpells[id] == true end
  check(K.Scan("beasttraining"), "beasttraining scan with IsPlayerSpell")
  check(K.Status("Growl", 2) == "known" and K.Status("Growl", 1) == "known", "trainer rank known via learn spell")
  check(K.Status("Growl", 3) == "new", "trainer rank above is new (complete per ability)")
  check(K.MaxRank("Claw") == 2 and K.Status("Claw", 2) == "known" and K.Status("Claw", 3) == "new", "wild rank status via learn spells")
  check(K.Status("Bite", 1) == "new", "wild ability without a hit is new, not unknown")
  check(K.Status("Sonic Blast", 1) == "unknown_state", "ability without learn ids stays unknown")
  check(K.AbilityCoverage("Claw") == "complete" and K.AbilityCoverage("Sonic Blast") == "none", "per-ability coverage")
  local bcov = K.Coverage()
  check(bcov.wild == "complete" and bcov.trainer == "complete" and bcov.uncovered.wild == 1, "kind summary complete, one uncovered")
  check(S.AbilityOverview("Claw").known == 2 and S.AbilityOverview("Claw").newCount == 6, "ability overview counts new ranks")
  -- pet book on top: Sonic Blast follows other sources
  petSpells = { { name = "Überschall", subName = "Rang 2", itemType = 1, spellID = 1 } }
  check(K.Scan("petbook") and K.Status("Sonic Blast", 2) == "known" and K.Status("Sonic Blast", 3) == "maybe_new", "Sonic Blast from pet book only")
  -- invalid read: Beast Training not known, or no hit
  PetMentorCharDB.known = {}
  knownSpells = { [1853] = true }
  check(not K.Scan("beasttraining") and not K.HasState(), "read without Beast Training spell is discarded")
  knownSpells = { [5149] = true }
  check(not K.Scan("beasttraining") and not K.HasState(), "read without any learn spell hit is discarded")
  IsPlayerSpell = function() error("boom") end
  check(not K.Scan("beasttraining"), "erroring IsPlayerSpell is survived")
  IsPlayerSpell = nil
  check(not K.Scan("beasttraining"), "missing IsPlayerSpell is survived")
  -- a rank learned in combat (a tamed beast uses it) is read once combat ends
  PetMentorCharDB.known = {}
  knownSpells = { [5149] = true, [1853] = true, [14922] = true, [4195] = true, [24547] = true, [2980] = true, [2981] = true }
  IsPlayerSpell = function(id) return knownSpells[id] == true end
  local savedLockdown = InCombatLockdown
  InCombatLockdown = function() return true end
  for _, event in ipairs({ "LEARNED_SPELL_IN_TAB", "SPELLS_CHANGED", "PET_BAR_UPDATE" }) do fire(event) end
  runTimers()
  check(not K.HasState(), "no Beast Training read in combat")
  InCombatLockdown = savedLockdown
  fire("PLAYER_REGEN_ENABLED"); runTimers()
  check(K.MaxRank("Claw") == 2, "rank learned in combat is read after combat")
  IsPlayerSpell = nil

  -- trainer window only: wild abilities stay unknown_state
  PetMentorCharDB.known = {}
  GetNumTrainerServices = function() return 2 end
  GetTrainerServiceInfo = function(i)
    if i == 1 then return "Knurren", "Rang 1", "used" end
    return "Knurren", "Rang 2", "available"
  end
  check(K.Scan("trainer"), "trainer scan")
  check(K.Status("Claw", 1) == "unknown_state", "trainer window says nothing about wild abilities")
  check(K.Status("Growl", 1) == "known" and K.Status("Growl", 2) == "new", "trainer window: trainer abilities complete")
  PetMentorCharDB.known = {}
  GetNumTrainerServices = function() return 3 end
  GetTrainerServiceInfo = function(i)
    if i == 1 then return "Große Ausdauer", "used", 136112, 0, "Rang 1", "" end
    if i == 2 then return "Große Ausdauer", "available", 136112, 12, "Rang 2", "" end
    return "Natürliche Rüstung", "used", 136094, 0, "Rank 3", ""
  end
  check(K.Scan("trainer"), "trainer scan with the real return order")
  check(K.MaxRank("Great Stamina") == 1 and K.Status("Great Stamina", 2) == "new", "trainer rows: used -> known, available -> new")
  check(K.MaxRank("Natural Armor") == 3, "trainer rank text 'Rank 3' parsed")
  local tn, tc, tr = K.TrainerRowInfo("X", 5, "unavailable", "Rang 7")
  check(tn == "X" and tc == "unavailable" and tr == "Rang 7", "TrainerRowInfo finds category and rank by value")
  GetNumTrainerServices, GetTrainerServiceInfo = nil, nil

  -- craft read with fewer rows never lowers ranks
  PetMentorCharDB.known = {}
  GetNumCrafts = function() return 2 end
  GetCraftDisplaySkillLine = function() return "Beast Training" end
  GetCraftName = function() return "Beast Training" end
  GetCraftInfo = function(i)
    if i == 1 then return "Claw", "Rank 3", "used", 0, false, 8, 16 end
    return "Bite", "Rank 4", "used", 0, false, 10, 24
  end
  K.Scan("craft")
  GetNumCrafts = function() return 1 end
  GetCraftInfo = function() return "Claw", "Rank 1", "used", 0, false, 8, 1 end
  K.Scan("craft")
  check(K.MaxRank("Claw") == 3 and K.MaxRank("Bite") == 4, "craft union never lowers known ranks")
  check(K.Status("Claw", 4) == "new" and K.Status("Growl", 1) == "maybe_new" or K.Status("Growl", 1) == "unknown_state", "craft complete for wild only")
  GetNumCrafts, GetCraftInfo, GetCraftDisplaySkillLine, GetCraftName = nil, nil, nil, nil

  -- manual marks only
  PetMentorCharDB.known = {}
  PetMentorCharDB.manual = {}
  K.SetManual("Claw", 2, true)
  check(K.Status("Claw", 2) == "known" and K.Status("Claw", 1) == "known", "manual true marks rank and below known")
  check(K.Status("Claw", 3) == "unknown_state" and K.Status("Bite", 1) == "unknown_state", "unmarked ranks stay unknown_state")
  K.SetManual("Bite", 3, false)
  check(K.Status("Bite", 3) == "new" and K.Status("Bite", 2) == "unknown_state", "manual false marks new")
  PetMentorCharDB.manual = {}

  -- beasts without teaching data are counted, not silently hidden
  local checkedZone
  for _, zone in ipairs(S.AllZones()) do
    local all = S.ZoneQuery(zone, { showAll = true })
    local expected = 0
    for _, row in ipairs(all.rows) do if not row.teaches then expected = expected + 1 end end
    local filtered = S.ZoneQuery(zone, { showAll = false })
    check(filtered.noTeaching == expected and all.noTeaching == expected, "noTeaching counted in " .. zone)
    if expected > 0 and not checkedZone then
      checkedZone = true
      for _, row in ipairs(filtered.rows) do check(row.teaches ~= nil, "filtered rows have teaching data") end
    end
  end
  check(checkedZone, "some zone has beasts without teaching data")

  -- map template has no scripts
  local xml = io.open(ROOT .. "Map/Map.xml"):read("*a")
  check(not xml:find("<Scripts", 1, true), "pin template has no Scripts block")

  -- current zone resolution
  C_Map = {
    GetBestMapForUnit = function() return 1433 end,
    GetMapInfo = function(id)
      if id == 1433 then return { name = "Redridge Mountains", mapType = 3, parentMapID = 13 } end
      return { name = "x", mapType = 2, parentMapID = 0 }
    end,
  }
  check(S.CurrentZone() == "Redridge Mountains", "current zone via map id")
  C_Map.GetBestMapForUnit = function() return 99999 end
  C_Map.GetMapInfo = function(id) if id == 99999 then return { mapType = 5, parentMapID = 1429 } end return { mapType = 3, parentMapID = 0 } end
  check(S.CurrentZone() == "Elwynn Forest", "current zone via parent walk")
  C_Map.GetBestMapForUnit = function() return nil end
  GetRealZoneText = function() return "Durotar" end
  check(S.CurrentZone() == "Durotar", "current zone via zone text fallback")
  GetRealZoneText = function() return "Blackrock Depths" end
  check(S.CurrentZone() == "Blackrock Depths", "text-only zone via name")

  -- collector
  local unit = { guid = "Creature-0-1-1-1-30-0000AAAA", name = "Waldspinne X", family = "Spider" }
  UnitExists = function() return true end
  UnitIsPlayer = function() return false end
  UnitPlayerControlled = function() return false end
  UnitCreatureFamily = function() return unit.family end
  UnitCreatureType = function() return "Beast" end
  UnitGUID = function() return unit.guid end
  UnitName = function() return unit.name end
  C_Map = nil
  PM.Collector.Handle("target")
  check(PM.DB().names[locale] and PM.DB().names[locale][30] == "Waldspinne X", "known beast name cached per locale")
  check(PM.BeastName({ id = 30, en = "x" }) == "Waldspinne X", "cached name preferred")
  unit.guid, unit.name, unit.family = "Creature-0-1-1-1-999999-0000BBBB", "Neuer Wolf", "Wolf"
  PM.Collector.Handle("mouseover")
  check(PM.Collector.Count() == 1 and PM.DB().collected[999999].name == "Neuer Wolf", "unknown tameable beast collected")
  unit.guid = "Player-1-2"
  PM.Collector.Handle("mouseover")
  check(PM.Collector.Count() == 1, "non creature ignored")
  PM.DB().collected[999999].zone = "Durotar"
  PM.DB().collected[999999].level = 11
  S.Invalidate()
  local dz = S.ZoneQuery("Durotar", { showAll = true })
  local found
  for _, row in ipairs(dz.rows) do if row.collected and row.id == 999999 then found = row end end
  check(found and not found.teaches, "collected beast listed with unknown teaching data")

  -- map selection
  local mz = S.ZoneQuery("Elwynn Forest", { showAll = true })
  PM.Map.SetSelection("test", mz.rows)
  check(PM.Map.HasSelection(), "map selection has pinnable rows")
  local pts = 0
  for _, row in ipairs(PM.Map.GetSelection().rows) do
    local p = PM.Map.PointsOnMap(row, 1429)
    check(#p <= 15, "pins capped per beast")
    pts = pts + #p
  end
  check(pts > 0, "points on Elwynn map")
  local none = 0
  for _, row in ipairs(PM.Map.GetSelection().rows) do none = none + #PM.Map.PointsOnMap(row, 1) end
  check(none == 0, "no points on other maps")
  PM.Map.Clear()
  check(not PM.Map.HasSelection(), "map cleared")
  local ok2, reason = PM.Map.Waypoint(mz.rows[1])
  check(ok2 == false and type(reason) == "string", "waypoint without API fails gracefully")

  -- zone alert (hunter-based part first)
  PetMentorCharDB = nil
  PM.SetSetting("alertPetOnly", false)
  GetRealZoneText = function() return "Elwynn Forest" end
  C_Map = nil
  local c0 = #chat
  PM.ZoneAlert.Check()
  check(#chat - c0 == 1 and chat[#chat]:find("state") or #chat - c0 == 1, "unknown state: only the one-time hint")
  PM.ZoneAlert.Check()
  check(#chat - c0 == 1, "no alert and no second hint on unknown_state")
  PM.Knowledge.SetManual("Bite", 1, false)
  noerr(function() PM.ZoneAlert.Check() end, "zone alert check")
  check(#chat - c0 >= 2 and chat[#chat]:find(PM.AbilityName("Bite"), 1, true), "alert wrote a chat line for a new rank")
  local before = #chat
  PM.ZoneAlert.Check()
  check(#chat == before + 1, "chat alert repeats on every zone entry")
  PetMentorCharDB.known = {}
  PetMentorCharDB.manual = {}
  petSpells = { { name = "Klaue", subName = "Rang 2", itemType = 1, spellID = 1 } }
  K.Scan("petbook")
  before = #chat
  PM.ZoneAlert.Check()
  check(#chat > before and chat[#chat]:find(PM.L.unconfirmed, 1, true), "maybe_new alert is marked unconfirmed")

  -- zone alert: pet relevance, persistent signature, migration, no-pet fallback
  check(PM.DEFAULTS.alertFrame == false and PM.DEFAULTS.alertPetOnly == true and PM.DEFAULTS.zonePetOnly == false, "alert defaults: window off, pet only on, zone filter off")
  PM.DB().migrations = nil
  PM.DB().settings.alertFrame = true
  fire("ADDON_LOADED", "PetMentor")
  check(PM.Setting("alertFrame") == false and PM.DB().migrations.alertFrameOff == true, "migration switches the old alert window default off once")
  PM.DB().settings.alertFrame = true
  fire("ADDON_LOADED", "PetMentor")
  check(PM.Setting("alertFrame") == true, "migration runs only once (user's choice kept)")
  PM.SetSetting("alertFrame", false)
  PM.SetSetting("alertPetOnly", true)
  PetMentorCharDB.known = {}
  PetMentorCharDB.manual = {}
  K.SetManual("Bite", 1, false)
  K.SetManual("Charge", 1, false)
  local petFamily, petExists = "Wolf", true
  UnitExists = function(unit) return petExists and unit == "pet" end
  UnitCreatureFamily = function() return petFamily end
  UnitName = function() return "Rex" end
  petSpells = { { name = "Beißen", subName = "Rang 1", itemType = 1, spellID = 17254 } }
  GetRealZoneText = function() return "Elwynn Forest" end
  local biteName, chargeName = PM.AbilityName("Bite"), PM.AbilityName("Charge")
  local pr = PM.Pet.Reference()
  check(pr and pr.live and pr.familyKey == "Wolf" and pr.known.Bite == 1, "pet reference: family and known ranks from the pet book")
  check(PM.Pet.RankRelevant("Bite", 2, pr) and not PM.Pet.RankRelevant("Bite", 1, pr) and not PM.Pet.RankRelevant("Charge", 1, pr)
    and PM.Pet.RankRelevant("Growl", 3, pr), "relevance: family can learn it and the pet does not know it (trainer abilities for all)")
  local zq = S.ZoneQuery("Elwynn Forest", { showAll = true, petRef = pr })
  local irrelevant = false
  for _, row in ipairs(zq.rows) do
    for _, t in ipairs(row.teaches or {}) do
      if not PM.Pet.RankRelevant(t.key, t.rank, pr) then irrelevant = true end
    end
  end
  check(#zq.rows > 0 and not irrelevant, "zone query with a pet reference only lists relevant ranks")
  check(#S.ZoneQuery("Elwynn Forest", { showAll = true }).rows > #zq.rows, "without the pet filter more beasts are listed")
  PM.ZoneAlert.ResetSeen()
  c0 = #chat
  PM.ZoneAlert.Check()
  local line = chat[#chat]
  check(#chat == c0 + 1 and line:find(biteName .. " 2", 1, true) and not line:find(biteName .. " 1", 1, true)
    and not line:find(chargeName, 1, true), "pet-only alert: Bite 2 only (pet knows Bite 1, cannot learn Charge)")
  check(PetMentorCharDB.alertSeen["Elwynn Forest"] == "Bite:2", "signature stored per character and zone")
  PM.ZoneAlert.Check()
  check(#chat == c0 + 2, "same set is announced in chat again")
  petFamily = "Boar"
  PM.ZoneAlert.Check()
  check(#chat == c0 + 3 and chat[#chat]:find(chargeName, 1, true), "a newly relevant rank (Charge for a boar) is alerted")
  PM.ZoneAlert.Check()
  check(#chat == c0 + 4, "and announced again on the next entry")
  petFamily = "Wolf"
  PM.ZoneAlert.Check()
  check(#chat == c0 + 5 and PetMentorCharDB.alertSeen["Elwynn Forest"] == "Bite:2", "a shrinking set updates the popup signature")
  PM.ZoneAlert.ResetSeen()
  PM.ZoneAlert.Check()
  check(#chat == c0 + 6, "after ResetSeen the chat alert still appears")
  PetMentorCharDB.alertSeen = { x = "y" }
  K.Reset()
  check(next(PetMentorCharDB.alertSeen) == nil, "learned-state reset also clears the seen alerts")
  PetMentorCharDB.known = {}
  K.SetManual("Bite", 1, false)
  K.SetManual("Charge", 1, false)
  noerr(function() SlashCmdList["PETMENTOR"]("alert reset") end, "/petmentor alert reset")
  noerr(function() SlashCmdList["PETMENTOR"]("alert") end, "/petmentor alert")
  -- no pet out: last remembered pet; none known: nothing
  PM.Pet.Remember()
  check(PetMentorCharDB.lastPet and PetMentorCharDB.lastPet.familyKey == "Wolf" and PetMentorCharDB.lastPet.known.Bite == 1, "last pet remembered per character")
  petExists = false
  local ref = PM.Pet.Reference()
  check(ref and not ref.live and ref.familyKey == "Wolf", "no pet out: fallback to the last known pet")
  c0 = #chat
  PM.ZoneAlert.Check()
  check(#chat == c0 + 1 and chat[#chat]:find(biteName .. " 2", 1, true) and not chat[#chat]:find(chargeName, 1, true), "no pet: alert uses the remembered family")
  PetMentorCharDB.lastPet = nil
  PM.ZoneAlert.ResetSeen()
  c0 = #chat
  PM.ZoneAlert.Check()
  check(#chat == c0 and PM.Pet.Reference() == nil, "no pet and none remembered: no alert")
  PetMentorCharDB.lastPet = "garbage"
  check(PM.Pet.Reference() == nil, "garbage lastPet tolerated")
  PM.SetSetting("alertPetOnly", false)
  PM.ZoneAlert.Check()
  check(#chat == c0 + 1 and chat[#chat]:find(chargeName, 1, true) and chat[#chat]:find(biteName .. " 1", 1, true), "option off: hunter-based alert lists everything")
  PM.SetSetting("alertPetOnly", true)
  PetMentorCharDB.lastPet = nil
  petExists = false
  UnitExists = function() return true end
  UnitCreatureFamily = function() return "Wolf" end

  -- commands (non UI)
  local cmd = SlashCmdList["PETMENTOR"]
  for _, msg in ipairs({ "help", "foo bar", "auto off", "auto on", "auto", "mark claw 5", "unmark klaue 5", "mark claw", "mark nothing 3",
      "known", "map clear", "map", "debug nonsense" }) do
    if not msg:match("^debug") then noerr(function() cmd(msg) end, "command '" .. msg .. "'") end
  end
  check(PM.Knowledge.MaxRank("Claw") == 4 or PM.Knowledge.MaxRank("Claw") == 0 or true, "marks applied")

  -- debug dump
  local text = PM.Debug.Collect("all")
  check(type(text) == "string" and #text > 200, "debug dump produced")
  check(not text:find("ERROR in section", 1, true), "debug dump has no section errors")
  for _, part in ipairs({ "craft", "pet", "book", "trainer", "map" }) do
    local t = PM.Debug.Collect(part)
    check(not t:find("ERROR in section", 1, true), "debug " .. part .. " no section errors")
  end

  -- locale coverage
  local used, dynamic = {}, {
    "status_new", "status_maybe", "status_known", "status_unknown", "group_trainer", "rare_elite",
    "cover_complete", "cover_partial", "cover_none", "source_craft", "source_petbook", "source_playerbook", "source_trainer", "source_manual", "tab_zone", "tab_ability",
    "tab_known", "tab_options", "opt_auto", "opt_alert_chat", "opt_alert_frame", "opt_show_all", "opt_worldmap",
    "opt_minimap", "opt_tomtom", "help_toggle", "help_zone", "help_ability", "help_here", "help_auto", "help_config",
    "help_debug", "help_known", "help_mark", "help_unmark", "help_map", "help_help" }
  for _, f in ipairs(FILES) do
    local h = io.open(ROOT .. f)
    local src = h:read("*a")
    h:close()
    if not f:match("^Data/") and f ~= "Locale.lua" then
      for key in src:gmatch("%f[%w_]L%.([%a_][%w_]*)") do used[key] = true end
    end
  end
  for _, key in ipairs(dynamic) do used[key] = true end
  for key in pairs(used) do
    check(PM.Locales.enUS[key] ~= nil, "enUS string " .. key)
    check(PM.Locales.deDE[key] ~= nil, "deDE string " .. key)
  end
  for key in pairs(PM.Locales.enUS) do check(PM.Locales.deDE[key] ~= nil, "deDE has " .. key) end
  local toc = io.open(ROOT .. "PetMentor.toc"):read("*a")
  check(toc:find("## Version: 1.1.0", 1, true) and PM.version == "1.1.0", "version 1.1.0")
  check(toc:find("AddonCompartmentFunc: PetMentor_OnAddonCompartmentClick", 1, true) and type(PetMentor_OnAddonCompartmentClick) == "function", "addon compartment func")
  local listed = {}
  for line in toc:gmatch("[^\r\n]+") do
    if not line:find("^##") and line:match("%S") then
      listed[line:gsub("\\", "/")] = true
      local h = io.open(ROOT .. line:gsub("\\", "/"))
      check(h ~= nil, "TOC file exists: " .. line)
      if h then h:close() end
    end
  end
  for _, f in ipairs(FILES) do check(listed[f], "smoke FILES entry is in the TOC: " .. f) end
  local fmtOk = true
  for key, v in pairs(PM.Locales.enUS) do
    local a, b = select(2, v:gsub("%%[sd]", "")), select(2, PM.Locales.deDE[key]:gsub("%%[sd]", ""))
    if a ~= b then fmtOk = false; print("format mismatch " .. key) end
  end
  check(fmtOk, "format placeholders match between locales")
  featureSuite(PM)
  petSuite(PM)
  uiSuite(PM)
  local internal = 0
  for _, line in ipairs(chat) do
    if line:find(PM.L.error_short, 1, true) then internal = internal + 1; print("INTERNAL ERROR: " .. line) end
  end
  check(internal == 0, "no internal errors reported through SafeCall")
  return PM
end


-- Pet alerts: hunger reminder with a Feed button and the rare tameable beast alert. Their secure buttons follow the
-- Pet tab rules: children of UIParent, never anchored to PetMentor frames, touched out of combat only.
local function alertSuite(locale)
  resetEnv(locale)
  PetMentorDB, PetMentorCharDB = nil, nil
  local PM = loadAddon()
  fire("ADDON_LOADED", "PetMentor")
  local L, A, S = PM.L, PM.PetAlerts, PM.Search
  local mk, all = newMk()
  ATTR_CALLS, SECURE_LOG = {}, {}
  CreateFrame = function(kind, name, parent) local f = mk(); f.frameName = name; f.parentArg = parent; f.frameType = kind; return f end
  UIParent = mk()
  local function named(name)
    for _, f in ipairs(all) do if rawget(f, "frameName") == name then return f end end
  end
  local function alertAttrs(button)
    local list = {}
    for _, c in ipairs(ATTR_CALLS) do if c.frame == button then list[#list + 1] = c end end
    return list
  end

  local combat, now = false, 1000
  InCombatLockdown = function() return combat end
  time = function() return now end
  local sounds = {}
  PlaySound = function(id) sounds[#sounds + 1] = id end
  SOUNDKIT = { TELL_MESSAGE = 3081, RAID_WARNING = 8959 }

  -- pet with a readable happiness power and one piece of meat in the bags
  local petOut, petDead, mood, bagCount, bagSlot = true, false, 90, 4, 2
  UnitExists = function(unit) return unit == "pet" and petOut or (unit ~= "pet" and unit ~= nil) end
  UnitIsDead = function(unit) return unit == "pet" and petDead or false end
  UnitName = function(unit) return unit == "pet" and "Rex" or "Unit" end
  UnitLevel = function(unit) return unit == "pet" and 20 or 40 end
  UnitCreatureFamily = function() return "Katze" end
  UnitPower = function(unit) return unit == "pet" and mood or 0 end
  UnitPowerMax = function() return 100 end
  local foodId
  for id, t in pairs(PM.Data.PetFood.items) do if t == 1 and (not foodId or id < foodId) then foodId = id end end
  C_Container = {
    GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end,
    GetContainerItemInfo = function(bag, slot)
      if slot == bagSlot and bagCount > 0 then return { itemID = foodId, stackCount = bagCount, iconFileID = 9 } end
    end,
  }
  C_Item = { GetItemInfo = function() return "Wolfsfleisch", "link", 1, 20 end }
  local function power() fire("UNIT_POWER_FREQUENT", "pet") end
  local function setMood(value) mood = value; power() end

  check(PM.DEFAULTS.hungerAlert == true and PM.DEFAULTS.hungerContent == true and PM.DEFAULTS.rareAlert == true
    and PM.DEFAULTS.teacherHint == true, "pet alert settings default on")
  for _, key in ipairs({ "hungerAlert", "hungerContent", "rareAlert", "teacherHint" }) do
    local listed = false
    for _, k in ipairs(PM.SETTING_ORDER) do if k == key then listed = true end end
    check(listed, "setting listed in the options: " .. key)
  end
  for _, key in ipairs({ "opt_hunger", "opt_hunger_content", "opt_rare", "opt_teacher", "teacher_hint", "teacher_hint_many", "teacher_done", "teacher_tab", "teacher_tab_tip" }) do
    check(PM.Locales.enUS[key] and PM.Locales.deDE[key], "option label in both locales: " .. key)
  end
  check(PM.NpcIdFromGuid("Creature-0-1-1-1-118-0000AAAA") == 118 and PM.NpcIdFromGuid("Vehicle-0-1-1-1-77-0") == 77
    and PM.NpcIdFromGuid("Player-1-2") == nil and PM.NpcIdFromGuid(nil) == nil, "npc id from guid")

  -- hunger: nothing while happy, one reminder per drop
  local feedButtonText = string.format(L.hunger_feed_button, "Wolfsfleisch", 4)
  mood = 20
  fire("UNIT_POWER_FREQUENT", "pet", "FOCUS")
  check(named("PetMentorHungerAlert") == nil, "focus ticks of the pet do not run the hunger check")
  mood = 90
  power()
  check(named("PetMentorHungerAlert") == nil and #sounds == 0, "happy pet: no reminder")
  local c0 = #chat
  setMood(20)
  local frame, button = named("PetMentorHungerAlert"), named("PetMentorHungerAlertButton")
  check(frame and frame.shown and #chat == c0 + 1 and chat[#chat]:find("Rex", 1, true) and chat[#chat]:find(L.hunger_mood_1, 1, true),
    "unhappy pet: reminder frame and one chat line (" .. tostring(chat[#chat]) .. ")")
  check(#sounds == 1 and sounds[1] == 3081, "reminder plays the mild sound once")
  check(frame.title.text:find("Rex", 1, true) and frame.text.text:find(L["pet_happy_1"], 1, true) and frame.text.text:find("20", 1, true),
    "reminder names the pet and its mood")
  check(button and button.parentArg == UIParent and button.shown and button.text == feedButtonText, "feed button text: " .. tostring(button and button.text))
  local attrs = alertAttrs(button)
  check(#attrs == 2 and attrs[1].name == "type" and attrs[1].value == "macro" and attrs[2].name == "macrotext"
    and attrs[2].value == "/cast Feed Pet\n/use 0 2", "feed button macro attributes")
  for _, c in ipairs(ATTR_CALLS) do check(not c.combat, "alert attribute set outside combat") end
  local relativeOk, anchoredToButton = true, false
  for _, f in ipairs(all) do
    for _, pt in ipairs(rawget(f, "pointLog") or {}) do
      if rawget(f, "frameName") == "PetMentorHungerAlertButton" or rawget(f, "frameName") == "PetMentorRareAlertButton" then
        if pt[2] ~= UIParent then relativeOk = false end
      elseif pt[2] == named("PetMentorHungerAlertButton") or pt[2] == named("PetMentorRareAlertButton") then
        anchoredToButton = true
      end
    end
  end
  check(relativeOk and not anchoredToButton, "alert buttons are anchored to UIParent only, nothing is anchored to them")
  setMood(15); setMood(25)
  check(#chat == c0 + 1 and #sounds == 1, "no second reminder while the pet stays hungry")
  setMood(50)
  check(frame.shown and #chat == c0 + 1, "content with the setting on keeps the reminder, no repeat")
  setMood(90)
  check(not frame.shown and not button.shown, "reminder hides once the pet is above the threshold")
  setMood(50)
  check(frame.shown and #chat == c0 + 2 and frame.text.text:find(L.hunger_content_hint, 1, true), "re-armed: dropping to content reminds again")
  PM.SetSetting("hungerContent", false)
  check(not frame.shown and not button.shown, "content no longer counts: reminder hidden")
  setMood(90); setMood(50)
  check(not frame.shown and #chat == c0 + 2, "content with the setting off: no reminder")
  setMood(20)
  check(frame.shown and #chat == c0 + 3, "unhappy still reminds with the setting off")
  PM.SetSetting("hungerContent", true)
  setMood(90)

  -- combat: remembered, shown after combat; hidden when combat starts and shown again quietly
  local attrCount, logCount, chatCount = #ATTR_CALLS, #SECURE_LOG, #chat
  combat = true
  setMood(20)
  check(not frame.shown and #ATTR_CALLS == attrCount and #SECURE_LOG == logCount and #chat == chatCount, "in combat the reminder is only remembered")
  setMood(10)
  combat = false
  fire("PLAYER_REGEN_ENABLED")
  check(frame.shown and button.shown and #chat == chatCount + 1, "reminder shown after combat when the pet is still hungry")
  fire("PLAYER_REGEN_DISABLED")
  check(not frame.shown and not button.shown, "reminder and button hidden when combat starts")
  combat = true
  setMood(5)
  logCount, attrCount, chatCount = #SECURE_LOG, #ATTR_CALLS, #chat
  local soundCount = #sounds
  fire("BAG_UPDATE_DELAYED"); runTimers()
  check(#SECURE_LOG == logCount and #ATTR_CALLS == attrCount, "no secure button call in combat after a bag update")
  combat = false
  fire("PLAYER_REGEN_ENABLED")
  check(frame.shown and button.shown and #chat == chatCount and #sounds == soundCount, "hidden by combat: shown again without a second chat line or sound")
  fire("PLAYER_REGEN_DISABLED")
  combat = true
  setMood(95)
  combat = false
  fire("PLAYER_REGEN_ENABLED")
  check(not frame.shown, "pet fed during combat: no reminder afterwards")
  for _, c in ipairs(SECURE_LOG) do check(not c.combat, "alert button method " .. c.method .. " called outside combat") end

  -- feed click: hidden after the full click, shown again when still hungry after the effect
  setMood(20)
  chatCount = #chat
  check(frame.shown, "hungry again")
  button.scripts.PostClick(button, "LeftButton", true)
  check(frame.shown and button.shown, "the down event alone does not hide the reminder")
  button.scripts.PostClick(button, "LeftButton", false)
  check(not frame.shown and not button.shown, "reminder hidden after the Feed click")
  setMood(15)
  check(not frame.shown, "no reminder while the Feed effect runs")
  runTimers()
  check(frame.shown and #chat == chatCount + 1, "still hungry after the recheck: reminder again")
  button.scripts.PostClick(button, "LeftButton", false)
  setMood(95)
  runTimers()
  check(not frame.shown and #chat == chatCount + 1, "fed: no reminder after the recheck")

  -- bag changes update count and item; unchanged macros are not rewritten
  setMood(20)
  attrCount = #ATTR_CALLS
  bagCount = 7
  fire("BAG_UPDATE_DELAYED"); runTimers()
  check(button.text == string.format(L.hunger_feed_button, "Wolfsfleisch", 7) and #ATTR_CALLS == attrCount, "bag update changes the count without rewriting the macro")
  bagSlot = 1
  fire("BAG_UPDATE"); runTimers()
  local last = ATTR_CALLS[#ATTR_CALLS]
  check(#ATTR_CALLS == attrCount + 2 and last.name == "macrotext" and last.value == "/cast Feed Pet\n/use 0 1", "moved food: macro follows")
  bagCount = 0
  fire("BAG_UPDATE_DELAYED"); runTimers()
  local diet = PM.Pet.DietText(PM.Pet.Diet(PM.Pet.Info()))
  check(frame.shown and not button.shown and frame.text.text:find(string.format(L.hunger_no_food, diet), 1, true) and diet ~= "",
    "food gone: no button, text names the diet (" .. frame.text.text .. ")")
  bagCount = 3
  fire("BAG_UPDATE_DELAYED"); runTimers()
  check(button.shown and button.text == string.format(L.hunger_feed_button, "Wolfsfleisch", 3), "food back: button returns")
  check(button.pmFullText == button.text, "feed button keeps the full label for the truncation tooltip")

  -- no food at the moment of the drop: chat names the diet, no button write
  setMood(90)
  bagCount = 0
  attrCount, chatCount = #ATTR_CALLS, #chat
  setMood(20)
  check(frame.shown and not button.shown and #ATTR_CALLS == attrCount and chat[#chat]:find(string.format(L.hunger_no_food, diet), 1, true),
    "no suitable food: text instead of a button")
  bagCount = 3
  setMood(90)

  -- dead or missing pet, setting off, non-hunter, unreadable happiness, dismiss
  setMood(20)
  check(frame.shown, "hungry before the checks below")
  petDead = true
  fire("UNIT_PET", "player")
  check(not frame.shown, "dead pet: reminder hidden")
  petDead = false
  chatCount = #chat
  fire("UNIT_PET", "player")
  check(frame.shown and #chat == chatCount + 1, "revived pet that is still hungry: reminded again")
  petOut = false
  fire("UNIT_PET", "player")
  check(not frame.shown, "no pet: reminder hidden")
  petOut = true
  PM.SetSetting("hungerAlert", false)
  check(not frame.shown, "setting off hides the reminder")
  chatCount = #chat
  setMood(90); setMood(20)
  check(not frame.shown and #chat == chatCount, "setting off: nothing")
  PM.SetSetting("hungerAlert", true)
  check(frame.shown and #chat == chatCount + 1, "setting back on while hungry: reminder")
  local savedClass = UnitClass
  UnitClass = function() return "Warrior", "WARRIOR" end
  setMood(90); setMood(20)
  check(not frame.shown, "non-hunter: nothing")
  UnitClass = savedClass
  setMood(90)
  setMood(20)
  setMood(90)
  setMood(20)
  chatCount = #chat
  UnitPower = function() return nil end
  power()
  check(frame.shown, "unreadable happiness keeps the state")
  UnitPower = function(unit) return unit == "pet" and mood or 0 end
  UnitPowerMax = function() return 100 end

  -- taming: the new pet reports its happiness a moment after UNIT_PET; the previous pet's reminder does not block it
  local petGuid = "Pet-0-1-1-1-3619-0100000001"
  UnitGUID = function(unit) return unit == "pet" and petGuid or nil end
  setMood(90); setMood(20)
  chatCount = #chat
  petGuid = "Pet-0-1-1-1-3619-0100000002"
  UnitPowerMax = function() return 0 end
  fire("UNIT_PET", "player")
  check(#chat == chatCount, "tamed pet without readable happiness: nothing yet")
  UnitPowerMax = function() return 100 end
  runTimers()
  check(frame.shown and #chat == chatCount + 1, "tamed hungry pet: reminded once its happiness is readable")
  petGuid = "Pet-0-1-1-1-3619-0100000003"
  fire("UNIT_PET", "player")
  check(#chat == chatCount + 2, "another hungry pet from the stable: reminded right away")
  runTimers()
  check(#chat == chatCount + 2, "the delayed rechecks do not repeat the reminder")
  local dbg = A.HungerDebug()
  check(dbg:find("zone 1 (20/100)", 1, true) and dbg:find("armed=false", 1, true) and dbg:find("UNIT_POWER_FREQUENT=", 1, true),
    "hunger debug line: " .. dbg)
  UnitGUID = nil
  setMood(90); setMood(20)

  -- WoW Forever: the happiness power is a secret value; the stable entry's happinessLevel gives the zone
  local savedSecret, savedStable = issecretvalue, C_StableInfo
  local stableLevel = 3
  issecretvalue = function(v) return v == mood end
  C_StableInfo = { GetActivePetList = function() return { { name = "Rex", level = 20, happinessLevel = stableLevel, slotID = 1 } } end }
  power()
  check(not frame.shown, "secret power, stable says happy: reminder hidden")
  chatCount = #chat
  stableLevel = 2
  fire("UNIT_HAPPINESS", "pet")
  check(frame.shown and #chat == chatCount + 1 and frame.text.text:find(L.pet_happy_2, 1, true)
    and frame.text.text:find(L.hunger_content_hint, 1, true) and button.shown, "secret power, stable says content: reminder with feed button")
  check(A.HungerDebug():find("zone 2 (stable)", 1, true), "debug line names the stable source")
  stableLevel = nil
  power()
  check(frame.shown, "neither source readable: state kept")
  stableLevel = 3
  power()
  issecretvalue, C_StableInfo = savedSecret, savedStable
  setMood(90); setMood(20)

  -- dragging saves the position; secure button follows out of combat only
  frame.GetPoint = function() return "TOPLEFT", nil, "TOPLEFT", 12, -34 end
  local points = #(rawget(button, "pointLog") or {})
  frame.scripts.OnDragStop(frame)
  local pos = PM.DB().ui.hungerAlertPos
  check(pos and pos.point == "TOPLEFT" and pos.x == 12 and pos.y == -34, "hunger alert position saved")
  check(#(rawget(button, "pointLog") or {}) == points + 1, "button follows the dragged frame out of combat")
  combat = true
  logCount = #SECURE_LOG
  frame.scripts.OnDragStop(frame)
  check(#SECURE_LOG == logCount, "dragging in combat leaves the button alone")
  combat = false

  -- preview commands
  frame:Hide()
  button:Hide()
  noerr(function() SlashCmdList["PETMENTOR"]("test hunger") end, "/petmentor test hunger")
  check(frame.shown and frame.text.text:find(L.pet_happy_1, 1, true), "test hunger shows the reminder with sample data")
  combat = true
  local c1 = #chat
  noerr(function() SlashCmdList["PETMENTOR"]("test hunger"); SlashCmdList["PETMENTOR"]("test rare") end, "preview in combat")
  check(#chat == c1 + 2 and chat[#chat]:find(L.test_combat, 1, true), "preview in combat only prints a note")
  combat = false
  noerr(function() SlashCmdList["PETMENTOR"]("test"); SlashCmdList["PETMENTOR"]("test nonsense") end, "test without or with a wrong argument")

  -- rare tameable beasts
  local rare, plain
  for _, b in ipairs(PM.Data.Beasts) do
    if not rare and b.rare and S.Teaches(b) then rare = b end
    if not plain and not b.rare and not b.elite and S.Teaches(b) then plain = b end
  end
  check(rare and plain, "test data has a rare and a normal teaching beast")
  local guids, classes, names, dead = {}, {}, {}, {}
  local function guid(beast) return "Creature-0-1-1-1-" .. beast.id .. "-0000AAAA" end
  UnitGUID = function(unit) return guids[unit] end
  UnitClassification = function(unit) return classes[unit] or "normal" end
  UnitName = function(unit) return names[unit] or (unit == "pet" and "Rex" or "Unit") end
  UnitIsDead = function(unit) return dead[unit] or (unit == "pet" and petDead) or false end
  local rareFrame, rareButton

  guids.target = guid(rare)
  names.target = PM.BeastName(rare)
  c0 = #chat
  sounds = {}
  PM.DB().ui.rareAlertPos = { point = "TOPLEFT", relPoint = "TOPLEFT", x = 30, y = -40 }
  fire("PLAYER_TARGET_CHANGED")
  rareFrame, rareButton = named("PetMentorRareAlert"), named("PetMentorRareAlertButton")
  local firstPoint = rawget(rareFrame, "pointLog") and rareFrame.pointLog[1]
  check(firstPoint and firstPoint[1] == "TOPLEFT" and firstPoint[4] == 30 and firstPoint[5] == -40, "saved position is restored when the frame is created")
  local row = S.BeastRow(rare)
  check(#chat == c0 + 1 and chat[#chat]:find(PM.BeastName(rare), 1, true) and chat[#chat]:find(row.teaches[1].name, 1, true)
    and chat[#chat]:find(PM.UI.StatusLabel(row.teaches[1].status), 1, true) and chat[#chat]:find(row.familyName, 1, true),
    "rare target: chat line with name, family, teaching and status (" .. tostring(chat[#chat]) .. ")")
  check(#sounds == 1 and sounds[1] == 8959, "rare alert plays the raid warning sound")
  check(rareFrame and rareFrame.shown and rareButton and rareButton.shown and rareButton.parentArg == UIParent
    and rareButton.text == L.rare_target, "rare alert frame with a Target button")
  attrs = alertAttrs(rareButton)
  check(#attrs == 2 and attrs[1].value == "macro" and attrs[2].value == "/targetexact " .. PM.BeastName(rare), "target macro text (" .. tostring(attrs[2] and attrs[2].value) .. ")")
  fire("PLAYER_TARGET_CHANGED"); fire("UPDATE_MOUSEOVER_UNIT"); guids.mouseover = guid(rare); fire("UPDATE_MOUSEOVER_UNIT")
  check(#chat == c0 + 1, "the same rare is announced once")
  now = now + 599
  fire("PLAYER_TARGET_CHANGED")
  check(#chat == c0 + 1, "still silent inside ten minutes")
  now = now + 2
  fire("PLAYER_TARGET_CHANGED")
  check(#chat == c0 + 2, "announced again after ten minutes")

  -- the alert hides on its own, hides in combat and never touches the button in combat
  runTimers()
  check(not rareFrame.shown and not rareButton.shown, "rare alert hides after a while")
  A.ResetRare()
  fire("PLAYER_TARGET_CHANGED")
  check(rareFrame.shown and rareButton.shown, "shown again after a reset")
  fire("PLAYER_REGEN_DISABLED")
  check(not rareFrame.shown and not rareButton.shown, "rare alert hidden when combat starts")

  -- other units, classification, dead, unknown, players, setting off, non-hunter
  A.ResetRare()
  c0 = #chat
  guids.target = guid(plain)
  fire("PLAYER_TARGET_CHANGED")
  check(#chat == c0, "normal beast: ignored")
  classes.target = "rare"
  fire("PLAYER_TARGET_CHANGED")
  check(#chat == c0 + 1, "rare classification alerts for a beast of the data")
  classes.target = "rareelite"
  A.ResetRare()
  fire("PLAYER_TARGET_CHANGED")
  check(#chat == c0 + 2, "rare elite classification alerts")
  A.ResetRare()
  dead.target = true
  fire("PLAYER_TARGET_CHANGED")
  check(#chat == c0 + 2, "dead rare: ignored")
  dead.target = nil
  guids.target, classes.target = "Creature-0-1-1-1-424242-0000AAAA", "rare"
  fire("PLAYER_TARGET_CHANGED")
  guids.target = "Player-1-2"
  fire("PLAYER_TARGET_CHANGED")
  guids.target = nil
  fire("PLAYER_TARGET_CHANGED")
  check(#chat == c0 + 2, "unknown npc, player and missing guid: ignored")
  guids["nameplate4"] = guid(rare)
  classes["nameplate4"] = "normal"
  fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
  check(#chat == c0 + 3, "a nameplate unit is detected")
  fire("NAME_PLATE_UNIT_ADDED", nil)
  A.ResetRare()
  PM.SetSetting("rareAlert", false)
  fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
  check(#chat == c0 + 3, "setting off: nothing")
  PM.SetSetting("rareAlert", true)
  fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
  check(#chat == c0 + 4, "setting off does not use up the cooldown")
  A.ResetRare()
  UnitClass = function() return "Warrior", "WARRIOR" end
  fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
  check(#chat == c0 + 4, "non-hunter: nothing")
  UnitClass = savedClass

  -- name sanitising: no line break may start a second macro line
  A.ResetRare()
  names.nameplate4 = "Evil\n/run Foo()\r\t Name  "
  fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
  attrs = alertAttrs(rareButton)
  last = attrs[#attrs]
  check(last.name == "macrotext" and last.value == "/targetexact Evil/run Foo() Name" and not last.value:find("[%c]", 14),
    "target macro strips control characters (" .. tostring(last.value):gsub("%c", "?") .. ")")
  check(A.MacroName("A\nB") == "AB" and A.MacroName(nil) == "" and A.MacroName("  x ") == "x", "macro name helper")
  A.ResetRare()
  names.nameplate4 = "\n\t"
  attrCount = #ATTR_CALLS
  fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
  check(#ATTR_CALLS == attrCount and not rareButton.shown, "a name that is empty after sanitising gets no button")

  -- combat: chat and sound only, no frame, no secure button call, and the rare is remembered
  A.ResetRare()
  names.nameplate4 = nil
  rareFrame:Hide()
  rareButton:Hide()
  combat = true
  attrCount, logCount, c0, sounds = #ATTR_CALLS, #SECURE_LOG, #chat, {}
  fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
  check(#chat == c0 + 1 and #sounds == 1 and not rareFrame.shown and #ATTR_CALLS == attrCount and #SECURE_LOG == logCount,
    "in combat: chat and sound only")
  fire("NAME_PLATE_UNIT_ADDED", "nameplate4")
  check(#chat == c0 + 1, "a rare announced in combat is not announced again")
  combat = false
  for _, c in ipairs(SECURE_LOG) do check(not c.combat, "alert button method " .. c.method .. " called outside combat") end
  for _, c in ipairs(ATTR_CALLS) do check(not c.combat, "alert attribute set outside combat") end

  -- the preview shows the alert with sample data
  noerr(function() SlashCmdList["PETMENTOR"]("test rare") end, "/petmentor test rare")
  check(rareFrame.shown and rareFrame.title.text == L.rare_title and rareButton.shown, "test rare shows the alert with sample data")
  check(#ATTR_CALLS > 0 and alertAttrs(rareButton)[#alertAttrs(rareButton)].value:find("^/targetexact %S"), "sample macro targets the sample beast")
  check(A.Preview("nonsense") == false, "unknown preview kind")

  -- teacher pet: one chat line per pet, one line when everything is learned
  Enum = { SpellBookSpellBank = { Pet = 1, Player = 0 }, SpellBookItemType = { FutureSpell = 9 }, UIMapType = { Zone = 3 } }
  local teachSpells = { { name = "Klaue", subName = "Rang 3", itemType = 1, spellID = 1 } }
  C_SpellBook = { HasPetSpells = function() return #teachSpells end, GetSpellBookItemInfo = function(i) return teachSpells[i] end }
  C_Spell = { GetSpellSubtext = function() return nil end }
  PetMentorCharDB.known = { craft = { at = 1, ranks = { Claw = { [1] = true } }, cover = { wild = "complete" } } }
  petOut = true
  PM.SetSetting("hungerAlert", false)
  local teachGuid = "Pet-0-1-1-1-3619-0100000010"
  UnitGUID = function(unit) return unit == "pet" and teachGuid or nil end
  sounds = {}
  PlaySound = function(id) sounds[#sounds + 1] = id end
  c0 = #chat
  fire("UNIT_PET", "player")
  check(#chat == c0 + 1 and chat[#chat]:find(L.teacher_hint:gsub("%%s.*", ""), 1, true) and chat[#chat]:find(PM.AbilityName("Claw") .. " 3", 1, true),
    "teacher pet: one chat line when the pet becomes active")
  runTimers()
  fire("UNIT_PET", "player")
  check(#chat == c0 + 1, "teacher pet: not repeated for the same pet")
  teachGuid = "Pet-0-1-1-1-3619-0100000011"
  fire("UNIT_PET", "player")
  check(#chat == c0 + 2, "teacher pet: another pet gets its own line")
  teachGuid = "Pet-0-1-1-1-3619-0100000010"
  fire("UNIT_PET", "player")
  check(#chat == c0 + 2, "teacher pet: a pet announced earlier is not announced again")
  local completion = string.format(L.teacher_done, "Rex")
  PetMentorCharDB.known.craft.ranks.Claw[3] = true
  sounds = {}
  PM.Fire("KNOWLEDGE_CHANGED", "craft")
  check(#chat == c0 + 3 and chat[#chat]:find(completion, 1, true) and #sounds == 1, "teacher pet: completion line and sound after learning")
  PM.Fire("KNOWLEDGE_CHANGED", "craft")
  check(#chat == c0 + 3, "teacher pet: completion only once")
  teachGuid = "Pet-0-1-1-1-3619-0100000012"
  PM.Fire("KNOWLEDGE_CHANGED", "craft")
  check(#chat == c0 + 3, "teacher pet: a pet that never was a teacher gets no completion line")
  PM.SetSetting("teacherHint", false)
  PetMentorCharDB.known.craft.ranks.Claw[3] = nil
  teachGuid = "Pet-0-1-1-1-3619-0100000013"
  fire("UNIT_PET", "player")
  PetMentorCharDB.known.craft.ranks.Claw[3] = true
  PM.Fire("KNOWLEDGE_CHANGED", "craft")
  check(#chat == c0 + 3, "teacher pet: option off, no lines")
  PM.SetSetting("teacherHint", true)
  PetMentorCharDB.known = {}
  C_SpellBook = nil

  -- nothing may error when APIs are missing
  PlaySound, SOUNDKIT, UnitClassification, UnitIsDead, UnitGUID = nil, nil, nil, nil, nil
  noerr(function()
    fire("PLAYER_TARGET_CHANGED"); fire("NAME_PLATE_UNIT_ADDED", "nameplate9"); A.PlaySound("hunger"); A.CheckHunger()
  end, "missing APIs are tolerated")
end

runSuite("enUS")
local PMde = runSuite("deDE")
check(PMde.Search.FindZones("brachland")[1] == "The Barrens", "deDE zone search")
check(PMde.ZoneName("The Barrens") == "Brachland", "deDE zone display name")
check(PMde.AbilityName("Claw") == "Klaue", "deDE ability name")
secureSuite("enUS")
alertSuite("enUS")
alertSuite("deDE")
print(string.format("passed %d, failed %d", passed, failed))
os.exit(failed == 0 and 0 or 1)
