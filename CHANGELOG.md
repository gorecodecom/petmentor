# Changelog

## 1.1.0

- Pet tab: new collapsible "Best zones (N)" section after "Recommended" with the up to 3 zones where the most new ranks for
  the current pet can be learned right now, listing the abilities and ranks; on equal counts the current zone comes first,
  then zones on the same continent; clicking a zone opens it in the Zone tab.
- Teacher pet hints (option "Teacher pet hints", default on): when the active pet carries a rank you have not learned yet, the
  Pet tab shows a hint on top and chat names the ranks once per pet; once everything is learned, chat says the pet can be
  released and your main pet taken out of the stable.
- Feed buttons (Pet tab and hunger reminder) keep long food names on one line inside the button, cut with "...";
  hovering shows the full name.
- TOC carries the CurseForge project ID so the CurseForge app matches installs to the project.

## 1.0.0

First public release for WoW Forever (client 1.60.1).

- Zone tab: beasts in a zone that teach pet ability ranks your hunter has not learned yet, with mini map, 3D model,
  rare/elite tags and map pins; opens on the current zone.
- Ability tab: search by ability or beast name; every beast that teaches a rank, by zone.
- Pet tab: replaces the Beast Training list with only the ranks your pet can still learn, marks the rank to train in the Beast Training window, pet XP,
  happiness, loyalty and training points, diet and a feed button, "still to learn" and "recommended" targets.
- Learned tab: which ranks your hunter knows, read from the client.
- Tooltip hint on tameable beasts: which ranks they teach and what that means for you and your pet.
- Zone alert: a chat line on entering a zone with new ranks for your current pet; optional popup.
- Hunger reminder: chat line, sound and a small movable window with a one-click Feed button when your pet drops to Unhappy
  (or Content, optional). Shown once per drop, after combat if it happened in combat, checked again after feeding.
- Rare beast alert: chat line, sound and a window with a Target button when a rare tameable beast shows up on a nameplate, under
  the mouse or as your target, with what it teaches and what that means for your pet.
- `/petmentor test hunger|rare` previews both alerts; three new options (the Options tab now has two columns).
- Minimap button, addon compartment entry and two key bindings in their own "PetMentor" category.
- English and German.
