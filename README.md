# Postfix für WoW Forever

Postfix ergänzt das normale Postfenster um eine durchsuchbare Empfängerliste, eine nach Themen geordnete Versandtasche und einen automatischen Stapelversand. Passende Gegenstände werden außerdem in den Blizzard-Taschen markiert.

Zielclient: **WoW Forever 1.60.1, Interface `16001`, moderne API**. Keine zusätzlichen Add-ons oder Bibliotheken erforderlich.

## Installation

1. Das Paket `dist/Postfix-0.2.0.zip` entpacken oder den Ordner `Postfix` aus diesem Projekt kopieren.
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
5. Rechts neben dem Postfenster erscheint die **Postfix-Versandtasche**. Sie zeigt passende Gegenstände aus dem getragenen Inventar, gruppiert nach Stoffen, Leder, Kräutern, Erzen, Verzauberungsmaterial, weiteren Berufsgruppen und Entzaubern.
6. Die Häkchen wählen ganze Stapel aus. Materialien sind zunächst ausgewählt; ein Klick auf einen Gegenstand oder eine Materialüberschrift wählt einzelne Stapel bzw. die gesamte Gruppe ab oder an. **Ausrüstung zum Entzaubern muss einzeln ausgewählt werden.** Der Tooltip erklärt die Zuordnung und zeigt den Gegenstand.
7. **Auto senden** verschickt die ausgewählten Stapel an den angezeigten Empfänger. Bei mehr als zwölf Stapeln entstehen mehrere Briefe. **Abbrechen** stoppt die weitere Warteschlange.

In geöffneten Blizzard-Taschen erhalten dieselben passenden Gegenstände zusätzlich einen **goldenen Rahmen mit türkisfarbener Markierung**. Manuelles Anhängen und Versenden bleibt ebenfalls möglich.

Doppelte Empfänger werden zusammengeführt. Die Auswahl zeigt Charaktere desselben Realms und, soweit bekannt, derselben Fraktion; der aktuelle Charakter wird ausgeblendet. Andere Twinks bleiben gespeichert, damit sie beim Einloggen auf ihrem Realm zur Verfügung stehen.

Forever-Charaktere werden mit **Vor- und Nachnamen** gespeichert und genauso in das Empfängerfeld übernommen. Die Spielwelt wird separat über die Realm-ID zugeordnet. Beim Update von Version 0.1.0 jeden bereits erfassten Twink noch einmal einloggen: Dabei ordnet Postfix die alten Berufs- und Rezeptdaten dem vollständigen Namen zu und bewahrt die ursprünglichen Datensätze als Sicherung auf.

Freunde und Gildenmitglieder bleiben zwischen Sitzungen gespeichert. Die Gildenliste enthält auch Offline-Mitglieder und wird mit der aktuellen Mitgliedschaft abgeglichen. Bei Battle.net-Freunden merkt sich Postfix bereits gesehene Forever-Charaktere; offline kann der Client bisher unbekannte Charaktere nicht liefern. BattleTags und reale Namen werden nicht gespeichert.

## Gegenstandszuordnung

Die Versandtasche berücksichtigt sowohl Berufsgruppen als auch Zutaten **eingelesener, gelernter und nicht deaktivierter Rezepte**. So erscheinen Stoffe für einen Schneider oder Kräuter für einen Alchemisten auch, wenn dessen Berufsfenster noch nicht eingelesen wurde. Bekannte Rezepte ergänzen die Begründung im Tooltip. Ein physischer Stapel erscheint genau einmal.

- Berufsgruppen bedeuten „für diesen Beruf grundsätzlich interessant“. Bei dieser Zuordnung werden konkrete Rezeptkenntnisse, benötigte Fertigkeit und Werkbänke nicht vorausgesetzt. Genaue Rezeptzutaten werden über Item-IDs erkannt, einschließlich unterstützter Qualitätsvarianten.
- **Entzaubern** erscheint nur, wenn der native Gegenstandshinweis die Entzauberbarkeit und eine erforderliche Fertigkeit bestätigt und der Empfänger die passende gespeicherte Verzauberkunst-Fertigkeit hat. Ungeklärte Gegenstände werden ausgelassen; alte Stufenformeln werden nicht geraten. Dafür können je nach Client fehlende Tooltip-Daten oder nicht angezeigte Entzauberhinweise die Auswahl einschränken.
- Freunde und Gildenmitglieder liefern keine vollständigen Rezeptkenntnisse. Ohne gespeicherte Daten erscheint ein entsprechender Hinweis; es werden keine Berufe oder Rezeptkenntnisse geraten.
- Nach dem Lernen neuer Rezepte oder einem Berufswechsel den betroffenen Twink erneut einloggen und die Berufsfenster öffnen. Verlernte Berufe werden beim Aktualisieren entfernt.
- Ein unvollständig geladenes oder gefiltertes Berufsfenster löscht keine vorhandenen Rezeptdaten. Für eine vollständige neue Aufnahme Berufsfilter und Suchtext im Berufsfenster zurücksetzen.
- Gebundene, Quest-, beschworene und gesperrte Gegenstände sowie Gegenstände in gespeicherten Ausrüstungssets werden ausgelassen. Kontogebundene Gegenstände werden ebenfalls ausgeschlossen.
- Mahlen und Sondieren werden derzeit nicht gesondert auf Eignung geprüft; Kräuter und Erze können über ihre Berufsgruppe erscheinen.
- Die Markierung unterstützt die normalen Blizzard-Taschen, einschließlich kombinierter Taschen. Eigene Taschenoberflächen wie Bagnon oder BetterBags benötigen eine zusätzliche Integration.

## Automatischer Versand

Der Start erfolgt ausschließlich durch einen Klick auf **Auto senden**. Der Empfänger, die ausgewählten Stapel, deren Varianten und Mengen werden vor dem Anhängen erneut geprüft. Postfix wartet nach jedem Brief auf Blizzards Sendebestätigung, bevor es den nächsten Brief vorbereitet. Ein vorhandener Betreff und Nachrichtentext werden verwendet; sonst wird ein Postfix-Betreff erzeugt.

- Der Brief muss vorher frei von Anhängen, Geld und Nachnahme sein. Auch ein Gegenstand am Mauszeiger oder ein noch beschäftigter Postdienst verhindert den Start.
- Es wird das normale Porto bezahlt. Postfix verschickt kein Gold und verwendet keine Nachnahme.
- Empfängerwechsel, Kampf, das Schließen bzw. Verlassen von „Post senden“, geänderter Tascheninhalt und Postfehler stoppen die Warteschlange.
- Ein bereits abgeschickter Brief kann durch **Abbrechen** nicht zurückgeholt werden. Noch nicht verschickte Anhänge bleiben im normalen Brief zur Prüfung liegen.
- Bei einer fehlenden Sendebestätigung wird nicht erneut gesendet. Der normale Senden-Knopf bleibt bis zur Rückmeldung oder zum erneuten Öffnen des Postfensters gesperrt. Der vollständige Status ist auch per Mouseover auf dem Statustext lesbar.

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

Die automatisierten Tests prüfen Datenhaltung, Empfängersuche, UI-Ereignisse, Berufsaufnahme, Material- und Entzauberregeln sowie Taschenmarkierungen und Versandwarteschlange mit nachgebildeten WoW-Schnittstellen. Dabei werden unter anderem der Versand von mehr als zwölf Stapeln, verzögerte Rückmeldungen, Abbrüche und native Empfänger-Resets geprüft. Der Versand wurde in der Entwicklungsumgebung ausschließlich simuliert; es wurden keine echten Briefe abgeschickt.

Für den Spieltest: zwei Twinks mit unterschiedlichen Berufen erfassen, einen Twink am Briefkasten auswählen, passende und unpassende Zutaten vergleichen, den Empfänger wechseln, Taschen umsortieren und ins Posteingangsfach zurückwechseln. Die Versandtasche und Markierungen müssen jeweils aktualisiert oder ausgeblendet werden. Anschließend ausloggen und erneut einloggen, um die Speicherung zu prüfen. Einen tatsächlichen Versand nur mit der gewünschten Auswahl am angezeigten Empfänger starten.

Die Schnittstellen wurden mit dem [Forever-UI-Quellcode von Blizzard](https://github.com/Gethe/wow-ui-source/tree/forever) und einem [aus dem Forever-Client exportierten API-Dump](https://atraeau.github.io/WoW-Addons/api.json) abgeglichen. Die Interface-Version wird gezielt verwendet; sie wird nicht als Erkennung einer alten Classic-API interpretiert.
