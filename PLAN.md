# PetMentor – Plan and Risks

Target: WoW Forever, client 1.60.1 (seen builds 1.60.1.70938 and 1.60.1.70959), `## Interface: 16001`.
Modern (Midnight-based) client API with Classic rules. Client locale of the author: deDE.

## Goal

Answer for a hunter: "Which pet ability ranks that I have not learned yet can I learn from beasts in zone X,
and where are those beasts?" plus the reverse lookup (ability + rank -> all teaching beasts).

## Evidence gathered before building

| Topic | Finding | Source |
|---|---|---|
| Client | `1.60.1.70959`, product `wowf`, locale deDE | `.build.info` of the local install |
| Beast data | 686 tameable beasts for Forever, 362 with teaching data (`t = { [ability] = rank }`), spawn spots for 647 beasts, German names for 566 beasts, German zone and ability names | Hunter's Field Guide 1.1.0, `Forever/Data.lua`, `Forever/Beasts.lua`, `Forever/Locales/deDE.lua` |
| Ability ranks | 23 wild abilities with rank -> pet level, 8 pet-trainer abilities with rank, pet level, training points and the hunter's learn spell id | same, generated from the Forever client tables (build 1.60.1.70938) |
| Licence of that data | The Field Guide's *code* is all rights reserved, but its data files are explicitly excluded and stay under their sources' licences: cMaNGOS classic-db (GPL-3.0), pfQuest (MIT), warcraft.wiki.gg (CC BY-SA 4.0), QuestieDB (GPL-3.0), EG Link (CC BY 4.0), Blizzard client tables | `HuntersFieldGuide/LICENSE` |
| mmonster.co | No licence or terms of use found on the ability page (default: all rights reserved). Data for beta build 70888. Not copied; usable only as a manual cross-check | page fetched 2026-11-18 |
| Beastfinder | MIT code, but data from Petopia/Wowhead whose rights stay with them. Not used | `Beastfinder/LICENSE` |
| Questie / QuestieDB | GPL-3.0; internal, unstable data format. Not needed: the Field Guide data already carries the spawn spots | `QuestieDB/LICENSE.md` |
| Learned state | Both existing addons probe several sources (craft window "Beast Training", pet spellbook, hunter spellbook, stable, pet trainer window). Beastfinder's saved `craft` table on this account is empty, its `training.source` is `"trainer"`. There is no evidence yet where Forever stores the hunter's Beast Training ranks | local SavedVariables of Beastfinder and Hunter's Field Guide |

Consequence: PetMentor is licensed **GPL-3.0** (it redistributes GPL-3.0 data). No runtime dependency on any other addon.

## Risks and mitigations

1. **Learned-state API (highest risk).** Unknown whether Forever still has the Classic craft window for Beast
   Training, lists trained ranks in the spellbook, or something else.
   - Knowledge layer with independent providers, unioned per character: craft window (`CRAFT_SHOW`/`CRAFT_UPDATE`),
     pet spellbook, hunter spellbook, pet-trainer window (`TRAINER_SHOW`), manual marks.
   - Every provider is `pcall`-wrapped and feature-detected; a missing API just disables that provider.
   - `/petmentor debug` collects raw output of every candidate API into a copyable window so the real source can
     be confirmed and the providers adjusted.
   - The UI always shows which sources contributed and when they were last read.
2. **SavedVariables not reloaded reliably.** All state has defaults, every read goes through tolerant accessors,
   the cache is rebuilt from live sources at login and on events. Losing the cache only means "unknown" until the
   next read, never a Lua error.
3. **Data accuracy.** Field Guide data is generated from Classic databases plus Forever client tables; teaching
   data exists for 362 of 686 beasts. A missing entry is shown as "teaching data unknown", never as "teaches
   nothing". Every beast row carries a source id; sources and build are listed in `Data/Sources.lua`.
4. **Abilities only on mmonster.** mmonster lists "Schnellerer Angriff" (ranks I–VII, level 1), which is not in
   the client-table export. Not included (unverified); listed under known limitations.
5. **Localisation.** Zone names: English and German from the data, plus the client's own name via
   `C_Map.GetMapInfo(uiMapID).name`. Ability names: English and German from the data, plus `C_Spell` names where
   a spell id is known. Beast names: English plus German from the data; names seen in game (target) are stored per
   locale and npc id and used from then on.
6. **Map coordinates.** Spots are 0–1 zone map coordinates of known spawn points (not live positions). Beasts
   without spots show "position unknown". Dungeon spots are not pinned (instance maps differ), only listed.
7. **Midnight restrictions.** Secret values and combat restrictions: no protected actions, no secure templates,
   no Blizzard frame hooks, alerts deferred until `PLAYER_REGEN_ENABLED`, values checked with `issecretvalue`
   when that function exists.

## Architecture

```
PetMentor/
  PetMentor.toc
  LICENSE                 GPL-3.0 text
  README.md, TESTING.md, PLAN.md
  tools/convert_hfg.lua   regenerates Data/*.lua from a Hunter's Field Guide install (not loaded in game)
  Locale.lua              UI strings enUS + deDE
  Core.lua                namespace, print, safe call, SavedVariables defaults, event bus
  Data/Sources.lua        source list, build stamp
  Data/Abilities.lua      wild + trainer abilities, ranks, pet levels, de/en names, icons
  Data/Beasts.lua         beasts (npc id, en/de name, family, level range, zones, rare/elite, teaches, source)
  Data/Spots.lua          spawn spots by npc id and zone
  Data/Zones.lua          zone name (en) -> uiMapID, de name
  Knowledge.lua           learned-state providers and cache
  Search.lua              zone index, zone query, ability query, status classification
  Collector.lua           names and sightings from targeting
  Debug.lua               /petmentor debug
  Map/WorldMap.lua, Map/Map.xml, Map/Minimap.lua, Map/TomTom.lua
  Data/LearnSpells.lua    generated: hunter learn spell per ability rank (skill line 261)
  tools/convert_learnspells.lua  regenerates Data/LearnSpells.lua from wago.tools CSV exports
  UI/Widgets.lua          templates with fallbacks, lists (scroll box / scroll frame), search box, icons
  Pet.lua                 active pet info, teach list, BuyTrainerService wrapper
  UI/PetTab.lua           Pet tab (secure open and feed overlays, mood bar, food)
  UI/Legend.lua           legend of the active tab for the window-wide legend button
  UI/Tooltip.lua          unit tooltip hint for tameable beasts (TooltipDataProcessor or OnTooltipSetUnit)
  Bindings.xml, Bindings.lua   key bindings (toggle window, open Pet tab) and their localized names
  Data/PetFood.lua        generated: diet mask per family, pet food type per item
  tools/convert_petfood.lua, tools/csv.lua   generator and the shared CSV reader
  UI/MiniZoneMap.lua, UI/BeastDetail.lua, UI/BeastRow.lua   shared beast detail, mini map, compact rows
  UI/ZoneTab.lua, UI/AbilityTab.lua, UI/LearnedTab.lua, UI/OptionsTab.lua   tabs
  UI/MinimapButton.lua    own minimap button and addon compartment entry
  UI/MainFrame.lua        portrait frame, bottom tabs, open/toggle/refresh
  UI/ZoneAlert.lua        automatic mode
  Commands.lua            slash commands
```
