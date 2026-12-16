# AutoQuestTargetMark

Addon für **World of Warcraft: Forever** (`Interface: 16001`). Es zeigt eine Leiste mit Portraits der Questmobs in deiner Nähe. Ein Klick auf einen Button nimmt den Mob ins Ziel und setzt einen Raid-Marker. Ein Ping ist optional.

Weiterentwicklung von [AutoQuestTargetMacro](https://github.com/perschkem/AutoQuestTargetMacro), mit Korrekturen für die Forever-API (moderne Retail-API mit „Secret Values“ wie in Midnight).

## Funktionen

- **Questmobs erkennen:** Das Addon liest den Unit-Tooltip (`C_TooltipInfo.GetUnit`, Zeilentyp 17 = Questtitel mit Quest-ID, 8 = Questziel) und gleicht ihn mit dem Questlog ab. Mobs werden über Namensplaketten, Mouseover, dein Ziel, Fokus und die Ziele deiner Gruppe gefunden.
- **Lernt mit:** Jede erkannte Zuordnung „Questziel → Mobname“ wird gespeichert. Im Kampf ist der Tooltip oft „secret“, dann erkennt das Addon die Mobs trotzdem über diese gespeicherte Zuordnung.
- **Ein Klick:** `/cleartarget` und `/targetexact <Name>`, optional `/ping`. Danach setzt das Addon einen Marker, **aber nur, wenn das Ziel noch keinen hat** (sonst würde `/tm` ihn wieder entfernen).
- **Auto-Markieren:** Nimmst du einen bekannten Questmob auf anderem Weg ins Ziel (Tab, Klick), wird er ebenfalls markiert. Die Option lässt sich abschalten.
- **Getappte Mobs** (die schon jemand anderem gehören) bekommen keinen Marker. Die Option lässt sich abschalten.
- **Aufräumen:** Ist das Questziel erledigt, verschwindet der Mob. Hast du ihn eine Weile (Timeout) nicht gesehen, ebenfalls. Rechtsklick entfernt ihn sofort.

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
| `/aqtm test` | Testmodus (bis zu 2 Mobs aus der Nähe) |
| `/aqtm lock` / `unlock` | Leiste sperren/entsperren |
| `/aqtm ping` | Ping an/aus |
| `/aqtm plates` | Automatisches Einschalten der feindlichen Namensplaketten an/aus |
| `/aqtm mode` | Marker-Methode wechseln: direkt ↔ Makro (`/tm`) |
| `/aqtm scan` | Tooltip-Zeilen von Ziel/Mouseover im Chat ausgeben (Fehlersuche) |
| `/aqtm apicheck` | Prüfen, welche APIs der Client hat |
| `/aqtm forget` | Gelernte Zuordnungen löschen |
| `/aqtm debug` | Debug-Ausgaben an/aus |
| `/aqtm reset` | Position zurücksetzen |

## Grenzen

- Im Kampf kann die Leiste keine Buttons hinzufügen oder entfernen (Blizzard-Combat-Lockdown). Vorhandene Buttons bleiben klickbar, Änderungen erscheinen nach dem Kampf.
- Sollte der Client `SetRaidTarget` für Addons sperren, stellt das Addon selbst auf den Makro-Modus (`/tm`) um und meldet das im Chat.
- `/ping` wird nur eingefügt, wenn der Client ein Ping-System hat (`C_Ping`).
