# Organizer (nativ, Swift)

Die iOS-App in SwiftUI. Sie spricht mit demselben Supabase wie die Flutter-App
im Hauptordner und deckt deren Funktionsumfang ab. Sie hat eine eigene
Bundle-ID (`de.larsln.organizer.native`) und lässt sich neben der Flutter-App
installieren.

## Aufbau

- `project.yml`: das Xcode-Projekt wird mit XcodeGen erzeugt
  (`xcodegen generate`); `Organizer.xcodeproj` ist nicht eingecheckt.
- `Config/Shared.xcconfig`: Name, Bundle-ID, Team und die Adresse des
  Backends. Abweichungen für den eigenen Rechner gehören in
  `Config/Local.xcconfig` (nicht eingecheckt).
- `Brand/`: Farben, Flächen und Überschriften-Schrift. Papier, Tinte, Linie
  und Kräutergrün sind die Hausfarben von Dinnertime; Petrol ist der Akzent
  von Organizer, Orange steht für alles, was unterwegs ist.
- `Core/`: Verbindung zum Backend, Modelle und die Zugriffe auf die Daten
  (`InventoryAPI`, `StockAPI`, `HouseholdAPI`, `FieldsAPI`), dazu `Session`
  für Anmeldung und offenen Haushalt.
- `Labels/`: Data-Matrix- und QR-Encoder, der Etiketten-Zeichner und die
  Anbindung an das Brother Print SDK (`Frameworks/BRLMPrinterKit.xcframework`).
- `Features/`: die Screens, nach Bereich.

Screens laden ihre Daten selbst und laden neu, wenn `Session.revision`
hochzählt; wer etwas ändert, ruft `session.touch()` auf.

## Bauen und testen

```sh
xcodegen generate
xcodebuild -project Organizer.xcodeproj -scheme Organizer \
  -destination 'id=<Simulator-ID>' test
```

- Unit-Tests (`Tests/`): Codes, Gründe, Zielregeln beim Verschieben und alle
  Etiketten-Varianten. Der Simulator hat keinen Barcode-Leser; die Tests
  speichern die Etiketten, und ein Skript liest sie auf dem Mac:

  ```sh
  TEST_RUNNER_LABEL_SHOT_DIR=/tmp/labels xcodebuild … test
  swift Scripts/verify-labels.swift /tmp/labels
  ```

- UI-Test (`UITests/`): klickt den ganzen Ablauf gegen das laufende lokale
  Backend durch, in einem eigenen Haushalt, den er am Ende löscht. Er nutzt
  das Konto `e2e-test@organizer.test`, das es nur im lokalen Backend gibt.
  Mit `TEST_RUNNER_SHOT_DIR=<Ordner>` legt er Bildschirmfotos ab.

Startargumente für Tests und Bildschirmfotos: `--reset-session` meldet beim
Start ab, `--dark` erzwingt das dunkle Erscheinungsbild.

## Auf ein Gerät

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
