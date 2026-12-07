# PetMentor

[![Support: donate](https://img.shields.io/badge/support-donate-FF5E5B?logo=buymeacoffee&logoColor=white)](https://buymeacoffee.com/gorecode)
[![Source: GitHub](https://img.shields.io/badge/source-github-6E40C9?logo=github)](https://github.com/gorecodecom/petmentor)
[![Bugs: issues](https://img.shields.io/badge/bugs-issues-1F6FEB)](https://github.com/gorecodecom/petmentor/issues)
[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-3DA639)](https://github.com/gorecodecom/petmentor/blob/main/LICENSE)

Version 1.1.0.

A World of Warcraft addon for **hunters** on **WoW Forever** (client 1.60.1, `## Interface: 16001`).
It answers two questions:

1. *In zone X, which pet ability ranks that I have **not learned yet** can I get from beasts there, and where are those beasts?*
2. *Which beasts teach ability Y rank N, and in which zones?*

What sets it apart from a plain beast list: results are **filtered by what your hunter has already learned** in Beast
Training. A zone only shows beasts that teach at least one rank you still lack (switch "Show all" on to see everything).
It never silently assumes "not learned": when the learned state could not be read, every teachable rank is shown as
"state unknown".

PetMentor has no runtime dependency on other addons. TomTom is optional.

## Screenshots

| Zone tab | Ability search |
|---|---|
| ![Zone tab: beasts of the zone with 3D model, what they teach and spawn map](media/screenshots/01-zone-tab.jpg) | ![Ability search: every beast that teaches each rank](media/screenshots/03-ability-search.jpg) |
| **Pet tab** | **Learned ranks** |
| ![Pet tab: pet info, Feed button and ranks to teach](media/screenshots/04-pet-tab-teach.jpg) | ![Learned tab: ranks your hunter knows](media/screenshots/07-learned-tab.jpg) |
| **Best zones** | **Teacher pet** |
| ![Pet tab: best zones for new ranks of the current pet](media/screenshots/09-pet-tab-best-zones.jpg) | ![Chat: teacher pet hint after taming](media/screenshots/10-teacher-pet-hint.jpg)<br>![Chat: everything the teacher pet can teach is learned](media/screenshots/11-teacher-pet-done.jpg) |

More in [`media/screenshots/`](media/screenshots/).

## Installation

Copy the `PetMentor` folder to

```
World of Warcraft/_forever_/Interface/AddOns/PetMentor
```

so that `PetMentor.toc` sits directly inside it. Restart the game or `/reload`.

## Commands

All commands start with `/petmentor`. Unknown arguments print the help, they never raise errors.

| Command | Effect |
|---|---|
| `/petmentor` | Open or close the window |
| `/petmentor zone <text>` | Search a zone (English or German name, any part, case and umlaut insensitive) |
| `/petmentor ability <name> [rank]` | Which beasts teach the ability (all ranks or one rank) |
| `/petmentor here` | Show the zone you are in |
| `/petmentor auto on\|off` | Automatic zone alert |
| `/petmentor config` | Options tab |
| `/petmentor known` | Print the learned-state summary |
| `/petmentor mark <ability> <rank>` | Mark a rank as learned (wins over all other sources) |
| `/petmentor unmark <ability> <rank>` | Mark a rank as not learned (wins over all other sources) |
| `/petmentor map clear` | Remove map and minimap pins |
| `/petmentor minimap on\|off` | Show or hide the minimap button |
| `/petmentor pet` | Open the Pet tab |
| `/petmentor alert reset` | Show the zone alerts again (forget which were shown) |
| `/petmentor test hunger\|rare` | Preview the hunger reminder or the rare beast alert with sample data |
| `/petmentor debug [craft\|pet\|book\|trainer\|learn\|stable\|api\|map]` | Create a debug dump in a copyable window (see below) |
| `/petmentor help` | Command list |

### Window

A Blizzard-style window (portrait frame, tabs at the bottom, 940x580, movable, closes with ESC). It opens in the screen
centre until it is dragged; the dragged position (`PetMentorDB.ui.pos`) is restored on every fresh open. The "+" button left
of the legend button centres it again and forgets the saved position. The Beast Training window opens it at the same place.
Lists use the modern scroll box; every template and API is feature-detected, so a missing one falls back to plainer
widgets instead of breaking the addon.

* **Zone** (master/detail; the small ability icons of a row open that ability and rank in the Ability tab with the row's beast
  selected, without selecting the row): a single search box at the top searches **zones, beast names and abilities** at once
  (English, German and names seen in game; substring, case and umlaut insensitive; `Klaue 5` selects rank 5).
  Results are grouped (Zones / Beasts / Abilities) in a dropdown; a zone opens its list, a beast opens its detail,
  an ability jumps to the Ability tab. Buttons and checkboxes: "Current zone", "Show all", "Rare only" (rare and
  rare elite beasts), "All on world map", "Only for the current pet" (the same pet relevance filter as the alert; default off) and the window-wide legend button (see below), whose tooltip holds the legend (colors, `*`), the data
  build and the sources. The header reads e.g. "Durotar - 3 new ranks on 8 beasts". On every fresh open of the window the tab starts on the current zone (like "Current zone"; the prompt text only appears when it cannot be resolved), explicit targets (`/petmentor zone`, a beast, the alert button) win, and while the window stays open your choice is kept.
  The left list has compact rows: family icon with a gold (elite) or silver (rare) border, name colored by the best
  status, a Rare/Elite tag, "Level 6-7 - Boar", and small ability icons with the rank number tinted by status (tooltip
  per icon). One last row "Pet trainer - 8 abilities with new ranks" opens a table instead of the beast detail; a
  summary row counts beasts without teaching data (click lists them).
* **Beast detail** (shared by the Zone and Ability tab): header with quality-colored name and tag, "Level 6-7 - Boar",
  a 3D model preview (`PlayerModel:SetCreature(npcId)`, drag to rotate, mouse wheel to zoom; the family icon is drawn
  behind it and stays when no model loads), the taught abilities (icon, name, rank, pet level, status badge New /
  Probably new* / Known / Unknown; each entry is a link: a click opens the Ability tab with that ability and rank
  selected and this beast selected in the teacher list, or switches ability and rank in place when you are already there), a mini zone map (zone art tiles from `C_Map.GetMapArtLayers` and
  `GetMapArtLayerTextures`, dots for the known spawn areas, your position as a cyan dot, a zone switch button when the
  beast lives in several zones) and the buttons "Show on world map" (world map pin provider) and "Waypoint" (nearest
  spot; TomTom when enabled in the options, otherwise the built-in user waypoint).
* **Ability**: filterable ability list (icon, name, "Rank 2/8", count of new ranks; pet trainer abilities in their own
  group), a rank strip (one button per rank with the pet level, colored by status) and below it the beasts teaching the
  selected rank (sorted by level, zone in the sub line); the beast detail is on the right. Above the teacher list a
  **zone filter** (modern `WowStyle1DropdownTemplate` dropdown, falling back to `UIDropDownMenu`, then to a cycling button)
  offers "All zones" plus every zone where a teacher of the selected ability and rank spawns, with the teacher count per
  zone, the current zone first and marked, others sorted by name (`S.TeacherZones`, `S.FilterByZone`). The header then reads
  "4 of 13 teaching beasts"; the selected beast is kept if it is still listed, else the first one is selected; the mini
  map of the detail starts on the filtered zone. Changing ability or rank keeps the filter only while that zone still has
  teachers for the new selection, otherwise it resets to "All zones". Pet trainer abilities show
  "Teacher: Pet trainer" instead of beasts. `/petmentor ability <name>` without a rank selects the next rank you lack.
* **Pet**: replaces the list of the Forever Beast Training window for teaching the active pet, shows happiness and food (see below).
* **Learned state**: a grid of ability tiles (icon, name, rank progress bar, coverage dot complete / partial / none,
  manual +/- marks and a reset button), the sources with their read time at the bottom and "Rescan".
* **Options**: all settings, "Show minimap button", "Clear collected data", "Reset learned-state cache",
  debug dump button.

**Rare and elite beasts** come from the data flags `rare` and `elite` (a beast with both is "Rare Elite"): silver for
rare, gold for elite and rare elite. They are marked with a tag and a colored border in every list, in the beast
detail, in the automatic alert and in the map and minimap tooltips.

### Pet tab

The Forever "Beast Training" window (opened by casting spell 5149) is a trainer window (`C_Trainer.GetTrainerType()` = 3).
It lists the ranks the hunter knows that the pet's family can learn, **including ranks the pet already has**. The Pet tab
filters that out:

* Header: pet model (`PlayerModel:SetUnit("pet")`, then the stable list's display id, then the family icon), name, level,
  family, experience bar ("848 / 1900 XP - 1052 to level 11"), happiness (level 1 Unhappy red, 2 Content yellow, 3 Happy
  green), loyalty name, training points as "1 free (20 total, 19 used)". The tooltip shows the raw numbers; "free = total -
  spent" follows Classic semantics and is **not verified**.
* **Header slots are fixed**: slot A (top right) holds the "Open Beast Training" button while the window is closed and, in
  the very same place, the text "Beast Training is open: teach directly from this list" while it is open; slot B holds the
  Feed button or "Feed (no food)"; a hint line of fixed height follows, then the checkboxes. Nothing moves when states change.
* A filter box above the list filters every section by ability or food name (accent and case insensitive). The list has
  collapsible sections ("[-]" / "[+]"); the collapse state is saved in `PetMentorDB.ui.petCollapsed`:
  * **Teach (N)**: ONE list of every rank the hunter knows (all sources, manual marks and the Beast Training window), that the
    pet's family can learn (wild abilities by family, pet trainer abilities for all) and that the pet does not already know
    (pet spellbook). The next rank per ability is prominent, later ranks dimmed. Each row has the icon, name and rank, training
    point cost, required pet level and its state inline: green "Can be taught" (plus the Show button while the window is open),
    or the reason in yellow/red: "Pet level 8 required", "Not enough training points (3 needed, 1 free)", "Not listed in the
    window". Costs come from the open window or from the account-wide cache `PetMentorDB.trainCost[abilityKey][rank] = { tp,
    level, petSpellId }` filled whenever the window is open ("?" until seen; pet trainer abilities fall back to the data).
  * **Still to learn (N)**: ranks the pet's family can learn that the hunter has **not** learned yet: per ability the next
    unlearned rank (further ranks collapsed behind "[+] N more ranks"), the required pet level, "teachable by N beasts" and the
    best source (lowest-level teaching beast with zone and rare/elite tag). The "Locations" button opens the Ability tab with that
    ability and rank selected and the best beast preselected. Pet trainer abilities show "Teacher: Pet trainer". Needs a read
    learned state.
  * **Food (N)** (see below) and, with "Show known", **The pet already knows (N)**. Abilities of other families are hidden unless
    "Also show other families" is on.
* **Teaching**: while the Beast Training window is open (`TRAINER_SHOW` with type 3 until `TRAINER_CLOSED`), each teachable row
  has a "Show" button. WoW Forever blocks `BuyTrainerService` from addons in that window, and selecting a row through
  Blizzard's trainer code would taint its Train button, so PetMentor never changes the window: it finds the visible list
  button of the service (`ClassTrainerFrame.ScrollBox`, element `skillIndex`) and lays its own click-through marker over it;
  the player clicks the row and "Train". The index is looked up by ability name and rank at click time and again on
  `TRAINER_UPDATE`; the mark clears once the rank leaves the list or the window closes. The button is hidden in combat, when
  the level is too low, when training points are missing or when the window does not list the rank. If the window's type
  filter hides "available" rows, the tab says so; PetMentor never changes Blizzard's filters.
* **Window closed**: the button "Open Beast Training" is a `SecureActionButtonTemplate` button with `type = "spell"` and
  `spell = <Beast Training>`. It is the only secure template in PetMentor. It is a child of `UIParent`, never anchored to or
  by PetMentor frames (a protected frame would make the window protected), and positioned with absolute coordinates over the
  panel. It is shown only out of combat while the window is open on the Pet tab, a pet exists and the Beast Training window is
  closed; it is hidden on `PLAYER_REGEN_DISABLED` and re-evaluated after combat, and never touched while in combat.
* Option "Show the Pet tab when Beast Training opens" (default on): opens PetMentor on the Pet tab, left edge at the screen
  centre, without anchoring to or hooking Blizzard frames.
* The tab refreshes (throttled, not in combat) on `UNIT_PET`, `PET_BAR_UPDATE`, `UNIT_PET_EXPERIENCE`, `PET_UI_UPDATE`,
  `TRAINER_UPDATE` and `SPELLS_CHANGED`. Without a pet it shows a message and the stabled pets.

Pet APIs used: `UnitName/UnitLevel/UnitCreatureFamily("pet")`, `GetPetExperience`, `C_PetInfo.GetPetTrainingPoints`, and
`C_StableInfo.GetActivePetList` for happiness, loyalty and display id (`GetPetHappiness`, `GetPetLoyalty`,
`GetPetTrainingPoints`, `GetPetFoodTypes` do not exist in this client).

**Mood and happiness.** The mood line shows the happiness level from the stable list ("Unhappy / Content / Happy", in the
German client "Unglücklich / Zufrieden / Glücklich": level 1 red, 2 yellow, 3 green). The tooltip (and the Pet legend) lists
the three levels with their effects (Happy +25 % damage, Content normal damage, Unhappy -25 % damage, loyalty falls, the pet may
run away at low loyalty) and "It falls over time, faster in combat; feeding restores it". The probe of the raw happiness power
(`UnitPower("pet", Enum.PowerType.Happiness or 4)`, not available in the tested client) is only printed by
`/petmentor debug pet`; when the client does report it, a bar with three zones and ticks at 1/3 and 2/3 is drawn next to the
text, otherwise nothing is drawn.

**Food.** The Pet tab ends with a "Food" section: the diet of the pet's family and the matching food in bags 0-4 (icon, name,
count, item level, highest first). The diet comes from `C_StableInfo.GetStablePetFoodTypes(slotID)` when its entries can be
mapped (localized names or ids 1-8), otherwise from the family's `PetFoodMask` in `Data/PetFood.lua`; the items from the
`ItemPetFoodID` of the Item table (food types 1 Meat, 2 Fish, 3 Cheese, 4 Bread, 5 Fungus, 6 Fruit, 7 Raw Meat, 8 Raw Fish).
Food at least 10 item levels below the pet's level is marked "low value" (Classic rule, unverified: much lower food is refused,
10-20 levels lower gives less). Click a row to choose the food; the default is the best item that is not marked low. The
"Feed" button is the second secure overlay (same helper and rules as the open button): `type = "macro"`, `macrotext =
"/cast <Feed Pet, localized via C_Spell.GetSpellName(6991)>\n/use <bag> <slot>"`, attributes written out of combat only and
only when the choice changes. The list refreshes on `BAG_UPDATE_DELAYED` (throttled). Without matching food it shows "No
suitable food in the bags" and the diet.

**Window state.** `TRAINER_CLOSED` is not relied on: while the Beast Training window is believed open, a one-second poll
checks (read only) `ClassTrainerFrame:IsShown()` when that frame exists, otherwise `GetNumTrainerServices() > 0` and the
trainer type, and treats the window as closed when they disagree. The open button is re-evaluated at once on every state
change. `/petmentor debug trainer` prints `windowOpen`, the verified state, the `ClassTrainerFrame` shown state and the last
`TRAINER_SHOW` / close times.

### Recommended section

The Pet tab has a collapsible "Recommended (N)" section right after "Still to learn": the 3-5 best next targets for the active (or
last remembered) pet. `S.Recommendations(petRef, zoneKey, opts)` takes, per beast-taught ability, the **highest** rank that is new
for the hunter, relevant for the pet (`P.RankRelevant`: family can learn it, the pet does not know it) and taught by a beast the
player can tame; lower ranks of that ability are superseded and skipped. The pet level requirement must be at most the pet's
level, or up to 5 levels above it (marked "pet level not reached yet" in yellow). Entries are sorted by where the best beast is:
current zone first, then the same continent (`C_Map` parent chain of the zone's map id up to the continent, feature-detected),
then elsewhere, then by beast level closest to the player. Each row shows the ability icon, name and rank, the best beast with
its rare/elite tag and zone; clicking the row opens that beast in the Zone tab, the "Locations" button opens the Ability tab
with the rank and the beast selected.

### Best zones section

Right after "Recommended" the Pet tab has a collapsible "Best zones (N)" section with the up to 3 zones where the most new ranks
for the pet can be learned right now. `S.BestZones(petRef, opts)` uses the same rank filters as the recommendations (new or
probably new for the hunter, relevant for the pet, pet level requirement within 5 levels above the pet) and counts, per zone, each
ability once with the **highest** rank taught there by a beast the player can tame; dungeon zones are skipped. Zones are sorted by
count, then by proximity (current zone, same continent, elsewhere), then by how close the beasts' levels are to the player, then
by name. A row shows the zone with the number of new ranks and
the abilities with their ranks (yellow when the pet level is not reached yet); clicking it opens the zone in the Zone tab.

### Unit tooltip hint

Hunters only, option "Show taught pet ranks in unit tooltips" (default on). Mousing over a beast of the data adds one line per
taught rank, e.g. `PetMentor: Claw 3 (Pet level 30) - New`, colored like the status colors (new green, probably new light green,
known grey, unknown yellow, and a blue-grey "not for your pet" when the active pet's family cannot learn the rank or the pet
already knows it). At most four lines, then "...". Beasts without teaching data add nothing. The hook uses
`TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, ...)` when present, otherwise `GameTooltip:HookScript("OnTooltipSetUnit")`;
the guid comes from the tooltip data or `UnitGUID` (Creature and Vehicle guids), and a secret or missing guid is skipped.

WoW Forever adds its own tameable block to the visible tooltip (not to `C_TooltipInfo`): a "Tameable: <family>" line and one
line per ability with an icon ("Bite 2"). PetMentor reads it from the tooltip's font strings (`T.ReadNative`), stores it
account-wide in `PetMentorDB.observedTeach[npcId] = { teaches = { [abilityKey] = rank }, at }` and from then on uses it instead
of the client teaching table for that beast everywhere (`S.Teaches`): the table lists abilities some beasts do not have in
Forever (Prairie Wolf Alpha: Furious Howl 1).
A block without abilities marks the beast as "teaches no abilities (seen in game)" (`row.teachesNothing`), counted apart
from beasts without teaching data in the Zone tab ("N beasts teach no abilities").

### Key bindings

`Bindings.xml` (loaded by the client, not listed in the TOC) adds its own "PetMentor" category to the Key Bindings
window with two bindings: open (Zone tab) or close the window, and open or close the Pet tab (on another tab it switches
to the Pet tab). Both act on key press only, through `PetMentor_ToggleWindow` / `PetMentor_OpenPetTab` (`Bindings.lua`,
which also defines the localized `BINDING_*` names). Opening
the non-protected window works in combat; the secure overlays are not touched by the bindings.

### Legend button

One legend button ("L") sits at a fixed place on the main frame (top right, below the title bar). Its tooltip is the legend of the
active tab: status colors and `*`, rare/elite marking and map dots (Zone and Ability), happiness rules (Pet), tile coverage dots
(Learned state), and always the data build and sources. The earlier per-tab "i" buttons are gone.

### Minimap button

A round 31 px button on the minimap edge (own implementation, no library): left click opens or closes the window,
right click opens the options, drag moves it around the edge (square and other minimap shapes via `GetMinimapShape`).
The position is saved in `PetMentorDB.minimapButton = { hide, angle }`; `/petmentor minimap on|off` or the option toggles
it. The TOC also registers an AddOn Compartment entry (`PetMentor_OnAddonCompartmentClick`), which is harmless on
clients without a compartment.

### Automatic mode

Hunters only. After entering a zone (and once after login) PetMentor waits about two seconds, and if you are not in
combat prints a chat line such as `PetMentor: In Durotar lernbar: [icon] Claw 5 (Beast A, B Rare)*, ...`. The popup window
("Alert window") is opt-in and off by default (a one-time migration switched it off for existing saved variables; the marker is
`PetMentorDB.migrations.alertFrameOff`); it has ability icons in front of each line, auto-hides after 20 seconds and has a
button that opens the zone. A `*` marks a rank that is only probably new. In combat it waits for the fight to end.

* **Only for the active pet** (option "Alert only for the active pet", default on): only ranks the active pet's family can
  learn and the pet does not already know (a rank up to the pet's book rank counts as known). Without a pet out the last known
  pet (family and pet-book ranks, stored in `PetMentorCharDB.lastPet`) is used; if none is known there is no alert. With the
  option off the alert is hunter-based (every rank the hunter lacks).
* **Frequency**: the chat line appears on every zone entry that has something new. The popup window (option, off by default)
  is limited: the alerted set of `ability:rank` is remembered per character and zone (`PetMentorCharDB.alertSeen[zone]`) and
  the popup appears again only when the set gained a rank that was not in the stored signature. The learned-state reset
  button and `/petmentor alert reset` clear it. While the learned state is unknown there is no alert, only a one-time hint.

### Teacher pet

Hunters only (option "Teacher pet hints", default on). In WoW Forever a beast ability rank is learned by fighting with a tamed
beast that carries it. The active pet is a teacher pet when its own spellbook (`K.ScanPetBook`) holds a wild rank whose
**hunter-side** status (`K.HunterStatus`: hunter sources and manual marks only, the pet book is no evidence) is new or probably
new. `P.TeacherRanks()` returns that list; it is empty, and "not judged", without a pet, with an unreadable pet book or while the
learned state is unknown. The Pet tab shows two short lines above "Teach" (green: the ranks not learned yet; grey: fight with it until they are learned), and `UI/PetAlerts.lua` prints one chat line per pet
GUID and session on `UNIT_PET` (rechecked after 1 and 3 seconds). When the learned state changes (`KNOWLEDGE_CHANGED`) and a pet
that was a teacher pet has nothing left to teach, one line says so (with the mild hunger sound). Nothing is abandoned or stabled
automatically. Chat output also works in combat; no frames are involved.

### Pet alerts

Hunters only (`UI/PetAlerts.lua`). Both alerts share one small movable alert window (title, text, close button and an
optional secure button); each remembers where it was dragged (`PetMentorDB.ui.hungerAlertPos`, `rareAlertPos`).

* **Hunger reminder** (option "Remind me to feed a hungry pet", default on): when the living pet's happiness (happiness power,
  zones Unhappy below 1/3, Content below 2/3, Happy above) drops to Unhappy, or to Content as well with the option "Also
  remind when the pet is only content" (default on; Content = normal damage, Happy = +25 %), PetMentor prints a chat line,
  plays a mild sound and shows the window with the pet's name, mood and the button "Feed: <food> (<count>)". The button is
  the same secure macro as the Feed button of the Pet tab (`/cast Feed Pet` + `/use <bag> <slot>`) and uses the food picked in
  the Pet tab, else the best food in the bags. The reminder fires once per drop and is re-armed when the mood is above the
  threshold again. Feed Pet cannot be used in combat: a drop in combat is only remembered and shown after combat if the pet
  is still hungry; the window is hidden when combat starts and comes back (without a second chat line) if the pet is still
  hungry. Without suitable food in the bags the window says so and names the diet instead of showing a button. After a click
  the window is hidden and checked again 25 seconds later (Feed Pet lasts about 20); a bag change updates count and item.
  Events: `UNIT_HAPPINESS`, `UNIT_POWER_UPDATE` / `UNIT_POWER_FREQUENT` (pet), `UNIT_PET`, `BAG_UPDATE(_DELAYED)`,
  `PLAYER_REGEN_ENABLED`; each is feature-detected.
* **Rare tameable beasts** (option "Alert for rare tameable beasts", default on; nameplates widen the detection range, since
  without them only target and mouseover are seen): a unit is checked on `NAME_PLATE_UNIT_ADDED`, `UPDATE_MOUSEOVER_UNIT` and
  `PLAYER_TARGET_CHANGED`. Only beasts of the data (tameable ones) count; the beast is rare when the data says so or
  `UnitClassification` is `rare` / `rareelite`. Dead units are skipped, each npc is announced once per 10 minutes (per
  session). The chat line names the beast, family, level, rarity and what it teaches with its status for you and your pet; the
  window adds a "Target" button (secure macro `/targetexact <name>`, control characters are stripped from the name). In combat only
  chat and sound appear; the window opens out of combat only and closes by itself after 30 seconds.

Both secure buttons follow the Pet tab's rules: children of `UIParent`, never anchored to PetMentor frames, created,
configured, shown and hidden out of combat only (hidden on `PLAYER_REGEN_DISABLED`).

## How the learned state is determined (and how sure that is)

The learned state is the **hunter's Beast Training**, not only the pet that is out. PetMentor unions several
independent providers, each protected by `pcall` and API feature detection, and stores the result per character
(`PetMentorCharDB.known[source]` with a timestamp and the coverage of the source). Automatic reads are merged into the
stored record, so a smaller read never lowers a known rank; "Rescan" replaces the record of every source that delivers
data now (use "Reset learned-state cache" to start over). `PetMentorCharDB.owner` holds the player GUID: the game keys the
file by name and realm, so on login data of another owner (a deleted and recreated character with the same name) or of no
recorded owner is dropped, with a chat line when there was anything to drop.

**Primary source: Beast Training learn spells.** The client table `SkillLineAbility` (skill line 261, Beast Training)
lists the hunter's learn spell for every rank of the wild and the trainer abilities. `Data/LearnSpells.lua` holds them
(generated, see "Regenerating the data") and is merged into `PM.Data.Abilities[key].ranks[n].learnSpellId` at load.
`IsPlayerSpell(learnSpellId)` is true for learned ranks. This is **confirmed in game for the pet trainer ranks** (Growl,
Great Stamina, Natural Armor of a level 11 hunter matched the pet exactly); for the **wild ranks the same mechanism is
expected but still to be confirmed by the next debug dump** (`/petmentor debug learn` lists every rank as
`Claw r1:2980=yes ...`).

| Source | Read when | Scope and coverage |
|---|---|---|
| Beast Training learn spells (`IsPlayerSpell`) | login, `SPELLS_CHANGED`, `LEARNED_SPELL_IN_TAB` (throttled, not in combat) | hunter; **complete per ability** for every ability whose ranks all have a learn spell id (everything except Sonic Blast). Only a valid read counts: the hunter must know spell 5149 (Beast Training) and at least one learn spell must be reported (Growl rank 1 always is), otherwise the read is discarded |
| Beast Training window (trainer type 3) | window opens or updates | hunter; **partial**. Every listed rank (any category except header) is a rank the hunter knows; the window is filtered by family, so a missing rank proves nothing. It also harvests costs into `PetMentorDB.trainCost`. This window is never treated as the pet trainer NPC |
| Pet trainer NPC window (`GetTrainerServiceInfo`, category "used") | window opens | hunter; **complete** for pet trainer abilities. Category and rank text are found by value, so the Classic order (name, rank, category) and the current one (name, category, texture, level, rank, ...) both work |
| Beast Training craft window (`GetNumCrafts` / `GetCraftInfo`) | window opens or updates | hunter; complete for beast abilities. The in-game dumps show that Forever has **no craft API**; the provider stays as a harmless fallback |
| Hunter spellbook, name matches | login, `SPELLS_CHANGED` | hunter; partial. The dumps show no pet abilities there |
| Pet spellbook (`C_SpellBook` pet bank, fallback `GetSpellBookItemName(i, "pet")`) | login, pet summoned, `PET_BAR_UPDATE` | active pet only; partial; used as evidence only while no hunter source has data for that ability. Pet commands and stances (subtext `Begleiterbefehl` / `Begleiterhaltung`, ids >= 100000000) and the Forever passive "Schnellerer Angriff" / "Faster Attack" (id 1263107) are skipped, not listed as unmatched |
| Manual marks (`mark` / `unmark` or the +/- buttons) | by you | always win, also "explicitly not learned" |

"Complete" means a rank missing from the source is really not learned; "partial" means a missing rank proves nothing.
Coverage is **per ability**: an ability with learn spell ids read by a valid Beast Training read is complete, an ability
without them (Sonic Blast, no entry in the client table) stays at whatever the other sources say. The kind-level summary
("beast abilities complete, 1 without learn data") is only for display. A rank is reported as:

* **known**: the same or a higher rank is known (or you marked it).
* **new**: a complete source for that ability was read and the rank is above the highest known rank (or you unmarked it).
* **probably new (not confirmed)**: only partial sources were read and the rank was not found in them. Shown in a
  distinct color with `*`; the default filter includes it, and the automatic alert marks it with `*`.
* **state unknown**: nothing was read for that ability and no manual mark covers the rank. Never alerted on.

**Uncertainty:** the wild-rank learn spells are taken from the same client table that is confirmed for trainer ranks,
but no in-game read of a wild rank has been seen yet. If `/petmentor debug learn` shows all wild ranks as `no` for a hunter
that has learned some, the learn spells are not reported for them and the state falls back to the pet book and manual
marks.

`/petmentor debug` writes the raw output of every candidate API (see below) so the providers can be adjusted.

## Debug dump

`/petmentor debug` opens a window with a pre-selected text. Press **Ctrl+A, Ctrl+C** and paste it into the chat with the
developer. It lists the client build, which APIs exist, whether the Beast Training spells are known, and the raw rows
of the Beast Training window, the pet spellbook, the hunter spellbook, the trainer window, the stable, the map chain
and PetMentor's own learned state. For complete data first open the Beast Training window, summon your pet and open a
pet trainer, then run the command. `/petmentor debug craft|pet|book|trainer|learn|stable|api|map` limits it to one part.
`learn` lists every ability rank with its learn spell id and the `IsPlayerSpell` result; `stable` expands the nested
tables (pet ability and specialization spell ids with names); `api` scans `_G` for `C_*` namespaces and global functions
whose names contain craft, train, stable, petabilit or beasttrain (bounded output). The last dump
is also saved in `PetMentorDB.debug`.

## Localisation

* **UI strings:** `Locale.lua`, enUS and deDE; the client locale picks, anything else falls back to enUS.
* **Zones:** English and German names from the data, plus the client's own name via `C_Map.GetMapInfo(uiMapID).name`.
  Search matches all three, ignoring case, accents, spaces and apostrophes (`ä` matches `a` and `ae`, `ß` matches `ss`).
* **Abilities:** English and German names from the data; for pet trainer abilities also the client's spell name via
  `C_Spell.GetSpellName`.
* **Beasts:** English and German names from the data (German for 566 of 686 beasts). Names seen in game by targeting or
  mouseover are stored per locale and npc id (`PetMentorDB.names`) and used from then on.
* **Collected beasts:** tameable beasts you meet that are not in the data are stored with name, family, level, zone and
  rough position, listed as "collected" with "teaching data unknown". They can be cleared in the options.

## Data sources and licences

PetMentor's data files in `Data/` are generated by `tools/convert_hfg.lua` from the data files of the addon
*Hunter's Field Guide* (`Forever/Data.lua`, `Forever/Beasts.lua`, `Forever/Locales/deDE.lua`). Those data files are
explicitly excluded from that addon's code licence and stay under the licences of their sources (the Field Guide's
code is not used). Every beast row carries a `src` id; `Data/Sources.lua` lists the sources with licence, URL and
build.

| Source | Used for | Licence |
|---|---|---|
| cMaNGOS classic-db, https://github.com/cmangos/classic-db | tameable beasts: family, level, rank; dungeon spawn positions | GPL-3.0 |
| pfQuest, https://github.com/shagu/pfQuest (Copyright (c) 2017-2021 Eric Mauser / Shagu) | zones and spawn coordinates, German beast names | MIT |
| warcraft.wiki.gg, https://warcraft.wiki.gg | some spawn points | CC BY-SA 4.0 |
| QuestieDB, https://github.com/Questie/QuestieDB | some spawn points | GPL-3.0 |
| EG Link dataset by Efficient Games, https://efficient.games | some beasts new in Forever and their spawn points (changed: converted, only tameable beasts) | CC BY 4.0 |
| Blizzard Entertainment client tables via wago.tools, build 1.60.1.70938 | families, abilities, ranks, pet levels, training points, zone map ids, teaching data | game data (c) Blizzard Entertainment |

Reviewed but **not used**: mmonster.co (no licence or terms found, so all rights reserved by default; only used as a
manual cross-check reference), Beastfinder (MIT code, but its data comes from Petopia/Wowhead whose rights stay with
them) and Questie (not needed, the Field Guide data already carries the spawn spots).

**Build stamp:** data build `1.60.1.70938` (see `Data/Sources.lua`, `PM.Data.Meta`).

## Known limits

* Teaching data exists for **362 of 686 beasts**. A beast without it is shown as "teaching data unknown", never as
  "teaches nothing".
* "Schnellerer Angriff" (ranks I-VII, level 1) appears on mmonster.co but not in the client table export, so it is not
  included (unverified); the pet spellbook reader ignores it. Sonic Blast has no learn spell in the client table, so
  its learned state comes from the pet book or manual marks. Cobra Reflexes, Harass and Lava Breath exist in the table
  but are not in the beast data and are ignored.
* Spots are **known spawn areas**, not live positions. 653 beasts have spots (647 by name plus 8 inline entries, 2
  overlapping); the rest show "Position unknown". Two spot entries in the input (`Böenspringer`, `Savannah Cub`) match
  no beast and are skipped.
* Dungeon spots are listed ("In dungeon: ...") but not pinned. Four zones of the data have no map id (Blackrock Depths,
  Excavation Site: Wetlands, Dalaran, Ruins of Lordaeron) and are text-only.
* Pet tab: the "free training points = total - spent" reading of `C_PetInfo.GetPetTrainingPoints` follows Classic and is not
  verified; teaching with `BuyTrainerService` from the Beast Training window is unverified (it may need a hardware event or
  behave differently in this client); the normal pet trainer NPC has an unknown trainer type (everything except 3 is treated
  as an NPC trainer); whether `SetUnit("pet")` renders a model is unverified (fallbacks exist).
* The learned state of wild ranks via learn spells is still to be confirmed by a debug dump (see above); the trainer
  ranks are confirmed. Model previews depend on the client resolving the Classic npc ids with `SetCreature`; if it does
  not, the family icon is shown.
* Beasts without teaching data are never dropped silently: with "Show all" off the zone shows a count line
  ("N beasts without teaching data"), with "Show all" on they are listed as "teaching data unknown" and their spots can
  be pinned.
* Data anomalies inherited from the source (kept as is, not corrected):
  * Shadow Resistance rank 4 (pet level 40, 90 training points) duplicates rank 3.
  * Demoralizing Screech is listed as taught by Bat / Bird of Prey beasts and Claw by a Crocolisk although the family
    ability lists differ.
  * 13 beasts have an empty zone list; the ability search shows "zone unknown" for them.
  * About 19 spot entries lie in zones that are not in the beast's zone list (for example npc 3100 in Orgrimmar, which
    is not in `Data/Zones.lua`).
* Tooltips show both data origins: beast rows come from cMaNGOS (or EG Link for new beasts), teaching data from the
  Blizzard client tables (`teachSrc`).
* The client sometimes does not reload SavedVariables. Every access tolerates nil or garbage; the worst case is
  "learned state unknown" until the next read.
* Midnight restrictions are respected: no protected actions, no hooks into Blizzard frames, secret values are treated
  as unknown, scans and pin updates are skipped in combat.
* The new UI (version 1.0.0) was only exercised headless with API stubs, nothing of it in the real client yet; see `TESTING.md`.

## Regenerating the data

```
lua tools/convert_hfg.lua "<World of Warcraft>/_forever_/Interface/AddOns/HuntersFieldGuide/Forever" Data
```

Needs a Lua 5.1-5.5 interpreter. The script loads the three input files with a stubbed `GetLocale` returning `deDE`,
writes `Sources.lua`, `Abilities.lua`, `Families.lua`, `Zones.lua`, `Beasts.lua` and `Spots.lua` with sorted keys, and
prints counts (686 beasts, 362 with teaching data, 647 spot entries by name, 23 wild + 8 trainer abilities).

```
lua tools/convert_learnspells.lua SkillLineAbility.csv SpellName.csv Spell.csv Data
lua tools/convert_petfood.lua CreatureFamily.csv Item.csv Data
```

(The CSV reader shared by both converters is `tools/csv.lua`.) The second command writes `Data/PetFood.lua`
(`PM.Data.PetFood = { mask = { [family] = PetFoodMask }, items = { [itemID] = food type } }`, 18 families, 411 food items,
none of type 8 "Raw Fish" in this table) from the client tables `CreatureFamily` (`Name_lang`, `PetFoodMask`) and `Item`
(`ItemPetFoodID`), build 1.60.1.70938.

writes `Data/LearnSpells.lua` (`PM.Data.LearnSpells[key][rank] = learnSpellId`) from the three client tables exported
from wago.tools (build 1.60.1.70938; columns `SkillLine`/`Spell`, `ID`/`Name_lang`, `ID`/`NameSubtext_lang`). It takes the
spells of skill line 261, maps names to the ability keys of `Data/Abilities.lua`, reads the rank from the "Rank N"
subtext (not from the id order) and prints the rank counts and any mismatch against `Data/Abilities.lua` (30 abilities
match, Sonic Blast has no entries). The CSV parser handles quoted fields with commas and line breaks.

## Licence

Copyright (C) 2026 PetMentor contributors. PetMentor is free software under the GNU General Public License,
version 3; see `LICENSE` (it redistributes GPL-3.0 data). The notices the data sources require are in
`THIRD_PARTY_NOTICES.md`. Not affiliated with Blizzard Entertainment.

## Release

`tools/package.sh` builds `dist/PetMentor-<version>.zip`; `CURSEFORGE.md` lists the publishing steps.

## Development

- Source: https://github.com/gorecodecom/petmentor
- Headless smoke test (stubs the WoW API, runs enUS and deDE): `lua tests/smoke.lua`
- Syntax check: `luac -p` on every `.lua` file; XML: `xmllint --noout Bindings.xml UI/Templates.xml Map/Map.xml`
- In-game checklist: `TESTING.md`
