import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Organizer'**
  String get appTitle;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @edit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get edit;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @add.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get add;

  /// No description provided for @remove.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get remove;

  /// No description provided for @create.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get create;

  /// No description provided for @invite.
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get invite;

  /// No description provided for @accept.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get accept;

  /// No description provided for @decline.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get decline;

  /// No description provided for @print.
  ///
  /// In en, this message translates to:
  /// **'Print'**
  String get print;

  /// No description provided for @go.
  ///
  /// In en, this message translates to:
  /// **'Go'**
  String get go;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signIn;

  /// No description provided for @signOut.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get signOut;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get signUp;

  /// No description provided for @saveChanges.
  ///
  /// In en, this message translates to:
  /// **'Save Changes'**
  String get saveChanges;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get languageSystem;

  /// No description provided for @languageGerman.
  ///
  /// In en, this message translates to:
  /// **'Deutsch'**
  String get languageGerman;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @nameLabel.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get nameLabel;

  /// No description provided for @emailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get emailLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @confirmPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPasswordLabel;

  /// No description provided for @descriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Description'**
  String get descriptionLabel;

  /// No description provided for @descriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Optional description'**
  String get descriptionHint;

  /// No description provided for @colorLabel.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get colorLabel;

  /// No description provided for @titleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title *'**
  String get titleLabel;

  /// No description provided for @categoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get categoryLabel;

  /// No description provided for @quantityLabel.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantityLabel;

  /// No description provided for @notesLabel.
  ///
  /// In en, this message translates to:
  /// **'Notes'**
  String get notesLabel;

  /// No description provided for @notesHint.
  ///
  /// In en, this message translates to:
  /// **'Additional notes...'**
  String get notesHint;

  /// No description provided for @locationLabel.
  ///
  /// In en, this message translates to:
  /// **'Location'**
  String get locationLabel;

  /// No description provided for @tagsLabel.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tagsLabel;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your account'**
  String get loginSubtitle;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot password?'**
  String get forgotPassword;

  /// No description provided for @noAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account?'**
  String get noAccount;

  /// No description provided for @validationEnterEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter your email.'**
  String get validationEnterEmail;

  /// No description provided for @validationValidEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email.'**
  String get validationValidEmail;

  /// No description provided for @validationEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password.'**
  String get validationEnterPassword;

  /// No description provided for @loginFailed.
  ///
  /// In en, this message translates to:
  /// **'Login failed.'**
  String get loginFailed;

  /// No description provided for @forgotPasswordEmailHint.
  ///
  /// In en, this message translates to:
  /// **'Please enter your email address first.'**
  String get forgotPasswordEmailHint;

  /// No description provided for @passwordResetSent.
  ///
  /// In en, this message translates to:
  /// **'Password reset email sent. Check your inbox.'**
  String get passwordResetSent;

  /// No description provided for @failedToSendResetEmail.
  ///
  /// In en, this message translates to:
  /// **'Failed to send reset email.'**
  String get failedToSendResetEmail;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccount;

  /// No description provided for @signUpSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Sign up to get started'**
  String get signUpSubtitle;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account?'**
  String get alreadyHaveAccount;

  /// No description provided for @accountCreated.
  ///
  /// In en, this message translates to:
  /// **'Account created successfully!'**
  String get accountCreated;

  /// No description provided for @registrationFailed.
  ///
  /// In en, this message translates to:
  /// **'Registration failed.'**
  String get registrationFailed;

  /// No description provided for @validationEnterNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter a password.'**
  String get validationEnterNewPassword;

  /// No description provided for @validationPasswordLength.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters.'**
  String get validationPasswordLength;

  /// No description provided for @validationConfirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Please confirm your password.'**
  String get validationConfirmPassword;

  /// No description provided for @validationPasswordsMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match.'**
  String get validationPasswordsMatch;

  /// No description provided for @myHouseholdsTitle.
  ///
  /// In en, this message translates to:
  /// **'My Households'**
  String get myHouseholdsTitle;

  /// No description provided for @invitationsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Invitations'**
  String get invitationsTooltip;

  /// No description provided for @pendingInvitationsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} pending invitations'**
  String pendingInvitationsCount(int count);

  /// No description provided for @noHouseholdsYet.
  ///
  /// In en, this message translates to:
  /// **'No households yet'**
  String get noHouseholdsYet;

  /// No description provided for @createOneToGetStarted.
  ///
  /// In en, this message translates to:
  /// **'Create one to get started'**
  String get createOneToGetStarted;

  /// No description provided for @tapToOpen.
  ///
  /// In en, this message translates to:
  /// **'Tap to open'**
  String get tapToOpen;

  /// No description provided for @newHouseholdButton.
  ///
  /// In en, this message translates to:
  /// **'New Household'**
  String get newHouseholdButton;

  /// No description provided for @createHouseholdTitle.
  ///
  /// In en, this message translates to:
  /// **'Create Household'**
  String get createHouseholdTitle;

  /// No description provided for @newHouseholdHeading.
  ///
  /// In en, this message translates to:
  /// **'New Household'**
  String get newHouseholdHeading;

  /// No description provided for @householdNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Household Name'**
  String get householdNameLabel;

  /// No description provided for @householdNameHint.
  ///
  /// In en, this message translates to:
  /// **'e.g. My Home'**
  String get householdNameHint;

  /// No description provided for @householdCreated.
  ///
  /// In en, this message translates to:
  /// **'Household created!'**
  String get householdCreated;

  /// No description provided for @failedToCreateHousehold.
  ///
  /// In en, this message translates to:
  /// **'Failed to create household.'**
  String get failedToCreateHousehold;

  /// No description provided for @validationEnterName.
  ///
  /// In en, this message translates to:
  /// **'Please enter a name.'**
  String get validationEnterName;

  /// No description provided for @householdSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Household Settings'**
  String get householdSettingsTitle;

  /// No description provided for @noHouseholdSelected.
  ///
  /// In en, this message translates to:
  /// **'No household selected.'**
  String get noHouseholdSelected;

  /// No description provided for @membersSection.
  ///
  /// In en, this message translates to:
  /// **'Members'**
  String get membersSection;

  /// No description provided for @inviteMemberSection.
  ///
  /// In en, this message translates to:
  /// **'Invite Member'**
  String get inviteMemberSection;

  /// No description provided for @emailAddressLabel.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get emailAddressLabel;

  /// No description provided for @pendingInvitationsSection.
  ///
  /// In en, this message translates to:
  /// **'Pending Invitations'**
  String get pendingInvitationsSection;

  /// No description provided for @rolePrefix.
  ///
  /// In en, this message translates to:
  /// **'Role: {role}'**
  String rolePrefix(String role);

  /// No description provided for @deleteHouseholdButton.
  ///
  /// In en, this message translates to:
  /// **'Delete Household'**
  String get deleteHouseholdButton;

  /// No description provided for @removeMemberTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove Member'**
  String get removeMemberTitle;

  /// No description provided for @removeMemberConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to remove this member ({userId})?'**
  String removeMemberConfirm(String userId);

  /// No description provided for @memberRemoved.
  ///
  /// In en, this message translates to:
  /// **'Member removed.'**
  String get memberRemoved;

  /// No description provided for @failedToRemoveMember.
  ///
  /// In en, this message translates to:
  /// **'Failed to remove member.'**
  String get failedToRemoveMember;

  /// No description provided for @deleteHouseholdTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Household'**
  String get deleteHouseholdTitle;

  /// No description provided for @deleteHouseholdConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this household? This action cannot be undone and all data will be lost.'**
  String get deleteHouseholdConfirm;

  /// No description provided for @householdNameUpdated.
  ///
  /// In en, this message translates to:
  /// **'Household name updated.'**
  String get householdNameUpdated;

  /// No description provided for @failedToUpdateName.
  ///
  /// In en, this message translates to:
  /// **'Failed to update name.'**
  String get failedToUpdateName;

  /// No description provided for @failedToDeleteHousehold.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete household.'**
  String get failedToDeleteHousehold;

  /// No description provided for @validationValidEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email address.'**
  String get validationValidEmailAddress;

  /// No description provided for @invitationSent.
  ///
  /// In en, this message translates to:
  /// **'Invitation sent!'**
  String get invitationSent;

  /// No description provided for @failedToSendInvitation.
  ///
  /// In en, this message translates to:
  /// **'Failed to send invitation.'**
  String get failedToSendInvitation;

  /// No description provided for @invitationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Invitations'**
  String get invitationsTitle;

  /// No description provided for @noPendingInvitations.
  ///
  /// In en, this message translates to:
  /// **'No pending invitations'**
  String get noPendingInvitations;

  /// No description provided for @householdLabel.
  ///
  /// In en, this message translates to:
  /// **'Household: {id}'**
  String householdLabel(String id);

  /// No description provided for @invitedBy.
  ///
  /// In en, this message translates to:
  /// **'Invited by: {user}'**
  String invitedBy(String user);

  /// No description provided for @invitationAccepted.
  ///
  /// In en, this message translates to:
  /// **'Invitation accepted!'**
  String get invitationAccepted;

  /// No description provided for @failedToAcceptInvitation.
  ///
  /// In en, this message translates to:
  /// **'Failed to accept invitation.'**
  String get failedToAcceptInvitation;

  /// No description provided for @invitationDeclined.
  ///
  /// In en, this message translates to:
  /// **'Invitation declined.'**
  String get invitationDeclined;

  /// No description provided for @failedToDeclineInvitation.
  ///
  /// In en, this message translates to:
  /// **'Failed to decline invitation.'**
  String get failedToDeclineInvitation;

  /// No description provided for @noHouseholdSelectedHome.
  ///
  /// In en, this message translates to:
  /// **'No household selected.'**
  String get noHouseholdSelectedHome;

  /// No description provided for @selectHousehold.
  ///
  /// In en, this message translates to:
  /// **'Select Household'**
  String get selectHousehold;

  /// No description provided for @backToHouseholdsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Back to households'**
  String get backToHouseholdsTooltip;

  /// No description provided for @householdSettingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Household Settings'**
  String get householdSettingsTooltip;

  /// No description provided for @navOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get navOverview;

  /// No description provided for @navScan.
  ///
  /// In en, this message translates to:
  /// **'Scan'**
  String get navScan;

  /// No description provided for @navRemoved.
  ///
  /// In en, this message translates to:
  /// **'Out'**
  String get navRemoved;

  /// No description provided for @searchBarHint.
  ///
  /// In en, this message translates to:
  /// **'Search items, boxes, cabinets...'**
  String get searchBarHint;

  /// No description provided for @summarySection.
  ///
  /// In en, this message translates to:
  /// **'Summary'**
  String get summarySection;

  /// No description provided for @recentItemsSection.
  ///
  /// In en, this message translates to:
  /// **'Recently Added'**
  String get recentItemsSection;

  /// No description provided for @recentItemsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No items yet'**
  String get recentItemsEmpty;

  /// No description provided for @showAll.
  ///
  /// In en, this message translates to:
  /// **'Show all'**
  String get showAll;

  /// No description provided for @itemQuantityShort.
  ///
  /// In en, this message translates to:
  /// **'{count}×'**
  String itemQuantityShort(int count);

  /// No description provided for @noRemovedItems.
  ///
  /// In en, this message translates to:
  /// **'No removed items'**
  String get noRemovedItems;

  /// No description provided for @noRemovedItemsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Temporarily removed items will appear here.'**
  String get noRemovedItemsSubtitle;

  /// No description provided for @cabinetsTitle.
  ///
  /// In en, this message translates to:
  /// **'Cabinets'**
  String get cabinetsTitle;

  /// No description provided for @failedToLoadCabinets.
  ///
  /// In en, this message translates to:
  /// **'Failed to load cabinets.'**
  String get failedToLoadCabinets;

  /// No description provided for @noCabinetsYet.
  ///
  /// In en, this message translates to:
  /// **'No cabinets yet'**
  String get noCabinetsYet;

  /// No description provided for @noCabinetsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create your first cabinet to start organizing.'**
  String get noCabinetsSubtitle;

  /// No description provided for @editCabinet.
  ///
  /// In en, this message translates to:
  /// **'Edit Cabinet'**
  String get editCabinet;

  /// No description provided for @newCabinet.
  ///
  /// In en, this message translates to:
  /// **'New Cabinet'**
  String get newCabinet;

  /// No description provided for @cabinetTitleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., Kitchen Cabinet'**
  String get cabinetTitleHint;

  /// No description provided for @locationHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., Kitchen, Living Room'**
  String get locationHint;

  /// No description provided for @cabinetUpdated.
  ///
  /// In en, this message translates to:
  /// **'Cabinet updated.'**
  String get cabinetUpdated;

  /// No description provided for @cabinetCreated.
  ///
  /// In en, this message translates to:
  /// **'Cabinet created.'**
  String get cabinetCreated;

  /// No description provided for @failedToUpdateCabinet.
  ///
  /// In en, this message translates to:
  /// **'Failed to update cabinet.'**
  String get failedToUpdateCabinet;

  /// No description provided for @failedToCreateCabinet.
  ///
  /// In en, this message translates to:
  /// **'Failed to create cabinet.'**
  String get failedToCreateCabinet;

  /// No description provided for @failedToLoadCabinet.
  ///
  /// In en, this message translates to:
  /// **'Failed to load cabinet.'**
  String get failedToLoadCabinet;

  /// No description provided for @createCabinet.
  ///
  /// In en, this message translates to:
  /// **'Create Cabinet'**
  String get createCabinet;

  /// No description provided for @cabinetFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Cabinet'**
  String get cabinetFallbackTitle;

  /// No description provided for @deleteCabinet.
  ///
  /// In en, this message translates to:
  /// **'Delete Cabinet'**
  String get deleteCabinet;

  /// No description provided for @deleteCabinetConfirm.
  ///
  /// In en, this message translates to:
  /// **'Contains {boxes} box(es) and {items} item(s).'**
  String deleteCabinetConfirm(int boxes, int items);

  /// No description provided for @deleteCabinetEmpty.
  ///
  /// In en, this message translates to:
  /// **'This cabinet is empty.'**
  String get deleteCabinetEmpty;

  /// No description provided for @deleteAlsoContents.
  ///
  /// In en, this message translates to:
  /// **'Delete contents too'**
  String get deleteAlsoContents;

  /// No description provided for @deleteKeepContents.
  ///
  /// In en, this message translates to:
  /// **'Keep contents'**
  String get deleteKeepContents;

  /// No description provided for @cabinetDeleted.
  ///
  /// In en, this message translates to:
  /// **'Cabinet deleted.'**
  String get cabinetDeleted;

  /// No description provided for @failedToDeleteCabinet.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete cabinet.'**
  String get failedToDeleteCabinet;

  /// No description provided for @failedToLoadCabinetDetails.
  ///
  /// In en, this message translates to:
  /// **'Failed to load cabinet details.'**
  String get failedToLoadCabinetDetails;

  /// No description provided for @addBox.
  ///
  /// In en, this message translates to:
  /// **'Add Box'**
  String get addBox;

  /// No description provided for @cabinetNumber.
  ///
  /// In en, this message translates to:
  /// **'Cabinet {number}'**
  String cabinetNumber(String number);

  /// No description provided for @boxesCount.
  ///
  /// In en, this message translates to:
  /// **'Boxes ({count})'**
  String boxesCount(int count);

  /// No description provided for @noBoxesInCabinet.
  ///
  /// In en, this message translates to:
  /// **'No boxes in this cabinet.'**
  String get noBoxesInCabinet;

  /// No description provided for @noLooseItemsInCabinet.
  ///
  /// In en, this message translates to:
  /// **'No loose items in this cabinet.'**
  String get noLooseItemsInCabinet;

  /// No description provided for @boxesTitle.
  ///
  /// In en, this message translates to:
  /// **'Boxes'**
  String get boxesTitle;

  /// No description provided for @failedToLoadBoxes.
  ///
  /// In en, this message translates to:
  /// **'Failed to load boxes.'**
  String get failedToLoadBoxes;

  /// No description provided for @noBoxesYet.
  ///
  /// In en, this message translates to:
  /// **'No boxes yet'**
  String get noBoxesYet;

  /// No description provided for @noBoxesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Create your first box to start organizing items.'**
  String get noBoxesSubtitle;

  /// No description provided for @createBox.
  ///
  /// In en, this message translates to:
  /// **'Create Box'**
  String get createBox;

  /// No description provided for @editBox.
  ///
  /// In en, this message translates to:
  /// **'Edit Box'**
  String get editBox;

  /// No description provided for @newBox.
  ///
  /// In en, this message translates to:
  /// **'New Box'**
  String get newBox;

  /// No description provided for @boxTitleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., Electronics Box'**
  String get boxTitleHint;

  /// No description provided for @boxCategoryHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., Electronics, Tools'**
  String get boxCategoryHint;

  /// No description provided for @cabinetOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Cabinet (optional)'**
  String get cabinetOptionalLabel;

  /// No description provided for @noCabinet.
  ///
  /// In en, this message translates to:
  /// **'No cabinet'**
  String get noCabinet;

  /// No description provided for @parentBoxOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Parent Box (optional)'**
  String get parentBoxOptionalLabel;

  /// No description provided for @noParentBox.
  ///
  /// In en, this message translates to:
  /// **'No parent box'**
  String get noParentBox;

  /// No description provided for @boxUpdated.
  ///
  /// In en, this message translates to:
  /// **'Box updated.'**
  String get boxUpdated;

  /// No description provided for @boxCreated.
  ///
  /// In en, this message translates to:
  /// **'Box created.'**
  String get boxCreated;

  /// No description provided for @failedToUpdateBox.
  ///
  /// In en, this message translates to:
  /// **'Failed to update box.'**
  String get failedToUpdateBox;

  /// No description provided for @failedToCreateBox.
  ///
  /// In en, this message translates to:
  /// **'Failed to create box.'**
  String get failedToCreateBox;

  /// No description provided for @failedToLoadFormData.
  ///
  /// In en, this message translates to:
  /// **'Failed to load form data.'**
  String get failedToLoadFormData;

  /// No description provided for @validationEnterTitle.
  ///
  /// In en, this message translates to:
  /// **'Please enter a title.'**
  String get validationEnterTitle;

  /// No description provided for @boxFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Box'**
  String get boxFallbackTitle;

  /// No description provided for @dataMatrixCode.
  ///
  /// In en, this message translates to:
  /// **'Data Matrix Code'**
  String get dataMatrixCode;

  /// No description provided for @showPrintCode.
  ///
  /// In en, this message translates to:
  /// **'Show / Print Code'**
  String get showPrintCode;

  /// No description provided for @addSubBox.
  ///
  /// In en, this message translates to:
  /// **'Add Sub-Box'**
  String get addSubBox;

  /// No description provided for @addItem.
  ///
  /// In en, this message translates to:
  /// **'Add Item'**
  String get addItem;

  /// No description provided for @deleteBox.
  ///
  /// In en, this message translates to:
  /// **'Delete Box'**
  String get deleteBox;

  /// No description provided for @deleteBoxConfirm.
  ///
  /// In en, this message translates to:
  /// **'Contains {subBoxes} sub-box(es) and {items} item(s).'**
  String deleteBoxConfirm(int subBoxes, int items);

  /// No description provided for @deleteBoxEmpty.
  ///
  /// In en, this message translates to:
  /// **'This box is empty.'**
  String get deleteBoxEmpty;

  /// No description provided for @boxDeleted.
  ///
  /// In en, this message translates to:
  /// **'Box deleted.'**
  String get boxDeleted;

  /// No description provided for @failedToDeleteBox.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete box.'**
  String get failedToDeleteBox;

  /// No description provided for @failedToLoadBoxDetails.
  ///
  /// In en, this message translates to:
  /// **'Failed to load box details.'**
  String get failedToLoadBoxDetails;

  /// No description provided for @boxNumber.
  ///
  /// In en, this message translates to:
  /// **'Box {number}'**
  String boxNumber(String number);

  /// No description provided for @subBoxesCount.
  ///
  /// In en, this message translates to:
  /// **'Sub-Boxes ({count})'**
  String subBoxesCount(int count);

  /// No description provided for @itemsCount.
  ///
  /// In en, this message translates to:
  /// **'Items ({count})'**
  String itemsCount(int count);

  /// No description provided for @noSubBoxes.
  ///
  /// In en, this message translates to:
  /// **'No sub-boxes.'**
  String get noSubBoxes;

  /// No description provided for @noItemsInBox.
  ///
  /// In en, this message translates to:
  /// **'No items in this box.'**
  String get noItemsInBox;

  /// No description provided for @itemsTitle.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get itemsTitle;

  /// No description provided for @goToItemNumberTooltip.
  ///
  /// In en, this message translates to:
  /// **'Go to item'**
  String get goToItemNumberTooltip;

  /// No description provided for @goToItemNumberTitle.
  ///
  /// In en, this message translates to:
  /// **'Go to item'**
  String get goToItemNumberTitle;

  /// No description provided for @itemNumberHint.
  ///
  /// In en, this message translates to:
  /// **'Item number'**
  String get itemNumberHint;

  /// No description provided for @searchItemsHint.
  ///
  /// In en, this message translates to:
  /// **'Search items...'**
  String get searchItemsHint;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @failedToLoadItems.
  ///
  /// In en, this message translates to:
  /// **'Failed to load items.'**
  String get failedToLoadItems;

  /// No description provided for @noItemsYet.
  ///
  /// In en, this message translates to:
  /// **'No items yet'**
  String get noItemsYet;

  /// No description provided for @noItemsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Add your first item to start tracking.'**
  String get noItemsSubtitle;

  /// No description provided for @addItemAction.
  ///
  /// In en, this message translates to:
  /// **'Add Item'**
  String get addItemAction;

  /// No description provided for @noMatches.
  ///
  /// In en, this message translates to:
  /// **'No matches'**
  String get noMatches;

  /// No description provided for @noMatchesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Try a different search or filter.'**
  String get noMatchesSubtitle;

  /// No description provided for @itemNotFound.
  ///
  /// In en, this message translates to:
  /// **'Item {number} not found.'**
  String itemNotFound(int number);

  /// No description provided for @editItem.
  ///
  /// In en, this message translates to:
  /// **'Edit Item'**
  String get editItem;

  /// No description provided for @newItem.
  ///
  /// In en, this message translates to:
  /// **'New Item'**
  String get newItem;

  /// No description provided for @itemTitleHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., USB Cable'**
  String get itemTitleHint;

  /// No description provided for @noCategoryOption.
  ///
  /// In en, this message translates to:
  /// **'No category'**
  String get noCategoryOption;

  /// No description provided for @validationQuantityMin.
  ///
  /// In en, this message translates to:
  /// **'Must be 1 or more.'**
  String get validationQuantityMin;

  /// No description provided for @scanProductCode.
  ///
  /// In en, this message translates to:
  /// **'Scan product code'**
  String get scanProductCode;

  /// No description provided for @productBarcode.
  ///
  /// In en, this message translates to:
  /// **'Product barcode (EAN, QR, …)'**
  String get productBarcode;

  /// No description provided for @boxOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Box (optional)'**
  String get boxOptionalLabel;

  /// No description provided for @noBoxOption.
  ///
  /// In en, this message translates to:
  /// **'No box'**
  String get noBoxOption;

  /// No description provided for @purchaseInformation.
  ///
  /// In en, this message translates to:
  /// **'Purchase Information'**
  String get purchaseInformation;

  /// No description provided for @purchaseDatePicker.
  ///
  /// In en, this message translates to:
  /// **'Purchase Date'**
  String get purchaseDatePicker;

  /// No description provided for @priceLabel.
  ///
  /// In en, this message translates to:
  /// **'Price'**
  String get priceLabel;

  /// No description provided for @currencyLabel.
  ///
  /// In en, this message translates to:
  /// **'Currency'**
  String get currencyLabel;

  /// No description provided for @warrantyUntilPicker.
  ///
  /// In en, this message translates to:
  /// **'Warranty Until'**
  String get warrantyUntilPicker;

  /// No description provided for @createItem.
  ///
  /// In en, this message translates to:
  /// **'Create Item'**
  String get createItem;

  /// No description provided for @itemUpdated.
  ///
  /// In en, this message translates to:
  /// **'Item updated.'**
  String get itemUpdated;

  /// No description provided for @itemCreated.
  ///
  /// In en, this message translates to:
  /// **'Item created.'**
  String get itemCreated;

  /// No description provided for @failedToUpdateItem.
  ///
  /// In en, this message translates to:
  /// **'Failed to update item.'**
  String get failedToUpdateItem;

  /// No description provided for @failedToCreateItem.
  ///
  /// In en, this message translates to:
  /// **'Failed to create item.'**
  String get failedToCreateItem;

  /// No description provided for @barcodeScanSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan product code'**
  String get barcodeScanSheetTitle;

  /// No description provided for @itemFallbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Item'**
  String get itemFallbackTitle;

  /// No description provided for @moveItem.
  ///
  /// In en, this message translates to:
  /// **'Move'**
  String get moveItem;

  /// No description provided for @moveItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Move Item'**
  String get moveItemTitle;

  /// No description provided for @moveItemSuccess.
  ///
  /// In en, this message translates to:
  /// **'Item moved.'**
  String get moveItemSuccess;

  /// No description provided for @moveItemFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to move item.'**
  String get moveItemFailed;

  /// No description provided for @removeItem.
  ///
  /// In en, this message translates to:
  /// **'Remove Item'**
  String get removeItem;

  /// No description provided for @deleteItem.
  ///
  /// In en, this message translates to:
  /// **'Delete Item'**
  String get deleteItem;

  /// No description provided for @deleteItemConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete this item?'**
  String get deleteItemConfirm;

  /// No description provided for @itemDeleted.
  ///
  /// In en, this message translates to:
  /// **'Item deleted.'**
  String get itemDeleted;

  /// No description provided for @failedToDeleteItem.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete item.'**
  String get failedToDeleteItem;

  /// No description provided for @failedToLoadItemDetails.
  ///
  /// In en, this message translates to:
  /// **'Failed to load item details.'**
  String get failedToLoadItemDetails;

  /// No description provided for @itemNumber.
  ///
  /// In en, this message translates to:
  /// **'Item {number}'**
  String itemNumber(int number);

  /// No description provided for @quantityDetailLabel.
  ///
  /// In en, this message translates to:
  /// **'Quantity'**
  String get quantityDetailLabel;

  /// No description provided for @quantityAvailableOf.
  ///
  /// In en, this message translates to:
  /// **'{available} / {total} available'**
  String quantityAvailableOf(int available, int total);

  /// No description provided for @addQuantityTitle.
  ///
  /// In en, this message translates to:
  /// **'Add quantity'**
  String get addQuantityTitle;

  /// No description provided for @addQuantityHint.
  ///
  /// In en, this message translates to:
  /// **'How many do you want to add?'**
  String get addQuantityHint;

  /// No description provided for @addQuantitySuccess.
  ///
  /// In en, this message translates to:
  /// **'{count} added.'**
  String addQuantitySuccess(int count);

  /// No description provided for @colorDetailLabel.
  ///
  /// In en, this message translates to:
  /// **'Color'**
  String get colorDetailLabel;

  /// No description provided for @purchaseDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Purchase Date'**
  String get purchaseDateLabel;

  /// No description provided for @purchasePriceLabel.
  ///
  /// In en, this message translates to:
  /// **'Purchase Price'**
  String get purchasePriceLabel;

  /// No description provided for @warrantyUntilLabel.
  ///
  /// In en, this message translates to:
  /// **'Warranty Until'**
  String get warrantyUntilLabel;

  /// No description provided for @removeItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Remove Item'**
  String get removeItemTitle;

  /// No description provided for @noneAvailableAlreadyRemoved.
  ///
  /// In en, this message translates to:
  /// **'None available – everything already removed.'**
  String get noneAvailableAlreadyRemoved;

  /// No description provided for @quantityAvailable.
  ///
  /// In en, this message translates to:
  /// **'Quantity ({count} available)'**
  String quantityAvailable(int count);

  /// No description provided for @removeTemporary.
  ///
  /// In en, this message translates to:
  /// **'Temporary'**
  String get removeTemporary;

  /// No description provided for @removePermanent.
  ///
  /// In en, this message translates to:
  /// **'Permanent'**
  String get removePermanent;

  /// No description provided for @temporarilyRemoved.
  ///
  /// In en, this message translates to:
  /// **'Item temporarily removed.'**
  String get temporarilyRemoved;

  /// No description provided for @permanentlyRemoved.
  ///
  /// In en, this message translates to:
  /// **'Item permanently removed.'**
  String get permanentlyRemoved;

  /// No description provided for @errorRemoving.
  ///
  /// In en, this message translates to:
  /// **'Error while removing.'**
  String get errorRemoving;

  /// No description provided for @activeRemovalsTitle.
  ///
  /// In en, this message translates to:
  /// **'Active Removals'**
  String get activeRemovalsTitle;

  /// No description provided for @failedToLoadRemovals.
  ///
  /// In en, this message translates to:
  /// **'Failed to load removals.'**
  String get failedToLoadRemovals;

  /// No description provided for @noActiveRemovals.
  ///
  /// In en, this message translates to:
  /// **'No active removals'**
  String get noActiveRemovals;

  /// No description provided for @noActiveRemovalsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Items that are temporarily removed will appear here.'**
  String get noActiveRemovalsSubtitle;

  /// No description provided for @removalTypeTemporary.
  ///
  /// In en, this message translates to:
  /// **'Temporary'**
  String get removalTypeTemporary;

  /// No description provided for @removalTypePermanent.
  ///
  /// In en, this message translates to:
  /// **'Permanent'**
  String get removalTypePermanent;

  /// No description provided for @quantityOut.
  ///
  /// In en, this message translates to:
  /// **'Quantity out: {count}'**
  String quantityOut(int count);

  /// No description provided for @reasonPrefix.
  ///
  /// In en, this message translates to:
  /// **'Reason: {reason}'**
  String reasonPrefix(String reason);

  /// No description provided for @returnButton.
  ///
  /// In en, this message translates to:
  /// **'Return'**
  String get returnButton;

  /// No description provided for @returnItemTitle.
  ///
  /// In en, this message translates to:
  /// **'Return Item'**
  String get returnItemTitle;

  /// No description provided for @currentlyOut.
  ///
  /// In en, this message translates to:
  /// **'Currently out: {count}'**
  String currentlyOut(int count);

  /// No description provided for @quantityToReturn.
  ///
  /// In en, this message translates to:
  /// **'Quantity to return: {count}'**
  String quantityToReturn(int count);

  /// No description provided for @returnedCount.
  ///
  /// In en, this message translates to:
  /// **'Returned {count} item(s).'**
  String returnedCount(int count);

  /// No description provided for @failedToReturnItem.
  ///
  /// In en, this message translates to:
  /// **'Failed to return item.'**
  String get failedToReturnItem;

  /// No description provided for @returnToNewLocation.
  ///
  /// In en, this message translates to:
  /// **'Return to different location'**
  String get returnToNewLocation;

  /// No description provided for @itemLocationsTitle.
  ///
  /// In en, this message translates to:
  /// **'Locations'**
  String get itemLocationsTitle;

  /// No description provided for @locationLoose.
  ///
  /// In en, this message translates to:
  /// **'Loose (no container)'**
  String get locationLoose;

  /// No description provided for @locationQuantityAt.
  ///
  /// In en, this message translates to:
  /// **'{count}× at {location}'**
  String locationQuantityAt(int count, String location);

  /// No description provided for @scanCode.
  ///
  /// In en, this message translates to:
  /// **'Scan Code'**
  String get scanCode;

  /// No description provided for @scanTorch.
  ///
  /// In en, this message translates to:
  /// **'Torch'**
  String get scanTorch;

  /// No description provided for @scanFlip.
  ///
  /// In en, this message translates to:
  /// **'Flip'**
  String get scanFlip;

  /// No description provided for @noHouseholdSelectedError.
  ///
  /// In en, this message translates to:
  /// **'No household selected.'**
  String get noHouseholdSelectedError;

  /// No description provided for @noItemFoundForCode.
  ///
  /// In en, this message translates to:
  /// **'No item found for this code.'**
  String get noItemFoundForCode;

  /// No description provided for @entityNotFound.
  ///
  /// In en, this message translates to:
  /// **'Entity not found in current household.'**
  String get entityNotFound;

  /// No description provided for @failedToLookUpCode.
  ///
  /// In en, this message translates to:
  /// **'Failed to look up scanned code.'**
  String get failedToLookUpCode;

  /// No description provided for @categoriesAndTagsTitle.
  ///
  /// In en, this message translates to:
  /// **'Categories & Tags'**
  String get categoriesAndTagsTitle;

  /// No description provided for @tabItemCategories.
  ///
  /// In en, this message translates to:
  /// **'Item Categories'**
  String get tabItemCategories;

  /// No description provided for @tabBoxCategories.
  ///
  /// In en, this message translates to:
  /// **'Box Categories'**
  String get tabBoxCategories;

  /// No description provided for @tabCabinetCategories.
  ///
  /// In en, this message translates to:
  /// **'Cabinet Categories'**
  String get tabCabinetCategories;

  /// No description provided for @tabTags.
  ///
  /// In en, this message translates to:
  /// **'Tags'**
  String get tabTags;

  /// No description provided for @newTagHint.
  ///
  /// In en, this message translates to:
  /// **'New tag…'**
  String get newTagHint;

  /// No description provided for @newCategoryHint.
  ///
  /// In en, this message translates to:
  /// **'New category…'**
  String get newCategoryHint;

  /// No description provided for @noEntriesYet.
  ///
  /// In en, this message translates to:
  /// **'No entries yet.\nAdd one above.'**
  String get noEntriesYet;

  /// No description provided for @couldNotAdd.
  ///
  /// In en, this message translates to:
  /// **'Could not add: {error}'**
  String couldNotAdd(String error);

  /// No description provided for @couldNotDelete.
  ///
  /// In en, this message translates to:
  /// **'Could not delete: {error}'**
  String couldNotDelete(String error);

  /// No description provided for @deleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get deleteTooltip;

  /// No description provided for @multipleItemsForCode.
  ///
  /// In en, this message translates to:
  /// **'Multiple items for this code'**
  String get multipleItemsForCode;

  /// No description provided for @correctQuantity.
  ///
  /// In en, this message translates to:
  /// **'Correct quantity'**
  String get correctQuantity;

  /// No description provided for @labelAvailable.
  ///
  /// In en, this message translates to:
  /// **'Available'**
  String get labelAvailable;

  /// No description provided for @labelTotal.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get labelTotal;

  /// No description provided for @quantityCorrected.
  ///
  /// In en, this message translates to:
  /// **'Quantity corrected'**
  String get quantityCorrected;

  /// No description provided for @tabAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get tabAll;

  /// No description provided for @removeBoxTitle.
  ///
  /// In en, this message translates to:
  /// **'Take out box'**
  String get removeBoxTitle;

  /// No description provided for @reasonOptionalHint.
  ///
  /// In en, this message translates to:
  /// **'Reason (optional)'**
  String get reasonOptionalHint;

  /// No description provided for @boxTakenOut.
  ///
  /// In en, this message translates to:
  /// **'Box taken out.'**
  String get boxTakenOut;

  /// No description provided for @failedToRemoveBox.
  ///
  /// In en, this message translates to:
  /// **'Failed to take out box.'**
  String get failedToRemoveBox;

  /// No description provided for @returnBoxTitle.
  ///
  /// In en, this message translates to:
  /// **'Return box'**
  String get returnBoxTitle;

  /// No description provided for @returnBox.
  ///
  /// In en, this message translates to:
  /// **'Return to place'**
  String get returnBox;

  /// No description provided for @boxReturnedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Box returned.'**
  String get boxReturnedSuccess;

  /// No description provided for @failedToReturnBox.
  ///
  /// In en, this message translates to:
  /// **'Failed to return box.'**
  String get failedToReturnBox;

  /// No description provided for @boxIsOut.
  ///
  /// In en, this message translates to:
  /// **'Taken out'**
  String get boxIsOut;

  /// No description provided for @noRemovedBoxes.
  ///
  /// In en, this message translates to:
  /// **'No taken-out boxes'**
  String get noRemovedBoxes;

  /// No description provided for @noRemovedBoxesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Taken-out boxes will appear here.'**
  String get noRemovedBoxesSubtitle;

  /// No description provided for @revokeInvitation.
  ///
  /// In en, this message translates to:
  /// **'Revoke invitation'**
  String get revokeInvitation;

  /// No description provided for @revokeInvitationConfirm.
  ///
  /// In en, this message translates to:
  /// **'Really revoke the invitation to {email}?'**
  String revokeInvitationConfirm(String email);

  /// No description provided for @invitationRevoked.
  ///
  /// In en, this message translates to:
  /// **'Invitation revoked.'**
  String get invitationRevoked;

  /// No description provided for @failedToRevokeInvitation.
  ///
  /// In en, this message translates to:
  /// **'Failed to revoke invitation.'**
  String get failedToRevokeInvitation;

  /// No description provided for @leaveHousehold.
  ///
  /// In en, this message translates to:
  /// **'Leave household'**
  String get leaveHousehold;

  /// No description provided for @leaveHouseholdConfirm.
  ///
  /// In en, this message translates to:
  /// **'Do you really want to leave this household?'**
  String get leaveHouseholdConfirm;

  /// No description provided for @leftHousehold.
  ///
  /// In en, this message translates to:
  /// **'Left household.'**
  String get leftHousehold;

  /// No description provided for @failedToLeaveHousehold.
  ///
  /// In en, this message translates to:
  /// **'Failed to leave household.'**
  String get failedToLeaveHousehold;

  /// No description provided for @signOutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Really sign out?'**
  String get signOutConfirmTitle;

  /// No description provided for @signOutConfirmContent.
  ///
  /// In en, this message translates to:
  /// **'You will be signed out of your account.'**
  String get signOutConfirmContent;

  /// No description provided for @cannotInviteYourself.
  ///
  /// In en, this message translates to:
  /// **'You cannot invite yourself.'**
  String get cannotInviteYourself;

  /// No description provided for @searchCodeOrTitle.
  ///
  /// In en, this message translates to:
  /// **'Code or title…'**
  String get searchCodeOrTitle;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Enter a code or title to search across cabinets, boxes, and items.'**
  String get searchHint;

  /// No description provided for @selectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectedCount(int count);

  /// No description provided for @deleteSelectedConfirm.
  ///
  /// In en, this message translates to:
  /// **'Delete {count} selected item(s)?'**
  String deleteSelectedConfirm(int count);

  /// No description provided for @deleteCategoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Category'**
  String get deleteCategoryTitle;

  /// No description provided for @deleteCategoryConfirm.
  ///
  /// In en, this message translates to:
  /// **'Really delete \"{name}\"? The category will also be removed from all cabinets, boxes, and items.'**
  String deleteCategoryConfirm(String name);

  /// No description provided for @tabCabinets.
  ///
  /// In en, this message translates to:
  /// **'Cabinets'**
  String get tabCabinets;

  /// No description provided for @tabFreeBoxes.
  ///
  /// In en, this message translates to:
  /// **'Boxes'**
  String get tabFreeBoxes;

  /// No description provided for @tabFreeItems.
  ///
  /// In en, this message translates to:
  /// **'Items'**
  String get tabFreeItems;

  /// No description provided for @noFreeBoxes.
  ///
  /// In en, this message translates to:
  /// **'No free boxes'**
  String get noFreeBoxes;

  /// No description provided for @noFreeBoxesSubtitle.
  ///
  /// In en, this message translates to:
  /// **'All boxes are inside cabinets or other boxes.'**
  String get noFreeBoxesSubtitle;

  /// No description provided for @noFreeItems.
  ///
  /// In en, this message translates to:
  /// **'No free items'**
  String get noFreeItems;

  /// No description provided for @noFreeItemsSubtitle.
  ///
  /// In en, this message translates to:
  /// **'All items are inside cabinets or boxes.'**
  String get noFreeItemsSubtitle;

  /// No description provided for @selectSourceLocation.
  ///
  /// In en, this message translates to:
  /// **'Remove from'**
  String get selectSourceLocation;

  /// No description provided for @itemIsFree.
  ///
  /// In en, this message translates to:
  /// **'This item is not stored in a container.'**
  String get itemIsFree;

  /// No description provided for @removalFromLocation.
  ///
  /// In en, this message translates to:
  /// **'from {location}'**
  String removalFromLocation(String location);

  /// No description provided for @brotherPrintLabel.
  ///
  /// In en, this message translates to:
  /// **'Print label'**
  String get brotherPrintLabel;

  /// No description provided for @brotherPdf.
  ///
  /// In en, this message translates to:
  /// **'PDF'**
  String get brotherPdf;

  /// No description provided for @brotherSearching.
  ///
  /// In en, this message translates to:
  /// **'Searching for Brother printers…'**
  String get brotherSearching;

  /// No description provided for @brotherConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting to {name}…'**
  String brotherConnecting(String name);

  /// No description provided for @brotherPrinting.
  ///
  /// In en, this message translates to:
  /// **'Printing on {mm} mm tape…'**
  String brotherPrinting(int mm);

  /// No description provided for @brotherDone.
  ///
  /// In en, this message translates to:
  /// **'Label printed'**
  String get brotherDone;

  /// No description provided for @brotherPickPrinter.
  ///
  /// In en, this message translates to:
  /// **'Several printers found. Which one should print?'**
  String get brotherPickPrinter;

  /// No description provided for @brotherNoPrinter.
  ///
  /// In en, this message translates to:
  /// **'No Brother printer found. Switch the printer on and pair it via Bluetooth.'**
  String get brotherNoPrinter;

  /// No description provided for @brotherPair.
  ///
  /// In en, this message translates to:
  /// **'Pair printer'**
  String get brotherPair;

  /// No description provided for @brotherSearchAgain.
  ///
  /// In en, this message translates to:
  /// **'Search again'**
  String get brotherSearchAgain;

  /// No description provided for @brotherOtherPrinter.
  ///
  /// In en, this message translates to:
  /// **'Search for another printer'**
  String get brotherOtherPrinter;

  /// No description provided for @brotherErrorConnect.
  ///
  /// In en, this message translates to:
  /// **'Could not connect to {name}. Is the printer switched on and nearby?'**
  String brotherErrorConnect(String name);

  /// No description provided for @brotherErrorNoTape.
  ///
  /// In en, this message translates to:
  /// **'There is no tape in the printer.'**
  String get brotherErrorNoTape;

  /// No description provided for @brotherErrorCoverOpen.
  ///
  /// In en, this message translates to:
  /// **'The printer cover is open.'**
  String get brotherErrorCoverOpen;

  /// No description provided for @brotherErrorBusy.
  ///
  /// In en, this message translates to:
  /// **'The printer is busy.'**
  String get brotherErrorBusy;

  /// No description provided for @brotherErrorJam.
  ///
  /// In en, this message translates to:
  /// **'The tape is jammed or cannot be fed.'**
  String get brotherErrorJam;

  /// No description provided for @brotherErrorBattery.
  ///
  /// In en, this message translates to:
  /// **'The printer battery is too low.'**
  String get brotherErrorBattery;

  /// No description provided for @brotherErrorUnknownTape.
  ///
  /// In en, this message translates to:
  /// **'The printer does not report a tape it can print on.'**
  String get brotherErrorUnknownTape;

  /// No description provided for @brotherErrorUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This printer is not supported. Brother P-touch printers (PT series) work.'**
  String get brotherErrorUnsupported;

  /// No description provided for @brotherErrorCanceled.
  ///
  /// In en, this message translates to:
  /// **'Printing was cancelled.'**
  String get brotherErrorCanceled;

  /// No description provided for @brotherErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'The label could not be printed.'**
  String get brotherErrorGeneric;

  /// No description provided for @labelFormatFull.
  ///
  /// In en, this message translates to:
  /// **'Code + text'**
  String get labelFormatFull;

  /// No description provided for @labelFormatCode.
  ///
  /// In en, this message translates to:
  /// **'Code only'**
  String get labelFormatCode;

  /// No description provided for @labelFormatMini.
  ///
  /// In en, this message translates to:
  /// **'Mini'**
  String get labelFormatMini;

  /// No description provided for @actionTakeOut.
  ///
  /// In en, this message translates to:
  /// **'Take out'**
  String get actionTakeOut;

  /// No description provided for @actionPutBack.
  ///
  /// In en, this message translates to:
  /// **'Put back'**
  String get actionPutBack;

  /// No description provided for @moveSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Move {name}'**
  String moveSheetTitle(String name);

  /// No description provided for @moveQuantity.
  ///
  /// In en, this message translates to:
  /// **'How many? ({max} available)'**
  String moveQuantity(int max);

  /// No description provided for @moveScanTarget.
  ///
  /// In en, this message translates to:
  /// **'Scan destination'**
  String get moveScanTarget;

  /// No description provided for @moveSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search cabinet or box'**
  String get moveSearchHint;

  /// No description provided for @moveCurrent.
  ///
  /// In en, this message translates to:
  /// **'This is where it is now'**
  String get moveCurrent;

  /// No description provided for @moveScanNoTarget.
  ///
  /// In en, this message translates to:
  /// **'The scanned code is not a possible destination.'**
  String get moveScanNoTarget;

  /// No description provided for @moveNoMatch.
  ///
  /// In en, this message translates to:
  /// **'No cabinet or box matches “{query}”.'**
  String moveNoMatch(String query);

  /// No description provided for @moveLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'The destinations could not be loaded.'**
  String get moveLoadFailed;

  /// No description provided for @movedTo.
  ///
  /// In en, this message translates to:
  /// **'{name} is now in {target}.'**
  String movedTo(String name, String target);

  /// No description provided for @movedLoose.
  ///
  /// In en, this message translates to:
  /// **'{name} now has no fixed place.'**
  String movedLoose(String name);

  /// No description provided for @moveFailed.
  ///
  /// In en, this message translates to:
  /// **'Moving did not work.'**
  String get moveFailed;

  /// No description provided for @moveFailedGeneric.
  ///
  /// In en, this message translates to:
  /// **'That did not work.'**
  String get moveFailedGeneric;

  /// No description provided for @switchHousehold.
  ///
  /// In en, this message translates to:
  /// **'Switch household'**
  String get switchHousehold;

  /// No description provided for @removalSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Take out {name}'**
  String removalSheetTitle(String name);

  /// No description provided for @removalAvailableAt.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 is in {place}.} other{{count} are in {place}.}}'**
  String removalAvailableAt(int count, String place);

  /// No description provided for @removalOf.
  ///
  /// In en, this message translates to:
  /// **'of {count}'**
  String removalOf(int count);

  /// No description provided for @removalAll.
  ///
  /// In en, this message translates to:
  /// **'All {count}'**
  String removalAll(int count);

  /// No description provided for @removalComesBack.
  ///
  /// In en, this message translates to:
  /// **'Comes back'**
  String get removalComesBack;

  /// No description provided for @removalIsGone.
  ///
  /// In en, this message translates to:
  /// **'Is gone'**
  String get removalIsGone;

  /// No description provided for @removalWhatHappened.
  ///
  /// In en, this message translates to:
  /// **'What happened to it?'**
  String get removalWhatHappened;

  /// No description provided for @reasonConsumed.
  ///
  /// In en, this message translates to:
  /// **'Used up'**
  String get reasonConsumed;

  /// No description provided for @reasonGifted.
  ///
  /// In en, this message translates to:
  /// **'Given away'**
  String get reasonGifted;

  /// No description provided for @reasonSold.
  ///
  /// In en, this message translates to:
  /// **'Sold'**
  String get reasonSold;

  /// No description provided for @reasonDisposed.
  ///
  /// In en, this message translates to:
  /// **'Disposed of'**
  String get reasonDisposed;

  /// No description provided for @reasonLost.
  ///
  /// In en, this message translates to:
  /// **'Lost'**
  String get reasonLost;

  /// No description provided for @removalToWhom.
  ///
  /// In en, this message translates to:
  /// **'To whom? (optional)'**
  String get removalToWhom;

  /// No description provided for @removalNoteOptional.
  ///
  /// In en, this message translates to:
  /// **'Note (optional)'**
  String get removalNoteOptional;

  /// No description provided for @removalConsequenceBack.
  ///
  /// In en, this message translates to:
  /// **'Afterwards: {inPlace} in place, {out} out. The stock stays at {total}.'**
  String removalConsequenceBack(int inPlace, int out, int total);

  /// No description provided for @removalConsequenceGone.
  ///
  /// In en, this message translates to:
  /// **'The stock goes from {from} to {to}. This will not show up under “Out”.'**
  String removalConsequenceGone(int from, int to);

  /// No description provided for @removalConsequenceLast.
  ///
  /// In en, this message translates to:
  /// **'These are the last pieces. The stock will be 0 afterwards.'**
  String get removalConsequenceLast;

  /// No description provided for @removalConfirmBack.
  ///
  /// In en, this message translates to:
  /// **'Take out {count}'**
  String removalConfirmBack(int count);

  /// No description provided for @removalConfirmGone.
  ///
  /// In en, this message translates to:
  /// **'Record {count} as “{reason}”'**
  String removalConfirmGone(int count, String reason);

  /// No description provided for @outSummary.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 thing is not in its place right now.} other{{count} things are not in their place right now.}}'**
  String outSummary(int count);

  /// No description provided for @outEmpty.
  ///
  /// In en, this message translates to:
  /// **'Everything is in its place.'**
  String get outEmpty;

  /// No description provided for @outGroupToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get outGroupToday;

  /// No description provided for @outGroupWeek.
  ///
  /// In en, this message translates to:
  /// **'This week'**
  String get outGroupWeek;

  /// No description provided for @outGroupMonth.
  ///
  /// In en, this message translates to:
  /// **'This month'**
  String get outGroupMonth;

  /// No description provided for @outGroupOlder.
  ///
  /// In en, this message translates to:
  /// **'More than 30 days'**
  String get outGroupOlder;

  /// No description provided for @outWholeBox.
  ///
  /// In en, this message translates to:
  /// **'whole box'**
  String get outWholeBox;

  /// No description provided for @outOfTotal.
  ///
  /// In en, this message translates to:
  /// **'{out} of {total}'**
  String outOfTotal(int out, int total);

  /// No description provided for @outPieces.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 piece} other{{count} pieces}}'**
  String outPieces(int count);

  /// No description provided for @outSinceToday.
  ///
  /// In en, this message translates to:
  /// **'since today'**
  String get outSinceToday;

  /// No description provided for @outSinceDays.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{since yesterday} other{for {days} days}}'**
  String outSinceDays(int days);

  /// No description provided for @outBelongsTo.
  ///
  /// In en, this message translates to:
  /// **'belongs in {place}'**
  String outBelongsTo(String place);

  /// No description provided for @outPutBack.
  ///
  /// In en, this message translates to:
  /// **'Put back'**
  String get outPutBack;

  /// No description provided for @homeSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get homeSearch;

  /// No description provided for @homeLooseBoxes.
  ///
  /// In en, this message translates to:
  /// **'Boxes without a fixed place'**
  String get homeLooseBoxes;

  /// No description provided for @homeLooseItems.
  ///
  /// In en, this message translates to:
  /// **'Items without a fixed place'**
  String get homeLooseItems;

  /// No description provided for @homeLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'The overview could not be loaded.'**
  String get homeLoadFailed;

  /// No description provided for @homeOutCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 thing out} other{{count} things out}}'**
  String homeOutCount(int count);

  /// No description provided for @homeOutMore.
  ///
  /// In en, this message translates to:
  /// **'{names} and {count} more'**
  String homeOutMore(String names, int count);

  /// No description provided for @fieldAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Add property'**
  String get fieldAddTitle;

  /// No description provided for @fieldFor.
  ///
  /// In en, this message translates to:
  /// **'for {name}'**
  String fieldFor(String name);

  /// No description provided for @fieldNew.
  ///
  /// In en, this message translates to:
  /// **'New property'**
  String get fieldNew;

  /// No description provided for @fieldName.
  ///
  /// In en, this message translates to:
  /// **'Name of the property'**
  String get fieldName;

  /// No description provided for @fieldKindText.
  ///
  /// In en, this message translates to:
  /// **'Text'**
  String get fieldKindText;

  /// No description provided for @fieldKindNumber.
  ///
  /// In en, this message translates to:
  /// **'Number'**
  String get fieldKindNumber;

  /// No description provided for @fieldKindDate.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get fieldKindDate;

  /// No description provided for @fieldKindBoolean.
  ///
  /// In en, this message translates to:
  /// **'Yes/No'**
  String get fieldKindBoolean;

  /// No description provided for @fieldIsExpiry.
  ///
  /// In en, this message translates to:
  /// **'This is an expiry date'**
  String get fieldIsExpiry;

  /// No description provided for @fieldValue.
  ///
  /// In en, this message translates to:
  /// **'Value'**
  String get fieldValue;

  /// No description provided for @fieldUnit.
  ///
  /// In en, this message translates to:
  /// **'Unit'**
  String get fieldUnit;

  /// No description provided for @fieldPickDate.
  ///
  /// In en, this message translates to:
  /// **'Choose {name}'**
  String fieldPickDate(String name);

  /// No description provided for @fieldAskForCategory.
  ///
  /// In en, this message translates to:
  /// **'Ask for this on every item in “{categories}”'**
  String fieldAskForCategory(String categories);

  /// No description provided for @fieldRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove property'**
  String get fieldRemove;

  /// No description provided for @fieldValueMissing.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid value.'**
  String get fieldValueMissing;

  /// No description provided for @fieldNameMissing.
  ///
  /// In en, this message translates to:
  /// **'Please enter a name.'**
  String get fieldNameMissing;

  /// No description provided for @fieldSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'The property could not be saved.'**
  String get fieldSaveFailed;

  /// No description provided for @fieldPresetExpiry.
  ///
  /// In en, this message translates to:
  /// **'Best before'**
  String get fieldPresetExpiry;

  /// No description provided for @fieldPresetVolume.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get fieldPresetVolume;

  /// No description provided for @fieldPresetWeight.
  ///
  /// In en, this message translates to:
  /// **'Weight'**
  String get fieldPresetWeight;

  /// No description provided for @fieldPresetSerial.
  ///
  /// In en, this message translates to:
  /// **'Serial number'**
  String get fieldPresetSerial;

  /// No description provided for @fieldsTitle.
  ///
  /// In en, this message translates to:
  /// **'Properties'**
  String get fieldsTitle;

  /// No description provided for @fieldsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No properties yet. Add a best-before date or a volume, for example.'**
  String get fieldsEmpty;

  /// No description provided for @fieldYes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get fieldYes;

  /// No description provided for @fieldNo.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get fieldNo;

  /// No description provided for @fieldSuggested.
  ///
  /// In en, this message translates to:
  /// **'add'**
  String get fieldSuggested;

  /// No description provided for @stockInPlace.
  ///
  /// In en, this message translates to:
  /// **'{inPlace} of {total} in place'**
  String stockInPlace(int inPlace, int total);

  /// No description provided for @stockEmpty.
  ///
  /// In en, this message translates to:
  /// **'Used up'**
  String get stockEmpty;

  /// No description provided for @stockRefill.
  ///
  /// In en, this message translates to:
  /// **'Refill'**
  String get stockRefill;

  /// No description provided for @stockOut.
  ///
  /// In en, this message translates to:
  /// **'Out'**
  String get stockOut;

  /// No description provided for @historyTitle.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get historyTitle;

  /// No description provided for @historyOutBack.
  ///
  /// In en, this message translates to:
  /// **'taken out, comes back'**
  String get historyOutBack;

  /// No description provided for @historyReturned.
  ///
  /// In en, this message translates to:
  /// **'put back'**
  String get historyReturned;

  /// No description provided for @historyGone.
  ///
  /// In en, this message translates to:
  /// **'taken out'**
  String get historyGone;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No movements yet.'**
  String get historyEmpty;

  /// No description provided for @expiringTitle.
  ///
  /// In en, this message translates to:
  /// **'Expires soon'**
  String get expiringTitle;

  /// No description provided for @expiresToday.
  ///
  /// In en, this message translates to:
  /// **'today'**
  String get expiresToday;

  /// No description provided for @expiresInDays.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{tomorrow} other{in {days} days}}'**
  String expiresInDays(int days);

  /// No description provided for @expiredDays.
  ///
  /// In en, this message translates to:
  /// **'{days, plural, =1{expired yesterday} other{expired {days} days ago}}'**
  String expiredDays(int days);

  /// No description provided for @outWriteOffHint.
  ///
  /// In en, this message translates to:
  /// **'Is it still coming back?'**
  String get outWriteOffHint;

  /// No description provided for @outWriteOff.
  ///
  /// In en, this message translates to:
  /// **'Record as gone'**
  String get outWriteOff;

  /// No description provided for @outWrittenOff.
  ///
  /// In en, this message translates to:
  /// **'{name} is recorded as gone.'**
  String outWrittenOff(String name);

  /// No description provided for @contentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Contents'**
  String get contentsTitle;

  /// No description provided for @contentsSummary.
  ///
  /// In en, this message translates to:
  /// **'{boxes, plural, =0{} =1{1 box · } other{{boxes} boxes · }}{items, plural, =1{1 item} other{{items} items}}'**
  String contentsSummary(int boxes, int items);

  /// No description provided for @contentsEmpty.
  ///
  /// In en, this message translates to:
  /// **'Nothing in here yet.'**
  String get contentsEmpty;

  /// No description provided for @contentsAdd.
  ///
  /// In en, this message translates to:
  /// **'Put something in'**
  String get contentsAdd;

  /// No description provided for @invitationsWaiting.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 invitation is waiting for you} other{{count} invitations are waiting for you}}'**
  String invitationsWaiting(int count);

  /// No description provided for @returnSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Put back {name}'**
  String returnSheetTitle(String name);

  /// No description provided for @returnTo.
  ///
  /// In en, this message translates to:
  /// **'Back to {place}'**
  String returnTo(String place);

  /// No description provided for @returnElsewhere.
  ///
  /// In en, this message translates to:
  /// **'Put it somewhere else'**
  String get returnElsewhere;

  /// No description provided for @returnConfirm.
  ///
  /// In en, this message translates to:
  /// **'Put back {count}'**
  String returnConfirm(int count);

  /// No description provided for @returnFailed.
  ///
  /// In en, this message translates to:
  /// **'Putting it back did not work.'**
  String get returnFailed;

  /// No description provided for @genericError.
  ///
  /// In en, this message translates to:
  /// **'That did not work. Please try again.'**
  String get genericError;

  /// No description provided for @photoTake.
  ///
  /// In en, this message translates to:
  /// **'Take photo'**
  String get photoTake;

  /// No description provided for @photoChoose.
  ///
  /// In en, this message translates to:
  /// **'Choose from gallery'**
  String get photoChoose;

  /// No description provided for @photoAdd.
  ///
  /// In en, this message translates to:
  /// **'Add photo'**
  String get photoAdd;

  /// No description provided for @photoDeleteTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete photo'**
  String get photoDeleteTitle;

  /// No description provided for @photoDeleteConfirm.
  ///
  /// In en, this message translates to:
  /// **'Do you really want to delete this photo?'**
  String get photoDeleteConfirm;

  /// No description provided for @photoUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'The photo could not be uploaded.'**
  String get photoUploadFailed;

  /// No description provided for @photoDeleteFailed.
  ///
  /// In en, this message translates to:
  /// **'The photo could not be deleted.'**
  String get photoDeleteFailed;

  /// No description provided for @quickAddTitle.
  ///
  /// In en, this message translates to:
  /// **'Put into {place}'**
  String quickAddTitle(String place);

  /// No description provided for @quickAddDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get quickAddDone;

  /// No description provided for @quickAddHint.
  ///
  /// In en, this message translates to:
  /// **'Name of the item'**
  String get quickAddHint;

  /// No description provided for @quickAddMore.
  ///
  /// In en, this message translates to:
  /// **'More details'**
  String get quickAddMore;

  /// No description provided for @quickAddItems.
  ///
  /// In en, this message translates to:
  /// **'Add items'**
  String get quickAddItems;

  /// No description provided for @quickAddTitleNoPlace.
  ///
  /// In en, this message translates to:
  /// **'New item'**
  String get quickAddTitleNoPlace;

  /// No description provided for @quickAddPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get quickAddPhoto;

  /// No description provided for @quickAddPhotos.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 photo} other{{count} photos}}'**
  String quickAddPhotos(int count);

  /// No description provided for @quickAddCategory.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get quickAddCategory;

  /// No description provided for @quickAddUntil.
  ///
  /// In en, this message translates to:
  /// **'until {date}'**
  String quickAddUntil(String date);

  /// No description provided for @quickAddNote.
  ///
  /// In en, this message translates to:
  /// **'Note'**
  String get quickAddNote;

  /// No description provided for @quickAddBarcode.
  ///
  /// In en, this message translates to:
  /// **'Product code'**
  String get quickAddBarcode;

  /// No description provided for @quickAddPlace.
  ///
  /// In en, this message translates to:
  /// **'Choose place'**
  String get quickAddPlace;

  /// No description provided for @quickAddExtrasFailed.
  ///
  /// In en, this message translates to:
  /// **'Added, but the photo or best-before date could not be saved.'**
  String get quickAddExtrasFailed;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
