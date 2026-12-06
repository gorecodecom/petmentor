# PetMentor testen

Bisher wurde das Addon nur headless (Lua-Stubs) geprüft, **nichts davon im echten Client** (auch nicht die komplett
neue Oberfläche der Version 1.0.0; die Punkte 17-24 prüfen sie). Diese Liste führt Dich
Schritt für Schritt durch alles. Schreib mir pro Punkt kurz, ob es passt (OK), und bei Abweichungen den genauen Text
bzw. das Ergebnis von `/petmentor debug`.

## 0. Vorbereitung

1. Ordner `PetMentor` nach `World of Warcraft/_forever_/Interface/AddOns/` kopieren (die Datei `PetMentor.toc` muss
   direkt darin liegen).
2. Lua-Fehleranzeige einschalten: `/console scriptErrors 1`
3. Spiel starten (oder `/reload`) mit einem **Jäger** (Stufe egal), am besten mit Pet und Wildtier-Training.

## 1. Laden ohne Fehler

- [ ] Kein Lua-Fehler-Popup beim Login oder `/reload`.
- [ ] AddOn-Liste zeigt "PetMentor" (Version 1.1.0), nicht als "inkompatibel" markiert.
- [ ] `/petmentor help` listet die Befehle auf Deutsch.

**Melden bei Fehler:** kompletten Fehlertext (Popup) kopieren.

## 2. Debug-Auszug (wichtigster Test)

Der Auszug zeigt, woher das Spiel den Lernstand liefert. Mach ihn dreimal:

1. Nur eingeloggt, Pet **nicht** gerufen: `/petmentor debug`
2. Pet rufen, **Wildtier-Training-Fenster** öffnen (Zauber "Wildtier-Training"), Fenster offen lassen: `/petmentor debug`
3. Bei einem **Pet-Trainer** (Jägerlehrer für Pets) das Trainerfenster öffnen, offen lassen: `/petmentor debug`

Erwartung: Es öffnet sich ein Fenster mit vorselektiertem Text. **Strg+A, Strg+C**, dann hier im Chat einfügen.
Im Text sollten stehen: Client-Build, API-Liste (yes/NO), Zeilen zum Craft-Fenster (bei 2.), Pet-Zauberbuch (bei 2./3.),
Trainerzeilen (bei 3.).

- [ ] Fenster erscheint, Text ist markiert, Kopieren klappt.
- [ ] Abschnitt "Craft window" zeigt bei 2. Zeilen mit Fähigkeit, Rang, Kosten.
- [ ] `/petmentor debug craft`, `debug pet`, `debug book`, `debug trainer`, `debug map` liefern jeweils nur ihren Teil.
- [ ] Neu: `/petmentor debug learn` listet jeden Rang jeder Fähigkeit als `Klaue [wild, client name ...] r1:2980=yes r2:... =no ...`.
      Das ist der Beleg, ob die Lernzauber auch für **Wildtier-Ränge** gelten (für Pet-Trainer-Ränge ist es bestätigt).
- [ ] Neu: `/petmentor debug stable` zeigt die verschachtelten Tabellen (petAbilities/specAbilities mit Spell-IDs und Namen).
- [ ] Neu: `/petmentor debug api` listet C_*-Namespaces und globale Funktionen mit Craft/Train/Stable/PetAbilit/BeastTrain im Namen.
- [ ] Im Pet-Zauberbuch-Abschnitt stehen Begleiterbefehle/-haltungen und "Schnellerer Angriff" mit dem Zusatz `skipped: ...`.

**Melden:** alle drei Auszüge einfügen (auch wenn Abschnitte leer sind, das ist genau die Information, die ich brauche).

## 3. Gelernter Stand (Quellen)

Das Addon unterscheidet vier Zustände: **neu** (grün, eine vollständige Quelle belegt, dass Du den Rang nicht hast),
**wahrscheinlich neu (unbestätigt)** (hellgrün mit `*`, nur Teilquellen gelesen), **bekannt** (grau) und
**unbekannt** (gelb `?`, nichts gelesen).

1. Wildtier-Training-Fenster öffnen, kurz warten, schließen (falls es das im Client gibt).
2. `/petmentor known`

- [ ] Es erscheint eine Zeile "Wildtier-Training-Fenster: zuletzt gelesen ..." mit Anzahl Einträgen und die Liste der
      höchsten bekannten Ränge pro Fähigkeit.
- [ ] Die Ränge stimmen mit Deinem Wildtier-Training überein (Fähigkeit und Rang vergleichen).
- [ ] Mehrfaches Öffnen mit weniger Zeilen senkt keinen bekannten Rang.
- [ ] Pet rufen: Quelle "Pet-Zauberbuch" erscheint (Hinweis "nur aktives Pet"); allein ergibt sie nur "wahrscheinlich neu",
      nie "neu".
- [ ] Quelle "Wildtier-Training (Lernzauber)" erscheint schon nach dem Login (ohne Fenster, ohne Pet) und liefert
      Trainer- **und** Wildtier-Ränge; Ränge darüber sind "neu" (grün), nicht "wahrscheinlich neu".
- [ ] Pet-Trainer öffnen: Quelle "Pet-Trainer-Fenster" erscheint (Zeilen mit "used" zählen jetzt, vorher 0 Einträge);
      Trainer-Fähigkeiten (Knurren usw.) sind "neu"/"bekannt".
- [ ] Sonic Blast / Überschall hat keine Lernzauber: sein Stand kommt nur aus dem Pet-Zauberbuch oder manuell.
- [ ] Tab "Gelernter Stand" zeigt dieselben Werte, die Quellen mit Zeitstempel und die Zeile "Abdeckung" (vollständig /
      teilweise / keine) je Fähigkeitsart.
- [ ] Ohne jede Quelle (frischer Charakter / SV gelöscht): gelber Hinweis "Gelernter Stand noch nicht gelesen ...",
      alle Ränge gelb "?", kein Alarm.
- [ ] Mouseover auf einem Kartensymbol zeigt zwei Zeilen: "Wildtierdaten: ..." und "Lehrdaten: ...".

**Melden bei Abweichung:** welche Fähigkeit/Rang falsch ist und den Auszug aus Punkt 2.

## 4. Manuelle Markierungen

- [ ] `/petmentor mark Klaue 5` meldet "Als gelernt markiert", `/petmentor known` bzw. Tab zeigt Rang >= 5.
- [ ] `/petmentor unmark Klaue 5` setzt Rang 5 auf "nicht gelernt" (höchster Rang danach 4 oder weniger), auch wenn eine
      andere Quelle ihn kennt.
- [ ] Im Tab: "+" erhöht, "-" senkt, "Zurücksetzen" entfernt die manuelle Markierung (Kennzeichnung "[manuell]").
- [ ] Englische Namen gehen auch: `/petmentor mark claw 5`.
- [ ] Ungültiger Rang (`mark Klaue 99`) gibt eine Meldung, keinen Fehler.

## 5. Zonensuche

Im Tab "Zone" oder per `/petmentor zone <Text>`:

- [ ] `durotar` und `Durotar` (Groß-/Kleinschreibung egal) zeigt Durotar.
- [ ] `brachland` zeigt Brachland (= The Barrens), `barrens` auch.
- [ ] `elwynn` findet den Wald von Elwynn, `wald von` ebenfalls (bei mehreren Treffern erscheinen Knöpfe zum Auswählen).
- [ ] Umlaute: `Schlingendorntal` (oder Teil davon, auch `Schlingendorn`) und `Ungoro` / `un'goro` funktionieren.
- [ ] Unsinn (`xyzzy`) zeigt "Keine Zone gefunden", kein Fehler.
- [ ] "Aktuelle Zone" nimmt die Zone, in der Du stehst (auch in einer Unterzone/Stadt); `/petmentor here` ebenso.
- [ ] Jede Zeile zeigt Name, Stufe, Familie, ggf. Elite/Selten, Ränge farbig (grün neu, grau bekannt, gelb unbekannt)
      mit Pet-Stufe, Position bzw. "Position unbekannt".
- [ ] Wildtiere über Deiner Stufe sind mit "noch nicht zähmbar: Stufe X" markiert.
- [ ] Am Ende der Liste steht genau **eine** Zeile "Pet-Trainer · N Fähigkeiten mit neuen Rängen" (Klick zeigt die Tabelle).

**Melden:** Zone, erwartetes vs. angezeigtes Ergebnis.

## 6. "Alle anzeigen"

- [ ] Häkchen aus: nur Wildtiere mit mindestens einem neuen oder wahrscheinlich neuen Rang (bei unbekanntem Lernstand: alle mit Lehrdaten, gelb). Gibt es Wildtiere ohne Lehrdaten, steht oben die Zeile "N Wildtiere ohne Lehrdaten (mit 'Alle anzeigen' auflisten)".
- [ ] Häkchen an: alle Wildtiere der Zone, auch "Lehrdaten unbekannt" (gelb) und solche, bei denen alles bekannt ist (grau).
- [ ] Die Einstellung bleibt nach `/reload` erhalten.

## 7. Fähigkeitssuche

- [ ] Tab "Fähigkeit": links Liste (erst Wildtier-, dann Pet-Trainer-Gruppe), Namen deutsch.
- [ ] `Klaue` wählen, die Rangleiste zeigt R1-R8 mit Pet-Stufe; Rang 5 zeigt Wildtiere nach Stufe sortiert mit Zonen.
- [ ] `/petmentor ability klaue 5` springt direkt dorthin; `/petmentor ability growl` zeigt "wird von Pet-Trainern gelehrt".
- [ ] Status-Farben passen zum Lernstand aus Punkt 3.

## 8. Automatikmodus

- [ ] Option "Automatikmodus" ist standardmäßig an (`/petmentor config`).
- [ ] Zonenwechsel (Flugpunkt/Grenze) mit gelesenem Lernstand: nach ca. 2 Sekunden Chatzeile "PetMentor: In <Zone> lernbar: ..." und ein
      kleines Fenster mit Knopf "PetMentor öffnen"; Fenster verschwindet nach ca. 20 s oder per X.
- [ ] Dieselbe Zone nochmal betreten: **keine** zweite Meldung (pro Sitzung einmalig).
- [ ] Zonenwechsel **im Kampf**: Meldung kommt erst nach dem Kampf.
- [ ] Lernstand unbekannt: keine Alarmmeldung, nur einmal der Hinweistext.
- [ ] Nur Pet-Zauberbuch gelesen: Alarm nur mit dem Zusatz "(unbestätigt)".
- [ ] `/petmentor auto off` schaltet ab (keine Meldungen mehr), `auto on` wieder an.
- [ ] Chat- und Fenster-Hinweis lassen sich in den Optionen einzeln abschalten.

## 9. Weltkarte

- [ ] Tab "Zone", Zone mit bekannten Positionen wählen, "Auf Karte zeigen" anhaken, Weltkarte öffnen (M) und die
      Zone anzeigen: kleine Symbole (Familien-Icon) an den Spawn-Gebieten.
- [ ] Mouseover: Name, Stufe, gelehrte Ränge, "Bekanntes Spawn-Gebiet (keine Live-Position)", Quelle.
- [ ] Andere Zone auf der Karte: dort nur Symbole, falls die Auswahl dort Spawns hat.
- [ ] "Karte leeren" bzw. `/petmentor map clear` entfernt die Symbole.
- [ ] Option "Markierungen auf der Weltkarte" aus: keine Symbole.
- [ ] Die Weltkarte funktioniert unverändert (kein Lua-Fehler beim Öffnen/Wechseln der Karten).

**Melden bei Fehler:** Lua-Fehlertext, Zone, ob Symbole fehlen oder falsch sitzen.

## 10. Minimap

- [ ] Auswahl wie in Punkt 9 aktiv, in der Zone stehen: Symbole auf der Minimap, sobald Spawn-Gebiete in Reichweite sind.
- [ ] Beim Laufen wandern die Symbole korrekt (Richtung stimmt: Ziel im Norden = oben bei fester Minimap).
- [ ] **Minimap drehen** (Optionen > Minimap > Minimap drehen): Symbole drehen mit, Ziel vor Dir = oben.
- [ ] Zoomen der Minimap ändert die Abstände passend.
- [ ] In Instanzen/Dungeons: keine Symbole, kein Fehler.
- [ ] Mouseover auf einem Symbol zeigt den Tooltip.
- [ ] Option "Markierungen auf der Minimap" aus: Symbole weg.

## 11. Wegpunkte / TomTom

Ohne TomTom:
- [ ] Knopf "Wegpunkt" in einer Zeile mit bekannten Spawns setzt den normalen Kartenwegpunkt (Markierung auf der Karte) oder
      meldet verständlich, dass es nicht geht.

Mit TomTom (Addon aktiv) und Option "TomTom für Wegpunkte nutzen":
- [ ] Der Knopf setzt einen TomTom-Pfeil zum nächsten Spawn.
- [ ] Option aus: es wird der normale Wegpunkt genutzt.

## 12. Dungeon-Wildtiere

- [ ] Wildtier, das nur in einem Dungeon vorkommt (z. B. Höhlen des Wehklagens): Zeile zeigt "Im Dungeon: ...", **kein**
      Pin, kein Wegpunkt-Knopf.

## 13. Gesammelte Namen (deutscher Client)

1. Ein Wildtier der Datenbank anvisieren (Target) oder mit der Maus darüberfahren.
2. Ein Wildtier anvisieren, das **nicht** in der Liste ist (z. B. ein neues Forever-Tier).

- [ ] Der angezeigte Name des ersten Tiers entspricht dem deutschen Clientnamen.
- [ ] Das zweite Tier erscheint in seiner Zone als "[gesammelt]" mit "Lehrdaten unbekannt".
- [ ] Optionen > "Gesammelte Daten löschen" entfernt es wieder.
- [ ] Keine Abstürze, wenn Du Spielerpets oder Spieler anvisierst.

## 14. Nicht-Jäger

Mit einem anderen Charakter (z. B. Krieger):
- [ ] Kein Fehler beim Login, keine Auto-Meldungen.
- [ ] Fenster lässt sich öffnen, Suche funktioniert; alle Ränge erscheinen als "Lernstand unbekannt" (gelb); Hinweis
      "kein Jäger: gelernter Stand wird nicht erfasst" unten im Fenster.

## 15. Robustheit: leere/fehlende SavedVariables

Das Spiel komplett beenden, dann in `WTF/Account/<ACCOUNT>/SavedVariables/` die Datei `PetMentor.lua` (und
`.lua.bak`) umbenennen, im Charakterordner `WTF/Account/<ACCOUNT>/<Realm>/<Charakter>/SavedVariables/` ebenso. (Alternativ
den Inhalt durch `PetMentorDB = "kaputt"` ersetzen.)

- [ ] Login ohne Lua-Fehler, Einstellungen stehen auf Standard (Automatik an usw.).
- [ ] `/petmentor known` zeigt "noch nicht gelesen" und der Hinweis erscheint; Suche funktioniert.
- [ ] Optionen-Tab zeigt unten "SavedVariables: Account defaulted, Charakter defaulted".
- [ ] Nach dem Neulesen (Wildtier-Training öffnen) ist der Lernstand wieder da.

## 16. Allgemein

- [ ] Fenster lässt sich verschieben, Position bleibt nach `/reload` und nach Schließen/Öffnen (auch wenn die Wildtierausbildung
      es öffnet: gleiche Stelle wie sonst). Knopf "+" links neben "L": Fenster springt in die Mitte und öffnet danach wieder dort.
      Ohne gespeicherte Position öffnet es in der Bildschirmmitte.
- [ ] ESC schließt das Fenster.
- [ ] Der Tab "Optionen" zeigt Version, Datenstand 1.60.1.70938 und alle Häkchen funktionieren (bleiben nach `/reload`).
- [ ] Im Kampf wird nichts Schweres ausgelöst (keine Fehler beim Kampfbeginn mit offenem Fenster).

## 17. Neues Fenster (Rahmen, Tabs, Schriften)

- [ ] Fenster im Blizzard-Stil mit Porträt (Wildtier-Training-Symbol), Titel "PetMentor 1.1.0", Tabs **unten**
      (Zone, Fähigkeit, Gelernter Stand, Optionen); kein roter Knopfblock oben mehr, keine riesigen Schriften.
- [ ] Verschiebbar, bleibt im Bildschirm, Position bleibt nach `/reload`, ESC schließt.
- [ ] Listen haben die moderne Scrollleiste; Scrollen mit dem Mausrad funktioniert.
- [ ] Kein Lua-Fehler beim Öffnen und beim Wechsel aller Tabs (auch im Kampf: Fenster öffnen/schließen).

## 18. Zone-Tab und Suche

- [ ] Oben ein Suchfeld: `durotar` -> Dropdown "Zonen"; Enter bei genau einem Treffer öffnet ihn direkt.
- [ ] Wildtiernamen: `Waldspinne`, `forest spider`, `Giftzahnbrutmutter` (Teil des Namens, Groß-/Kleinschreibung und
      Umlaute egal) -> Gruppe "Wildtiere" mit Stufe, Familie und Zone; Klick öffnet Zone und Detail des Tiers.
- [ ] Name, den Du per Target/Mouseover im Spiel gesehen hast (auch abweichend vom Datenbestand), wird gefunden.
- [ ] Fähigkeiten: `klaue` -> Gruppe "Fähigkeiten"; `klaue 5` springt in den Fähigkeit-Tab mit Rang 5.
- [ ] Kopfzeile "Durotar · N neue Ränge bei M Wildtieren"; bei unbekanntem Lernstand "... Lernstand unbekannt" plus gelber Hinweis.
- [ ] Linke Liste: Familien-Symbol, Name (nach bestem Status gefärbt), "Stufe 1-2 · Eber", rechts kleine Fähigkeitssymbole
      mit Rangzahl in Statusfarbe; Mouseover auf einem Symbol zeigt Name, Rang, Pet-Stufe, Status.
- [ ] Erste Zeile ist automatisch gewählt und füllt das Detail rechts; Klick auf andere Zeilen wechselt es.
- [ ] Legenden-Knopf "L" oben rechts im Fenster (unter der Titelleiste): Tooltip mit Legende (neu/wahrscheinlich neu */bekannt/unbekannt), Rare/Elite, Kartenpunkte, Datenstand, Quellen.
- [ ] "Alle anzeigen" und "Nur Rare" filtern wie beschrieben; beide Einstellungen bleiben nach `/reload`.
- [ ] Die Zeile "N Wildtiere ohne Lehrdaten" steht in der Liste (Klick = alle anzeigen).

## 19. Rare/Elite

Daten: `rare = true` (81 Tiere) und `elite = true` (81 Tiere), 10 Tiere haben beides (Selten-Elite).

- [ ] Elite: goldener Rahmen am Symbol und goldene Markierung "Elite" neben dem Namen; Rare: silberner Rahmen und
      Markierung "Selten"; beides: "Selten-Elite" in Gold. Gilt in der Zonenliste, der Fähigkeitsliste, dem Detail-Kopf,
      den Suchtreffern, dem Hinweisfenster/Chat bei Zonenwechsel und den Tooltips von Weltkarte und Minimap.
- [ ] "Nur Rare" zeigt nur seltene und seltene Elite-Tiere (z. B. Westfall: Vultros), die Kopfzeile zählt entsprechend.

## 20. Detailansicht: Modell und Minikarte

- [ ] Header: Name in Qualitätsfarbe, "Stufe 6-7 · Eber", Tag Rare/Elite; Mouseover auf dem Symbol zeigt Quellen.
- [ ] Modell: ein 3D-Modell des Tiers erscheint (Ziehen dreht, Mausrad zoomt). **Erwartung offen:** erscheint keins
      (Classic-NPC-IDs), bleibt nach ca. 1 Sekunde das große Familien-Symbol, ohne Fehler. Bitte melden, was passiert.
- [ ] "Lehrt": je Fähigkeit Symbol, Name + Rang, Pet-Stufe und Statuszeile (Neu grün / Wahrscheinlich neu* hellgrün /
      Bekannt grau / Unbekannt gelb); bei Tieren ohne Daten "Lehrdaten unbekannt".
- [ ] Minikarte (ca. 300x190): Kartenkacheln der Zone, Punkte an den bekannten Spawnbereichen, Beschriftung
      "bekannte Spawnbereiche"; Dungeon-Tiere oder Tiere ohne Spots zeigen "Im Dungeon: ..." bzw. "Position unbekannt".
- [ ] Stehst Du in der gezeigten Zone, erscheint Dein Standort als hellblauer Punkt und wandert beim Laufen.
- [ ] Hat ein Tier Spots in mehreren Zonen, wechselt der Knopf über der Karte die Zone.
- [ ] "Auf Weltkarte zeigen" öffnet die Weltkarte dieser Zone mit den Pins des Tiers (im Kampf: Hinweis, kein Fehler).
- [ ] "Wegpunkt" setzt einen Wegpunkt zum nächsten Spot (TomTom nur mit aktivierter Option, sonst Kartenwegpunkt).

## 21. Fähigkeit-Tab

- [ ] Filterfeld über der Liste filtert nach deutschem/englischem Namen (`klau`, `claw`, `knur`).
- [ ] Liste: Symbol, Name, "Rang 2/8", Zahl der neuen Ränge rechts (grün; hellgrün bei `*`; gelbes `?` bei unbekanntem Stand).
- [ ] Rangleiste: je Rang ein Knopf "R3" mit Pet-Stufe darunter, in Statusfarbe; der gewählte ist hervorgehoben.
- [ ] Darunter die lehrenden Tiere nach Stufe sortiert (Zone in der Unterzeile, Rare/Elite markiert); rechts das Detail.
- [ ] Pet-Trainer-Fähigkeit (z. B. Knurren): statt Tieren "Lehrer: Pet-Trainer" mit Rang, Pet-Stufe, Trainingspunkten.
- [ ] `/petmentor ability klaue` ohne Rang wählt den nächsten Rang, der Dir fehlt.

## 22. Gelernter-Stand-Tab

- [ ] Raster aus Kacheln (Symbol, Name, "Rang 5/8", Fortschrittsbalken); Punkt oben rechts: grün vollständig, gelb teilweise,
      grau keine (Tooltip nennt die Abdeckung).
- [ ] "+" / "-" / "R" ändern die manuelle Markierung (Kennzeichnung "[manuell]"); "Neu einlesen" liest alle Quellen und ersetzt
      deren gespeicherten Stand (Ränge, die eine Quelle nicht mehr meldet, verschwinden).
- [ ] Erster Login nach dem Update: Chatzeile "Der gespeicherte Lernstand gehörte einem anderen Charakter ..." bei jedem Jäger mit
      altem Stand; danach zeigt "Gelernt" nur, was dieser Charakter liest. Charakter löschen, gleichnamig neu erstellen: wieder
      die Chatzeile, kein Fortschritt des alten Charakters.
- [ ] Unten: Quellen mit Lesezeit und "Abdeckung: ...".

## 23. Minimap-Button

- [ ] Runder Knopf mit Wildtier-Training-Symbol am Rand der Minimap; Tooltip nennt Linksklick/Rechtsklick/Ziehen.
- [ ] Linksklick öffnet/schließt das Fenster, Rechtsklick öffnet die Optionen.
- [ ] Ziehen verschiebt ihn um die Minimap (auch bei eckiger Minimap); Position bleibt nach `/reload`.
- [ ] `/petmentor minimap off` / `on` und die Option "Minimap-Button anzeigen" blenden ihn aus/ein.
- [ ] Eintrag in der AddOn-Übersicht der Minimap (Addon Compartment), falls der Client sie hat; Klick öffnet das Fenster.

## 24. Hinweisfenster (Automatikmodus)

- [ ] Jede Zeile beginnt mit dem Fähigkeitssymbol, kurze Fassung "Klaue 5 (Tier A, Tier B Selten) - Pet 16".
- [ ] "wahrscheinlich neu" steht als `*` hinter der Zeile, unten erscheint die Legende "* unbestätigt".

## 25. Pet-Reiter und Wildtierausbildung

Voraussetzung: Jäger mit Pet, das nicht auf der höchsten Stufe ist.

- [ ] Tab "Pet": Kopf zeigt Modell (oder Familien-Symbol), Name, "Stufe 10 Katze", EP-Balken mit "848 / 1900 EP · 1052 bis Stufe 11",
      Stimmung (zufrieden grün / neutral gelb / unglücklich rot), Treue-Name und "Ausbildungspunkte: N frei (X gesamt, Y verwendet)".
- [ ] Tooltip auf der Ausbildungspunkte-Zeile nennt die Rohwerte. **Bitte prüfen:** stimmt "frei" mit dem Wert im Fenster der
      Wildtierausbildung überein (Annahme: gesamt - verwendet)?
- [ ] Ohne gerufenes Pet: Hinweis "Kein Pet gerufen ..." und Liste der eingestallten Pets.
- [ ] Liste "Kann beigebracht werden": nur Ränge, die Du kennst, die die Familie Deines Pets lernen kann und die das Pet noch nicht
      hat (Beispiel Katze mit Beißen 2 und Klaue 1: Beißen 1/2 und Klaue 1 erscheinen **nicht**, Klaue 2 schon).
- [ ] Jede Zeile: Symbol, Name + Rang, AP-Kosten (oder "?"), Pet-Stufe, Status; "Nicht möglich" (einklappbar) nennt den Grund
      ("Pet-Stufe 8 nötig" / "Zu wenig Ausbildungspunkte (3 nötig, 1 frei)").
- [ ] "Bekannte zeigen" blendet "Kennt das Pet bereits" ein; "Auch andere Familien zeigen" listet z. B. Sturmangriff (Eber) als
      "Die Familie des Pets kann das nicht lernen".
- [ ] "Wildtierausbildung öffnen" (Fenster geschlossen) öffnet das Blizzard-Fenster per Zauber 5149; der Knopf funktioniert auch
      nach einem Kampf, im Kampf wird er nicht verändert (kein "action blocked"-Fehler).
- [ ] Öffnet sich die Wildtierausbildung (Option "Pet-Reiter beim Öffnen der Wildtierausbildung zeigen" an), erscheint PetMentor
      rechts der Bildschirmmitte auf dem Pet-Tab und der Status zeigt "Wildtierausbildung ist geöffnet ...".
- [ ] Bei geöffnetem Fenster haben beibringbare Zeilen einen Knopf "Zeigen": Klick legt eine goldene Markierung über die passende
      Zeile im Blizzard-Fenster (ist sie weggescrollt, sagt der Chat "dorthin scrollen"; scrollst Du hin, erscheint die Markierung).
      Zeile anklicken, dann "Ausbilden": das Pet lernt den Rang **ohne** "Aktion blockiert"-Meldung, die Markierung verschwindet.
      Das Spiel lässt Addons im Fenster der Wildtierausbildung nicht selbst ausbilden (`BuyTrainerService` wird geblockt).
- [ ] Ist im Blizzard-Fenster der Typfilter "verfügbar" aus, erscheint der gelbe Hinweis; PetMentor ändert den Filter nicht.
- [ ] Nach dem Schließen des Fensters bleiben die Kosten (aus dem Cache) sichtbar; unbekannte zeigen "?".
- [ ] Option aus: das Öffnen der Wildtierausbildung öffnet PetMentor nicht.
- [ ] Beim normalen Pet-Trainer (NPC) bleibt der Lernstand unverändert (Quelle "Pet-Trainer-Fenster", Trainer-Fähigkeiten
      vollständig); die Wildtierausbildung liefert die neue Quelle "Wildtierausbildung-Fenster" (teilweise Abdeckung).
- [ ] `/petmentor pet` öffnet den Tab; `/petmentor debug trainer` und `debug pet` enthalten die Pet-Infos und je Zeile Kosten/Stufe.

## 26. Pet-Reiter: Fensterstatus, Stimmung, Futter, Legende

- [ ] Wildtierausbildung über den PetMentor-Knopf öffnen: Knopf verschwindet. **Fenster schließen (X oder ESC):** der Knopf
      "Wildtierausbildung öffnen" kommt sofort zurück, der grüne Text "ist geöffnet" verschwindet (spätestens nach ca. 1 s, auch
      wenn der Client kein TRAINER_CLOSED sendet). Erneut öffnen funktioniert.
- [ ] `/petmentor debug trainer` enthält die Zeile "PetMentor window state: windowOpen=..., verified open=..., ClassTrainerFrame
      shown=..., last TRAINER_SHOW=..., last close=... (event|poll)". **Bitte einmal mit offenem und einmal mit geschlossenem Fenster.**
- [ ] Stimmung deutsch: 1 = Unglücklich (rot), 2 = Zufrieden (gelb), 3 = Glücklich (grün).
- [ ] Stimmungsbalken (falls `UnitPower("pet", 4)` Werte liefert): drei Zonen mit Strichen bei 1/3 und 2/3, Füllung in der Zonenfarbe,
      Text "Glücklich · 82 %"; Tooltip mit Regeln (Glücklich +25 % Schaden, Zufrieden normal, Unglücklich −25 %, Treue sinkt, Pet kann
      weglaufen; "Classic-Regeln, in Forever nicht verifiziert") und Rohwert. Ohne Wert nur der Stufentext.
      **Bitte prüfen:** Rohwert/Maximum (Classic: 1.050.000), sinkt der Balken mit der Zeit, steigt er nach dem Füttern?
- [ ] `/petmentor debug pet` zeigt `UnitPower/UnitPowerMax(pet, happiness 4)`, `GetStablePetFoodTypes(slot)` samt Tabelle und "PetMentor diet".
- [ ] Abschnitt "Futter (N)" am Ende der Pet-Liste: "Nahrung: Fleisch, Fisch" (Katze), danach passende Gegenstände aus den Taschen mit
      Symbol, Name, Anzahl, Gegenstandsstufe, höchste zuerst; stark veraltetes Futter ist als "bringt wenig" markiert (Tooltip: Classic-Regel,
      unverifiziert). Ohne passendes Futter: "Kein passendes Futter in den Taschen" plus Nahrungsliste.
- [ ] Futter kaufen/wegwerfen aktualisiert die Liste kurz danach (BAG_UPDATE_DELAYED).
- [ ] Zeile anklicken wählt das Futter (gelbe Markierung); der Knopf "Füttern: <Name>" rechts oben (unter dem Öffnen-Knopf) füttert das Pet
      mit genau diesem Gegenstand (Zauber "Tier füttern" + Gegenstand). **Offen/ungeprüft:** funktioniert das Makro `/cast ...` + `/use <Tasche> <Platz>`?
- [ ] Beide Knöpfe (Öffnen, Füttern) erscheinen nur auf dem Pet-Tab bei sichtbarem Fenster, verschwinden beim Tabwechsel, beim Schließen des
      Fensters und bei Kampfbeginn; ESC/Schließen im Kampf bleibt ohne "Aktion blockiert"-Meldung.
- [ ] Genau ein Legenden-Knopf "L" (oben rechts, unter der Titelleiste), auf allen Tabs an derselben Stelle; der Tooltip passt zum aktiven Tab
      (Pet: Stimmungsregeln und Futter-Hinweis; Zone/Fähigkeit: Rare/Elite und Kartenpunkte; Gelernter Stand: Abdeckungspunkte). Kein "i"-Knopf mehr.

## 27. Pet-Reiter Umbau, Zonenhinweis, Zonen-Tab

- [ ] Kopfbereich: Der Knopf "Wildtierausbildung öffnen" und der Text "Wildtierausbildung ist geöffnet ..." stehen **an derselben Stelle**
      (oben rechts); nie beides gleichzeitig. Futter-Knopf/"Füttern (kein Futter)" darunter; darunter eine Hinweiszeile fester Höhe;
      beim Öffnen/Schließen der Wildtierausbildung verschiebt sich nichts.
- [ ] Mood-Tooltip: nur die drei Stufen mit Wirkung und "Sinkt mit der Zeit, schneller im Kampf; Füttern stellt sie wieder her."
      (kein "Classic-Regeln"-Hinweis, kein "Rohwert"); ohne Rohwert kein Balken.
- [ ] Liste mit einklappbaren Abschnitten "[-] Beibringen (N)", "[-] Noch zu lernen (N)", "[-] Futter (N)", optional "Kennt das Pet bereits"
      (Häkchen "Bekannte zeigen"); Einklappen bleibt nach `/reload` erhalten.
- [ ] "Beibringen": eine Liste; jede Zeile zeigt ihren Zustand direkt: grün "Kann beigebracht werden" (+ Knopf "Zeigen" bei geöffnetem
      Fenster) oder gelb/rot der Grund ("Zu wenig Ausbildungspunkte (3 nötig, 1 frei)", "Pet-Stufe 12 nötig", "Nicht im Fenster gelistet").
- [ ] "Noch zu lernen": Fähigkeiten/Ränge, die die Familie Deines Pets lernen kann, Du aber noch nicht; je Fähigkeit der nächste Rang,
      weitere Ränge hinter "[+] N weitere Ränge"; Zeile mit Pet-Stufe, "lernbar von N Wildtieren", bester Quelle (niedrigste Stufe, Zone,
      Selten/Elite); Pet-Trainer-Fähigkeiten zeigen "Lehrer: Pet-Trainer".
- [ ] "Fundorte" öffnet den Fähigkeit-Tab mit genau dieser Fähigkeit und diesem Rang, das beste Wildtier ist vorgewählt.
- [ ] Filterfeld über der Liste filtert alle Abschnitte nach Fähigkeits- oder Futtername (`naturliche` findet "Natürliche Rüstung").
- [ ] Futterzeilen: Spalte zeigt "Stufe 15" (nicht abgeschnitten), "bringt wenig" bleibt.
- [ ] Zonen-Tab: Jedes frische Öffnen des Fensters (`/petmentor`, Minimap-Knopf, AddOn-Übersicht) zeigt sofort die aktuelle Zone; die Eingabeaufforderung
      erscheint nur, wenn sie nicht ermittelbar ist. Eine selbst gesuchte Zone bleibt, solange das Fenster offen ist; nach Schließen/Öffnen wieder die aktuelle.
- [ ] Zonen-Tab: Häkchen "Nur für aktuelles Pet" (Standard aus) blendet Ränge aus, die die Familie nicht lernen kann oder die das Pet schon kennt.
- [ ] Zonenhinweis: Standard nur Chatzeile, kein Fenster (Option "Hinweisfenster" aus; auch bei bestehenden Einstellungen einmalig ausgeschaltet).
- [ ] Zonenhinweis "nur für das aktuelle Pet" (Standard an): in Durotar kein "Ducken 1", wenn Dein Pet es schon kennt, und kein "Skorpidgift", wenn die
      Familie es nicht lernen kann. Ohne gerufenes Pet gilt das zuletzt bekannte Pet; kennt das Addon keins, kommt kein Hinweis.
- [ ] Die Chatzeile kommt bei jedem Betreten einer Zone, in der es etwas Neues gibt. Das Hinweisfenster (falls eingeschaltet) kommt pro Zone nur
      einmal und erst wieder, wenn ein neuer Rang dazugekommen ist (bleibt nach `/reload` erhalten); `/petmentor alert reset` und
      "Lernstand-Cache zurücksetzen" zeigen es wieder.

## 28. Tooltip-Hinweis, Tastenbelegung, Empfehlungen

- [ ] Option "Gelehrte Pet-Ränge in Einheiten-Tooltips zeigen" (Optionen, Standard an). Mit der Maus über ein Wildtier der Datenbank (z. B. "Streuner", Wald von Elwynn)
      erscheint im Tooltip eine Zeile "PetMentor: Beißen 2 (Pet-Stufe 8) – Neu" in der Statusfarbe (neu grün, wahrscheinlich neu hellgrün, bekannt grau, unbekannt gelb).
- [ ] Kennt Dein Pet den Rang schon oder kann seine Familie ihn nicht lernen: blaugraue Zeile "nicht für Dein Pet". Ohne Pet gilt das zuletzt bekannte Pet.
- [ ] Wildtier ohne Lehrdaten, Spieler, NPCs und Wildtiere außerhalb der Datenbank: keine PetMentor-Zeile. Option aus: keine Zeile. Nicht-Jäger: keine Zeile.
- [ ] Präriewolfalpha (Mulgore) überfahren: Das Spiel zeigt "Beißen 2", PetMentor danach nur noch "Beißen 2", kein "Wutgeheul 1"
      mehr (auch nach `/reload`, im Zonen-Reiter und im Fähigkeiten-Reiter bei Wutgeheul 1).
- [ ] Zonenhinweis im Chat: nur ein "PetMentor:" am Zeilenanfang.
- [ ] Der Kratzer / Flachlandstreuner überfahren (Spiel zeigt keine Fähigkeit): Zonen-Reiter zählt sie unter "N Wildtiere lehren keine
      Fähigkeiten" statt "ohne Lehrdaten"; ihre Detailansicht sagt "lehrt keine Fähigkeiten (im Spiel gesehen)".
- [ ] Ein Tier mit vielen Fähigkeiten zeigt höchstens vier Zeilen, danach "...". Kein Lua-Fehler beim Überfahren von Einheiten, auch im Kampf.
- [ ] Optionen > Tastenbelegung: eigene Kategorie "PetMentor" (keine Zeile "HEADER_PETMENTOR"), darin "PetMentor-Fenster öffnen oder schließen" und "PetMentor-Pet-Reiter öffnen oder schließen"
- [ ] Fenster-Taste: öffnet den Zonen-Reiter, zweiter Druck schließt (egal welcher Reiter offen ist)
- [ ] Pet-Taste: öffnet den Pet-Reiter, zweiter Druck schließt; auf einem anderen Reiter wechselt sie zum Pet-Reiter
      bzw. den Pet-Tab (auch im Kampf, ohne "Aktion blockiert"-Meldung).
- [ ] Pet-Tab: Abschnitt "Empfohlen (N)" direkt nach "Noch zu lernen", einklappbar (bleibt nach `/reload` erhalten), 3-5 Einträge.
- [ ] Jeder Eintrag: Symbol, Fähigkeit + **höchster sinnvoller Rang** (niedrigere Ränge derselben Fähigkeit fehlen), Pet-Stufe-Anforderung höchstens Pet-Stufe (bis +5 gelb
      markiert "Pet-Stufe noch nicht erreicht"), bestes Wildtier mit Selten/Elite-Markierung und Zone.
- [ ] Reihenfolge: Wildtiere in der aktuellen Zone zuerst, dann derselbe Kontinent, dann der Rest; innerhalb davon das Wildtier mit der Stufe nahe an Deiner.
      Zu hochstufige Wildtiere (über Deiner Stufe) werden nicht empfohlen.
- [ ] Klick auf die Zeile öffnet das Wildtier im Zonen-Tab; "Fundorte" öffnet den Fähigkeit-Tab mit Rang und Wildtier.
- [ ] **Offen/ungeprüft:** Kontinent-Erkennung über `C_Map` (parentMapID bis Kontinent); bitte melden, wenn Wildtiere vom selben Kontinent nicht vor fremden stehen.

## 29. Fähigkeiten-Links und Zonenfilter

- [ ] Detailansicht (Zonen- und Fähigkeit-Tab), Liste "Lehrt": Mouseover hebt einen Eintrag hervor, der Tooltip endet mit "Klicken: in Fähigkeiten anzeigen".
- [ ] Klick auf einen Eintrag (z. B. "Ducken Rang 1") öffnet den Fähigkeit-Tab mit genau dieser Fähigkeit, diesem Rang und diesem Wildtier in der Lehrerliste.
- [ ] Im Fähigkeit-Tab wechselt der Klick auf eine andere gelehrte Fähigkeit des Tiers Fähigkeit und Rang direkt (kein Tabwechsel nötig).
- [ ] Zonen-Tab: Klick auf ein kleines Fähigkeitssymbol rechts in einer Wildtierzeile öffnet dieselbe Ansicht für **diese** Fähigkeit/diesen Rang; die Zeile wird dadurch **nicht**
      ausgewählt (Auswahl und Detail rechts bleiben vorher/nachher gleich). Bei mehreren Symbolen führt jedes zu seiner eigenen Fähigkeit.
      Ein Klick auf die Zeile außerhalb der Symbole wählt sie weiterhin aus.
- [ ] Fähigkeit-Tab mit gewählter Wildtier-Fähigkeit: unter der Rangleiste, unter der Überschrift "N lehrende Wildtiere", ein Dropdown "Alle Zonen (N)" plus jede Zone, in der ein
      Lehrer dieses Rangs vorkommt, mit Anzahl; die aktuelle Zone steht zuerst und ist markiert, der Rest alphabetisch.
- [ ] Zone wählen: Liste zeigt nur Lehrer dieser Zone, Überschrift "4 von 13 lehrenden Wildtieren"; die Minikarte der Detailansicht zeigt die gewählte Zone.
- [ ] Gewähltes Wildtier bleibt ausgewählt, wenn es noch in der Liste ist, sonst wird das erste gewählt.
- [ ] Rang oder Fähigkeit wechseln: Filter bleibt, solange die Zone dafür Lehrer hat, sonst springt er auf "Alle Zonen".
- [ ] Pet-Trainer-Fähigkeiten zeigen kein Dropdown. Das Dropdown sieht wie die übrigen Blizzard-Dropdowns aus (bei älteren Clients ersatzweise das klassische Menü).

## 30. Pet-Hinweise: Hunger und seltene Wildtiere

- [ ] `/petmentor test hunger`: kleines Hinweisfenster mit Pet-Name, "Glückseligkeit: Unglücklich" und - bei Futter in den Taschen - Knopf "Füttern: <Futter> (<Anzahl>)",
      sonst der Text "Kein passendes Futter in den Taschen (Nahrung: ...)". Schließen-Kreuz schließt; ziehen verschiebt, die Position bleibt nach `/reload`.
- [ ] `/petmentor test rare`: Fenster "Seltenes zähmbares Wildtier" mit Name, Selten-Markierung, Stufe, Familie, gelehrten Rängen mit Status und Knopf "Anvisieren"; schließt nach etwa 30 s.
- [ ] Im Kampf zeigen beide Testbefehle nur einen Hinweis im Chat, kein Fenster.
- [ ] Hunger: Pet hungern lassen (nicht füttern) bis "Unglücklich": genau eine Chatzeile "<Pet> ist unglücklich.", leiser Ton, Fenster mit Knopf. Weitere Schwankungen im Bereich
      "Unglücklich" melden nichts neu.
- [ ] Knopf klicken: Pet frisst, Fenster verschwindet. Ist das Pet nach etwa 25 s noch unglücklich, erscheint das Fenster wieder; ist es satt, bleibt es weg.
- [ ] Im Pet-Reiter ein anderes Futter angeklickt: der Knopf im Hinweis nutzt dieses Futter. Beim Verbrauchen/Verschieben von Futter aktualisiert sich der Knopf (Anzahl, Futter).
- [ ] Alles Futter aus den Taschen: Text mit der Nahrung des Pets, kein Knopf. Futter wieder ins Gepäck: Knopf erscheint (außerhalb des Kampfs).
- [ ] Option "Auch erinnern, wenn das Pet nur zufrieden ist": an = Hinweis auch bei "Zufrieden" (mit Satz zu +25 % Schaden), aus = nur bei "Unglücklich". Erneuter Hinweis erst nach
      einem Anstieg über die Schwelle.
- [ ] Pet wird im Kampf hungrig: im Kampf nichts; nach dem Kampf erscheint der Hinweis, falls es noch hungrig ist. Kampfbeginn blendet ein offenes Fenster samt Knopf aus,
      nach dem Kampf kommt es ohne zweite Chatzeile wieder. Kein "Aktion blockiert", kein Lua-Fehler.
- [ ] Pet tot oder weggeschickt: kein Hinweis; wiederbelebt und hungrig: Hinweis. Option "An hungriges Pet erinnern" aus: nie ein Hinweis.
- [ ] Seltenes zähmbares Wildtier anvisieren, überfahren oder (mit eingeschalteten Namensplaketten) in Sichtweite bringen: Chatzeile mit Name, Familie, Stufe, "Selten"/"Selten Elite"
      und gelehrten Rängen samt Status, Raidwarnungs-Ton, Fenster mit Knopf "Anvisieren". Der Knopf visiert das Tier an (`/targetexact`).
- [ ] Dasselbe Tier meldet sich 10 Minuten lang nicht erneut; andere seltene Tiere sofort. Normale Wildtiere, tote Tiere, Spieler und Tiere außerhalb der Datenbank melden nichts.
- [ ] Im Kampf nur Chatzeile und Ton, kein Fenster; Kampfbeginn blendet das offene Fenster aus. Option "Hinweis bei seltenen zähmbaren Wildtieren" aus: nichts.
- [ ] Optionen-Reiter: zwei Spalten, alle Häkchen sichtbar (auch die drei neuen), nichts ragt über den Rand, Häkchen bleiben nach `/reload`.
- [ ] **Offen/ungeprüft:** Ereignisse für die Glückseligkeit (`UNIT_HAPPINESS` bzw. `UNIT_POWER_*` für "pet") und die Namensplaketten-Erkennung auf WoW Forever; bitte melden, wenn ein Hinweis ausbleibt.

## Was ich zu jedem Fehler brauche

1. Der genaue Fehlertext (Popup) oder was angezeigt wurde statt des Erwarteten.
2. Der Auszug `/petmentor debug` (vollständig, nach Punkt 2).
3. Zone, Charakter (Klasse, Stufe) und was zuvor geöffnet war (Wildtier-Training, Pet gerufen, ...).

## 31. Lehrtier

- [ ] Wildtier mit einem Rang zähmen, den Du noch nicht gelernt hast: Pet-Reiter zeigt oben zwei Zeilen, grün "Lehrtier - noch nicht gelernt: <Fähigkeit> <Rang>" und grau "Kämpfe mit ihm, ...", im Chat genau eine Zeile "Lehrtier: ...".
- [ ] Pet wegschicken und wieder rufen / Gefecht verlassen: keine zweite Chatzeile für dasselbe Pet in der Sitzung (nach `/reload` ist eine neue Zeile erlaubt).
- [ ] Mit dem Pet kämpfen, bis der Rang gelernt ist (die Meldung sollte von selbst kommen; sonst Beast-Training-Fenster einmal öffnen oder "Neu einlesen"): Chatzeile "Alles gelernt, was <Pet> Dir beibringen kann. ..." genau einmal, leiser Ton; die Hinweiszeile im Pet-Reiter verschwindet.
- [ ] Haupt-Pet (kennt nur gelernte Ränge) rufen: weder Zeile noch Chatausgabe.
- [ ] Lernstand unbekannt (Optionen > Lernstand zurücksetzen, nichts gelesen): keine Lehrtier-Meldung.
- [ ] Option "Lehrtier-Hinweise" aus: keine Chatzeilen und keine Hinweiszeile im Pet-Reiter.

## 32. Beste Zonen

- [ ] Pet-Reiter mit aktivem Pet: Abschnitt "[-] Beste Zonen (N)" direkt unter "Empfohlen", höchstens 3 Zonen, keine Dungeons.
- [ ] Zeile 1 "<Zone> - N neue Ränge" (bei 1: "1 neuer Rang"), Zeile 2 die Fähigkeiten mit Rang; Ränge über der Pet-Stufe gelb.
- [ ] Gleiche Rangzahl: aktuelle Zone zuerst, dann Zonen auf demselben Kontinent, dann der Rest (z. B. im Brachland Ashenvale vor
  Alterac und Vorgebirge des Hügellands).
- [ ] Klick auf eine Zone öffnet den Zonen-Reiter mit dieser Zone.
- [ ] Abschnitt einklappen, Fenster schließen und öffnen: bleibt eingeklappt.
- [ ] Alles gelernt oder kein passendes Wildtier: Abschnitt fehlt ganz.
