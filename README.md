# Organizer

Haushaltsinventar als Flutter-App: Schränke, Kisten und Gegenstände mit
alphanumerischen Codes und QR-Etiketten, Entnahmen und Rückgaben, geteilte
Haushalte. Backend ist ein selbst gehostetes Supabase.

## Backend

Die App erwartet ein Supabase unter der in `lib/main.dart` hinterlegten
Standardadresse (lokaler Server im Heimnetz, Port 8100). Für ein anderes
Backend beim Bauen überschreiben:

```sh
flutter run \
  --dart-define=SUPABASE_URL=https://example.org \
  --dart-define=SUPABASE_ANON_KEY=...
```

Lokales Backend starten (benötigt `supabase/.env`, Vorlage: `.env.example`):

```sh
cd supabase && docker compose up -d
```

Das Schema liegt in `supabase/volumes/db/init`, Änderungen danach in
`supabase/volumes/db/migrations` (der Reihe nach einspielen).

iOS erlaubt unverschlüsseltes HTTP nur ins lokale Netz
(`NSAllowsLocalNetworking`). Ein Backend außerhalb des Heimnetzes muss HTTPS
mit gültigem Zertifikat sprechen.

## Tests

```sh
flutter analyze
flutter test                      # Unit- und Widget-Tests, ohne Backend

# End-to-End gegen das laufende Backend, im iOS-Simulator.
# Legt das Konto e2e-test@organizer.test an und löscht bei jedem Lauf
# dessen Haushalte.
flutter test integration_test/app_test.dart -d <Simulator-ID> \
  --dart-define=E2E_SHOT_DIR=/absoluter/pfad/fuer/screenshots
```

## Design

Farben, Formen und Komponenten-Stile stehen zentral in
`lib/theme/app_theme.dart`. Screens verwenden keine festen Farbwerte:

- `Theme.of(context).colorScheme` für Flächen, Text, Primär- und Fehlerfarbe
- `OrganizerColors.of(context)` für die Typfarben (Schrank, Kiste,
  Gegenstand) und die Statusfarben (am Platz, entnommen, teilweise)
- `CodeBadge` für jeden angezeigten Code

## Etikettendruck (Brother)

Auf iOS druckt die App Etiketten direkt auf Brother-P-touch-Drucker
(entwickelt für den PT-E920BT). Die native Seite steht in
`ios/Runner/BrotherLabelPrinter.swift` und nutzt das Brother Print SDK
(Pod `BRLMPrinterKit`); Dart spricht sie über den Kanal
`de.larsln.organizer/brother` an (`lib/services/brother_print_service.dart`).

Die App liest die eingelegte Bandbreite aus dem Drucker und zeichnet das
Etikett passend dazu (`lib/services/label_renderer.dart`). Ab 18 mm Band:
QR-Code mit dem Kurzcode in der Mitte, Titel darunter. Auf schmalerem Band:
Data-Matrix-Code, Kurzcode und Titel nebeneinander. Drei Formate stehen zur
Wahl: Code + Text, nur Code, Mini (nur Data-Matrix-Code). Der zuletzt benutzte Drucker
wird gemerkt. Auf anderen Plattformen bleibt der PDF-Druck.

## iOS-Build

Mindestversion ist iOS 15 (Vorgabe von Xcode 27). Die App nutzt den
UIScene-Lebenszyklus, ohne den Apps ab iOS 27 beim Start beendet werden.

```sh
flutter build ios --release
xcrun devicectl device install app --device <Geräte-ID> build/ios/iphoneos/Runner.app
```
