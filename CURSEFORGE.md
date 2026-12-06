# Publishing PetMentor on CurseForge

Not shipped in the release zip. Steps marked **(you)** need your CurseForge account; everything else is prepared.

## Prepared

- `tools/package.sh` builds `dist/PetMentor-<version>.zip` (one top-level `PetMentor/` folder; without `tools/`,
  `PLAN.md`, `TESTING.md`, this file and hidden files). The version comes from `## Version` in `PetMentor.toc`.
- `CHANGELOG.md`: paste the section of the uploaded version into the "Changelog" field of the upload.
- `THIRD_PARTY_NOTICES.md`: attributions and licence notices the data sources require (MIT notice of pfQuest,
  CC BY / CC BY-SA attribution). It must stay in every zip.
- `LICENSE`: GPL-3.0. Pick "GNU General Public License version 3 (GPLv3)" as the project licence.

## Rules that apply (Blizzard UI Add-On Development Policy)

- Free of charge, no paid or "premium" features.
- No donation requests and no advertising **inside the addon**. A donation link on the CurseForge page is allowed.
- Code must not be obfuscated (PetMentor is plain Lua).

## Steps

1. **(you)** CurseForge account, then https://authors.curseforge.com → "Create Project" → game "World of Warcraft".
2. **(you)** Project fields (texts below): name, summary, description, category "Hunter" (class) and optionally
   "Map & Minimap", licence GPLv3, avatar image (own image; avoid Blizzard artwork). Check the exact category names and image size in the form.
3. Put the project id from the "About Project" box into `PetMentor.toc` as `## X-Curse-Project-ID: <id>` (only needed
   for automated uploads later).
4. Build: `tools/package.sh`.
5. **(you)** "Upload File": the zip, release type "Release", game version **1.60.1** (Forever), display name
   `PetMentor-<version>.zip` (the zip file name), changelog from `CHANGELOG.md`.
6. **(you)** Screenshots on the project page (suggested: Zone tab, Pet tab, Ability search, tooltip hint, world map
   pins).
7. New projects and files go through CurseForge moderation before they are public; the duration is not documented here.

For each later release: raise `## Version` in the TOC, add a `CHANGELOG.md` section, run `tools/package.sh`, upload.

Optional later: a Git repository (GitHub) with the BigWigs packager action can tag and upload automatically; this
needs the project id in the TOC and a CurseForge API token as repository secret.

## Page texts

**Name:** PetMentor

**Summary** (one line):
Which pet ability ranks can your hunter still learn in this zone, from which beasts, and where are they? For WoW Forever.

**Description:**

> PetMentor helps hunters on WoW Forever collect pet abilities. It knows which ranks your hunter has already learned
> and only shows what is still missing.
>
> - **Zone tab:** every beast in a zone that teaches a rank you lack, with a small map, 3D model, rare/elite tag and
>   map pins. Opens on your current zone.
> - **Ability search:** search abilities or beasts; see every beast that teaches a rank, by zone.
> - **Pet tab:** a clean Beast Training list with only what your pet can still learn, marks what to train, XP,
>   happiness, loyalty, training points, diet and a feed button, plus recommended next targets.
> - **Best zones:** the up to three zones where your current pet can get the most new ranks right now, one click away.
> - **Teacher pet:** when your pet carries a rank you have not learned yet, PetMentor tells you to fight with it, and
>   says so once everything it can teach you is learned.
> - **Tooltip hint:** hover a tameable beast to see which ranks it teaches and whether you need them.
> - **Zone alert:** a chat line when you enter a zone with something new for your current pet.
> - **Hunger reminder:** when your pet drops to Content or Unhappy, a small window with a one-click Feed button that uses
>   matching food from your bags (after combat if it happened in combat).
> - **Rare beast alert:** a chat line, sound and a Target button when a rare tameable beast shows up nearby, with what it
>   teaches. It only covers tameable beasts, so it does not replace a general rare scanner.
> - Minimap button, key bindings, English and German.
>
> No dependencies; TomTom is optional.
>
> Found a bug or have an idea? Please open an issue on GitHub: https://github.com/gorecodecom/petmentor/issues
>
> PetMentor is free and open source. If it saves you time, you can buy me a coffee: https://buymeacoffee.com/gorecode
>
> Beast and spawn data come from cMaNGOS, pfQuest, QuestieDB, warcraft.wiki.gg, EG Link and the game client tables;
> see THIRD_PARTY_NOTICES.md in the download. Licence: GPL-3.0.

**Badge bar** (first line of the description, Markdown):

[![Support: donate](https://img.shields.io/badge/support-donate-FF5E5B?logo=buymeacoffee&logoColor=white)](https://buymeacoffee.com/gorecode)
[![Source: GitHub](https://img.shields.io/badge/source-github-6E40C9?logo=github)](https://github.com/gorecodecom/petmentor)
[![Bugs: issues](https://img.shields.io/badge/bugs-issues-1F6FEB)](https://github.com/gorecodecom/petmentor/issues)
[![License: GPL-3.0](https://img.shields.io/badge/license-GPL--3.0-3DA639)](https://github.com/gorecodecom/petmentor/blob/main/LICENSE)

