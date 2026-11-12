# Postfix für WoW Forever

Postfix ergänzt das normale Postfenster um eine durchsuchbare Empfängerliste, gruppierte Versandvorschläge und konfigurierbare Automationen für Post und Händlerverkauf.

Zielclient: **WoW Forever 1.60.1, Interface `16001`, moderne API**. Keine zusätzlichen Add-ons oder Bibliotheken erforderlich.

## Installation

1. Das Paket `dist/Postfix-0.3.0.zip` entpacken oder den Ordner `Postfix` aus diesem Projekt kopieren.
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
5. Die **Versandtasche** neben dem Postfenster zeigt passende Items nach Gruppen. Gruppen oder einzelne Stapel auswählen und mit **Auto senden** versenden; Ausrüstung muss einzeln ausgewählt werden. Größere Mengen werden auf Briefe mit jeweils höchstens zwölf Anhängen verteilt. Alternativ Gegenstände wie gewohnt manuell anhängen. In offenen Blizzard-Taschen kennzeichnet ein **goldener Rahmen mit türkisfarbener Markierung** passende Items; der Tooltip nennt den Empfänger und den Grund.

Doppelte Empfänger werden zusammengeführt. Die Auswahl zeigt Charaktere desselben Realms und, soweit bekannt, derselben Fraktion; der aktuelle Charakter wird ausgeblendet. Andere Twinks bleiben gespeichert, damit sie beim Einloggen auf ihrem Realm zur Verfügung stehen.

Forever-Charaktere werden mit **Vor- und Nachnamen** gespeichert und genauso in das Empfängerfeld übernommen. Die Spielwelt wird separat über die Realm-ID zugeordnet. Beim Update von Version 0.1.0 jeden bereits erfassten Twink noch einmal einloggen: Dabei ordnet Postfix die alten Berufs- und Rezeptdaten dem vollständigen Namen zu und bewahrt die ursprünglichen Datensätze als Sicherung auf.

Freunde und Gildenmitglieder bleiben zwischen Sitzungen gespeichert. Die Gildenliste enthält auch Offline-Mitglieder und wird mit der aktuellen Mitgliedschaft abgeglichen. Bei Battle.net-Freunden merkt sich Postfix bereits gesehene Forever-Charaktere; offline kann der Client bisher unbekannte Charaktere nicht liefern. BattleTags und reale Namen werden nicht gespeichert.

## Automationen einrichten

Mit `/postfix automation` oder **Automationen** in der Versandtasche das Einstellungsfenster öffnen. Die Einstellungen gelten jeweils für den aktuell eingeloggten **Absender** und bleiben nach Ausloggen oder `/reload` erhalten. Automatischer Versand und Händlerverkauf sind zunächst ausgeschaltet und lassen sich unabhängig voneinander aktivieren.

1. **Neue Regel** wählen und einen Empfänger aus eigenen Charakteren, Freunden oder Gilde auswählen. Die Suche berücksichtigt Namen und gespeicherte Berufe.
2. Eine oder mehrere **ganze Gruppen** auswählen, etwa Stoffe, Kräuter oder Erze. Diese ausdrücklich konfigurierten Materialgruppen benötigen keinen gespeicherten Beruf des Empfängers. **Bekannte Rezepte** verwendet dessen tatsächlich eingelesene Rezeptzutaten.
3. Alternativ oder zusätzlich unter **Einzelne Items** Item-IDs durch Komma oder Leerzeichen getrennt eintragen, einen Item-Link einfügen oder ein Item aus der Tasche auf das Eingabefeld ziehen. Diese Auswahl gilt für alle vorhandenen Stapel derselben Item-ID und benötigt keine Berufskenntnisse. Auch Ausrüstung lässt sich so ausdrücklich auswählen; eine automatische Gruppe „Entzaubern“ gibt es nicht.
4. **Regel speichern** wählen und **Beim Öffnen des Briefkastens automatisch senden** aktivieren. Vorhandene Regeln links auswählen, bearbeiten, einzeln deaktivieren oder löschen.

Beim nächsten Öffnen des Briefkastens wechselt Postfix bei passenden Items selbst zu **Post senden** und arbeitet die aktiven Regeln in ihrer angezeigten Reihenfolge ab. Bei Überschneidungen gewinnt die erste passende Regel; derselbe Stapel wird nur einmal eingeplant. Ein Empfängerwechsel erfolgt erst nach bestätigtem Abschluss des vorherigen Versands. **Abbrechen** in der Versandtasche oder **Versand stoppen** in den Einstellungen beendet die restliche Automation.

Ein vorhandener Briefentwurf, Geld/Nachnahme oder ein belegter Mauszeiger verhindert den automatischen Start. Gebundene Items, Questgegenstände und Teile gespeicherter Ausrüstungssets bleiben ausgeschlossen. Schließen des Briefkastens, Kampf, Änderungen an Regeln oder Empfänger sowie Versandfehler stoppen den Ablauf. Ein bereits an den Server übergebener Brief kann noch zugestellt werden; ein unbestätigter Versand wird nicht automatisch wiederholt. Pro Briefkastenbesuch läuft die Automation einmal; neu erhaltene Items werden beim nächsten Öffnen berücksichtigt. Normales Porto wird vom Absender bezahlt.

Für den Händlerverkauf **Graue Gegenstände beim Händler automatisch verkaufen** aktivieren. Beim Öffnen eines Händlers verkauft Postfix graue Items mit Verkaufswert aus den getragenen Taschen, einschließlich Reagenzientasche. Questgegenstände, gesperrte Items und Teile gespeicherter Ausrüstungssets werden übersprungen. Im Kampf, bei belegtem Mauszeiger, im Rückkaufreiter oder Reparaturmodus wird nicht verkauft. Nach dem Verkauf erscheint eine Zusammenfassung im Chat.

## Was die Markierung bedeutet

Ein Gegenstand wird markiert und vorgeschlagen, wenn er zu einer Materialgruppe eines gespeicherten Berufs gehört, Zutat eines **eingelesenen, gelernten und nicht deaktivierten Rezepts** ist oder anhand des nativen Tooltips für den Empfänger nachweislich entzauberbar ist. Zutaten werden über Item-IDs erkannt, unabhängig von der Sprache des Clients. Unterstützte Qualitätsvarianten eines Rezepts werden berücksichtigt.

- Eine Markierung bedeutet „verwendbare Zutat“. Sie prüft nicht, ob bereits alle Zutaten, Werkzeuge oder die erforderliche Werkbank vorhanden sind.
- Freunde und Gildenmitglieder liefern keine vollständigen Rezeptkenntnisse. Ohne gespeicherte Daten erscheint ein entsprechender Hinweis; manuelle Vorschläge raten keine Berufe oder Rezeptkenntnisse. Explizite Automationsregeln für Materialgruppen und Item-IDs funktionieren auch ohne diese Daten.
- Nach dem Lernen neuer Rezepte oder einem Berufswechsel den betroffenen Twink erneut einloggen und die Berufsfenster öffnen. Verlernte Berufe werden beim Aktualisieren entfernt.
- Ein unvollständig geladenes oder gefiltertes Berufsfenster löscht keine vorhandenen Rezeptdaten. Für eine vollständige neue Aufnahme Berufsfilter und Suchtext im Berufsfenster zurücksetzen.
- Seelengebundene und Questgegenstände werden nicht markiert. Kontogebundene Gegenstände werden vorsichtshalber ebenfalls ausgeschlossen, wenn der Client sie als gebunden meldet.
- Entzauberbare Ausrüstung wird nur bei passendem nativen Gegenstandshinweis und ausreichender gespeicherter Fertigkeit des Empfängers vorgeschlagen. Ziele für Mahlen, Sondieren oder andere Verarbeitungsfähigkeiten ohne konkrete Rezeptzutaten sind derzeit nicht abgedeckt.
- Die Markierung unterstützt die normalen Blizzard-Taschen, einschließlich kombinierter Taschen. Eigene Taschenoberflächen wie Bagnon oder BetterBags benötigen eine zusätzliche Integration.

## Befehle und gespeicherte Daten

| Befehl | Funktion |
| --- | --- |
| `/postfix` | Kurze Bedienhilfe |
| `/postfix scan` | Aktuell geöffneten eigenen Beruf erneut einlesen |
| `/postfix status` | Anzahl gespeicherter Charaktere und Berufe sowie Client-Version anzeigen |
| `/postfix automation` | Versandregeln und automatischen Verkauf grauer Items konfigurieren |

Die kontoweite SavedVariable heißt `PostfixDB`. WoW schreibt sie beim normalen Ausloggen oder bei `/reload` in `WTF/Account/<Account>/SavedVariables/Postfix.lua`. Daten werden lokal gespeichert. Zum vollständigen Zurücksetzen das Spiel schließen und diese Datei sowie gegebenenfalls `Postfix.lua.bak` entfernen.

## Entwicklung und Prüfung

```sh
python3 tests/run.py
python3 tools/package.py
```

Die Tests benötigen Lua 5.1, LuaJIT oder optional Python mit `lupa==2.6`. Das installierte Add-on benötigt ausschließlich den WoW-Client. Das Paket enthält nur die Laufzeitdateien und diese Anleitung.

Die automatisierten Tests prüfen Datenhaltung, Empfängersuche, UI-Ereignisse, Berufsaufnahme, Taschenmarkierungen, Versandwarteschlange, Automationsregeln und Händlerverkauf mit nachgebildeten WoW-Schnittstellen. Ein echter Forever-Client steht in dieser Entwicklungsumgebung nicht zur Verfügung; insbesondere die neuen Automationen benötigen deshalb noch einen Test im Spiel.

Für den ersten Spieltest: zwei Twinks mit unterschiedlichen Berufen erfassen, einen Twink am Briefkasten auswählen, passende und unpassende Zutaten vergleichen, den Empfänger wechseln, Taschen umsortieren und ins Posteingangsfach zurückwechseln. Die Markierungen müssen jeweils aktualisiert oder entfernt werden. Anschließend ausloggen und erneut einloggen, um die Speicherung zu prüfen.

Für die Automationen: zunächst eine Regel mit wenigen günstigen Items an einen eigenen Twink anlegen. Den Briefkasten schließen und erneut öffnen, Empfänger, Porto und zugestellte Stapel prüfen. Danach zwei Empfänger mit überschneidenden Regeln, mehr als zwölf Stapel, Abbruch und einen vorhandenen Entwurf testen. Den Händlerverkauf separat mit grauen und weißen Items prüfen; nur die grauen, verkäuflichen Items dürfen verschwinden. Einstellungen nach `/reload` und auf einem anderen Absender kontrollieren.

Die Schnittstellen wurden mit dem [Forever-UI-Quellcode von Blizzard](https://github.com/Gethe/wow-ui-source/tree/forever) und einem [aus dem Forever-Client exportierten API-Dump](https://atraeau.github.io/WoW-Addons/api.json) abgeglichen. Die Interface-Version wird gezielt verwendet; sie wird nicht als Erkennung einer alten Classic-API interpretiert.
