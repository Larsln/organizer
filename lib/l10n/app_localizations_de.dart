// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Organizer';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get delete => 'Löschen';

  @override
  String get edit => 'Bearbeiten';

  @override
  String get save => 'Speichern';

  @override
  String get retry => 'Erneut versuchen';

  @override
  String get close => 'Schließen';

  @override
  String get add => 'Hinzufügen';

  @override
  String get remove => 'Entfernen';

  @override
  String get create => 'Erstellen';

  @override
  String get invite => 'Einladen';

  @override
  String get accept => 'Annehmen';

  @override
  String get decline => 'Ablehnen';

  @override
  String get print => 'Drucken';

  @override
  String get go => 'Los';

  @override
  String get signIn => 'Anmelden';

  @override
  String get signOut => 'Abmelden';

  @override
  String get signUp => 'Registrieren';

  @override
  String get saveChanges => 'Änderungen speichern';

  @override
  String get settings => 'Einstellungen';

  @override
  String get language => 'Sprache';

  @override
  String get languageSystem => 'Systemsprache';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageEnglish => 'English';

  @override
  String get nameLabel => 'Name';

  @override
  String get emailLabel => 'E-Mail';

  @override
  String get passwordLabel => 'Passwort';

  @override
  String get confirmPasswordLabel => 'Passwort bestätigen';

  @override
  String get descriptionLabel => 'Beschreibung';

  @override
  String get descriptionHint => 'Optionale Beschreibung';

  @override
  String get colorLabel => 'Farbe';

  @override
  String get titleLabel => 'Titel *';

  @override
  String get categoryLabel => 'Kategorie';

  @override
  String get quantityLabel => 'Menge';

  @override
  String get notesLabel => 'Notizen';

  @override
  String get notesHint => 'Zusätzliche Notizen...';

  @override
  String get locationLabel => 'Standort';

  @override
  String get tagsLabel => 'Tags';

  @override
  String get loginSubtitle => 'Bei deinem Konto anmelden';

  @override
  String get forgotPassword => 'Passwort vergessen?';

  @override
  String get noAccount => 'Noch kein Konto?';

  @override
  String get validationEnterEmail => 'Bitte E-Mail-Adresse eingeben.';

  @override
  String get validationValidEmail =>
      'Bitte eine gültige E-Mail-Adresse eingeben.';

  @override
  String get validationEnterPassword => 'Bitte Passwort eingeben.';

  @override
  String get loginFailed => 'Anmeldung fehlgeschlagen.';

  @override
  String get forgotPasswordEmailHint => 'Bitte zuerst E-Mail-Adresse eingeben.';

  @override
  String get passwordResetSent =>
      'Passwort-Reset-E-Mail gesendet. Bitte prüfe deinen Posteingang.';

  @override
  String get failedToSendResetEmail =>
      'Reset-E-Mail konnte nicht gesendet werden.';

  @override
  String get createAccount => 'Konto erstellen';

  @override
  String get signUpSubtitle => 'Registrieren, um loszulegen';

  @override
  String get alreadyHaveAccount => 'Bereits ein Konto vorhanden?';

  @override
  String get accountCreated => 'Konto erfolgreich erstellt!';

  @override
  String get registrationFailed => 'Registrierung fehlgeschlagen.';

  @override
  String get validationEnterNewPassword => 'Bitte ein Passwort eingeben.';

  @override
  String get validationPasswordLength =>
      'Das Passwort muss mindestens 6 Zeichen lang sein.';

  @override
  String get validationConfirmPassword => 'Bitte Passwort bestätigen.';

  @override
  String get validationPasswordsMatch => 'Passwörter stimmen nicht überein.';

  @override
  String get myHouseholdsTitle => 'Meine Haushalte';

  @override
  String get invitationsTooltip => 'Einladungen';

  @override
  String pendingInvitationsCount(int count) {
    return '$count ausstehende Einladungen';
  }

  @override
  String get noHouseholdsYet => 'Noch keine Haushalte';

  @override
  String get createOneToGetStarted => 'Erstelle einen, um loszulegen';

  @override
  String get tapToOpen => 'Antippen zum Öffnen';

  @override
  String get newHouseholdButton => 'Neuer Haushalt';

  @override
  String get createHouseholdTitle => 'Haushalt erstellen';

  @override
  String get newHouseholdHeading => 'Neuer Haushalt';

  @override
  String get householdNameLabel => 'Haushaltsname';

  @override
  String get householdNameHint => 'z. B. Mein Zuhause';

  @override
  String get householdCreated => 'Haushalt erstellt!';

  @override
  String get failedToCreateHousehold =>
      'Haushalt konnte nicht erstellt werden.';

  @override
  String get validationEnterName => 'Bitte einen Namen eingeben.';

  @override
  String get householdSettingsTitle => 'Haushaltseinstellungen';

  @override
  String get noHouseholdSelected => 'Kein Haushalt ausgewählt.';

  @override
  String get membersSection => 'Mitglieder';

  @override
  String get inviteMemberSection => 'Mitglied einladen';

  @override
  String get emailAddressLabel => 'E-Mail-Adresse';

  @override
  String get pendingInvitationsSection => 'Ausstehende Einladungen';

  @override
  String rolePrefix(String role) {
    return 'Rolle: $role';
  }

  @override
  String get deleteHouseholdButton => 'Haushalt löschen';

  @override
  String get removeMemberTitle => 'Mitglied entfernen';

  @override
  String removeMemberConfirm(String userId) {
    return 'Möchtest du dieses Mitglied ($userId) wirklich entfernen?';
  }

  @override
  String get memberRemoved => 'Mitglied entfernt.';

  @override
  String get failedToRemoveMember => 'Mitglied konnte nicht entfernt werden.';

  @override
  String get deleteHouseholdTitle => 'Haushalt löschen';

  @override
  String get deleteHouseholdConfirm =>
      'Möchtest du diesen Haushalt wirklich löschen? Diese Aktion kann nicht rückgängig gemacht werden und alle Daten gehen verloren.';

  @override
  String get householdNameUpdated => 'Haushaltsname aktualisiert.';

  @override
  String get failedToUpdateName => 'Name konnte nicht aktualisiert werden.';

  @override
  String get failedToDeleteHousehold =>
      'Haushalt konnte nicht gelöscht werden.';

  @override
  String get validationValidEmailAddress =>
      'Bitte eine gültige E-Mail-Adresse eingeben.';

  @override
  String get invitationSent => 'Einladung gesendet!';

  @override
  String get failedToSendInvitation =>
      'Einladung konnte nicht gesendet werden.';

  @override
  String get invitationsTitle => 'Einladungen';

  @override
  String get noPendingInvitations => 'Keine ausstehenden Einladungen';

  @override
  String householdLabel(String id) {
    return 'Haushalt: $id';
  }

  @override
  String invitedBy(String user) {
    return 'Eingeladen von: $user';
  }

  @override
  String get invitationAccepted => 'Einladung angenommen!';

  @override
  String get failedToAcceptInvitation =>
      'Einladung konnte nicht angenommen werden.';

  @override
  String get invitationDeclined => 'Einladung abgelehnt.';

  @override
  String get failedToDeclineInvitation =>
      'Einladung konnte nicht abgelehnt werden.';

  @override
  String get noHouseholdSelectedHome => 'Kein Haushalt ausgewählt.';

  @override
  String get selectHousehold => 'Haushalt auswählen';

  @override
  String get backToHouseholdsTooltip => 'Zurück zu den Haushalten';

  @override
  String get householdSettingsTooltip => 'Haushaltseinstellungen';

  @override
  String get navOverview => 'Übersicht';

  @override
  String get navScan => 'Scannen';

  @override
  String get navRemoved => 'Unterwegs';

  @override
  String get searchBarHint => 'Gegenstände, Kisten, Schränke suchen...';

  @override
  String get summarySection => 'Zusammenfassung';

  @override
  String get recentItemsSection => 'Zuletzt hinzugefügt';

  @override
  String get recentItemsEmpty => 'Noch keine Gegenstände vorhanden';

  @override
  String get showAll => 'Alle anzeigen';

  @override
  String itemQuantityShort(int count) {
    return '$count×';
  }

  @override
  String get noRemovedItems => 'Keine entnommenen Gegenstände';

  @override
  String get noRemovedItemsSubtitle =>
      'Temporär entnommene Gegenstände erscheinen hier.';

  @override
  String get cabinetsTitle => 'Schränke';

  @override
  String get failedToLoadCabinets => 'Schränke konnten nicht geladen werden.';

  @override
  String get noCabinetsYet => 'Noch keine Schränke';

  @override
  String get noCabinetsSubtitle =>
      'Erstelle deinen ersten Schrank, um loszulegen.';

  @override
  String get editCabinet => 'Schrank bearbeiten';

  @override
  String get newCabinet => 'Neuer Schrank';

  @override
  String get cabinetTitleHint => 'z. B. Küchenschrank';

  @override
  String get locationHint => 'z. B. Küche, Wohnzimmer';

  @override
  String get cabinetUpdated => 'Schrank aktualisiert.';

  @override
  String get cabinetCreated => 'Schrank erstellt.';

  @override
  String get failedToUpdateCabinet =>
      'Schrank konnte nicht aktualisiert werden.';

  @override
  String get failedToCreateCabinet => 'Schrank konnte nicht erstellt werden.';

  @override
  String get failedToLoadCabinet => 'Schrank konnte nicht geladen werden.';

  @override
  String get createCabinet => 'Schrank erstellen';

  @override
  String get cabinetFallbackTitle => 'Schrank';

  @override
  String get deleteCabinet => 'Schrank löschen';

  @override
  String deleteCabinetConfirm(int boxes, int items) {
    return 'Enthält $boxes Kiste(n) und $items Gegenstand/Gegenstände.';
  }

  @override
  String get deleteCabinetEmpty => 'Dieser Schrank ist leer.';

  @override
  String get deleteAlsoContents => 'Inhalt auch löschen';

  @override
  String get deleteKeepContents => 'Inhalt behalten';

  @override
  String get cabinetDeleted => 'Schrank gelöscht.';

  @override
  String get failedToDeleteCabinet => 'Schrank konnte nicht gelöscht werden.';

  @override
  String get failedToLoadCabinetDetails =>
      'Schrankdetails konnten nicht geladen werden.';

  @override
  String get addBox => 'Kiste hinzufügen';

  @override
  String cabinetNumber(String number) {
    return 'Schrank $number';
  }

  @override
  String boxesCount(int count) {
    return 'Kisten ($count)';
  }

  @override
  String get noBoxesInCabinet => 'Keine Kisten in diesem Schrank.';

  @override
  String get noLooseItemsInCabinet =>
      'Keine losen Gegenstände in diesem Schrank.';

  @override
  String get boxesTitle => 'Kisten';

  @override
  String get failedToLoadBoxes => 'Kisten konnten nicht geladen werden.';

  @override
  String get noBoxesYet => 'Noch keine Kisten';

  @override
  String get noBoxesSubtitle =>
      'Erstelle deine erste Kiste, um Gegenstände zu organisieren.';

  @override
  String get createBox => 'Kiste erstellen';

  @override
  String get editBox => 'Kiste bearbeiten';

  @override
  String get newBox => 'Neue Kiste';

  @override
  String get boxTitleHint => 'z. B. Elektronik-Kiste';

  @override
  String get boxCategoryHint => 'z. B. Elektronik, Werkzeug';

  @override
  String get cabinetOptionalLabel => 'Schrank (optional)';

  @override
  String get noCabinet => 'Kein Schrank';

  @override
  String get parentBoxOptionalLabel => 'Übergeordnete Kiste (optional)';

  @override
  String get noParentBox => 'Keine übergeordnete Kiste';

  @override
  String get boxUpdated => 'Kiste aktualisiert.';

  @override
  String get boxCreated => 'Kiste erstellt.';

  @override
  String get failedToUpdateBox => 'Kiste konnte nicht aktualisiert werden.';

  @override
  String get failedToCreateBox => 'Kiste konnte nicht erstellt werden.';

  @override
  String get failedToLoadFormData =>
      'Formulardaten konnten nicht geladen werden.';

  @override
  String get validationEnterTitle => 'Bitte einen Titel eingeben.';

  @override
  String get boxFallbackTitle => 'Kiste';

  @override
  String get dataMatrixCode => 'Data-Matrix-Code';

  @override
  String get showPrintCode => 'Code anzeigen / drucken';

  @override
  String get addSubBox => 'Unterkiste hinzufügen';

  @override
  String get addItem => 'Gegenstand hinzufügen';

  @override
  String get deleteBox => 'Kiste löschen';

  @override
  String deleteBoxConfirm(int subBoxes, int items) {
    return 'Enthält $subBoxes Unterkiste(n) und $items Gegenstand/Gegenstände.';
  }

  @override
  String get deleteBoxEmpty => 'Diese Kiste ist leer.';

  @override
  String get boxDeleted => 'Kiste gelöscht.';

  @override
  String get failedToDeleteBox => 'Kiste konnte nicht gelöscht werden.';

  @override
  String get failedToLoadBoxDetails =>
      'Kistendetails konnten nicht geladen werden.';

  @override
  String boxNumber(String number) {
    return 'Kiste $number';
  }

  @override
  String subBoxesCount(int count) {
    return 'Unterkisten ($count)';
  }

  @override
  String itemsCount(int count) {
    return 'Gegenstände ($count)';
  }

  @override
  String get noSubBoxes => 'Keine Unterkisten.';

  @override
  String get noItemsInBox => 'Keine Gegenstände in dieser Kiste.';

  @override
  String get itemsTitle => 'Gegenstände';

  @override
  String get goToItemNumberTooltip => 'Zu Gegenstand gehen';

  @override
  String get goToItemNumberTitle => 'Zu Gegenstand gehen';

  @override
  String get itemNumberHint => 'Gegenstandsnummer';

  @override
  String get searchItemsHint => 'Gegenstände suchen...';

  @override
  String get filterAll => 'Alle';

  @override
  String get failedToLoadItems => 'Gegenstände konnten nicht geladen werden.';

  @override
  String get noItemsYet => 'Noch keine Gegenstände';

  @override
  String get noItemsSubtitle =>
      'Füge deinen ersten Gegenstand hinzu, um mit der Verwaltung zu beginnen.';

  @override
  String get addItemAction => 'Gegenstand hinzufügen';

  @override
  String get noMatches => 'Keine Treffer';

  @override
  String get noMatchesSubtitle => 'Versuche eine andere Suche oder Filter.';

  @override
  String itemNotFound(int number) {
    return 'Gegenstand $number nicht gefunden.';
  }

  @override
  String get editItem => 'Gegenstand bearbeiten';

  @override
  String get newItem => 'Neuer Gegenstand';

  @override
  String get itemTitleHint => 'z. B. USB-Kabel';

  @override
  String get noCategoryOption => 'Keine Kategorie';

  @override
  String get validationQuantityMin => 'Muss mindestens 1 sein.';

  @override
  String get scanProductCode => 'Produktcode scannen';

  @override
  String get productBarcode => 'Produktbarcode (EAN, QR, …)';

  @override
  String get boxOptionalLabel => 'Kiste (optional)';

  @override
  String get noBoxOption => 'Keine Kiste';

  @override
  String get purchaseInformation => 'Kaufinformationen';

  @override
  String get purchaseDatePicker => 'Kaufdatum';

  @override
  String get priceLabel => 'Preis';

  @override
  String get currencyLabel => 'Währung';

  @override
  String get warrantyUntilPicker => 'Garantie bis';

  @override
  String get createItem => 'Gegenstand erstellen';

  @override
  String get itemUpdated => 'Gegenstand aktualisiert.';

  @override
  String get itemCreated => 'Gegenstand erstellt.';

  @override
  String get failedToUpdateItem =>
      'Gegenstand konnte nicht aktualisiert werden.';

  @override
  String get failedToCreateItem => 'Gegenstand konnte nicht erstellt werden.';

  @override
  String get barcodeScanSheetTitle => 'Produktcode scannen';

  @override
  String get itemFallbackTitle => 'Gegenstand';

  @override
  String get moveItem => 'Verschieben';

  @override
  String get moveItemTitle => 'Gegenstand verschieben';

  @override
  String get moveItemSuccess => 'Gegenstand verschoben.';

  @override
  String get moveItemFailed => 'Gegenstand konnte nicht verschoben werden.';

  @override
  String get removeItem => 'Gegenstand entfernen';

  @override
  String get deleteItem => 'Gegenstand löschen';

  @override
  String get deleteItemConfirm =>
      'Möchtest du diesen Gegenstand wirklich löschen?';

  @override
  String get itemDeleted => 'Gegenstand gelöscht.';

  @override
  String get failedToDeleteItem => 'Gegenstand konnte nicht gelöscht werden.';

  @override
  String get failedToLoadItemDetails => 'Details konnten nicht geladen werden.';

  @override
  String itemNumber(int number) {
    return 'Gegenstand $number';
  }

  @override
  String get quantityDetailLabel => 'Menge';

  @override
  String quantityAvailableOf(int available, int total) {
    return '$available / $total verfügbar';
  }

  @override
  String get addQuantityTitle => 'Menge hinzufügen';

  @override
  String get addQuantityHint => 'Wie viele möchtest du hinzufügen?';

  @override
  String addQuantitySuccess(int count) {
    return '$count hinzugefügt.';
  }

  @override
  String get colorDetailLabel => 'Farbe';

  @override
  String get purchaseDateLabel => 'Kaufdatum';

  @override
  String get purchasePriceLabel => 'Kaufpreis';

  @override
  String get warrantyUntilLabel => 'Garantie bis';

  @override
  String get removeItemTitle => 'Gegenstand entfernen';

  @override
  String get noneAvailableAlreadyRemoved =>
      'Keines verfügbar – bereits alles entfernt.';

  @override
  String quantityAvailable(int count) {
    return 'Anzahl ($count verfügbar)';
  }

  @override
  String get removeTemporary => 'Temporär';

  @override
  String get removePermanent => 'Dauerhaft';

  @override
  String get temporarilyRemoved => 'Gegenstand temporär entfernt.';

  @override
  String get permanentlyRemoved => 'Gegenstand dauerhaft entfernt.';

  @override
  String get errorRemoving => 'Fehler beim Entfernen.';

  @override
  String get activeRemovalsTitle => 'Aktive Entnahmen';

  @override
  String get failedToLoadRemovals => 'Entnahmen konnten nicht geladen werden.';

  @override
  String get noActiveRemovals => 'Keine aktiven Entnahmen';

  @override
  String get noActiveRemovalsSubtitle =>
      'Temporär entnommene Gegenstände erscheinen hier.';

  @override
  String get removalTypeTemporary => 'Temporär';

  @override
  String get removalTypePermanent => 'Dauerhaft';

  @override
  String quantityOut(int count) {
    return 'Entnommene Menge: $count';
  }

  @override
  String reasonPrefix(String reason) {
    return 'Grund: $reason';
  }

  @override
  String get returnButton => 'Zurückgeben';

  @override
  String get returnItemTitle => 'Gegenstand zurückgeben';

  @override
  String currentlyOut(int count) {
    return 'Aktuell entnommen: $count';
  }

  @override
  String quantityToReturn(int count) {
    return 'Rückgabemenge: $count';
  }

  @override
  String returnedCount(int count) {
    return '$count Gegenstände zurückgegeben.';
  }

  @override
  String get failedToReturnItem =>
      'Gegenstand konnte nicht zurückgegeben werden.';

  @override
  String get returnToNewLocation => 'An anderen Ort zurücklegen';

  @override
  String get itemLocationsTitle => 'Standorte';

  @override
  String get locationLoose => 'Lose (kein Behälter)';

  @override
  String locationQuantityAt(int count, String location) {
    return '$count× bei $location';
  }

  @override
  String get scanCode => 'Code scannen';

  @override
  String get scanTorch => 'Taschenlampe';

  @override
  String get scanFlip => 'Kamera wechseln';

  @override
  String get noHouseholdSelectedError => 'Kein Haushalt ausgewählt.';

  @override
  String get noItemFoundForCode => 'Kein Gegenstand mit diesem Code gefunden.';

  @override
  String get entityNotFound => 'Eintrag im aktuellen Haushalt nicht gefunden.';

  @override
  String get failedToLookUpCode => 'Code konnte nicht aufgelöst werden.';

  @override
  String get categoriesAndTagsTitle => 'Kategorien & Tags';

  @override
  String get tabItemCategories => 'Gegenstandskategorien';

  @override
  String get tabBoxCategories => 'Kistenkategorien';

  @override
  String get tabCabinetCategories => 'Schrankkategorien';

  @override
  String get tabTags => 'Tags';

  @override
  String get newTagHint => 'Neuer Tag…';

  @override
  String get newCategoryHint => 'Neue Kategorie…';

  @override
  String get noEntriesYet => 'Noch keine Einträge.\nOben hinzufügen.';

  @override
  String couldNotAdd(String error) {
    return 'Konnte nicht hinzugefügt werden: $error';
  }

  @override
  String couldNotDelete(String error) {
    return 'Konnte nicht gelöscht werden: $error';
  }

  @override
  String get deleteTooltip => 'Löschen';

  @override
  String get multipleItemsForCode => 'Mehrere Gegenstände für diesen Code';

  @override
  String get correctQuantity => 'Anzahl korrigieren';

  @override
  String get labelAvailable => 'Verfügbar';

  @override
  String get labelTotal => 'Gesamt';

  @override
  String get quantityCorrected => 'Anzahl korrigiert';

  @override
  String get tabAll => 'Alle';

  @override
  String get removeBoxTitle => 'Kiste entnehmen';

  @override
  String get reasonOptionalHint => 'Grund (optional)';

  @override
  String get boxTakenOut => 'Kiste entnommen.';

  @override
  String get failedToRemoveBox => 'Kiste konnte nicht entnommen werden.';

  @override
  String get returnBoxTitle => 'Kiste zurückstellen';

  @override
  String get returnBox => 'Zurückstellen';

  @override
  String get boxReturnedSuccess => 'Kiste zurückgestellt.';

  @override
  String get failedToReturnBox => 'Kiste konnte nicht zurückgestellt werden.';

  @override
  String get boxIsOut => 'Entnommen';

  @override
  String get noRemovedBoxes => 'Keine entnommenen Kisten';

  @override
  String get noRemovedBoxesSubtitle => 'Entnommene Kisten erscheinen hier.';

  @override
  String get revokeInvitation => 'Einladung zurückziehen';

  @override
  String revokeInvitationConfirm(String email) {
    return 'Einladung an $email wirklich zurückziehen?';
  }

  @override
  String get invitationRevoked => 'Einladung zurückgezogen.';

  @override
  String get failedToRevokeInvitation =>
      'Einladung konnte nicht zurückgezogen werden.';

  @override
  String get leaveHousehold => 'Haushalt verlassen';

  @override
  String get leaveHouseholdConfirm =>
      'Möchtest du diesen Haushalt wirklich verlassen?';

  @override
  String get leftHousehold => 'Haushalt verlassen.';

  @override
  String get failedToLeaveHousehold =>
      'Haushalt konnte nicht verlassen werden.';

  @override
  String get signOutConfirmTitle => 'Wirklich abmelden?';

  @override
  String get signOutConfirmContent => 'Du wirst von deinem Konto abgemeldet.';

  @override
  String get cannotInviteYourself => 'Du kannst dich nicht selbst einladen.';

  @override
  String get searchCodeOrTitle => 'Code oder Titel…';

  @override
  String get searchHint =>
      'Code oder Titel eingeben, um Schränke, Kisten und Gegenstände zu durchsuchen.';

  @override
  String selectedCount(int count) {
    return '$count ausgewählt';
  }

  @override
  String deleteSelectedConfirm(int count) {
    return '$count ausgewählte(s) Element(e) löschen?';
  }

  @override
  String get deleteCategoryTitle => 'Kategorie löschen';

  @override
  String deleteCategoryConfirm(String name) {
    return '\"$name\" wirklich löschen? Die Kategorie wird auch von allen Schränken, Kisten und Gegenständen entfernt.';
  }

  @override
  String get tabCabinets => 'Schränke';

  @override
  String get tabFreeBoxes => 'Kisten';

  @override
  String get tabFreeItems => 'Gegenstände';

  @override
  String get noFreeBoxes => 'Keine freien Kisten';

  @override
  String get noFreeBoxesSubtitle =>
      'Alle Kisten sind in Schränken oder anderen Kisten.';

  @override
  String get noFreeItems => 'Keine freien Gegenstände';

  @override
  String get noFreeItemsSubtitle =>
      'Alle Gegenstände sind in Schränken oder Kisten.';

  @override
  String get selectSourceLocation => 'Entfernen von';

  @override
  String get itemIsFree =>
      'Dieser Gegenstand befindet sich in keinem Behälter.';

  @override
  String removalFromLocation(String location) {
    return 'von $location';
  }

  @override
  String get brotherPrintLabel => 'Etikett drucken';

  @override
  String get brotherPdf => 'PDF';

  @override
  String get brotherSearching => 'Suche Brother-Drucker …';

  @override
  String brotherConnecting(String name) {
    return 'Verbinde mit $name …';
  }

  @override
  String brotherPrinting(int mm) {
    return 'Drucke auf $mm-mm-Band …';
  }

  @override
  String get brotherDone => 'Etikett gedruckt';

  @override
  String get brotherPickPrinter =>
      'Mehrere Drucker gefunden. Welcher soll drucken?';

  @override
  String get brotherNoPrinter =>
      'Kein Brother-Drucker gefunden. Schalte den Drucker ein und kopple ihn per Bluetooth.';

  @override
  String get brotherPair => 'Drucker koppeln';

  @override
  String get brotherSearchAgain => 'Erneut suchen';

  @override
  String get brotherOtherPrinter => 'Anderen Drucker suchen';

  @override
  String brotherErrorConnect(String name) {
    return 'Keine Verbindung zu $name. Ist der Drucker eingeschaltet und in der Nähe?';
  }

  @override
  String get brotherErrorNoTape => 'Im Drucker ist kein Band eingelegt.';

  @override
  String get brotherErrorCoverOpen => 'Die Abdeckung des Druckers ist offen.';

  @override
  String get brotherErrorBusy => 'Der Drucker ist gerade beschäftigt.';

  @override
  String get brotherErrorJam =>
      'Das Band klemmt oder lässt sich nicht einziehen.';

  @override
  String get brotherErrorBattery => 'Der Akku des Druckers ist zu schwach.';

  @override
  String get brotherErrorUnknownTape =>
      'Der Drucker meldet kein Band, das sich bedrucken lässt.';

  @override
  String get brotherErrorUnsupported =>
      'Dieser Drucker wird nicht unterstützt. Es funktionieren Brother-P-touch-Drucker (PT-Serie).';

  @override
  String get brotherErrorCanceled => 'Der Druck wurde abgebrochen.';

  @override
  String get brotherErrorGeneric => 'Das Etikett konnte nicht gedruckt werden.';

  @override
  String get labelFormatFull => 'Code + Text';

  @override
  String get labelFormatCode => 'Nur Code';

  @override
  String get labelFormatMini => 'Mini';

  @override
  String get actionTakeOut => 'Entnehmen';

  @override
  String get actionPutBack => 'Zurücklegen';

  @override
  String moveSheetTitle(String name) {
    return '$name verschieben';
  }

  @override
  String moveQuantity(int max) {
    return 'Wie viele? ($max verfügbar)';
  }

  @override
  String get moveScanTarget => 'Ziel scannen';

  @override
  String get moveSearchHint => 'Schrank oder Kiste suchen';

  @override
  String get moveCurrent => 'Hier ist es gerade';

  @override
  String get moveScanNoTarget => 'Der gescannte Code ist kein mögliches Ziel.';

  @override
  String moveNoMatch(String query) {
    return 'Kein Schrank und keine Kiste passt zu „$query“.';
  }

  @override
  String get moveLoadFailed => 'Die Ziele konnten nicht geladen werden.';

  @override
  String movedTo(String name, String target) {
    return '$name ist jetzt in $target.';
  }

  @override
  String movedLoose(String name) {
    return '$name hat jetzt keinen festen Ort.';
  }

  @override
  String get moveFailed => 'Verschieben hat nicht geklappt.';

  @override
  String get moveFailedGeneric => 'Das hat nicht geklappt.';

  @override
  String get switchHousehold => 'Haushalt wechseln';

  @override
  String removalSheetTitle(String name) {
    return '$name entnehmen';
  }

  @override
  String removalAvailableAt(int count, String place) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count liegen in $place.',
      one: '1 liegt in $place.',
    );
    return '$_temp0';
  }

  @override
  String removalOf(int count) {
    return 'von $count';
  }

  @override
  String removalAll(int count) {
    return 'Alle $count';
  }

  @override
  String get removalComesBack => 'Kommt zurück';

  @override
  String get removalIsGone => 'Ist weg';

  @override
  String get removalWhatHappened => 'Was ist damit passiert?';

  @override
  String get reasonConsumed => 'Verbraucht';

  @override
  String get reasonGifted => 'Verschenkt';

  @override
  String get reasonSold => 'Verkauft';

  @override
  String get reasonDisposed => 'Entsorgt';

  @override
  String get reasonLost => 'Verloren';

  @override
  String get removalToWhom => 'An wen? (optional)';

  @override
  String get removalNoteOptional => 'Notiz (optional)';

  @override
  String removalConsequenceBack(int inPlace, int out, int total) {
    return 'Danach: $inPlace am Platz, $out unterwegs. Der Bestand bleibt bei $total.';
  }

  @override
  String removalConsequenceGone(int from, int to) {
    return 'Der Bestand sinkt von $from auf $to. Das taucht nicht unter „Unterwegs“ auf.';
  }

  @override
  String get removalConsequenceLast =>
      'Das sind die letzten Stücke. Der Bestand ist danach 0.';

  @override
  String removalConfirmBack(int count) {
    return '$count entnehmen';
  }

  @override
  String removalConfirmGone(int count, String reason) {
    return '$count als „$reason“ verbuchen';
  }

  @override
  String outSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dinge fehlen gerade an ihrem Platz.',
      one: '1 Sache fehlt gerade an ihrem Platz.',
    );
    return '$_temp0';
  }

  @override
  String get outEmpty => 'Alles ist an seinem Platz.';

  @override
  String get outGroupToday => 'Heute';

  @override
  String get outGroupWeek => 'Diese Woche';

  @override
  String get outGroupMonth => 'Diesen Monat';

  @override
  String get outGroupOlder => 'Länger als 30 Tage';

  @override
  String get outWholeBox => 'ganze Kiste';

  @override
  String outOfTotal(int out, int total) {
    return '$out von $total Stück';
  }

  @override
  String outPieces(int count) {
    return '$count Stück';
  }

  @override
  String get outSinceToday => 'seit heute';

  @override
  String outSinceDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'seit $days Tagen',
      one: 'seit gestern',
    );
    return '$_temp0';
  }

  @override
  String outBelongsTo(String place) {
    return 'gehört in $place';
  }

  @override
  String get outPutBack => 'Zurück';

  @override
  String get homeSearch => 'Suchen';

  @override
  String get homeLooseBoxes => 'Kisten ohne festen Ort';

  @override
  String get homeLooseItems => 'Gegenstände ohne festen Ort';

  @override
  String get homeLoadFailed => 'Die Übersicht konnte nicht geladen werden.';

  @override
  String homeOutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dinge unterwegs',
      one: '1 Sache unterwegs',
    );
    return '$_temp0';
  }

  @override
  String homeOutMore(String names, int count) {
    return '$names und $count weitere';
  }

  @override
  String get fieldAddTitle => 'Eigenschaft hinzufügen';

  @override
  String fieldFor(String name) {
    return 'für $name';
  }

  @override
  String get fieldNew => 'Neue Eigenschaft';

  @override
  String get fieldName => 'Name der Eigenschaft';

  @override
  String get fieldKindText => 'Text';

  @override
  String get fieldKindNumber => 'Zahl';

  @override
  String get fieldKindDate => 'Datum';

  @override
  String get fieldKindBoolean => 'Ja/Nein';

  @override
  String get fieldIsExpiry => 'Das ist ein Haltbarkeitsdatum';

  @override
  String get fieldValue => 'Wert';

  @override
  String get fieldUnit => 'Einheit';

  @override
  String fieldPickDate(String name) {
    return '$name wählen';
  }

  @override
  String fieldAskForCategory(String categories) {
    return 'Bei allen Gegenständen in „$categories“ abfragen';
  }

  @override
  String get fieldRemove => 'Eigenschaft entfernen';

  @override
  String get fieldValueMissing => 'Bitte einen gültigen Wert eingeben.';

  @override
  String get fieldNameMissing => 'Bitte einen Namen eingeben.';

  @override
  String get fieldSaveFailed =>
      'Die Eigenschaft konnte nicht gespeichert werden.';

  @override
  String get fieldPresetExpiry => 'Haltbar bis';

  @override
  String get fieldPresetVolume => 'Volumen';

  @override
  String get fieldPresetWeight => 'Gewicht';

  @override
  String get fieldPresetSerial => 'Seriennummer';

  @override
  String get fieldsTitle => 'Eigenschaften';

  @override
  String get fieldsEmpty =>
      'Noch keine Eigenschaften. Füge z. B. Haltbarkeit oder Volumen hinzu.';

  @override
  String get fieldYes => 'Ja';

  @override
  String get fieldNo => 'Nein';

  @override
  String get fieldSuggested => 'hinzufügen';

  @override
  String stockInPlace(int inPlace, int total) {
    return '$inPlace von $total am Platz';
  }

  @override
  String get stockEmpty => 'Aufgebraucht';

  @override
  String get stockRefill => 'Auffüllen';

  @override
  String get stockOut => 'Unterwegs';

  @override
  String get historyTitle => 'Verlauf';

  @override
  String get historyOutBack => 'entnommen, kommt zurück';

  @override
  String get historyReturned => 'zurückgelegt';

  @override
  String get historyGone => 'entnommen';

  @override
  String get historyEmpty => 'Noch keine Bewegungen.';

  @override
  String get expiringTitle => 'Läuft bald ab';

  @override
  String get expiresToday => 'heute';

  @override
  String expiresInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'in $days Tagen',
      one: 'morgen',
    );
    return '$_temp0';
  }

  @override
  String expiredDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'seit $days Tagen abgelaufen',
      one: 'seit gestern abgelaufen',
    );
    return '$_temp0';
  }

  @override
  String get outWriteOffHint => 'Kommt es noch zurück?';

  @override
  String get outWriteOff => 'Als weg verbuchen';

  @override
  String outWrittenOff(String name) {
    return '$name ist als weg verbucht.';
  }

  @override
  String get contentsTitle => 'Inhalt';

  @override
  String contentsSummary(int boxes, int items) {
    String _temp0 = intl.Intl.pluralLogic(
      boxes,
      locale: localeName,
      other: '$boxes Kisten · ',
      one: '1 Kiste · ',
      zero: '',
    );
    String _temp1 = intl.Intl.pluralLogic(
      items,
      locale: localeName,
      other: '$items Gegenstände',
      one: '1 Gegenstand',
    );
    return '$_temp0$_temp1';
  }

  @override
  String get contentsEmpty => 'Hier liegt noch nichts.';

  @override
  String get contentsAdd => 'Etwas hineinlegen';

  @override
  String invitationsWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Einladungen warten auf dich',
      one: '1 Einladung wartet auf dich',
    );
    return '$_temp0';
  }

  @override
  String returnSheetTitle(String name) {
    return '$name zurücklegen';
  }

  @override
  String returnTo(String place) {
    return 'Zurück nach $place';
  }

  @override
  String get returnElsewhere => 'Woanders hinlegen';

  @override
  String returnConfirm(int count) {
    return '$count zurücklegen';
  }

  @override
  String get returnFailed => 'Zurücklegen hat nicht geklappt.';

  @override
  String get genericError =>
      'Das hat nicht geklappt. Bitte versuche es noch einmal.';

  @override
  String get photoTake => 'Foto aufnehmen';

  @override
  String get photoChoose => 'Aus Galerie wählen';

  @override
  String get photoAdd => 'Foto hinzufügen';

  @override
  String get photoDeleteTitle => 'Foto löschen';

  @override
  String get photoDeleteConfirm => 'Soll dieses Foto wirklich gelöscht werden?';

  @override
  String get photoUploadFailed => 'Das Foto konnte nicht hochgeladen werden.';

  @override
  String get photoDeleteFailed => 'Das Foto konnte nicht gelöscht werden.';

  @override
  String quickAddTitle(String place) {
    return 'In $place legen';
  }

  @override
  String get quickAddDone => 'Fertig';

  @override
  String get quickAddHint => 'Name des Gegenstands';

  @override
  String get quickAddMore => 'Mehr Angaben';

  @override
  String get quickAddItems => 'Gegenstände hinzufügen';

  @override
  String get quickAddTitleNoPlace => 'Gegenstand anlegen';

  @override
  String get quickAddPhoto => 'Foto';

  @override
  String quickAddPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Fotos',
      one: '1 Foto',
    );
    return '$_temp0';
  }

  @override
  String get quickAddCategory => 'Kategorie';

  @override
  String quickAddUntil(String date) {
    return 'bis $date';
  }

  @override
  String get quickAddNote => 'Notiz';

  @override
  String get quickAddBarcode => 'Produktcode';

  @override
  String get quickAddPlace => 'Ort wählen';

  @override
  String get quickAddExtrasFailed =>
      'Angelegt, aber Foto oder Haltbarkeit konnten nicht gespeichert werden.';
}
