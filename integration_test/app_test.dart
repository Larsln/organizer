// End-to-end test against a running Supabase backend.
//
// Signs in through the UI, creates a household, fills it with sample
// inventory and walks through the main screens, taking a screenshot of each.
//
//   flutter test integration_test/app_test.dart -d <simulator>
//
// The test account only exists on the backend the app points to. Override it
// with --dart-define=E2E_EMAIL=... / E2E_PASSWORD=... if needed.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:organizer/widgets/entity_card.dart';
import 'package:organizer/main.dart' as app;
import 'package:organizer/screens/box/box_detail_screen.dart';
import 'package:organizer/screens/cabinet/cabinet_detail_screen.dart';
import 'package:organizer/screens/home_screen.dart';
import 'package:organizer/screens/household/create_household_screen.dart';
import 'package:organizer/screens/household/household_list_screen.dart';
import 'package:organizer/screens/item/item_detail_screen.dart';
import 'package:organizer/widgets/search_results.dart';
import 'package:organizer/services/box_service.dart';
import 'package:organizer/services/cabinet_service.dart';
import 'package:organizer/services/household_service.dart';
import 'package:organizer/services/item_service.dart';
import 'package:organizer/services/removal_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _email = String.fromEnvironment(
  'E2E_EMAIL',
  defaultValue: 'e2e-test@organizer.test',
);
const _password = String.fromEnvironment(
  'E2E_PASSWORD',
  defaultValue: 'e2e-test-local-only',
);
const _shotDir = String.fromEnvironment('E2E_SHOT_DIR');
const _householdName = 'Musterhaushalt';

Future<void> _settle(WidgetTester tester, [int ms = 1200]) async {
  for (var elapsed = 0; elapsed < ms; elapsed += 100) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Future<void> _waitFor(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 25),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) return;
  }
  fail('Timed out waiting for $finder');
}

/// Leaves the current screen the way a user does: via the app bar's back
/// button.
Future<void> _back(WidgetTester tester) async {
  await tester.tap(find.byType(BackButton).last);
  await _settle(tester);
}

/// Scrolls [finder] into view, then taps it.
Future<void> _tapVisible(WidgetTester tester, Finder finder) async {
  await _waitFor(tester, finder);
  await tester.ensureVisible(finder.first);
  await _settle(tester, 400);
  await tester.tap(finder.first);
  await _settle(tester, 600);
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sign in, build an inventory and browse it', (tester) async {
    tester.platformDispatcher.localeTestValue = const Locale('de');
    tester.platformDispatcher.localesTestValue = const [Locale('de')];
    addTearDown(tester.platformDispatcher.clearAllTestValues);

    // Screenshots are written by the app itself. A simulator app can write
    // to a folder on the Mac, so pass one with
    // --dart-define=E2E_SHOT_DIR=/absolute/path to keep them after the run.
    final shotDir = Directory(
      _shotDir.isNotEmpty
          ? _shotDir
          : '${Directory.systemTemp.path}/e2e_screenshots',
    );
    if (shotDir.existsSync()) shotDir.deleteSync(recursive: true);
    shotDir.createSync(recursive: true);
    debugPrint('E2E screenshots: ${shotDir.path}');

    Future<void> shot(String name) async {
      await _settle(tester, 600);
      final bytes = await binding.takeScreenshot(name);
      File('${shotDir.path}/$name.png').writeAsBytesSync(bytes);
    }

    await app.main();
    await _settle(tester, 2000);

    // ── Prepare a clean test account directly through the API ─────────────
    final auth = Supabase.instance.client.auth;
    try {
      await auth.signInWithPassword(email: _email, password: _password);
    } on AuthException {
      await auth.signUp(
        email: _email,
        password: _password,
        data: {'display_name': 'E2E Test'},
      );
    }
    final households = HouseholdService();
    for (final h in await households.getMyHouseholds()) {
      await households.deleteHousehold(h.id);
    }
    await auth.signOut();
    await _waitFor(tester, find.byType(TextFormField));
    await _settle(tester, 2000); // let the sign-out redirect finish
    await shot('01_login');

    // ── A failed sign-in must keep what the user typed ────────────────────
    await tester.enterText(find.byType(TextFormField).at(0), _email);
    await tester.enterText(find.byType(TextFormField).at(1), 'wrong-password');
    await tester.tap(find.byType(FilledButton));
    await _waitFor(tester, find.byType(SnackBar));
    expect(find.text(_email), findsOneWidget,
        reason: 'e-mail was cleared after a failed sign-in');
    await _settle(tester, 4500); // let the snackbar leave

    // ── Sign in through the UI ────────────────────────────────────────────
    await tester.enterText(find.byType(TextFormField).at(1), _password);
    await tester.tap(find.byType(FilledButton));
    await _waitFor(tester, find.byType(HouseholdListScreen));
    await shot('02_households_empty');

    // ── Create a household through the UI ─────────────────────────────────
    await tester.tap(find.byType(FloatingActionButton));
    await _waitFor(tester, find.byType(CreateHouseholdScreen));
    await tester.enterText(find.byType(TextFormField), _householdName);
    await tester.tap(find.byType(FilledButton));
    await _waitFor(tester, find.text(_householdName));
    await _settle(tester);

    // ── Seed inventory through the service layer ──────────────────────────
    final householdId = (await households.getMyHouseholds()).single.id;
    final cabinets = CabinetService();
    final boxes = BoxService();
    final items = ItemService();

    final shelf = await cabinets.createCabinet(
      householdId,
      'Kellerregal',
      location: 'Keller',
    );
    await cabinets.createCabinet(
      householdId,
      'Kleiderschrank',
      location: 'Schlafzimmer',
    );
    final toolbox = await boxes.createBox(
      householdId,
      'Werkzeugkiste',
      cabinetId: shelf.id,
      description: 'Rot, oberstes Fach',
    );
    await boxes.createBox(
      householdId,
      'Weihnachtsdeko',
      cabinetId: shelf.id,
    );
    await boxes.createBox(householdId, 'Umzugskarton');
    final drill = await items.createItem(
      householdId,
      'Akkuschrauber',
      boxId: toolbox.id,
      quantity: 3,
      description: 'Mit zwei Akkus',
    );
    await items.createItem(
      householdId,
      'Schraubenset',
      boxId: toolbox.id,
      quantity: 40,
    );
    await items.createItem(householdId, 'Wasserwaage', cabinetId: shelf.id);
    await items.createItem(householdId, 'Regenschirm');
    await RemovalService().temporaryRemove(
      drill.id,
      householdId,
      1,
      fromBoxId: toolbox.id,
      reason: 'Verliehen',
    );

    // ── Home ──────────────────────────────────────────────────────────────
    await tester.tap(find.text(_householdName));
    await _waitFor(tester, find.byType(HomeScreen));
    await _waitFor(tester, find.text('Kellerregal'));
    expect(find.text('Kleiderschrank'), findsOneWidget);
    await shot('03_home');

    // Things without a fixed place are further down the same page.
    await tester.scrollUntilVisible(find.text('Regenschirm'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Umzugskarton'), findsOneWidget);
    await shot('04_home_loose');
    await tester.scrollUntilVisible(find.text('Kellerregal'), -200,
        scrollable: find.byType(Scrollable).first);
    await _settle(tester);

    // ── Cabinet → box → item ──────────────────────────────────────────────
    await tester.tap(find.text('Kellerregal'));
    await _waitFor(tester, find.byType(CabinetDetailScreen));
    await _waitFor(tester, find.text('Werkzeugkiste'));
    expect(find.text('Weihnachtsdeko'), findsOneWidget);
    await shot('06_cabinet_detail');

    await tester.tap(find.text('Werkzeugkiste'));
    await _waitFor(tester, find.byType(BoxDetailScreen));
    await _waitFor(tester, find.text('Akkuschrauber'));
    expect(find.text('Schraubenset'), findsOneWidget);
    // One of three is lent out.
    await _waitFor(tester, find.text('2/3'));
    await shot('07_box_detail');

    // A box has its own plus.
    await tester.tap(find.byKey(const Key('add-button')));
    await _waitFor(tester, find.text('Gegenstände hinzufügen'));
    await shot('07b_box_add_menu');

    // Adding in a row: name, number and category without leaving the sheet.
    await tester.tap(find.text('Gegenstände hinzufügen'));
    final nameField = find.byKey(const Key('quick-add-name'));
    await _waitFor(tester, nameField);
    await tester.enterText(nameField, 'Zollstock');
    await tester.tap(find.byKey(const Key('quick-add-more')));
    await tester.tap(find.text('Kategorie'));
    await _waitFor(tester, find.byType(ChoiceChip));
    await tester.tap(find.byType(ChoiceChip).first);
    await _settle(tester, 400);
    await shot('07c_quick_add');
    await tester.tap(find.byKey(const Key('quick-add-submit')));
    await _waitFor(tester, find.text('2 × Zollstock'));
    await shot('07d_quick_add_added');
    await tester.tap(find.text('Fertig'));
    await _waitFor(
      tester,
      find.descendant(
        of: find.byType(ItemCard),
        matching: find.text('Zollstock'),
      ),
    );
    final added = (await items.searchItems(householdId, 'Zollstock')).single;
    expect(added.quantity, 2);
    expect(added.categories, hasLength(1),
        reason: 'the chosen category must be saved with the item');

    await tester.tap(find.text('Akkuschrauber'));
    await _waitFor(tester, find.byType(ItemDetailScreen));
    await _waitFor(tester, find.text('Akkuschrauber'));
    await shot('08_item_detail');

    await _back(tester);
    await _back(tester);
    await _back(tester);
    await _waitFor(tester, find.byKey(const Key('home-scan')));

    // ── Out ───────────────────────────────────────────────────────────────
    await tester.tap(find.byKey(const Key('home-out')));
    await _waitFor(tester, find.byType(OutScreen));
    await _waitFor(tester, find.text('Akkuschrauber'));
    await shot('09_out');
    await _back(tester);
    await _waitFor(tester, find.text('Kellerregal'));

    // ── Search in place, including characters that are filter syntax ─────
    final searchField = find.byKey(const Key('home-search'));
    await tester.tap(searchField);
    await _settle(tester, 600);
    await tester.enterText(searchField, 'Akku');
    await _waitFor(
      tester,
      find.descendant(
        of: find.byType(SearchResultsList),
        matching: find.text('Akkuschrauber'),
      ),
    );
    await shot('10_search');

    await tester.enterText(searchField, 'a,b(c).d"e');
    await _settle(tester, 2500);
    expect(tester.takeException(), isNull);
    expect(
      await items.searchItems(householdId, 'a,b(c).d"e'),
      isEmpty,
    );
    expect(
      (await items.searchItems(householdId, 'Akku')).map((i) => i.title),
      ['Akkuschrauber'],
    );
    await tester.tap(find.byKey(const Key('home-search-close')));
    await _waitFor(tester, find.text('Kellerregal'));

    // The plus opens its choices right at the button.
    await tester.tap(find.byKey(const Key('add-button')));
    await _waitFor(tester, find.text('Schrank erstellen'));
    await shot('10b_add_menu');
    // Tapping the plus again closes the menu.
    await tester.tap(find.byKey(const Key('add-button')));
    await _settle(tester, 600);

    // ── Item page: property, giving away, putting back, moving ───────────
    await tester.tap(find.text('Kellerregal'));
    await _waitFor(tester, find.text('Werkzeugkiste'));
    await tester.tap(find.text('Werkzeugkiste'));
    await _waitFor(tester, find.text('Akkuschrauber'));
    // The name also shows in the "out" summary of the start screen.
    await tester.tap(find.descendant(
      of: find.byType(ItemCard),
      matching: find.text('Akkuschrauber'),
    ));
    await _waitFor(tester, find.byType(ItemDetailScreen));
    await _waitFor(tester, find.textContaining('von 3 am Platz'));
    await shot('13_item_stock');

    // A property: Volumen 250 ml.
    await _tapVisible(tester, find.text('Hinzufügen'));
    await _waitFor(tester, find.text('Volumen'));
    await tester.tap(find.text('Volumen'));
    await _settle(tester, 400);
    await tester.enterText(find.byType(TextField).last, '250');
    await tester.tap(find.text('Speichern'));
    await _waitFor(tester, find.text('250 ml'));

    // One of the two that are in place is given away: stock 3 → 2.
    await tester.tap(find.text('Entnehmen'));
    await _waitFor(tester, find.text('Ist weg'));
    await tester.tap(find.text('Ist weg'));
    await _settle(tester, 400);
    await tester.tap(find.text('Verschenkt'));
    await _settle(tester, 400);
    await _tapVisible(tester, find.textContaining('verbuchen'));
    await _waitFor(tester, find.textContaining('von 2 am Platz'));
    await tester.scrollUntilVisible(find.text('Verschenkt'), 200,
        scrollable: find.byType(Scrollable).first);
    await shot('14_item_history');

    // The one that is out comes back to where it was.
    await _tapVisible(tester, find.text('Unterwegs'));
    await _waitFor(tester, find.text('Zurück nach Werkzeugkiste'));
    await tester.tap(find.text('Zurück nach Werkzeugkiste'));
    await _waitFor(tester, find.text('zurückgelegt'));
    expect(find.text('Unterwegs'), findsNothing);

    // Both pieces move to another box.
    await tester.tap(find.text('Verschieben'));
    await _waitFor(tester, find.text('Ziel scannen'));
    await tester.tap(find.text('Weihnachtsdeko'));
    // The place row shows the name together with the box code.
    await _waitFor(tester, find.textContaining('Weihnachtsdeko  '));
    await _settle(tester, 1500);
    expect(find.textContaining('Werkzeugkiste'), findsNothing);
    await shot('15_item_moved');
    expect(tester.takeException(), isNull);

    await _back(tester);
    await _back(tester);
    await _back(tester);
    await _waitFor(tester, find.text('Kellerregal'));

    // ── Dark mode ─────────────────────────────────────────────────────────
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await _settle(tester, 1500);
    await shot('11_home_dark');
    await tester.tap(find.text('Kellerregal'));
    await _waitFor(tester, find.text('Werkzeugkiste'));
    await shot('12_cabinet_detail_dark');
  });
}
