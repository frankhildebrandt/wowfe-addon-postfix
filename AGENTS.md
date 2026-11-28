# Arbeit an Postfix

## Client und API

- Ziel ist WoW Forever 1.60.1 mit Interface 16001 und moderner Lua-API. Prüfe geänderte API-Aufrufe im [Forever-UI-Quellcode](https://github.com/Gethe/wow-ui-source/tree/forever) und im [Forever-API-Dump](https://atraeau.github.io/WoW-Addons/api.json). Bei Postfenster-Fragen beginne mit Blizzard_MailFrame/MailFrame.lua im Forever-Zweig.
- Postfix/Postfix.toc definiert Version, SavedVariables, optionale Abhängigkeiten und Modulreihenfolge. Trage neue Laufzeitmodule dort in Ladereihenfolge ein. Der Paketbau verwendet dieselbe Liste.
- Baue die Postoberfläche mit nativen Blizzard-Rahmen und Reitern. Erhalte die vorhandenen Mail-Handler. Teste Empfängerwechsel, geleertes Adressfeld und den Wechsel zum Posteingang.

## Identität und Daten

- Behandle den vollständigen Forever-Namen einschließlich Nachnamen als Postadresse. Ermittle den Realm separat. Fehlen Realmname und Realm-ID, verwende die Realm-ID der Spieler-GUID. Warte bei unvollständiger Identität mit charakterbezogenen Aktionen.
- PostfixDB enthält accountweite Charakter-, Berufs- und Rezeptdaten. Einstellungen, Versandregeln und Verlauf gehören zum jeweiligen Absender. Prüfe Änderungen am Datenmodell auch mit bestehenden SavedVariables.
- Eigene Berufsfenster liefern gelernte Rezepte und Zutaten. Geteilte Chat-Rezeptbücher gehören dem verifizierten Besitzer. Lies Altoholic/DataStore optional und ergänzend. Eigene Scans haben Vorrang.

## Versand und Verkauf

- Halte manuelle Stapelauswahl und gespeicherte Versandregeln unabhängig. Die Materialvorauswahl gilt pro Absender. Ausrüstung zum manuellen Entzauberversand wird einzeln ausgewählt.
- Prüfe Empfänger, Entwurf und tatsächlichen Tascheninhalt unmittelbar vor der Aktion. Schütze gebundene Gegenstände beim Versand und gespeicherte Ausrüstungssets bei automatischem Versand und Verkauf. Bei unklaren Gegenstandsdaten warte oder überspringe den Gegenstand.
- Versende höchstens zwölf Stapel pro Brief und warte auf die Serverbestätigung. Prüfe Abbruch, verzögerte Ereignisse und native Empfänger-Resets. Bei Rezeptpaketen gehört Geld nur in den ersten Brief.

## Lokale Prüfung und Paketbau

- Starte im Repository-Stamm mit `python3 tests/run.py`. Der Runner prüft alle Lua-Dateien und entdeckt `tests/*_test.lua` automatisch. Er unterstützt Lua 5.1, LuaJIT und als Python-Fallback `lupa==2.6`. Verwende für Regressionen die vorhandene Suite des betroffenen Moduls.
- `python3 tools/package.py` erzeugt `dist/Postfix-<Version>.zip` mit dem Ordner Postfix. Das Installationsziel relativ zum Spielordner ist `_forever_/Interface/AddOns/Postfix`. Bei einer verlinkten Installation zuerst das Linkziel prüfen.
- Die Tests simulieren WoW-Ereignisse. Gib bei Versand- und Verkaufsänderungen an, welche Fälle simuliert und welche im Spiel geprüft wurden.
