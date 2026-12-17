# AutoQuestTargetMark

Addon für **World of Warcraft: Forever** (`Interface: 16001`). Es zeigt eine Leiste mit Portraits der Questmobs in deiner Nähe. Ein Klick auf einen Button nimmt den Mob ins Ziel und setzt einen Raid-Marker. Ein Ping ist optional.

Weiterentwicklung von [AutoQuestTargetMacro](https://github.com/perschkem/AutoQuestTargetMacro), mit Korrekturen für die Forever-API (moderne Retail-API mit „Secret Values“ wie in Midnight).

## Funktionen

- **Questmobs erkennen:** Das Addon liest den Unit-Tooltip (`C_TooltipInfo.GetUnit`, Zeilentyp 17 = Questtitel mit Quest-ID, 8 = Questziel) und gleicht ihn mit dem Questlog ab. Mobs werden über Namensplaketten, Mouseover, dein Ziel, Fokus und die Ziele deiner Gruppe gefunden.
- **Lernt mit:** Jede erkannte Zuordnung „Questziel → Mobname“ wird gespeichert. Im Kampf ist der Tooltip oft „secret“, dann erkennt das Addon die Mobs trotzdem über diese gespeicherte Zuordnung.
- **Verschieben:** Shift gedrückt halten und die Leiste ziehen, auch wenn sie gesperrt ist (nicht im Kampf). Shift+Klick nimmt nichts ins Ziel.
- **Größe:** Skalierung, Button-Größe und Abstand in den Einstellungen oder per `/aqtm scale` und `/aqtm size`.
- **Ein Klick:** `/cleartarget`, `/targetexact <Name>` und `/tm <Marker>`, optional `/ping`. Der Marker kommt nur dazu, wenn der Mob noch keinen hat (sonst würde `/tm` ihn wieder entfernen).
- **Getappte Mobs** (die schon jemand anderem gehören) bekommen keinen Marker. Die Option lässt sich abschalten.
- **Aufräumen:** Ist das Questziel erledigt, verschwindet der Mob. Hast du ihn 5 Minuten nicht gesehen, ebenfalls (einstellbar, 0 = nie). Rechtsklick entfernt ihn sofort. Mit `/aqtm add` hinzugefügte Mobs bleiben, bis du sie per Rechtsklick entfernst (nicht über `/reload` hinaus).

## Installation

Kopiere den Ordner `AutoQuestTargetMark` nach:

```text
World of Warcraft\_forever_\Interface\AddOns\AutoQuestTargetMark
```

Wenn das alte **AutoQuestTargetMacro** noch installiert ist, deaktiviere es, denn beide nutzen `/aqtm`. Ohne feindliche Namensplaketten sieht das Addon nur dein Ziel, den Mouseover und den Fokus. Deshalb schaltet es sie standardmäßig ein (abschaltbar in den Einstellungen).

## Befehle

| Befehl | Wirkung |
|---|---|
| `/aqtm` | Einstellungen öffnen |
| `/aqtm add` | Aktuelles feindliches Ziel zur Leiste hinzufügen |
| `/aqtm add Name1 Name2` | Mobs per Name hinzufügen (Namen mit Leerzeichen in `"..."` oder mit Komma trennen) |
| `/aqtm test` | Testmodus (bis zu 2 Mobs aus der Nähe) |
| `/aqtm lock` / `unlock` | Leiste sperren/entsperren (Shift+Ziehen verschiebt immer) |
| `/aqtm scale <50-200>` | Skalierung der ganzen Leiste in Prozent |
| `/aqtm size <24-96>` | Größe der Buttons |
| `/aqtm ping` | Ping an/aus |
| `/aqtm plates` | Automatisches Einschalten der feindlichen Namensplaketten an/aus |
| `/aqtm nearby` | Zeigt alle Mobs in Plaketten-Reichweite und ob sie als Questmob erkannt werden |
| `/aqtm scan` | Tooltip-Zeilen von Ziel/Mouseover im Chat ausgeben (Fehlersuche) |
| `/aqtm apicheck` | Prüfen, welche APIs der Client hat |
| `/aqtm forget` | Gelernte Zuordnungen löschen |
| `/aqtm debug` | Debug-Ausgaben an/aus |
| `/aqtm reset` | Position zurücksetzen |

## Grenzen

- Im Kampf kann die Leiste keine Buttons hinzufügen oder entfernen (Blizzard-Combat-Lockdown). Vorhandene Buttons bleiben klickbar, Änderungen erscheinen nach dem Kampf.
- Marker werden nur über den Klick auf die Leiste gesetzt (`/tm` im Makro). `SetRaidTarget` aus Addon-Code sperrt Forever, deshalb gibt es kein automatisches Markieren beim Zielwechsel.
- Blockiert das Spiel trotzdem eine Aktion, schreibt das Addon den Namen der Funktion in den Chat.
- `/ping` wird nur eingefügt, wenn der Client ein Ping-System hat (`C_Ping`).
