# Putaway (nativ, Swift)

Die iOS-App in SwiftUI; im Code und in den Projektnamen heißt sie noch
Organizer. Sie spricht mit dem Laravel-Backend in `../backend`
(JSON-API, ein Token pro Gerät) und deckt den Funktionsumfang der Flutter-App
im Hauptordner ab, die weiter mit Supabase arbeitet. Sie hat eine eigene
Bundle-ID (`de.larsln.putaway`) und lässt sich neben der Flutter-App
installieren.

Nach dem Installieren fragt die App zuerst nach der Adresse des Servers und
prüft, ob dort einer antwortet; danach steht sie beim Anmelden unter dem
Formular und lässt sich dort ändern. Ein Build mit `BACKEND_URL` in der
Konfiguration überspringt die Frage.
Das Token liegt im Schlüsselbund, außer `BRLMPrinterKit` für den
Etikettendruck hat die App keine Abhängigkeiten.

## Aufbau

- `project.yml`: das Xcode-Projekt wird mit XcodeGen erzeugt
  (`xcodegen generate`); `Organizer.xcodeproj` ist nicht eingecheckt.
- `Config/Shared.xcconfig`: Name, Bundle-ID und Team. Die Adresse des
  Backends (`BACKEND_URL`) ist dort leer; für die Entwicklung und die
  UI-Tests gehört sie in `Config/Local.xcconfig` (nicht eingecheckt).
- `Brand/`: Farben, Flächen und Überschriften-Schrift. Papier, Tinte, Linie
  und Kräutergrün sind die Hausfarben von Dinnertime; Petrol ist der Akzent
  von Organizer, Orange steht für alles, was unterwegs ist.

  Die Bedienelemente sind die des Systems (iOS 26, Liquid Glass): Leisten oben
  und unten, Suche, Menüs und Sheets zeichnet iOS, die App färbt sie nur über
  den Akzent. Inhalte stehen in gruppierten Listen und Karten auf Papier. Glas
  zeichnet die App selbst nur dort, wo etwas über dem Inhalt schwebt: beim
  Hauptknopf (`.buttonStyle(.primary)`) und über dem Kamerabild im Scanner.
- `Core/`: `Backend` schickt Anfragen an die API und liest die Antworten;
  darüber liegen die Modelle und die Zugriffe auf die Daten (`InventoryAPI`,
  `StockAPI`, `HouseholdAPI`, `FieldsAPI`) und `Session` für Anmeldung und
  offenen Haushalt. Die Ansichten kennen nur diese Zugriffe, nicht die API.
  Wie die App ohne Verbindung arbeitet, steht unter [Offline](#offline).
- `Labels/`: Data-Matrix- und QR-Encoder, der Etiketten-Zeichner und die
  Anbindung an das Brother Print SDK (`Frameworks/BRLMPrinterKit.xcframework`).
  Etiketten gehen als ein Druckauftrag an den Drucker, auch mehrere Stück und
  die Etiketten mehrerer Gegenstände: vor jedem Auftrag schiebt der Drucker
  das leere Band zwischen Druckkopf und Messer heraus. „Band sparen" lässt das
  letzte Etikett im Drucker (`chainPrint`), der nächste Auftrag schließt dann
  direkt an.
- `Features/`: die Screens, nach Bereich. Der Scanner (`Features/Scan`) ist
  eine eigene Kamera-Sitzung, die für sehr kleine Codes von selbst auf die
  Nahlinse wechselt (mit nur einer Linse: fester Zoom); es zählt nur ein Code,
  dessen Mitte im Rahmen liegt.

Screens laden ihre Daten selbst und laden neu, wenn `Session.revision`
hochzählt; wer etwas ändert, ruft `session.touch()` auf.

## Offline

Die App hält eine Kopie des offenen Haushalts auf dem Gerät und liest immer
daraus; Listen, Suche und Scanner warten nie auf das Netz.

- `Inventory` ist diese Kopie. Sie führt jede Änderung, die die App machen
  kann, selbst aus, nach denselben Regeln wie der Server (`StockKeeper` und
  die Controller im Backend). Wer dort eine Regel ändert, ändert sie hier mit.
- `LocalStore` verwaltet die Kopie, die Warteschlange und den Abgleich:
  - Eine Änderung geht sofort an den Server, wenn er erreichbar ist. Sonst
    wird sie auf der Kopie ausgeführt und eingereiht; die Warteschlange geht
    der Reihe nach raus, sobald der Server wieder antwortet.
  - Solange Änderungen eines Haushalts warten, wird seine Kopie nicht durch
    den Stand des Servers ersetzt. Danach holt die App den Stand neu.
  - Jede Änderung trägt einen Schlüssel (`Idempotency-Key`); ging die Antwort
    verloren, schickt die App sie einfach noch einmal.
  - Lehnt der Server eine eingereihte Änderung ab (etwa weil jemand anderes
    den Gegenstand inzwischen gelöscht hat), fällt sie weg und die Startseite
    nennt sie. Ein neues Ding, dessen Ort es nicht mehr gibt, wird ohne Ort
    angelegt.
- Neue Schränke, Kisten und Gegenstände bekommen ihre Etikettennummer aus
  einem Vorrat, den der Server für das Gerät zurücklegt (100 Nummern,
  aufgefüllt ab 60, sobald der Server erreichbar ist). So lassen sich Etiketten
  auch offline drucken. Ist der Vorrat offline aufgebraucht, sagt die App das
  und legt nichts Neues mehr an, bis sie den Server wieder erreicht.
- Fotos liegen unter ihrer ID auf dem Gerät, sobald sie einmal angezeigt oder
  aufgenommen wurden; den Verlauf eines Gegenstands kennt das Gerät so weit,
  wie er schon einmal geöffnet war.
- Nur mit Verbindung gehen Anmelden, Haushalte anlegen und verwalten,
  Mitglieder und Einladungen.

## Bauen und testen

```sh
xcodegen generate
xcodebuild -project Organizer.xcodeproj -scheme Organizer \
  -destination 'id=<Simulator-ID>' test
```

- Unit-Tests (`Tests/`): Codes, Gründe, Zielregeln beim Verschieben, alle
  Etiketten-Varianten, die Regeln der Kopie auf dem Gerät und der Abgleich
  gegen einen gespielten Server. Der Simulator hat keinen Barcode-Leser; die
  Tests speichern die Etiketten, und ein Skript liest sie auf dem Mac:

  ```sh
  TEST_RUNNER_LABEL_SHOT_DIR=/tmp/labels xcodebuild … test
  swift Scripts/verify-labels.swift /tmp/labels
  ```

- UI-Test (`UITests/`): klickt den ganzen Ablauf gegen das laufende lokale
  Backend durch, in einem eigenen Haushalt, den er am Ende löscht. Er nutzt
  das Konto `e2e-test@organizer.test`, das es nur im lokalen Backend gibt
  (`./artisan.sh php artisan user:create e2e-test@organizer.test` in
  `../backend`, Passwort siehe Test).
  Mit `TEST_RUNNER_SHOT_DIR=<Ordner>` legt er Bildschirmfotos ab.

Startargumente für Tests und Bildschirmfotos: `--reset-session` meldet beim
Start ab und leert die Kopie auf dem Gerät, `--dark` erzwingt das dunkle
Erscheinungsbild, `--offline` lässt jede Anfrage an den Server scheitern,
`--small-reserve` hält nur drei Etikettennummern vor, `--no-server` zeigt die
App wie frisch installiert, ohne bekannten Server.

## Auf ein Gerät

Updates gehen über TestFlight:

```sh
Scripts/testflight.sh
```

Das Skript baut die App ohne voreingestellten Server (`BACKEND_URL` leer),
gibt ihr die Uhrzeit als Build-Nummer und lädt sie zu App Store Connect hoch;
nach der Verarbeitung dort steht sie in TestFlight. Xcode muss dafür im
Konto des Teams angemeldet sein.

Direkt auf ein angeschlossenes Gerät, zum Ausprobieren ohne Upload:

```sh
xcodebuild -project Organizer.xcodeproj -scheme Organizer -configuration Release \
  -destination 'id=<Geräte-ID>' -derivedDataPath build/dd -allowProvisioningUpdates build
xcrun devicectl device install app --device <Geräte-ID> \
  build/dd/Build/Products/Release-iphoneos/Organizer.app
```

## Übersetzung

Die Texte im Code sind deutsch. `App/Localizable.xcstrings` enthält die
englische Übersetzung und wird von `Scripts/english.py` aus einem Export der
Texte geschrieben; das Skript meldet Texte ohne Übersetzung.

```sh
xcodebuild -exportLocalizations -project Organizer.xcodeproj \
  -localizationPath build/loc -exportLanguage en
# Schlüssel aus build/loc/en.xcloc nach build/loc/keys.txt, dann:
python3 Scripts/english.py build/loc/keys.txt
```
