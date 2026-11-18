-- PetMentor - Key binding names and the functions Bindings.xml calls. Opening our own (non-protected) window is safe in
-- combat; the secure overlays are not touched here.
-- Copyright (C) 2026 PetMentor contributors. GPL-3.0, see LICENSE.
local _, PM = ...
local L = PM.L

BINDING_HEADER_PETMENTOR = "PetMentor" -- also the category name: Bindings.xml uses category="BINDING_HEADER_PETMENTOR"
BINDING_NAME_PETMENTOR_TOGGLE = L.binding_toggle
BINDING_NAME_PETMENTOR_PET = L.binding_pet

-- Shows the window on this tab, or hides it when it is already showing that tab (any tab when tab is nil).
local function toggle(tab, openTab)
  local UI = PM.UI
  if UI.IsShown() and (tab == nil or UI.state.tab == tab) then
    UI.Hide()
  else
    UI.Open(openTab or tab)
  end
end

-- keystate is "down" or "up"; only the key press acts, so a client that also reports the release cannot undo it.
function PetMentor_ToggleWindow(keystate)
  if keystate == "up" then return end
  PM.SafeCall(toggle, nil, "zone")
end

function PetMentor_OpenPetTab(keystate)
  if keystate == "up" then return end
  PM.SafeCall(toggle, "pet")
end
