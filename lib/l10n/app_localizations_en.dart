// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Organizer';

  @override
  String get cancel => 'Cancel';

  @override
  String get delete => 'Delete';

  @override
  String get edit => 'Edit';

  @override
  String get save => 'Save';

  @override
  String get retry => 'Retry';

  @override
  String get close => 'Close';

  @override
  String get add => 'Add';

  @override
  String get remove => 'Remove';

  @override
  String get create => 'Create';

  @override
  String get invite => 'Invite';

  @override
  String get accept => 'Accept';

  @override
  String get decline => 'Decline';

  @override
  String get print => 'Print';

  @override
  String get go => 'Go';

  @override
  String get signIn => 'Sign In';

  @override
  String get signOut => 'Sign Out';

  @override
  String get signUp => 'Sign Up';

  @override
  String get saveChanges => 'Save Changes';

  @override
  String get settings => 'Settings';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System';

  @override
  String get languageGerman => 'Deutsch';

  @override
  String get languageEnglish => 'English';

  @override
  String get nameLabel => 'Name';

  @override
  String get emailLabel => 'Email';

  @override
  String get passwordLabel => 'Password';

  @override
  String get confirmPasswordLabel => 'Confirm Password';

  @override
  String get descriptionLabel => 'Description';

  @override
  String get descriptionHint => 'Optional description';

  @override
  String get colorLabel => 'Color';

  @override
  String get titleLabel => 'Title *';

  @override
  String get categoryLabel => 'Category';

  @override
  String get quantityLabel => 'Quantity';

  @override
  String get notesLabel => 'Notes';

  @override
  String get notesHint => 'Additional notes...';

  @override
  String get locationLabel => 'Location';

  @override
  String get tagsLabel => 'Tags';

  @override
  String get loginSubtitle => 'Sign in to your account';

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get noAccount => 'Don\'t have an account?';

  @override
  String get validationEnterEmail => 'Please enter your email.';

  @override
  String get validationValidEmail => 'Please enter a valid email.';

  @override
  String get validationEnterPassword => 'Please enter your password.';

  @override
  String get loginFailed => 'Login failed.';

  @override
  String get forgotPasswordEmailHint =>
      'Please enter your email address first.';

  @override
  String get passwordResetSent =>
      'Password reset email sent. Check your inbox.';

  @override
  String get failedToSendResetEmail => 'Failed to send reset email.';

  @override
  String get createAccount => 'Create Account';

  @override
  String get signUpSubtitle => 'Sign up to get started';

  @override
  String get alreadyHaveAccount => 'Already have an account?';

  @override
  String get accountCreated => 'Account created successfully!';

  @override
  String get registrationFailed => 'Registration failed.';

  @override
  String get validationEnterNewPassword => 'Please enter a password.';

  @override
  String get validationPasswordLength =>
      'Password must be at least 6 characters.';

  @override
  String get validationConfirmPassword => 'Please confirm your password.';

  @override
  String get validationPasswordsMatch => 'Passwords do not match.';

  @override
  String get myHouseholdsTitle => 'My Households';

  @override
  String get invitationsTooltip => 'Invitations';

  @override
  String pendingInvitationsCount(int count) {
    return '$count pending invitations';
  }

  @override
  String get noHouseholdsYet => 'No households yet';

  @override
  String get createOneToGetStarted => 'Create one to get started';

  @override
  String get tapToOpen => 'Tap to open';

  @override
  String get newHouseholdButton => 'New Household';

  @override
  String get createHouseholdTitle => 'Create Household';

  @override
  String get newHouseholdHeading => 'New Household';

  @override
  String get householdNameLabel => 'Household Name';

  @override
  String get householdNameHint => 'e.g. My Home';

  @override
  String get householdCreated => 'Household created!';

  @override
  String get failedToCreateHousehold => 'Failed to create household.';

  @override
  String get validationEnterName => 'Please enter a name.';

  @override
  String get householdSettingsTitle => 'Household Settings';

  @override
  String get noHouseholdSelected => 'No household selected.';

  @override
  String get membersSection => 'Members';

  @override
  String get inviteMemberSection => 'Invite Member';

  @override
  String get emailAddressLabel => 'Email address';

  @override
  String get pendingInvitationsSection => 'Pending Invitations';

  @override
  String rolePrefix(String role) {
    return 'Role: $role';
  }

  @override
  String get deleteHouseholdButton => 'Delete Household';

  @override
  String get removeMemberTitle => 'Remove Member';

  @override
  String removeMemberConfirm(String userId) {
    return 'Are you sure you want to remove this member ($userId)?';
  }

  @override
  String get memberRemoved => 'Member removed.';

  @override
  String get failedToRemoveMember => 'Failed to remove member.';

  @override
  String get deleteHouseholdTitle => 'Delete Household';

  @override
  String get deleteHouseholdConfirm =>
      'Are you sure you want to delete this household? This action cannot be undone and all data will be lost.';

  @override
  String get householdNameUpdated => 'Household name updated.';

  @override
  String get failedToUpdateName => 'Failed to update name.';

  @override
  String get failedToDeleteHousehold => 'Failed to delete household.';

  @override
  String get validationValidEmailAddress =>
      'Please enter a valid email address.';

  @override
  String get invitationSent => 'Invitation sent!';

  @override
  String get failedToSendInvitation => 'Failed to send invitation.';

  @override
  String get invitationsTitle => 'Invitations';

  @override
  String get noPendingInvitations => 'No pending invitations';

  @override
  String householdLabel(String id) {
    return 'Household: $id';
  }

  @override
  String invitedBy(String user) {
    return 'Invited by: $user';
  }

  @override
  String get invitationAccepted => 'Invitation accepted!';

  @override
  String get failedToAcceptInvitation => 'Failed to accept invitation.';

  @override
  String get invitationDeclined => 'Invitation declined.';

  @override
  String get failedToDeclineInvitation => 'Failed to decline invitation.';

  @override
  String get noHouseholdSelectedHome => 'No household selected.';

  @override
  String get selectHousehold => 'Select Household';

  @override
  String get backToHouseholdsTooltip => 'Back to households';

  @override
  String get householdSettingsTooltip => 'Household Settings';

  @override
  String get navOverview => 'Overview';

  @override
  String get navScan => 'Scan';

  @override
  String get navRemoved => 'Out';

  @override
  String get searchBarHint => 'Search items, boxes, cabinets...';

  @override
  String get summarySection => 'Summary';

  @override
  String get recentItemsSection => 'Recently Added';

  @override
  String get recentItemsEmpty => 'No items yet';

  @override
  String get showAll => 'Show all';

  @override
  String itemQuantityShort(int count) {
    return '$count×';
  }

  @override
  String get noRemovedItems => 'No removed items';

  @override
  String get noRemovedItemsSubtitle =>
      'Temporarily removed items will appear here.';

  @override
  String get cabinetsTitle => 'Cabinets';

  @override
  String get failedToLoadCabinets => 'Failed to load cabinets.';

  @override
  String get noCabinetsYet => 'No cabinets yet';

  @override
  String get noCabinetsSubtitle =>
      'Create your first cabinet to start organizing.';

  @override
  String get editCabinet => 'Edit Cabinet';

  @override
  String get newCabinet => 'New Cabinet';

  @override
  String get cabinetTitleHint => 'e.g., Kitchen Cabinet';

  @override
  String get locationHint => 'e.g., Kitchen, Living Room';

  @override
  String get cabinetUpdated => 'Cabinet updated.';

  @override
  String get cabinetCreated => 'Cabinet created.';

  @override
  String get failedToUpdateCabinet => 'Failed to update cabinet.';

  @override
  String get failedToCreateCabinet => 'Failed to create cabinet.';

  @override
  String get failedToLoadCabinet => 'Failed to load cabinet.';

  @override
  String get createCabinet => 'Create Cabinet';

  @override
  String get cabinetFallbackTitle => 'Cabinet';

  @override
  String get deleteCabinet => 'Delete Cabinet';

  @override
  String deleteCabinetConfirm(int boxes, int items) {
    return 'Contains $boxes box(es) and $items item(s).';
  }

  @override
  String get deleteCabinetEmpty => 'This cabinet is empty.';

  @override
  String get deleteAlsoContents => 'Delete contents too';

  @override
  String get deleteKeepContents => 'Keep contents';

  @override
  String get cabinetDeleted => 'Cabinet deleted.';

  @override
  String get failedToDeleteCabinet => 'Failed to delete cabinet.';

  @override
  String get failedToLoadCabinetDetails => 'Failed to load cabinet details.';

  @override
  String get addBox => 'Add Box';

  @override
  String cabinetNumber(String number) {
    return 'Cabinet $number';
  }

  @override
  String boxesCount(int count) {
    return 'Boxes ($count)';
  }

  @override
  String get noBoxesInCabinet => 'No boxes in this cabinet.';

  @override
  String get noLooseItemsInCabinet => 'No loose items in this cabinet.';

  @override
  String get boxesTitle => 'Boxes';

  @override
  String get failedToLoadBoxes => 'Failed to load boxes.';

  @override
  String get noBoxesYet => 'No boxes yet';

  @override
  String get noBoxesSubtitle =>
      'Create your first box to start organizing items.';

  @override
  String get createBox => 'Create Box';

  @override
  String get editBox => 'Edit Box';

  @override
  String get newBox => 'New Box';

  @override
  String get boxTitleHint => 'e.g., Electronics Box';

  @override
  String get boxCategoryHint => 'e.g., Electronics, Tools';

  @override
  String get cabinetOptionalLabel => 'Cabinet (optional)';

  @override
  String get noCabinet => 'No cabinet';

  @override
  String get parentBoxOptionalLabel => 'Parent Box (optional)';

  @override
  String get noParentBox => 'No parent box';

  @override
  String get boxUpdated => 'Box updated.';

  @override
  String get boxCreated => 'Box created.';

  @override
  String get failedToUpdateBox => 'Failed to update box.';

  @override
  String get failedToCreateBox => 'Failed to create box.';

  @override
  String get failedToLoadFormData => 'Failed to load form data.';

  @override
  String get validationEnterTitle => 'Please enter a title.';

  @override
  String get boxFallbackTitle => 'Box';

  @override
  String get dataMatrixCode => 'Data Matrix Code';

  @override
  String get showPrintCode => 'Show / Print Code';

  @override
  String get addSubBox => 'Add Sub-Box';

  @override
  String get addItem => 'Add Item';

  @override
  String get deleteBox => 'Delete Box';

  @override
  String deleteBoxConfirm(int subBoxes, int items) {
    return 'Contains $subBoxes sub-box(es) and $items item(s).';
  }

  @override
  String get deleteBoxEmpty => 'This box is empty.';

  @override
  String get boxDeleted => 'Box deleted.';

  @override
  String get failedToDeleteBox => 'Failed to delete box.';

  @override
  String get failedToLoadBoxDetails => 'Failed to load box details.';

  @override
  String boxNumber(String number) {
    return 'Box $number';
  }

  @override
  String subBoxesCount(int count) {
    return 'Sub-Boxes ($count)';
  }

  @override
  String itemsCount(int count) {
    return 'Items ($count)';
  }

  @override
  String get noSubBoxes => 'No sub-boxes.';

  @override
  String get noItemsInBox => 'No items in this box.';

  @override
  String get itemsTitle => 'Items';

  @override
  String get goToItemNumberTooltip => 'Go to item';

  @override
  String get goToItemNumberTitle => 'Go to item';

  @override
  String get itemNumberHint => 'Item number';

  @override
  String get searchItemsHint => 'Search items...';

  @override
  String get filterAll => 'All';

  @override
  String get failedToLoadItems => 'Failed to load items.';

  @override
  String get noItemsYet => 'No items yet';

  @override
  String get noItemsSubtitle => 'Add your first item to start tracking.';

  @override
  String get addItemAction => 'Add Item';

  @override
  String get noMatches => 'No matches';

  @override
  String get noMatchesSubtitle => 'Try a different search or filter.';

  @override
  String itemNotFound(int number) {
    return 'Item $number not found.';
  }

  @override
  String get editItem => 'Edit Item';

  @override
  String get newItem => 'New Item';

  @override
  String get itemTitleHint => 'e.g., USB Cable';

  @override
  String get noCategoryOption => 'No category';

  @override
  String get validationQuantityMin => 'Must be 1 or more.';

  @override
  String get scanProductCode => 'Scan product code';

  @override
  String get productBarcode => 'Product barcode (EAN, QR, …)';

  @override
  String get boxOptionalLabel => 'Box (optional)';

  @override
  String get noBoxOption => 'No box';

  @override
  String get purchaseInformation => 'Purchase Information';

  @override
  String get purchaseDatePicker => 'Purchase Date';

  @override
  String get priceLabel => 'Price';

  @override
  String get currencyLabel => 'Currency';

  @override
  String get warrantyUntilPicker => 'Warranty Until';

  @override
  String get createItem => 'Create Item';

  @override
  String get itemUpdated => 'Item updated.';

  @override
  String get itemCreated => 'Item created.';

  @override
  String get failedToUpdateItem => 'Failed to update item.';

  @override
  String get failedToCreateItem => 'Failed to create item.';

  @override
  String get barcodeScanSheetTitle => 'Scan product code';

  @override
  String get itemFallbackTitle => 'Item';

  @override
  String get moveItem => 'Move';

  @override
  String get moveItemTitle => 'Move Item';

  @override
  String get moveItemSuccess => 'Item moved.';

  @override
  String get moveItemFailed => 'Failed to move item.';

  @override
  String get removeItem => 'Remove Item';

  @override
  String get deleteItem => 'Delete Item';

  @override
  String get deleteItemConfirm => 'Are you sure you want to delete this item?';

  @override
  String get itemDeleted => 'Item deleted.';

  @override
  String get failedToDeleteItem => 'Failed to delete item.';

  @override
  String get failedToLoadItemDetails => 'Failed to load item details.';

  @override
  String itemNumber(int number) {
    return 'Item $number';
  }

  @override
  String get quantityDetailLabel => 'Quantity';

  @override
  String quantityAvailableOf(int available, int total) {
    return '$available / $total available';
  }

  @override
  String get addQuantityTitle => 'Add quantity';

  @override
  String get addQuantityHint => 'How many do you want to add?';

  @override
  String addQuantitySuccess(int count) {
    return '$count added.';
  }

  @override
  String get colorDetailLabel => 'Color';

  @override
  String get purchaseDateLabel => 'Purchase Date';

  @override
  String get purchasePriceLabel => 'Purchase Price';

  @override
  String get warrantyUntilLabel => 'Warranty Until';

  @override
  String get removeItemTitle => 'Remove Item';

  @override
  String get noneAvailableAlreadyRemoved =>
      'None available – everything already removed.';

  @override
  String quantityAvailable(int count) {
    return 'Quantity ($count available)';
  }

  @override
  String get removeTemporary => 'Temporary';

  @override
  String get removePermanent => 'Permanent';

  @override
  String get temporarilyRemoved => 'Item temporarily removed.';

  @override
  String get permanentlyRemoved => 'Item permanently removed.';

  @override
  String get errorRemoving => 'Error while removing.';

  @override
  String get activeRemovalsTitle => 'Active Removals';

  @override
  String get failedToLoadRemovals => 'Failed to load removals.';

  @override
  String get noActiveRemovals => 'No active removals';

  @override
  String get noActiveRemovalsSubtitle =>
      'Items that are temporarily removed will appear here.';

  @override
  String get removalTypeTemporary => 'Temporary';

  @override
  String get removalTypePermanent => 'Permanent';

  @override
  String quantityOut(int count) {
    return 'Quantity out: $count';
  }

  @override
  String reasonPrefix(String reason) {
    return 'Reason: $reason';
  }

  @override
  String get returnButton => 'Return';

  @override
  String get returnItemTitle => 'Return Item';

  @override
  String currentlyOut(int count) {
    return 'Currently out: $count';
  }

  @override
  String quantityToReturn(int count) {
    return 'Quantity to return: $count';
  }

  @override
  String returnedCount(int count) {
    return 'Returned $count item(s).';
  }

  @override
  String get failedToReturnItem => 'Failed to return item.';

  @override
  String get returnToNewLocation => 'Return to different location';

  @override
  String get itemLocationsTitle => 'Locations';

  @override
  String get locationLoose => 'Loose (no container)';

  @override
  String locationQuantityAt(int count, String location) {
    return '$count× at $location';
  }

  @override
  String get scanCode => 'Scan Code';

  @override
  String get scanTorch => 'Torch';

  @override
  String get scanFlip => 'Flip';

  @override
  String get noHouseholdSelectedError => 'No household selected.';

  @override
  String get noItemFoundForCode => 'No item found for this code.';

  @override
  String get entityNotFound => 'Entity not found in current household.';

  @override
  String get failedToLookUpCode => 'Failed to look up scanned code.';

  @override
  String get categoriesAndTagsTitle => 'Categories & Tags';

  @override
  String get tabItemCategories => 'Item Categories';

  @override
  String get tabBoxCategories => 'Box Categories';

  @override
  String get tabCabinetCategories => 'Cabinet Categories';

  @override
  String get tabTags => 'Tags';

  @override
  String get newTagHint => 'New tag…';

  @override
  String get newCategoryHint => 'New category…';

  @override
  String get noEntriesYet => 'No entries yet.\nAdd one above.';

  @override
  String couldNotAdd(String error) {
    return 'Could not add: $error';
  }

  @override
  String couldNotDelete(String error) {
    return 'Could not delete: $error';
  }

  @override
  String get deleteTooltip => 'Delete';

  @override
  String get multipleItemsForCode => 'Multiple items for this code';

  @override
  String get correctQuantity => 'Correct quantity';

  @override
  String get labelAvailable => 'Available';

  @override
  String get labelTotal => 'Total';

  @override
  String get quantityCorrected => 'Quantity corrected';

  @override
  String get tabAll => 'All';

  @override
  String get removeBoxTitle => 'Take out box';

  @override
  String get reasonOptionalHint => 'Reason (optional)';

  @override
  String get boxTakenOut => 'Box taken out.';

  @override
  String get failedToRemoveBox => 'Failed to take out box.';

  @override
  String get returnBoxTitle => 'Return box';

  @override
  String get returnBox => 'Return to place';

  @override
  String get boxReturnedSuccess => 'Box returned.';

  @override
  String get failedToReturnBox => 'Failed to return box.';

  @override
  String get boxIsOut => 'Taken out';

  @override
  String get noRemovedBoxes => 'No taken-out boxes';

  @override
  String get noRemovedBoxesSubtitle => 'Taken-out boxes will appear here.';

  @override
  String get revokeInvitation => 'Revoke invitation';

  @override
  String revokeInvitationConfirm(String email) {
    return 'Really revoke the invitation to $email?';
  }

  @override
  String get invitationRevoked => 'Invitation revoked.';

  @override
  String get failedToRevokeInvitation => 'Failed to revoke invitation.';

  @override
  String get leaveHousehold => 'Leave household';

  @override
  String get leaveHouseholdConfirm =>
      'Do you really want to leave this household?';

  @override
  String get leftHousehold => 'Left household.';

  @override
  String get failedToLeaveHousehold => 'Failed to leave household.';

  @override
  String get signOutConfirmTitle => 'Really sign out?';

  @override
  String get signOutConfirmContent => 'You will be signed out of your account.';

  @override
  String get cannotInviteYourself => 'You cannot invite yourself.';

  @override
  String get searchCodeOrTitle => 'Code or title…';

  @override
  String get searchHint =>
      'Enter a code or title to search across cabinets, boxes, and items.';

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String deleteSelectedConfirm(int count) {
    return 'Delete $count selected item(s)?';
  }

  @override
  String get deleteCategoryTitle => 'Delete Category';

  @override
  String deleteCategoryConfirm(String name) {
    return 'Really delete \"$name\"? The category will also be removed from all cabinets, boxes, and items.';
  }

  @override
  String get tabCabinets => 'Cabinets';

  @override
  String get tabFreeBoxes => 'Boxes';

  @override
  String get tabFreeItems => 'Items';

  @override
  String get noFreeBoxes => 'No free boxes';

  @override
  String get noFreeBoxesSubtitle =>
      'All boxes are inside cabinets or other boxes.';

  @override
  String get noFreeItems => 'No free items';

  @override
  String get noFreeItemsSubtitle => 'All items are inside cabinets or boxes.';

  @override
  String get selectSourceLocation => 'Remove from';

  @override
  String get itemIsFree => 'This item is not stored in a container.';

  @override
  String removalFromLocation(String location) {
    return 'from $location';
  }

  @override
  String get brotherPrintLabel => 'Print label';

  @override
  String get brotherPdf => 'PDF';

  @override
  String get brotherSearching => 'Searching for Brother printers…';

  @override
  String brotherConnecting(String name) {
    return 'Connecting to $name…';
  }

  @override
  String brotherPrinting(int mm) {
    return 'Printing on $mm mm tape…';
  }

  @override
  String get brotherDone => 'Label printed';

  @override
  String get brotherPickPrinter =>
      'Several printers found. Which one should print?';

  @override
  String get brotherNoPrinter =>
      'No Brother printer found. Switch the printer on and pair it via Bluetooth.';

  @override
  String get brotherPair => 'Pair printer';

  @override
  String get brotherSearchAgain => 'Search again';

  @override
  String get brotherOtherPrinter => 'Search for another printer';

  @override
  String brotherErrorConnect(String name) {
    return 'Could not connect to $name. Is the printer switched on and nearby?';
  }

  @override
  String get brotherErrorNoTape => 'There is no tape in the printer.';

  @override
  String get brotherErrorCoverOpen => 'The printer cover is open.';

  @override
  String get brotherErrorBusy => 'The printer is busy.';

  @override
  String get brotherErrorJam => 'The tape is jammed or cannot be fed.';

  @override
  String get brotherErrorBattery => 'The printer battery is too low.';

  @override
  String get brotherErrorUnknownTape =>
      'The printer does not report a tape it can print on.';

  @override
  String get brotherErrorUnsupported =>
      'This printer is not supported. Brother P-touch printers (PT series) work.';

  @override
  String get brotherErrorCanceled => 'Printing was cancelled.';

  @override
  String get brotherErrorGeneric => 'The label could not be printed.';

  @override
  String get labelFormatFull => 'Code + text';

  @override
  String get labelFormatCode => 'Code only';

  @override
  String get labelFormatMini => 'Mini';

  @override
  String get actionTakeOut => 'Take out';

  @override
  String get actionPutBack => 'Put back';

  @override
  String moveSheetTitle(String name) {
    return 'Move $name';
  }

  @override
  String moveQuantity(int max) {
    return 'How many? ($max available)';
  }

  @override
  String get moveScanTarget => 'Scan destination';

  @override
  String get moveSearchHint => 'Search cabinet or box';

  @override
  String get moveCurrent => 'This is where it is now';

  @override
  String get moveScanNoTarget =>
      'The scanned code is not a possible destination.';

  @override
  String moveNoMatch(String query) {
    return 'No cabinet or box matches “$query”.';
  }

  @override
  String get moveLoadFailed => 'The destinations could not be loaded.';

  @override
  String movedTo(String name, String target) {
    return '$name is now in $target.';
  }

  @override
  String movedLoose(String name) {
    return '$name now has no fixed place.';
  }

  @override
  String get moveFailed => 'Moving did not work.';

  @override
  String get moveFailedGeneric => 'That did not work.';

  @override
  String get switchHousehold => 'Switch household';

  @override
  String removalSheetTitle(String name) {
    return 'Take out $name';
  }

  @override
  String removalAvailableAt(int count, String place) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count are in $place.',
      one: '1 is in $place.',
    );
    return '$_temp0';
  }

  @override
  String removalOf(int count) {
    return 'of $count';
  }

  @override
  String removalAll(int count) {
    return 'All $count';
  }

  @override
  String get removalComesBack => 'Comes back';

  @override
  String get removalIsGone => 'Is gone';

  @override
  String get removalWhatHappened => 'What happened to it?';

  @override
  String get reasonConsumed => 'Used up';

  @override
  String get reasonGifted => 'Given away';

  @override
  String get reasonSold => 'Sold';

  @override
  String get reasonDisposed => 'Disposed of';

  @override
  String get reasonLost => 'Lost';

  @override
  String get removalToWhom => 'To whom? (optional)';

  @override
  String get removalNoteOptional => 'Note (optional)';

  @override
  String removalConsequenceBack(int inPlace, int out, int total) {
    return 'Afterwards: $inPlace in place, $out out. The stock stays at $total.';
  }

  @override
  String removalConsequenceGone(int from, int to) {
    return 'The stock goes from $from to $to. This will not show up under “Out”.';
  }

  @override
  String get removalConsequenceLast =>
      'These are the last pieces. The stock will be 0 afterwards.';

  @override
  String removalConfirmBack(int count) {
    return 'Take out $count';
  }

  @override
  String removalConfirmGone(int count, String reason) {
    return 'Record $count as “$reason”';
  }

  @override
  String outSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things are not in their place right now.',
      one: '1 thing is not in its place right now.',
    );
    return '$_temp0';
  }

  @override
  String get outEmpty => 'Everything is in its place.';

  @override
  String get outGroupToday => 'Today';

  @override
  String get outGroupWeek => 'This week';

  @override
  String get outGroupMonth => 'This month';

  @override
  String get outGroupOlder => 'More than 30 days';

  @override
  String get outWholeBox => 'whole box';

  @override
  String outOfTotal(int out, int total) {
    return '$out of $total';
  }

  @override
  String outPieces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pieces',
      one: '1 piece',
    );
    return '$_temp0';
  }

  @override
  String get outSinceToday => 'since today';

  @override
  String outSinceDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'for $days days',
      one: 'since yesterday',
    );
    return '$_temp0';
  }

  @override
  String outBelongsTo(String place) {
    return 'belongs in $place';
  }

  @override
  String get outPutBack => 'Put back';

  @override
  String get homeSearch => 'Search';

  @override
  String get homeLooseBoxes => 'Boxes without a fixed place';

  @override
  String get homeLooseItems => 'Items without a fixed place';

  @override
  String get homeLoadFailed => 'The overview could not be loaded.';

  @override
  String homeOutCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things out',
      one: '1 thing out',
    );
    return '$_temp0';
  }

  @override
  String homeOutMore(String names, int count) {
    return '$names and $count more';
  }

  @override
  String get fieldAddTitle => 'Add property';

  @override
  String fieldFor(String name) {
    return 'for $name';
  }

  @override
  String get fieldNew => 'New property';

  @override
  String get fieldName => 'Name of the property';

  @override
  String get fieldKindText => 'Text';

  @override
  String get fieldKindNumber => 'Number';

  @override
  String get fieldKindDate => 'Date';

  @override
  String get fieldKindBoolean => 'Yes/No';

  @override
  String get fieldIsExpiry => 'This is an expiry date';

  @override
  String get fieldValue => 'Value';

  @override
  String get fieldUnit => 'Unit';

  @override
  String fieldPickDate(String name) {
    return 'Choose $name';
  }

  @override
  String fieldAskForCategory(String categories) {
    return 'Ask for this on every item in “$categories”';
  }

  @override
  String get fieldRemove => 'Remove property';

  @override
  String get fieldValueMissing => 'Please enter a valid value.';

  @override
  String get fieldNameMissing => 'Please enter a name.';

  @override
  String get fieldSaveFailed => 'The property could not be saved.';

  @override
  String get fieldPresetExpiry => 'Best before';

  @override
  String get fieldPresetVolume => 'Volume';

  @override
  String get fieldPresetWeight => 'Weight';

  @override
  String get fieldPresetSerial => 'Serial number';

  @override
  String get fieldsTitle => 'Properties';

  @override
  String get fieldsEmpty =>
      'No properties yet. Add a best-before date or a volume, for example.';

  @override
  String get fieldYes => 'Yes';

  @override
  String get fieldNo => 'No';

  @override
  String get fieldSuggested => 'add';

  @override
  String stockInPlace(int inPlace, int total) {
    return '$inPlace of $total in place';
  }

  @override
  String get stockEmpty => 'Used up';

  @override
  String get stockRefill => 'Refill';

  @override
  String get stockOut => 'Out';

  @override
  String get historyTitle => 'History';

  @override
  String get historyOutBack => 'taken out, comes back';

  @override
  String get historyReturned => 'put back';

  @override
  String get historyGone => 'taken out';

  @override
  String get historyEmpty => 'No movements yet.';

  @override
  String get expiringTitle => 'Expires soon';

  @override
  String get expiresToday => 'today';

  @override
  String expiresInDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'in $days days',
      one: 'tomorrow',
    );
    return '$_temp0';
  }

  @override
  String expiredDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'expired $days days ago',
      one: 'expired yesterday',
    );
    return '$_temp0';
  }

  @override
  String get outWriteOffHint => 'Is it still coming back?';

  @override
  String get outWriteOff => 'Record as gone';

  @override
  String outWrittenOff(String name) {
    return '$name is recorded as gone.';
  }

  @override
  String get contentsTitle => 'Contents';

  @override
  String contentsSummary(int boxes, int items) {
    String _temp0 = intl.Intl.pluralLogic(
      boxes,
      locale: localeName,
      other: '$boxes boxes · ',
      one: '1 box · ',
      zero: '',
    );
    String _temp1 = intl.Intl.pluralLogic(
      items,
      locale: localeName,
      other: '$items items',
      one: '1 item',
    );
    return '$_temp0$_temp1';
  }

  @override
  String get contentsEmpty => 'Nothing in here yet.';

  @override
  String get contentsAdd => 'Put something in';

  @override
  String invitationsWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count invitations are waiting for you',
      one: '1 invitation is waiting for you',
    );
    return '$_temp0';
  }

  @override
  String returnSheetTitle(String name) {
    return 'Put back $name';
  }

  @override
  String returnTo(String place) {
    return 'Back to $place';
  }

  @override
  String get returnElsewhere => 'Put it somewhere else';

  @override
  String returnConfirm(int count) {
    return 'Put back $count';
  }

  @override
  String get returnFailed => 'Putting it back did not work.';

  @override
  String get genericError => 'That did not work. Please try again.';

  @override
  String get photoTake => 'Take photo';

  @override
  String get photoChoose => 'Choose from gallery';

  @override
  String get photoAdd => 'Add photo';

  @override
  String get photoDeleteTitle => 'Delete photo';

  @override
  String get photoDeleteConfirm => 'Do you really want to delete this photo?';

  @override
  String get photoUploadFailed => 'The photo could not be uploaded.';

  @override
  String get photoDeleteFailed => 'The photo could not be deleted.';

  @override
  String quickAddTitle(String place) {
    return 'Put into $place';
  }

  @override
  String get quickAddDone => 'Done';

  @override
  String get quickAddHint => 'Name of the item';

  @override
  String get quickAddMore => 'More details';

  @override
  String get quickAddItems => 'Add items';

  @override
  String get quickAddTitleNoPlace => 'New item';

  @override
  String get quickAddPhoto => 'Photo';

  @override
  String quickAddPhotos(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos',
      one: '1 photo',
    );
    return '$_temp0';
  }

  @override
  String get quickAddCategory => 'Category';

  @override
  String quickAddUntil(String date) {
    return 'until $date';
  }

  @override
  String get quickAddNote => 'Note';

  @override
  String get quickAddBarcode => 'Product code';

  @override
  String get quickAddPlace => 'Choose place';

  @override
  String get quickAddExtrasFailed =>
      'Added, but the photo or best-before date could not be saved.';
}
