# Postfix für WoW Forever

![Ein Briefkasten im Wald, umgeben von Kräutern und Erz](assets/postfix.jpg)

Postfix hilft dir, Berufs­materialien und Rezeptzutaten an den richtigen Twink zu schicken. Im Postfenster siehst du, wer einen Gegenstand gebrauchen kann, und kannst mehrere Stapel auf einmal verschicken.

## Installation

Kopiere den Ordner `Postfix` nach `World of Warcraft/_forever_/Interface/AddOns/`. Die Datei `Postfix.toc` muss direkt unter `AddOns/Postfix/` liegen. Starte das Spiel neu und aktiviere **Postfix** in der Add-on-Liste.

Postfix läuft auf **WoW Forever 1.60.1** (Interface `16001`). Optional ergänzt Altoholic für Forever über DataStore bekannte Twinks, Berufe und Rezepte.

## Erster Versand

1. Logge jeden Twink einmal ein und öffne seine Berufsfenster, bis Postfix die gelernten Rezepte und Zutaten eingelesen hat.
2. Öffne am Briefkasten **Post senden**. Wähle im Reiter **Empfänger** einen Charakter aus oder suche über den Pfeil neben **An** nach Name oder Beruf.
3. Im Reiter **Autoversand** wählst du einzelne Stapel oder ganze Materialgruppen. Passende Gegenstände sind auch in den Blizzard-Taschen markiert. Prüfe Empfänger und Auswahl und klicke auf **Auto senden**. Mehr als zwölf Stapel verteilt Postfix auf mehrere Briefe.
4. Für ein konkretes Rezept öffnest du **Rezeptpaket**. Wähle Rezept und Anzahl der Herstellungen. Postfix zeigt vorhandene und fehlende Zutaten. Optional beigelegtes Geld geht einmalig mit dem ersten Brief mit.

## Automatische Regeln

Öffne mit `/postfix settings` den Regeleditor. Wähle Empfänger und Materialgruppen oder einzelne Items, klicke auf **Regel speichern** und aktiviere den Versand beim Öffnen des Briefkastens. **Zum Leveln benötigt** berücksichtigt, welcher Twink mit den Zutaten noch Berufspunkte sammeln kann. Ein vorhandener Briefentwurf verhindert den automatischen Start.

In denselben Einstellungen kannst du den Händlerverkauf für graue Gegenstände und schlechtere, nicht entzauberbare Ausrüstung getrennt einschalten. Teile gespeicherter Ausrüstungssets bleiben geschützt. Versandregeln und Händleroptionen gelten pro Absender und sind anfangs ausgeschaltet.

## Befehle

| Befehl | Funktion |
| --- | --- |
| `/postfix` | Bedienhilfe anzeigen |
| `/postfix status` | Gespeicherte Charaktere, Berufe und Client-Version anzeigen |
| `/postfix scan` | Geöffneten eigenen Beruf erneut einlesen |
| `/postfix rezepte [Name oder Beruf]` | Im Chat erfasste Rezeptbücher accountweit durchsuchen |
| `/postfix settings` oder `/postfix automation` | Einstellungen öffnen |

## Entwicklung

`python3 tests/run.py` prüft die Lua-Module und führt die Tests aus. `python3 tools/package.py` erstellt das installierbare ZIP in `dist/`. Weitere Hinweise stehen in den [Projektrichtlinien](https://github.com/frankhildebrandt/wowfe-addon-postfix/blob/main/AGENTS.md).

## Lizenz

[MIT](LICENSE) · Frank Hildebrandt
