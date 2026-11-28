# Postfix für WoW Forever

Postfix ergänzt das normale Postfenster um eine durchsuchbare Empfängerliste, eine nach Themen geordnete Versandtasche, automatischen Stapelversand und konfigurierbare Automationen für Post und Händlerverkauf. Passende Gegenstände werden außerdem in den Blizzard-Taschen markiert.

Zielclient: **WoW Forever 1.60.1, Interface `16001`, moderne API**. Keine zusätzlichen Add-ons oder Bibliotheken erforderlich.

## Installation

1. Das Paket `dist/Postfix-0.6.0.zip` entpacken oder den Ordner `Postfix` aus diesem Projekt kopieren.
2. Den Ordner im Add-on-Verzeichnis der Forever-Installation ablegen:

   ```text
   World of Warcraft/_forever_/Interface/AddOns/Postfix/Postfix.toc
   ```

3. Das Spiel nach der erstmaligen Installation vollständig neu starten und **Postfix** in der Add-on-Liste aktivieren.

Die Datei `Postfix.toc` muss direkt im Ordner `AddOns/Postfix` liegen. Den verwendeten Spielordner bei Bedarf über Battle.net → Spieleinstellungen → „Im Explorer anzeigen“ bzw. „Im Finder anzeigen“ öffnen.

Für die Entwicklung statt einer Kopie einen symbolischen Link auf den Projektordner anlegen, damit das Spiel immer den aktuellen Stand lädt (macOS):

```sh
ln -s "$PWD/Postfix" "<World of Warcraft>/_forever_/Interface/AddOns/Postfix"
```

Kann Postfix nach dem Einloggen den eigenen Charakter nicht eindeutig lesen, erscheint einmalig ein Hinweis im Chat und Postfix bleibt inaktiv. Liefert der Client keinen Realm-Namen und keine Realm-ID, liest Postfix die Realm-ID aus der Spieler-GUID.

## Einrichten und benutzen

1. Jeden eigenen Charakter einmal mit aktiviertem Postfix einloggen. Name, Realm, Fraktion, Berufe und Berufsfortschritt werden automatisch kontoweit gespeichert.
2. Auf jedem Twink die einzelnen Berufsfenster öffnen und kurz geöffnet lassen. Postfix liest die gelernten Rezepte und deren Zutaten ein. Auch Kochen und Erste Hilfe werden erfasst, soweit der Client dafür Rezepte anbietet.
3. Auf dem versendenden Charakter den Briefkasten und den Reiter **Post senden** öffnen.
4. Den kleinen Pfeil rechts neben **An** anklicken. Die Reihenfolge ist **Eigene Charaktere → Freunde → Gilde → Rezeptbücher aus dem Chat**. Suche nach Namen oder Berufen; Pfeiltasten und Enter wählen den Empfänger aus. Direktes Tippen im Feld **An** filtert die Liste ebenfalls; die Tastaturauswahl steht im Suchfeld des Dropdowns zur Verfügung.
5. Rechts neben dem Postfenster erscheint **Postfix** mit demselben nativen Fensterrahmen, Post-Icon und unteren Reitern wie das Spiel: **Empfänger → Autoversand → Rezeptpaket**. Ohne ausgewählten Empfänger ist **Empfänger** geöffnet; dort lassen sich die gespeicherten Charaktere nach Name oder Beruf durchsuchen und per Klick oder Pfeiltasten + Enter auswählen. Die beiden Versand-Reiter sind zunächst gesperrt. Nach der Auswahl wechselt Postfix automatisch zu **Autoversand**, deaktiviert **Empfänger** und gibt **Rezeptpaket** frei. Wenn das Feld **An** geleert wird oder keinem vollständigen gespeicherten Empfänger entspricht, ist die Empfängerauswahl wieder aktiv.

   Im Reiter **Autoversand** zeigt die Versandtasche passende Gegenstände aus dem getragenen Inventar, gruppiert nach Stoffen, Leder, Kräutern, Erzen, Verzauberungsmaterial, weiteren Berufsgruppen und Entzaubern.
6. Die Häkchen wählen ganze Stapel aus. Zunächst ist nichts ausgewählt. Mit **Materialien vorauswählen** in der Versandtasche kannst du die automatische Vorauswahl einschalten; diese Einstellung wird pro Absender gespeichert und gilt auch nach Empfängerwechsel und `/reload`. Umschalten setzt die aktuelle Auswahl zurück. Ein Klick auf einen Gegenstand oder eine Materialüberschrift wählt einzelne Stapel bzw. die gesamte Gruppe ab oder an. **Ausrüstung zum Entzaubern muss einzeln ausgewählt werden.** Der Tooltip erklärt die Zuordnung und zeigt den Gegenstand. Gespeicherte Versandregeln arbeiten unabhängig von dieser Vorauswahl.
7. **Auto senden** verschickt die ausgewählten Stapel an den angezeigten Empfänger. Bei mehr als zwölf Stapeln entstehen mehrere Briefe. **Abbrechen** stoppt die weitere Warteschlange.

Unter der Auswahl schätzt Postfix die Sendung, z. B. „2 Briefe · Versand ca. 9 Sek. · Zustellung sofort (eigener Account)“. Briefe an eigene Charaktere desselben Accounts (auch aus DataStore) kommen sofort an. Briefe mit Gegenständen an andere Spieler brauchen laut Spielregel ca. 1 Stunde. Die Versanddauer ist ein theoretischer Richtwert aus der Taktung der Versandwarteschlange.

In geöffneten Blizzard-Taschen erhalten dieselben passenden Gegenstände zusätzlich einen **goldenen Rahmen mit türkisfarbener Markierung**. Manuelles Anhängen und Versenden bleibt ebenfalls möglich.

Ohne ausgewählten Empfänger zeigt der Reiter **Empfänger** zuerst die letzten fünf unterschiedlichen Empfänger erfolgreicher manueller Sendungen, danach die gruppierten Kontakte. Bekannte Empfänger erscheinen dort mit ihren aktuell gespeicherten Berufen; gespeichert wird im Verlauf weiterhin nur die Adresse. Die Liste ist pro Absender gespeichert, der zuletzt verwendete Name steht oben. Ein Klick wählt den vollständigen Empfänger aus und verschickt noch keine Post. Auch bewusst per Klick gestartete Stapel- und Rezeptpakete zählen dazu; automatische Versandregeln werden ausgeschlossen. Die Erfassung beginnt, sobald Blizzard den Versand bestätigt.

Doppelte Empfänger werden zusammengeführt. Die Auswahl zeigt Charaktere desselben Realms und, soweit bekannt, derselben Fraktion; der aktuelle Charakter wird ausgeblendet. Andere Twinks bleiben gespeichert, damit sie beim Einloggen auf ihrem Realm zur Verfügung stehen.

Forever-Charaktere werden mit **Vor- und Nachnamen** gespeichert und genauso in das Empfängerfeld übernommen. Die Spielwelt wird separat über die Realm-ID zugeordnet. Beim Update von Version 0.1.0 jeden bereits erfassten Twink noch einmal einloggen: Dabei ordnet Postfix die alten Berufs- und Rezeptdaten dem vollständigen Namen zu und bewahrt die ursprünglichen Datensätze als Sicherung auf.

Freunde und Gildenmitglieder bleiben zwischen Sitzungen gespeichert. Die Gildenliste enthält auch Offline-Mitglieder und wird mit der aktuellen Mitgliedschaft abgeglichen. Bei Battle.net-Freunden merkt sich Postfix bereits gesehene Forever-Charaktere; offline kann der Client bisher unbekannte Charaktere nicht liefern. BattleTags und reale Namen werden nicht gespeichert.

## Altoholic / DataStore

Postfix erkennt optional die DataStore-Module aus der offiziellen [Altoholic-Forever-Ausgabe](https://www.curseforge.com/wow/addons/altoholic/files/9171739) (getestete Schnittstellen: Altoholic 1.60.005, DataStore 2026.10.14). Die Integration ist automatisch aktiv, sobald DataStore, DataStore_Characters und DataStore_Crafts geladen sind. Altoholic und seine Bibliotheken werden separat installiert und sind nicht im Postfix-ZIP enthalten.

Gespeicherte Twinks desselben DataStore-Accounts und Realms erscheinen unter **Eigene Charaktere**, einschließlich vollständiger Forever-Namen und Berufe mit Fertigkeit. Die vorhandene Fraktionsfilterung bleibt aktiv. Diese Empfänger lassen sich suchen, für Materialvorschläge und Taschenmarkierungen verwenden und in Versandregeln auswählen. Eigene Postfix-Scans haben Vorrang; fehlende Daten werden ergänzt. Die Integration schreibt weder in DataStore noch legt sie dauerhafte Kopien fremder Daten in Postfix an.

Gelernte Rezepte aus DataStore erscheinen ebenfalls in der Rezeptliste. Die Forever-Ausgabe speichert dort Rezeptkenntnisse, aber keine vollständigen Zutatenmengen. Ohne eigenen Postfix-Scan bleibt ein solches Rezeptpaket gesperrt. Auf dem entsprechenden Twink die Berufsfenster mit aktiviertem Postfix öffnen, um Zutaten und Mengen zu erfassen. Materialgruppen wie **Stoffe für Schneiderei** funktionieren bereits mit den gespeicherten Berufen.

Nach der Erstinstallation von Altoholic WoW vollständig beenden und neu starten. Jeden Twink einmal einloggen und die Berufsfenster öffnen, damit Altoholic und Postfix Daten erfassen können. `/postfix status` zeigt, ob DataStore geladen ist und wie viele Charakterdatensätze es auf dem aktuellen Realm liefert. Ohne Altoholic arbeitet Postfix weiterhin mit seinen eigenen Aufzeichnungen.

## Rezeptpakete versenden

Unten am Postfix-Fenster den Reiter **Rezeptpaket** auswählen. Die Liste gruppiert die gespeicherten Rezepte des gewählten Empfängers unter Berufsüberschriften mit Icon, Name und Fertigkeit (z. B. „Schneiderei 40/75“); über das Suchfeld nach Beruf oder Rezept filtern. Ein farbiger Balken zeigt die Rezeptfarbe beim letzten Berufsscan (orange, gelb, grün, grau). Rezepte mit Skillpunkten stehen oben, graue Rezepte unten. Ohne Balken ist die Farbe noch nicht bekannt; dann auf dem Empfänger das Berufsfenster erneut öffnen. Die Rezeptnamen erscheinen als Original-Rezeptlinks und zeigen beim Darüberfahren den nativen Tooltip. Zuerst auf dem Empfänger die Berufsfenster erneut öffnen, damit neben den bisherigen Materialhinweisen auch Rezeptnamen und Mengen gespeichert werden.

Bei fehlenden Zutaten zeigt die Vorschau die Gegenstandsnamen. Noch nicht geladene Namen werden automatisch angefordert; bis zur Antwort erscheint ein Ladehinweis, anschließend aktualisiert sich die Vorschau.

Mit dem Reiter **Autoversand** kehrst du zur Versandtasche zurück. Die Itemauswahl und der Rezeptentwurf bleiben beim Tabwechsel erhalten. Ein Tabwechsel startet oder stoppt keinen Versand. Der Schließen-Knopf blendet das gemeinsame Zusatzfenster bis zum erneuten Öffnen von **Post versenden** aus. Beim Zurückkehren ist abhängig vom Empfängerfeld **Empfänger** oder **Autoversand** ausgewählt.

1. Rezept auswählen und die Anzahl der **Herstellungen** eingeben. Diese Zahl bezeichnet Rezeptdurchläufe, auch wenn ein Durchlauf mehrere Gegenstände erzeugt.
2. Optional Gold, Silber und Kupfer sowie einen zusätzlichen Auftrag oder Hinweis eintragen.
3. Mailvorschau, Materialliste und geschätzte Zustellung prüfen. Postfix verwendet ausschließlich versendbare Zutaten aus den getragenen Taschen, teilt Stapel auf die benötigte Menge und berücksichtigt alternative Zutaten. Optionale und Veredelungsreagenzien werden nicht hinzugefügt. Fehlende Pflichtmaterialien oder ungeladene Daten verhindern den Paketversand.
4. **Rezeptpaket senden** verschickt das Paket. Bei mehr als zwölf Stapeln werden mehrere Briefe erstellt; der Geldbetrag wird **einmalig im ersten Brief** beigefügt. Jeder Brief nennt Rezept, Anzahl der Herstellungen, Zweck des Geldes und deinen Hinweis. Abbrechen stoppt die übrigen Briefe.

Die Rezeptauswahl benötigt gespeicherte Rezeptdetails. Für Freunde und Gildenmitglieder ohne diese Daten kann Postfix keine Rezeptliste anbieten. Es werden keine Materialien von Bank oder Empfänger eingerechnet. Der Empfängerwechsel setzt Rezeptauswahl, Betrag und Hinweis zurück. Normales Porto kommt zum angegebenen Geldbetrag hinzu.

## Rezeptbücher aus dem Chat

Postfix beobachtet automatisch alle beigetretenen öffentlichen und eigenen Chatkanäle sowie Sagen, Schreien, Flüstern, Gruppe, Schlachtzug, Gilde, Offizierschat und Community-Nachrichten, soweit der Client sie dem Addon zugänglich macht. Es speichert gepostete Berufslinks mit vollständigem Charakternamen, Realm und dem Zeitpunkt des letzten Posts. Mehrere Berufe bleiben getrennt erhalten; erneute Posts aktualisieren den jeweiligen Eintrag. Weitergeleitete Bücher werden dem weiterleitenden Spieler nicht als eigener Beruf zugeordnet.

Die Rezeptbücher liegen **accountweit** in `PostfixDB.recipeBooks` und sind auf allen Twinks verfügbar, auch wenn diese den Spieler weder als Freund noch in der Gilde haben. `/postfix rezepte` zeigt alle gespeicherten Bücher als anklickbare Chatlinks; `/postfix rezepte Name` oder `/postfix rezepte Alchemie` filtert die Liste. Am Briefkasten lassen sich dieselben Links per **Rechtsklick auf einen Empfänger** anzeigen. Ein Klick auf den ausgegebenen Link öffnet das native Rezeptbuch, sofern der Client die verlinkten Daten noch laden kann.

Gespeichert wird der Berufslink. Das Empfangen eines Links öffnet kein Fenster und liest keine Rezeptzutaten ein. Die genaue Materialzuordnung verwendet weiterhin eigene Berufsscans. Es werden keine vollständigen Chatverläufe gespeichert. Nach Ausloggen oder `/reload` bleiben die Bücher erhalten; Nachrichten vor dem Aktivieren des Addons und nicht zugängliche oder geschützte Nachrichten können nicht nachträglich erfasst werden.

## Automationen einrichten

Unter **Optionen → Add-ons → Postfix** befindet sich der vollständige Regeleditor mit Empfängersuche, Item-Auswahl und Händleroptionen. `/postfix settings`, `/postfix automation` und **Automationen** in der Versandtasche öffnen dieselbe Seite. Die Einstellungen gelten jeweils für den aktuell eingeloggten **Absender** und bleiben nach Ausloggen oder `/reload` erhalten. Automatischer Versand und Händlerverkauf sind zunächst ausgeschaltet und lassen sich unabhängig voneinander aktivieren.

Änderungen an den globalen Schaltern werden sofort gespeichert. Einzelne Versandregeln werden mit **Regel speichern** übernommen. Die Seite passt sich an die verfügbare Breite an und lässt sich bei geringer Fensterhöhe scrollen. Das Öffnen der Optionen startet keinen Versand und keinen Verkauf.

1. **Neue Regel** wählen und einen Empfänger aus eigenen Charakteren, Freunden oder Gilde auswählen. Die Suche berücksichtigt Namen und gespeicherte Berufe.
2. Eine oder mehrere **ganze Gruppen** auswählen, etwa Stoffe, Kräuter oder Erze. Diese ausdrücklich konfigurierten Materialgruppen benötigen keinen gespeicherten Beruf des Empfängers. **Bekannte Rezepte** verwendet dessen tatsächlich eingelesene Rezeptzutaten. **Entzaubern** berücksichtigt nicht gebundene grüne, blaue und violette Ausrüstung, siehe [Gegenstandszuordnung](#gegenstandszuordnung). **Zum Leveln benötigt** verteilt Materialien an eigene Charaktere, die damit noch Fertigkeit bekommen, siehe [Leveling-Verteilung](#leveling-verteilung).
3. Alternativ oder zusätzlich unter **Einzelne Items** Item-IDs durch Komma oder Leerzeichen getrennt eintragen, einen Item-Link einfügen oder ein Item aus der Tasche auf das Eingabefeld ziehen. Diese Auswahl gilt für alle vorhandenen Stapel derselben Item-ID und benötigt keine Berufskenntnisse. Auch Ausrüstung lässt sich so ausdrücklich anhand ihrer Item-ID auswählen.
4. **Regel speichern** wählen und **Beim Öffnen des Briefkastens automatisch senden** aktivieren. Vorhandene Regeln links auswählen, bearbeiten, einzeln deaktivieren oder löschen.

Beim nächsten Öffnen des Briefkastens wechselt Postfix bei passenden Items selbst zu **Post senden** und arbeitet die aktiven Regeln in ihrer angezeigten Reihenfolge ab. Bei Überschneidungen gewinnt die erste passende Regel; derselbe Stapel wird nur einmal eingeplant. Ein Empfängerwechsel erfolgt erst nach bestätigtem Abschluss des vorherigen Versands. **Abbrechen** in der Versandtasche oder **Versand stoppen** in den Einstellungen beendet die restliche Automation.

Der Start der Regelprüfung und ein Ergebnis ohne passende Items erscheinen im Chat. Laufzeitfehler während der zeitversetzten Prüfung stoppen die Automation mit einer Fehlermeldung. `/postfix status` zeigt zusätzlich den Autoversand-Schalter, die Zahl aktiver Regeln und den letzten Automationsstatus.

Ein vorhandener Briefentwurf, Geld/Nachnahme oder ein belegter Mauszeiger verhindert den automatischen Start. Gebundene Items, Questgegenstände und Teile gespeicherter Ausrüstungssets bleiben ausgeschlossen. Schließen des Briefkastens, Kampf, Änderungen an Regeln oder Empfänger sowie Versandfehler stoppen den Ablauf. Ein bereits an den Server übergebener Brief kann noch zugestellt werden; ein unbestätigter Versand wird nicht automatisch wiederholt. Pro Briefkastenbesuch läuft die Automation einmal; neu erhaltene Items werden beim nächsten Öffnen berücksichtigt. Normales Porto wird vom Absender bezahlt.

Für den Händlerverkauf stehen zwei unabhängige Optionen zur Verfügung, die beide zunächst ausgeschaltet sind:

- **Graue Gegenstände beim Händler automatisch verkaufen** verkauft graue Items mit Verkaufswert aus den getragenen Taschen, einschließlich Reagenzientasche.
- **Schlechtere, nicht entzauberbare Ausrüstung beim Händler automatisch verkaufen** berücksichtigt Kleidung, Halsketten, Umhänge, Ringe und Schmuckstücke, auch wenn sie gebunden sind. Die tatsächliche Gegenstandsstufe des Taschenitems muss strikt niedriger als die aktuell angelegte Ausrüstung im passenden Slot sein. Bei Ringen und Schmuckstücken müssen beide Slots belegt und beide angelegten Teile besser sein. Die Nicht-Entzauberbarkeit muss durch den nativen Gegenstandshinweis bestätigt sein; fehlende Verzauberkunst allein genügt nicht. Gleichwertige Teile, leere Vergleichsslots und ungeklärte Daten führen zu keinem Verkauf.

**Teile sämtlicher im Ausrüstungsmanager gespeicherter Sets bleiben bei beiden Optionen geschützt.** Auch Questgegenstände und gesperrte Items werden übersprungen. Setzugehörigkeit, Entzauberbarkeit und angelegte Vergleichsausrüstung werden unmittelbar vor jedem Verkauf erneut geprüft. Im Kampf, bei belegtem Mauszeiger, im Rückkaufreiter oder Reparaturmodus wird nicht verkauft. Nach dem Verkauf erscheint eine Zusammenfassung im Chat.

## Leveling-Verteilung

Die Regelgruppe **Zum Leveln benötigt** prüft für jedes Material, ob ein eigener Charakter es noch zum Leveln eines Berufs braucht. Ein Material zählt als benötigt, wenn ein gelerntes Rezept es verwendet, dieses Rezept beim letzten Berufsscan orange, gelb oder grün war und der Beruf noch nicht am Trainer-Limit steht (Fertigkeit kleiner als Maximum).

1. Braucht der Empfänger der Regel das Material noch, bekommt er es.
2. Sonst geht es an den nächsten eigenen Charakter, der es braucht: zuerst Hauptberufe, dann Kochen, dann Erste Hilfe. Bei gleichem Rang gewinnt die höhere Fertigkeit.
3. Braucht es niemand, bleibt es in der Tasche.

Ausdrücklich gewählte Materialgruppen derselben Regel (z. B. Stoffe) haben Vorrang und gehen direkt an den Regelempfänger. Ausrüstung wird nie über diese Gruppe verschickt. Die Rezeptfarbe stammt vom letzten Scan: Nach einigen Skillpunkten auf dem Twink kurz das Berufsfenster öffnen, damit grau gewordene Rezepte nicht weiter beliefert werden. Ältere Scans ohne Rezeptfarbe zählen nicht.

## Gegenstandszuordnung

Die Versandtasche berücksichtigt sowohl Berufsgruppen als auch Zutaten **eingelesener, gelernter und nicht deaktivierter Rezepte**. So erscheinen Stoffe für einen Schneider oder Kräuter für einen Alchemisten auch, wenn dessen Berufsfenster noch nicht eingelesen wurde. Bekannte Rezepte ergänzen die Begründung im Tooltip. Ein physischer Stapel erscheint genau einmal.

- Berufsgruppen bedeuten „für diesen Beruf grundsätzlich interessant“. Bei dieser Zuordnung werden konkrete Rezeptkenntnisse, benötigte Fertigkeit und Werkbänke nicht vorausgesetzt. Genaue Rezeptzutaten werden über Item-IDs erkannt, einschließlich unterstützter Qualitätsvarianten.
- **Entzaubern** berücksichtigt grüne, blaue und violette Ausrüstung mit Gegenstandsstufe, wenn der Empfänger Verzauberkunst hat. Der Client zeigt den Hinweis „Entzaubern erfordert Verzauberkunst (X)“ nur Charakteren mit Verzauberkunst:
  - Absender **mit** Verzauberkunst: Der Hinweis ist maßgeblich. Die geforderte Fertigkeit wird mit der gespeicherten Fertigkeit des Empfängers verglichen; fehlt der Hinweis, gilt das Teil als nicht entzauberbar.
  - Absender **ohne** Verzauberkunst: Das Teil wird ohne Fertigkeitsprüfung an jeden Verzauberer geschickt. Der Tooltip in der Versandtasche nennt das als „Fertigkeit ungeprüft“.
  - „Kann nicht entzaubert werden“ im Tooltip schließt das Teil immer aus.
- Freunde und Gildenmitglieder liefern keine vollständigen Rezeptkenntnisse. Ohne gespeicherte Daten erscheint ein entsprechender Hinweis; manuelle Vorschläge raten keine Berufe oder Rezeptkenntnisse. Explizite Automationsregeln für Materialgruppen und Item-IDs funktionieren auch ohne diese Daten.
- Nach dem Lernen neuer Rezepte oder einem Berufswechsel den betroffenen Twink erneut einloggen und die Berufsfenster öffnen. Verlernte Berufe werden beim Aktualisieren entfernt.
- Ein unvollständig geladenes oder gefiltertes Berufsfenster löscht keine vorhandenen Rezeptdaten. Für eine vollständige neue Aufnahme Berufsfilter und Suchtext im Berufsfenster zurücksetzen.
- Gebundene, Quest-, beschworene und gesperrte Gegenstände sowie Gegenstände in gespeicherten Ausrüstungssets werden ausgelassen. Kontogebundene Gegenstände werden ebenfalls ausgeschlossen.
- Mahlen und Sondieren werden derzeit nicht gesondert auf Eignung geprüft; Kräuter und Erze können über ihre Berufsgruppe erscheinen.
- Die Markierung unterstützt die normalen Blizzard-Taschen, einschließlich kombinierter Taschen. Eigene Taschenoberflächen wie Bagnon oder BetterBags benötigen eine zusätzliche Integration.

## Manueller Stapelversand

Der manuelle Stapelversand startet durch einen Klick auf **Auto senden**. Aktivierte Versandregeln können ihn außerdem beim Öffnen des Briefkastens auslösen. Der Empfänger, die ausgewählten Stapel, deren Varianten und Mengen werden vor dem Anhängen erneut geprüft. Postfix wartet nach jedem Brief auf Blizzards Sendebestätigung, bevor es den nächsten Brief vorbereitet. Ein vorhandener Betreff und Nachrichtentext werden verwendet; sonst wird ein Postfix-Betreff erzeugt.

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
| `/postfix rezepte [Name oder Beruf]` | Accountweit gespeicherte Rezeptbücher als anklickbare Links anzeigen |
| `/postfix status` | Anzahl gespeicherter Charaktere und Berufe sowie Client-Version anzeigen |
| `/postfix automation` | Versandregeln und automatischen Händlerverkauf konfigurieren |
| `/postfix settings` | Optionen → Add-ons → Postfix öffnen; auch `/postfix options` oder `/postfix optionen` |

Die kontoweite SavedVariable heißt `PostfixDB`. WoW schreibt sie beim normalen Ausloggen oder bei `/reload` in `WTF/Account/<Account>/SavedVariables/Postfix.lua`. Daten werden lokal gespeichert. Zum vollständigen Zurücksetzen das Spiel schließen und diese Datei sowie gegebenenfalls `Postfix.lua.bak` entfernen.

## Entwicklung und Prüfung

```sh
python3 tests/run.py
python3 tools/package.py
```

Die Tests benötigen Lua 5.1, LuaJIT oder optional Python mit `lupa==2.6`. Das installierte Add-on benötigt ausschließlich den WoW-Client. Das Paket enthält nur die Laufzeitdateien und diese Anleitung.

Die automatisierten Tests prüfen Datenhaltung, Empfängersuche, UI-Ereignisse, Berufsaufnahme, Material- und Entzauberregeln, Taschenmarkierungen, Versandwarteschlange, Automationsregeln und Händlerverkauf mit nachgebildeten WoW-Schnittstellen. Dabei werden unter anderem der Versand von mehr als zwölf Stapeln, verzögerte Rückmeldungen, Abbrüche und native Empfänger-Resets geprüft. Versand und Verkauf wurden in der Entwicklungsumgebung ausschließlich simuliert; es wurden keine echten Briefe abgeschickt oder Gegenstände verkauft.

Für den Spieltest: zwei Twinks mit unterschiedlichen Berufen erfassen, einen Twink am Briefkasten auswählen, passende und unpassende Zutaten vergleichen, den Empfänger wechseln, Taschen umsortieren und ins Posteingangsfach zurückwechseln. Die Versandtasche und Markierungen müssen jeweils aktualisiert oder ausgeblendet werden. Anschließend ausloggen und erneut einloggen, um die Speicherung zu prüfen. Einen tatsächlichen Versand nur mit der gewünschten Auswahl am angezeigten Empfänger starten.

Für die Automationen: zunächst eine Regel mit wenigen günstigen Items an einen eigenen Twink anlegen. Den Briefkasten schließen und erneut öffnen, Empfänger, Porto und zugestellte Stapel prüfen. Danach zwei Empfänger mit überschneidenden Regeln, mehr als zwölf Stapel, Abbruch und einen vorhandenen Entwurf testen. Die Gruppe **Entzaubern** mit günstiger, nicht gebundener Ausrüstung einmal von einem Absender mit und einmal ohne Verzauberkunst prüfen; seelengebundene Teile und Ausrüstungssets müssen erhalten bleiben, beim Absender mit Verzauberkunst auch Items oberhalb der Empfänger-Fertigkeit. Für **Zum Leveln benötigt** auf zwei Twinks die Berufsfenster öffnen und prüfen, dass ein Material bei grauem Rezept an den nächsten Twink geht. Den grauen Händlerverkauf separat mit grauen und weißen Items prüfen. Anschließend die neue Kleidungsoption getrennt mit günstigeren, gleichwertigen und besseren Teilen sowie entzauberbaren Gegenständen testen. Ein schlechteres Teil zuvor in einem Ausrüstungsset speichern und prüfen, dass es erhalten bleibt; Ringe und Schmuckstücke auch mit einem leeren oder schlechteren zweiten Slot prüfen. Einstellungen nach `/reload` und auf einem anderen Absender kontrollieren.

Die Schnittstellen wurden mit dem [Forever-UI-Quellcode von Blizzard](https://github.com/Gethe/wow-ui-source/tree/forever) und einem [aus dem Forever-Client exportierten API-Dump](https://atraeau.github.io/WoW-Addons/api.json) abgeglichen. Die Interface-Version wird gezielt verwendet; sie wird nicht als Erkennung einer alten Classic-API interpretiert.

Für die Rezeptbuchprüfung: einen Berufslink in Handel, Gilde und Flüstern posten lassen, mehrere Berufe desselben Spielers und erneutes Posten prüfen. Dann `/reload` ausführen und einen anderen Twink einloggen; `/postfix rezepte Name` muss die Bücher weiterhin anzeigen. Einen fremden Link durch einen anderen Spieler weiterleiten lassen: Er darf diesem Spieler nicht als eigener Beruf zugeordnet werden.
