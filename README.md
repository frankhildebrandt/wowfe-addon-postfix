# Postfix für WoW Forever

Postfix ergänzt das normale Postfenster um eine durchsuchbare Empfängerliste und markiert passende Berufsgegenstände in den Blizzard-Taschen.

Zielclient: **WoW Forever 1.60.1, Interface `16001`, moderne API**. Keine zusätzlichen Add-ons oder Bibliotheken erforderlich.

## Installation

1. Das Paket `dist/Postfix-0.1.1.zip` entpacken oder den Ordner `Postfix` aus diesem Projekt kopieren.
2. Den Ordner im Add-on-Verzeichnis der Forever-Installation ablegen:

   ```text
   World of Warcraft/_forever_/Interface/AddOns/Postfix/Postfix.toc
   ```

3. Das Spiel nach der erstmaligen Installation vollständig neu starten und **Postfix** in der Add-on-Liste aktivieren.

Die Datei `Postfix.toc` muss direkt im Ordner `AddOns/Postfix` liegen. Den verwendeten Spielordner bei Bedarf über Battle.net → Spieleinstellungen → „Im Explorer anzeigen“ bzw. „Im Finder anzeigen“ öffnen.

## Einrichten und benutzen

1. Jeden eigenen Charakter einmal mit aktiviertem Postfix einloggen. Name, Realm, Fraktion, Berufe und Berufsfortschritt werden automatisch kontoweit gespeichert.
2. Auf jedem Twink die einzelnen Berufsfenster öffnen und kurz geöffnet lassen. Postfix liest die gelernten Rezepte und deren Zutaten ein. Auch Kochen und Erste Hilfe werden erfasst, soweit der Client dafür Rezepte anbietet.
3. Auf dem versendenden Charakter den Briefkasten und den Reiter **Post senden** öffnen.
4. Den kleinen Pfeil rechts neben **An** anklicken. Die Reihenfolge ist **Eigene Charaktere → Freunde → Gilde**. Suche nach Namen oder Berufen; Pfeiltasten und Enter wählen den Empfänger aus. Direktes Tippen im Feld **An** filtert die Liste ebenfalls; die Tastaturauswahl steht im Suchfeld des Dropdowns zur Verfügung.
5. Taschen öffnen. Passende Zutaten erhalten einen **goldenen Rahmen mit türkisfarbener Markierung**. Der Tooltip nennt den Empfänger und den passenden Beruf. Gegenstände anschließend wie gewohnt an die Post anhängen und versenden.

Doppelte Empfänger werden zusammengeführt. Die Auswahl zeigt Charaktere desselben Realms und, soweit bekannt, derselben Fraktion; der aktuelle Charakter wird ausgeblendet. Andere Twinks bleiben gespeichert, damit sie beim Einloggen auf ihrem Realm zur Verfügung stehen.

Forever-Charaktere werden mit **Vor- und Nachnamen** gespeichert und genauso in das Empfängerfeld übernommen. Die Spielwelt wird separat über die Realm-ID zugeordnet. Beim Update von Version 0.1.0 jeden bereits erfassten Twink noch einmal einloggen: Dabei ordnet Postfix die alten Berufs- und Rezeptdaten dem vollständigen Namen zu und bewahrt die ursprünglichen Datensätze als Sicherung auf.

Freunde und Gildenmitglieder bleiben zwischen Sitzungen gespeichert. Die Gildenliste enthält auch Offline-Mitglieder und wird mit der aktuellen Mitgliedschaft abgeglichen. Bei Battle.net-Freunden merkt sich Postfix bereits gesehene Forever-Charaktere; offline kann der Client bisher unbekannte Charaktere nicht liefern. BattleTags und reale Namen werden nicht gespeichert.

## Was die Markierung bedeutet

Ein Gegenstand wird markiert, wenn er als Zutat eines **eingelesenen, gelernten und nicht deaktivierten Rezepts** des Empfängers vorkommt. Zutaten werden über Item-IDs erkannt, unabhängig von der Sprache des Clients. Unterstützte Qualitätsvarianten eines Rezepts werden berücksichtigt.

- Eine Markierung bedeutet „verwendbare Zutat“. Sie prüft nicht, ob bereits alle Zutaten, Werkzeuge oder die erforderliche Werkbank vorhanden sind.
- Freunde und Gildenmitglieder liefern keine vollständigen Rezeptkenntnisse. Ohne gespeicherte Daten erscheint ein entsprechender Hinweis; es werden keine Berufe oder Rezeptkenntnisse geraten.
- Nach dem Lernen neuer Rezepte oder einem Berufswechsel den betroffenen Twink erneut einloggen und die Berufsfenster öffnen. Verlernte Berufe werden beim Aktualisieren entfernt.
- Ein unvollständig geladenes oder gefiltertes Berufsfenster löscht keine vorhandenen Rezeptdaten. Für eine vollständige neue Aufnahme Berufsfilter und Suchtext im Berufsfenster zurücksetzen.
- Seelengebundene und Questgegenstände werden nicht markiert. Kontogebundene Gegenstände werden vorsichtshalber ebenfalls ausgeschlossen, wenn der Client sie als gebunden meldet.
- Entzauberbare Ausrüstung sowie Ziele für Mahlen, Sondieren oder andere Verarbeitungsfähigkeiten ohne konkrete Rezeptzutaten sind derzeit nicht abgedeckt.
- Die Markierung unterstützt die normalen Blizzard-Taschen, einschließlich kombinierter Taschen. Eigene Taschenoberflächen wie Bagnon oder BetterBags benötigen eine zusätzliche Integration.

## Befehle und gespeicherte Daten

| Befehl | Funktion |
| --- | --- |
| `/postfix` | Kurze Bedienhilfe |
| `/postfix scan` | Aktuell geöffneten eigenen Beruf erneut einlesen |
| `/postfix status` | Anzahl gespeicherter Charaktere und Berufe sowie Client-Version anzeigen |

Die kontoweite SavedVariable heißt `PostfixDB`. WoW schreibt sie beim normalen Ausloggen oder bei `/reload` in `WTF/Account/<Account>/SavedVariables/Postfix.lua`. Daten werden lokal gespeichert. Zum vollständigen Zurücksetzen das Spiel schließen und diese Datei sowie gegebenenfalls `Postfix.lua.bak` entfernen.

## Entwicklung und Prüfung

```sh
python3 tests/run.py
python3 tools/package.py
```

Die Tests benötigen Lua 5.1, LuaJIT oder optional Python mit `lupa==2.6`. Das installierte Add-on benötigt ausschließlich den WoW-Client. Das Paket enthält nur die Laufzeitdateien und diese Anleitung.

Die automatisierten Tests prüfen Datenhaltung, Empfängersuche, UI-Ereignisse, Berufsaufnahme und Taschenmarkierungen mit nachgebildeten WoW-Schnittstellen. Ein echter Forever-Client steht in dieser Entwicklungsumgebung nicht zur Verfügung; die erste Version benötigt deshalb noch einen Test im Spiel.

Für den ersten Spieltest: zwei Twinks mit unterschiedlichen Berufen erfassen, einen Twink am Briefkasten auswählen, passende und unpassende Zutaten vergleichen, den Empfänger wechseln, Taschen umsortieren und ins Posteingangsfach zurückwechseln. Die Markierungen müssen jeweils aktualisiert oder entfernt werden. Anschließend ausloggen und erneut einloggen, um die Speicherung zu prüfen.

Die Schnittstellen wurden mit dem [Forever-UI-Quellcode von Blizzard](https://github.com/Gethe/wow-ui-source/tree/forever) und einem [aus dem Forever-Client exportierten API-Dump](https://atraeau.github.io/WoW-Addons/api.json) abgeglichen. Die Interface-Version wird gezielt verwendet; sie wird nicht als Erkennung einer alten Classic-API interpretiert.
