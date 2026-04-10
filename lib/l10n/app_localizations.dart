import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_es.dart';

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
    Locale('en'),
    Locale('es'),
  ];

  /// No description provided for @appName.
  ///
  /// In en, this message translates to:
  /// **'Mychanic'**
  String get appName;

  /// No description provided for @welcome.
  ///
  /// In en, this message translates to:
  /// **'Welcome'**
  String get welcome;

  /// No description provided for @welcomeBack.
  ///
  /// In en, this message translates to:
  /// **'Welcome back'**
  String get welcomeBack;

  /// No description provided for @email.
  ///
  /// In en, this message translates to:
  /// **'Email'**
  String get email;

  /// No description provided for @password.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get password;

  /// No description provided for @confirmPassword.
  ///
  /// In en, this message translates to:
  /// **'Confirm Password'**
  String get confirmPassword;

  /// No description provided for @continueButton.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueButton;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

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

  /// No description provided for @home.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get home;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @about.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get about;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;

  /// No description provided for @error.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get error;

  /// No description provided for @success.
  ///
  /// In en, this message translates to:
  /// **'Success'**
  String get success;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @ok.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get ok;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @signIn.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signIn;

  /// No description provided for @signUp.
  ///
  /// In en, this message translates to:
  /// **'Sign Up'**
  String get signUp;

  /// No description provided for @logout.
  ///
  /// In en, this message translates to:
  /// **'Logout'**
  String get logout;

  /// No description provided for @login.
  ///
  /// In en, this message translates to:
  /// **'Login'**
  String get login;

  /// No description provided for @welcomeBackTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome Back'**
  String get welcomeBackTitle;

  /// No description provided for @signInToAccount.
  ///
  /// In en, this message translates to:
  /// **'Sign in to your mechanic shop account'**
  String get signInToAccount;

  /// No description provided for @emailAddress.
  ///
  /// In en, this message translates to:
  /// **'Email address'**
  String get emailAddress;

  /// No description provided for @enterEmailAddress.
  ///
  /// In en, this message translates to:
  /// **'Enter your email address'**
  String get enterEmailAddress;

  /// No description provided for @enterEmail.
  ///
  /// In en, this message translates to:
  /// **'Enter your email'**
  String get enterEmail;

  /// No description provided for @enterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get enterPassword;

  /// No description provided for @enterYourPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter your password'**
  String get enterYourPassword;

  /// No description provided for @rememberMe.
  ///
  /// In en, this message translates to:
  /// **'Remember me'**
  String get rememberMe;

  /// No description provided for @forgotPassword.
  ///
  /// In en, this message translates to:
  /// **'Forgot Password?'**
  String get forgotPassword;

  /// No description provided for @dontHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Don\'t have an account? '**
  String get dontHaveAccount;

  /// No description provided for @alreadyHaveAccount.
  ///
  /// In en, this message translates to:
  /// **'Already have an account? '**
  String get alreadyHaveAccount;

  /// No description provided for @resetPassword.
  ///
  /// In en, this message translates to:
  /// **'Reset Password'**
  String get resetPassword;

  /// No description provided for @sendResetCode.
  ///
  /// In en, this message translates to:
  /// **'Send Reset Code'**
  String get sendResetCode;

  /// No description provided for @verifyAndReset.
  ///
  /// In en, this message translates to:
  /// **'Verify & Reset Password'**
  String get verifyAndReset;

  /// No description provided for @enterVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Enter verification code'**
  String get enterVerificationCode;

  /// No description provided for @enterNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter new password'**
  String get enterNewPassword;

  /// No description provided for @newPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Enter new password (min. 6 characters)'**
  String get newPasswordHint;

  /// No description provided for @resetPasswordDesc.
  ///
  /// In en, this message translates to:
  /// **'Enter your email to receive a password reset code'**
  String get resetPasswordDesc;

  /// No description provided for @resetCodeSent.
  ///
  /// In en, this message translates to:
  /// **'Reset code sent! Check your email.'**
  String get resetCodeSent;

  /// No description provided for @passwordResetSuccess.
  ///
  /// In en, this message translates to:
  /// **'Password reset successfully! You can now sign in.'**
  String get passwordResetSuccess;

  /// No description provided for @invalidOrExpiredCode.
  ///
  /// In en, this message translates to:
  /// **'Invalid or expired code. Please try again.'**
  String get invalidOrExpiredCode;

  /// No description provided for @pleaseEnterEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter your email'**
  String get pleaseEnterEmail;

  /// No description provided for @pleaseEnterValidEmail.
  ///
  /// In en, this message translates to:
  /// **'Please enter a valid email'**
  String get pleaseEnterValidEmail;

  /// No description provided for @pleaseEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter your password'**
  String get pleaseEnterPassword;

  /// No description provided for @passwordMinLength.
  ///
  /// In en, this message translates to:
  /// **'Password must be at least 6 characters'**
  String get passwordMinLength;

  /// No description provided for @passwordsDoNotMatch.
  ///
  /// In en, this message translates to:
  /// **'Passwords do not match'**
  String get passwordsDoNotMatch;

  /// No description provided for @pleaseEnterCode.
  ///
  /// In en, this message translates to:
  /// **'Please enter the code'**
  String get pleaseEnterCode;

  /// No description provided for @pleaseEnterNewPassword.
  ///
  /// In en, this message translates to:
  /// **'Please enter a new password'**
  String get pleaseEnterNewPassword;

  /// No description provided for @pleaseFillAllFields.
  ///
  /// In en, this message translates to:
  /// **'Please fill in all required fields'**
  String get pleaseFillAllFields;

  /// No description provided for @verifyEmail.
  ///
  /// In en, this message translates to:
  /// **'Verify Email'**
  String get verifyEmail;

  /// No description provided for @emailVerification.
  ///
  /// In en, this message translates to:
  /// **'Email Verification'**
  String get emailVerification;

  /// No description provided for @verificationCodeSent.
  ///
  /// In en, this message translates to:
  /// **'We\'ve sent a 6-digit code to'**
  String get verificationCodeSent;

  /// No description provided for @enterVerificationCodeBelow.
  ///
  /// In en, this message translates to:
  /// **'Enter the code below to verify your email'**
  String get enterVerificationCodeBelow;

  /// No description provided for @enterSixDigitCode.
  ///
  /// In en, this message translates to:
  /// **'Enter 6-digit code'**
  String get enterSixDigitCode;

  /// No description provided for @verifyEmailButton.
  ///
  /// In en, this message translates to:
  /// **'Verify Email'**
  String get verifyEmailButton;

  /// No description provided for @resendCode.
  ///
  /// In en, this message translates to:
  /// **'Resend Code'**
  String get resendCode;

  /// No description provided for @resendCodeIn.
  ///
  /// In en, this message translates to:
  /// **'Resend code in {seconds}s'**
  String resendCodeIn(int seconds);

  /// No description provided for @didntReceiveCode.
  ///
  /// In en, this message translates to:
  /// **'Didn\'t receive the code?'**
  String get didntReceiveCode;

  /// No description provided for @enterComplete6DigitCode.
  ///
  /// In en, this message translates to:
  /// **'Please enter the complete 6-digit code'**
  String get enterComplete6DigitCode;

  /// No description provided for @emailVerifiedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Email verified successfully!'**
  String get emailVerifiedSuccess;

  /// No description provided for @invalidVerificationCode.
  ///
  /// In en, this message translates to:
  /// **'Invalid verification code'**
  String get invalidVerificationCode;

  /// No description provided for @verificationCodeSentSuccess.
  ///
  /// In en, this message translates to:
  /// **'Verification code sent! Check your email.'**
  String get verificationCodeSentSuccess;

  /// No description provided for @failedToResendCode.
  ///
  /// In en, this message translates to:
  /// **'Failed to resend code. Please try again.'**
  String get failedToResendCode;

  /// No description provided for @createAccount.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccount;

  /// No description provided for @inviteCode.
  ///
  /// In en, this message translates to:
  /// **'Invite Code'**
  String get inviteCode;

  /// No description provided for @enterInviteCode.
  ///
  /// In en, this message translates to:
  /// **'Enter your invite code'**
  String get enterInviteCode;

  /// No description provided for @validateCode.
  ///
  /// In en, this message translates to:
  /// **'Validate Code'**
  String get validateCode;

  /// No description provided for @inviteCodeRequired.
  ///
  /// In en, this message translates to:
  /// **'Invite code is required for sign up'**
  String get inviteCodeRequired;

  /// No description provided for @personalInformation.
  ///
  /// In en, this message translates to:
  /// **'Personal Information'**
  String get personalInformation;

  /// No description provided for @firstName.
  ///
  /// In en, this message translates to:
  /// **'First Name'**
  String get firstName;

  /// No description provided for @lastName.
  ///
  /// In en, this message translates to:
  /// **'Last Name'**
  String get lastName;

  /// No description provided for @enterFirstName.
  ///
  /// In en, this message translates to:
  /// **'Enter your first name'**
  String get enterFirstName;

  /// No description provided for @enterLastName.
  ///
  /// In en, this message translates to:
  /// **'Enter your last name'**
  String get enterLastName;

  /// No description provided for @shopInformation.
  ///
  /// In en, this message translates to:
  /// **'Shop Information'**
  String get shopInformation;

  /// No description provided for @shopName.
  ///
  /// In en, this message translates to:
  /// **'Shop Name'**
  String get shopName;

  /// No description provided for @shopCode.
  ///
  /// In en, this message translates to:
  /// **'Shop Code'**
  String get shopCode;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @city.
  ///
  /// In en, this message translates to:
  /// **'City'**
  String get city;

  /// No description provided for @state.
  ///
  /// In en, this message translates to:
  /// **'State'**
  String get state;

  /// No description provided for @zipCode.
  ///
  /// In en, this message translates to:
  /// **'ZIP Code'**
  String get zipCode;

  /// No description provided for @country.
  ///
  /// In en, this message translates to:
  /// **'Country'**
  String get country;

  /// No description provided for @phoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Phone Number'**
  String get phoneNumber;

  /// No description provided for @enterShopName.
  ///
  /// In en, this message translates to:
  /// **'Enter shop name'**
  String get enterShopName;

  /// No description provided for @enterAddress.
  ///
  /// In en, this message translates to:
  /// **'Enter street address'**
  String get enterAddress;

  /// No description provided for @enterCity.
  ///
  /// In en, this message translates to:
  /// **'Enter city'**
  String get enterCity;

  /// No description provided for @enterState.
  ///
  /// In en, this message translates to:
  /// **'Enter state'**
  String get enterState;

  /// No description provided for @enterZipCode.
  ///
  /// In en, this message translates to:
  /// **'Enter ZIP code'**
  String get enterZipCode;

  /// No description provided for @enterPhoneNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter phone number'**
  String get enterPhoneNumber;

  /// No description provided for @optional.
  ///
  /// In en, this message translates to:
  /// **'Optional'**
  String get optional;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @back.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get back;

  /// No description provided for @createAccountButton.
  ///
  /// In en, this message translates to:
  /// **'Create Account'**
  String get createAccountButton;

  /// No description provided for @welcomeBackUser.
  ///
  /// In en, this message translates to:
  /// **'Welcome back,'**
  String get welcomeBackUser;

  /// No description provided for @startNewDiagnostic.
  ///
  /// In en, this message translates to:
  /// **'Start New Diagnostic'**
  String get startNewDiagnostic;

  /// No description provided for @inProgressSessions.
  ///
  /// In en, this message translates to:
  /// **'In-progress Sessions'**
  String get inProgressSessions;

  /// No description provided for @viewAll.
  ///
  /// In en, this message translates to:
  /// **'View All'**
  String get viewAll;

  /// No description provided for @noSessionsYet.
  ///
  /// In en, this message translates to:
  /// **'No sessions yet'**
  String get noSessionsYet;

  /// No description provided for @startNewDiagnosticToGetGoing.
  ///
  /// In en, this message translates to:
  /// **'Start a new diagnostic to get going'**
  String get startNewDiagnosticToGetGoing;

  /// No description provided for @quickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick Actions'**
  String get quickActions;

  /// No description provided for @sessionHistory.
  ///
  /// In en, this message translates to:
  /// **'Session History'**
  String get sessionHistory;

  /// No description provided for @viewAllPastDiagnostics.
  ///
  /// In en, this message translates to:
  /// **'View all past diagnostics'**
  String get viewAllPastDiagnostics;

  /// No description provided for @sendFeedback.
  ///
  /// In en, this message translates to:
  /// **'Send Feedback'**
  String get sendFeedback;

  /// No description provided for @helpUsImprove.
  ///
  /// In en, this message translates to:
  /// **'Help us improve Mychanic'**
  String get helpUsImprove;

  /// No description provided for @recentSessions.
  ///
  /// In en, this message translates to:
  /// **'Recent Sessions'**
  String get recentSessions;

  /// No description provided for @total.
  ///
  /// In en, this message translates to:
  /// **'Total'**
  String get total;

  /// No description provided for @complete.
  ///
  /// In en, this message translates to:
  /// **'Complete'**
  String get complete;

  /// No description provided for @rate.
  ///
  /// In en, this message translates to:
  /// **'Rate'**
  String get rate;

  /// No description provided for @couldNotOpenFeedbackForm.
  ///
  /// In en, this message translates to:
  /// **'Could not open the feedback form'**
  String get couldNotOpenFeedbackForm;

  /// No description provided for @errorOpeningForm.
  ///
  /// In en, this message translates to:
  /// **'Error opening form: {error}'**
  String errorOpeningForm(String error);

  /// No description provided for @aboutMychanic.
  ///
  /// In en, this message translates to:
  /// **'About Mychanic'**
  String get aboutMychanic;

  /// No description provided for @version.
  ///
  /// In en, this message translates to:
  /// **'Version 1.0.0'**
  String get version;

  /// No description provided for @aiPoweredDiagnostic.
  ///
  /// In en, this message translates to:
  /// **'AI-powered automotive diagnostic assistant'**
  String get aiPoweredDiagnostic;

  /// No description provided for @copyright.
  ///
  /// In en, this message translates to:
  /// **'© 2024 Mychanic'**
  String get copyright;

  /// No description provided for @appVersion.
  ///
  /// In en, this message translates to:
  /// **'Mychanic v1.0.0'**
  String get appVersion;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @selectLanguage.
  ///
  /// In en, this message translates to:
  /// **'Select Language'**
  String get selectLanguage;

  /// No description provided for @english.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get english;

  /// No description provided for @spanish.
  ///
  /// In en, this message translates to:
  /// **'Español'**
  String get spanish;

  /// No description provided for @deleteChatSession.
  ///
  /// In en, this message translates to:
  /// **'Delete Chat Session'**
  String get deleteChatSession;

  /// No description provided for @deleteSessionConfirmation.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete \"{title}\"? This action cannot be undone.'**
  String deleteSessionConfirmation(String title);

  /// No description provided for @chatSessionDeleted.
  ///
  /// In en, this message translates to:
  /// **'Chat session deleted'**
  String get chatSessionDeleted;

  /// No description provided for @failedToDeleteSession.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete session'**
  String get failedToDeleteSession;

  /// No description provided for @vehicleInformation.
  ///
  /// In en, this message translates to:
  /// **'Vehicle Information'**
  String get vehicleInformation;

  /// No description provided for @manualEntry.
  ///
  /// In en, this message translates to:
  /// **'Manual Entry'**
  String get manualEntry;

  /// No description provided for @enterVehicleDetails.
  ///
  /// In en, this message translates to:
  /// **'Enter Vehicle Details'**
  String get enterVehicleDetails;

  /// No description provided for @startByEnteringVin.
  ///
  /// In en, this message translates to:
  /// **'Start by entering the VIN to automatically identify the vehicle'**
  String get startByEnteringVin;

  /// No description provided for @vehicleIdentificationNumber.
  ///
  /// In en, this message translates to:
  /// **'Vehicle Identification Number (VIN)'**
  String get vehicleIdentificationNumber;

  /// No description provided for @enter17CharacterVin.
  ///
  /// In en, this message translates to:
  /// **'Enter 17-character VIN'**
  String get enter17CharacterVin;

  /// No description provided for @scanVin.
  ///
  /// In en, this message translates to:
  /// **'Scan VIN'**
  String get scanVin;

  /// No description provided for @rescanVin.
  ///
  /// In en, this message translates to:
  /// **'Rescan VIN'**
  String get rescanVin;

  /// No description provided for @continueToDtcEntry.
  ///
  /// In en, this message translates to:
  /// **'Continue to DTC Entry'**
  String get continueToDtcEntry;

  /// No description provided for @tryVinEntry.
  ///
  /// In en, this message translates to:
  /// **'Try VIN Entry'**
  String get tryVinEntry;

  /// No description provided for @manuallyEnterVehicleInfo.
  ///
  /// In en, this message translates to:
  /// **'Manually Enter Vehicle Information'**
  String get manuallyEnterVehicleInfo;

  /// No description provided for @lookingUpVehicleInfo.
  ///
  /// In en, this message translates to:
  /// **'Looking up vehicle information...'**
  String get lookingUpVehicleInfo;

  /// No description provided for @vehicleIdentifiedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Vehicle identified successfully'**
  String get vehicleIdentifiedSuccess;

  /// No description provided for @unableToIdentifyVehicle.
  ///
  /// In en, this message translates to:
  /// **'Unable to identify vehicle - try manual entry'**
  String get unableToIdentifyVehicle;

  /// No description provided for @continueTypingVin.
  ///
  /// In en, this message translates to:
  /// **'Continue typing VIN...'**
  String get continueTypingVin;

  /// No description provided for @invalidVinFormat.
  ///
  /// In en, this message translates to:
  /// **'Invalid VIN format'**
  String get invalidVinFormat;

  /// No description provided for @vehicleIdentified.
  ///
  /// In en, this message translates to:
  /// **'Vehicle Identified'**
  String get vehicleIdentified;

  /// No description provided for @year.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get year;

  /// No description provided for @make.
  ///
  /// In en, this message translates to:
  /// **'Make'**
  String get make;

  /// No description provided for @model.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get model;

  /// No description provided for @engine.
  ///
  /// In en, this message translates to:
  /// **'Engine'**
  String get engine;

  /// No description provided for @vin.
  ///
  /// In en, this message translates to:
  /// **'VIN'**
  String get vin;

  /// No description provided for @unknown.
  ///
  /// In en, this message translates to:
  /// **'Unknown'**
  String get unknown;

  /// No description provided for @manualVehicleEntry.
  ///
  /// In en, this message translates to:
  /// **'Manual Vehicle Entry'**
  String get manualVehicleEntry;

  /// No description provided for @yearHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., 2020'**
  String get yearHint;

  /// No description provided for @makeHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., Honda, Toyota, Ford'**
  String get makeHint;

  /// No description provided for @modelHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., Civic, Camry, F-150'**
  String get modelHint;

  /// No description provided for @vehicleDiagnosis.
  ///
  /// In en, this message translates to:
  /// **'Vehicle Diagnosis'**
  String get vehicleDiagnosis;

  /// No description provided for @diagnosticTroubleCodes.
  ///
  /// In en, this message translates to:
  /// **'Diagnostic Trouble Codes (DTC)'**
  String get diagnosticTroubleCodes;

  /// No description provided for @enterDtcCodes.
  ///
  /// In en, this message translates to:
  /// **'Enter the DTC codes shown on your scanner, separated by commas'**
  String get enterDtcCodes;

  /// No description provided for @dtcCodesLabel.
  ///
  /// In en, this message translates to:
  /// **'DTC Codes'**
  String get dtcCodesLabel;

  /// No description provided for @dtcCodesHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., P0301, P0420, B0001'**
  String get dtcCodesHint;

  /// No description provided for @dtcCodesHelper.
  ///
  /// In en, this message translates to:
  /// **'Format: Letter + 4 digits (P0301, B0001, etc.)'**
  String get dtcCodesHelper;

  /// No description provided for @symptomsDescription.
  ///
  /// In en, this message translates to:
  /// **'Symptoms / Additional Info'**
  String get symptomsDescription;

  /// No description provided for @describeSymptomsPrompt.
  ///
  /// In en, this message translates to:
  /// **'Describe what symptoms you\'re experiencing with the vehicle'**
  String get describeSymptomsPrompt;

  /// No description provided for @symptomsLabel.
  ///
  /// In en, this message translates to:
  /// **'Symptoms / Additional Info'**
  String get symptomsLabel;

  /// No description provided for @symptomsHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., Engine rough idle, check engine light, poor acceleration, any additional context...'**
  String get symptomsHint;

  /// No description provided for @describeSymptoms.
  ///
  /// In en, this message translates to:
  /// **'Please describe the symptoms you\'re experiencing'**
  String get describeSymptoms;

  /// No description provided for @generateDiagnosis.
  ///
  /// In en, this message translates to:
  /// **'Generate Diagnosis'**
  String get generateDiagnosis;

  /// No description provided for @clearAll.
  ///
  /// In en, this message translates to:
  /// **'Clear All'**
  String get clearAll;

  /// No description provided for @completeFollowing.
  ///
  /// In en, this message translates to:
  /// **'Complete the following to continue:'**
  String get completeFollowing;

  /// No description provided for @enterValidDtcCodes.
  ///
  /// In en, this message translates to:
  /// **'Enter valid DTC codes (optional)'**
  String get enterValidDtcCodes;

  /// No description provided for @describeSymptomsCaps.
  ///
  /// In en, this message translates to:
  /// **'Describe symptoms'**
  String get describeSymptomsCaps;

  /// No description provided for @fixInvalidDtcCodes.
  ///
  /// In en, this message translates to:
  /// **'Fix invalid DTC codes'**
  String get fixInvalidDtcCodes;

  /// No description provided for @dtcAnalysis.
  ///
  /// In en, this message translates to:
  /// **'DTC Analysis'**
  String get dtcAnalysis;

  /// No description provided for @invalidFormatDtc.
  ///
  /// In en, this message translates to:
  /// **'Invalid format - should be Letter + 4 digits'**
  String get invalidFormatDtc;

  /// No description provided for @engineRoughIdle.
  ///
  /// In en, this message translates to:
  /// **'Engine rough idle'**
  String get engineRoughIdle;

  /// No description provided for @poorAcceleration.
  ///
  /// In en, this message translates to:
  /// **'Poor acceleration'**
  String get poorAcceleration;

  /// No description provided for @checkEngineLight.
  ///
  /// In en, this message translates to:
  /// **'Check engine light'**
  String get checkEngineLight;

  /// No description provided for @hardStarting.
  ///
  /// In en, this message translates to:
  /// **'Hard starting'**
  String get hardStarting;

  /// No description provided for @unusualNoises.
  ///
  /// In en, this message translates to:
  /// **'Unusual noises'**
  String get unusualNoises;

  /// No description provided for @scanVinTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan VIN'**
  String get scanVinTitle;

  /// No description provided for @takePhotoOrSelect.
  ///
  /// In en, this message translates to:
  /// **'Take a photo or select from your library'**
  String get takePhotoOrSelect;

  /// No description provided for @vehicleIdentifiedLabel.
  ///
  /// In en, this message translates to:
  /// **'Vehicle Identified:'**
  String get vehicleIdentifiedLabel;

  /// No description provided for @decodingVin.
  ///
  /// In en, this message translates to:
  /// **'Decoding VIN...'**
  String get decodingVin;

  /// No description provided for @tipsForBestResults.
  ///
  /// In en, this message translates to:
  /// **'Tips for Best Results:'**
  String get tipsForBestResults;

  /// No description provided for @tipFillFrame.
  ///
  /// In en, this message translates to:
  /// **'Fill frame with VIN label/sticker'**
  String get tipFillFrame;

  /// No description provided for @tipWorksInLighting.
  ///
  /// In en, this message translates to:
  /// **'Works in bright or dim lighting'**
  String get tipWorksInLighting;

  /// No description provided for @tipOkIfAngled.
  ///
  /// In en, this message translates to:
  /// **'OK if slightly angled or dirty'**
  String get tipOkIfAngled;

  /// No description provided for @orEnterCodeManually.
  ///
  /// In en, this message translates to:
  /// **'Or enter code manually...'**
  String get orEnterCodeManually;

  /// No description provided for @confirm.
  ///
  /// In en, this message translates to:
  /// **'Confirm'**
  String get confirm;

  /// No description provided for @sessionComplete.
  ///
  /// In en, this message translates to:
  /// **'Session Complete?'**
  String get sessionComplete;

  /// No description provided for @sessionCompleted.
  ///
  /// In en, this message translates to:
  /// **'Session Completed'**
  String get sessionCompleted;

  /// No description provided for @howWasDiagnosticExperience.
  ///
  /// In en, this message translates to:
  /// **'How was your diagnostic experience?'**
  String get howWasDiagnosticExperience;

  /// No description provided for @reviewYourFeedbackBelow.
  ///
  /// In en, this message translates to:
  /// **'Review your feedback below'**
  String get reviewYourFeedbackBelow;

  /// No description provided for @messages.
  ///
  /// In en, this message translates to:
  /// **'Messages'**
  String get messages;

  /// No description provided for @stepsRated.
  ///
  /// In en, this message translates to:
  /// **'Steps Rated'**
  String get stepsRated;

  /// No description provided for @overallExperience.
  ///
  /// In en, this message translates to:
  /// **'Overall Experience'**
  String get overallExperience;

  /// No description provided for @extremelyHelpful.
  ///
  /// In en, this message translates to:
  /// **'Extremely Helpful'**
  String get extremelyHelpful;

  /// No description provided for @veryHelpful.
  ///
  /// In en, this message translates to:
  /// **'Very Helpful'**
  String get veryHelpful;

  /// No description provided for @somewhatHelpful.
  ///
  /// In en, this message translates to:
  /// **'Somewhat Helpful'**
  String get somewhatHelpful;

  /// No description provided for @notVeryHelpful.
  ///
  /// In en, this message translates to:
  /// **'Not Very Helpful'**
  String get notVeryHelpful;

  /// No description provided for @notHelpfulAtAll.
  ///
  /// In en, this message translates to:
  /// **'Not Helpful At All'**
  String get notHelpfulAtAll;

  /// No description provided for @additionalFeedbackOptional.
  ///
  /// In en, this message translates to:
  /// **'Additional feedback (optional)'**
  String get additionalFeedbackOptional;

  /// No description provided for @completeSession.
  ///
  /// In en, this message translates to:
  /// **'Complete Session'**
  String get completeSession;

  /// No description provided for @backToHome.
  ///
  /// In en, this message translates to:
  /// **'Back to Home'**
  String get backToHome;

  /// No description provided for @vehicleAndDiagnosticInfo.
  ///
  /// In en, this message translates to:
  /// **'Vehicle & Diagnostic Info'**
  String get vehicleAndDiagnosticInfo;

  /// No description provided for @vehicleInformationTitle.
  ///
  /// In en, this message translates to:
  /// **'Vehicle Information'**
  String get vehicleInformationTitle;

  /// No description provided for @diagnosticInformationTitle.
  ///
  /// In en, this message translates to:
  /// **'Diagnostic Information'**
  String get diagnosticInformationTitle;

  /// No description provided for @vinOptional.
  ///
  /// In en, this message translates to:
  /// **'VIN (optional)'**
  String get vinOptional;

  /// No description provided for @yearPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Year (e.g., 2022)'**
  String get yearPlaceholder;

  /// No description provided for @makePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Make (e.g., Honda)'**
  String get makePlaceholder;

  /// No description provided for @modelPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Model (e.g., CR-V)'**
  String get modelPlaceholder;

  /// No description provided for @enginePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Engine (e.g., 2.0L 4-Cyl)'**
  String get enginePlaceholder;

  /// No description provided for @mileagePlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Mileage (e.g., 45000)'**
  String get mileagePlaceholder;

  /// No description provided for @dtcCodesPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'DTC Codes (e.g., P0420, P0171)'**
  String get dtcCodesPlaceholder;

  /// No description provided for @symptomsPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Symptoms (e.g., Check engine light)'**
  String get symptomsPlaceholder;

  /// No description provided for @done.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get done;

  /// No description provided for @whatAreWeWorkingOn.
  ///
  /// In en, this message translates to:
  /// **'What are we working on?'**
  String get whatAreWeWorkingOn;

  /// No description provided for @describeYourCarProblem.
  ///
  /// In en, this message translates to:
  /// **'Describe your car problem...'**
  String get describeYourCarProblem;

  /// No description provided for @examples.
  ///
  /// In en, this message translates to:
  /// **'Examples:'**
  String get examples;

  /// No description provided for @carWontStart.
  ///
  /// In en, this message translates to:
  /// **'Car won\'t start'**
  String get carWontStart;

  /// No description provided for @checkEngineLightIsOn.
  ///
  /// In en, this message translates to:
  /// **'Check engine light is on'**
  String get checkEngineLightIsOn;

  /// No description provided for @strangeNoiseWhenBraking.
  ///
  /// In en, this message translates to:
  /// **'Strange noise when braking'**
  String get strangeNoiseWhenBraking;

  /// No description provided for @airConditioningNotWorking.
  ///
  /// In en, this message translates to:
  /// **'Air conditioning not working'**
  String get airConditioningNotWorking;

  /// No description provided for @typeYourMessage.
  ///
  /// In en, this message translates to:
  /// **'Type your message...'**
  String get typeYourMessage;

  /// No description provided for @send.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get send;

  /// No description provided for @askMeAnything.
  ///
  /// In en, this message translates to:
  /// **'Ask me anything about your vehicle diagnosis...'**
  String get askMeAnything;

  /// No description provided for @startConversation.
  ///
  /// In en, this message translates to:
  /// **'Start a conversation'**
  String get startConversation;

  /// No description provided for @endSession.
  ///
  /// In en, this message translates to:
  /// **'End Session'**
  String get endSession;

  /// No description provided for @shareSession.
  ///
  /// In en, this message translates to:
  /// **'Share Session'**
  String get shareSession;

  /// No description provided for @exportSession.
  ///
  /// In en, this message translates to:
  /// **'Export Session'**
  String get exportSession;

  /// No description provided for @newChat.
  ///
  /// In en, this message translates to:
  /// **'New Chat'**
  String get newChat;

  /// No description provided for @allSessions.
  ///
  /// In en, this message translates to:
  /// **'All Sessions'**
  String get allSessions;

  /// No description provided for @completedSessions.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completedSessions;

  /// No description provided for @inProgress.
  ///
  /// In en, this message translates to:
  /// **'In Progress'**
  String get inProgress;

  /// No description provided for @searchSessions.
  ///
  /// In en, this message translates to:
  /// **'Search sessions...'**
  String get searchSessions;

  /// No description provided for @filterByStatus.
  ///
  /// In en, this message translates to:
  /// **'Filter by status'**
  String get filterByStatus;

  /// No description provided for @noSessionsFound.
  ///
  /// In en, this message translates to:
  /// **'No sessions found'**
  String get noSessionsFound;

  /// No description provided for @createFirstSession.
  ///
  /// In en, this message translates to:
  /// **'Create your first diagnostic session to get started'**
  String get createFirstSession;

  /// No description provided for @justNow.
  ///
  /// In en, this message translates to:
  /// **'Just now'**
  String get justNow;

  /// No description provided for @minutesAgo.
  ///
  /// In en, this message translates to:
  /// **'{minutes}m ago'**
  String minutesAgo(int minutes);

  /// No description provided for @hoursAgo.
  ///
  /// In en, this message translates to:
  /// **'{hours}h ago'**
  String hoursAgo(int hours);

  /// No description provided for @daysAgo.
  ///
  /// In en, this message translates to:
  /// **'{days}d ago'**
  String daysAgo(int days);

  /// No description provided for @noVehicleInfo.
  ///
  /// In en, this message translates to:
  /// **'No vehicle info'**
  String get noVehicleInfo;

  /// No description provided for @vehicle.
  ///
  /// In en, this message translates to:
  /// **'Vehicle'**
  String get vehicle;

  /// No description provided for @sessionNotFound.
  ///
  /// In en, this message translates to:
  /// **'Session Not Found'**
  String get sessionNotFound;

  /// No description provided for @sessionOverview.
  ///
  /// In en, this message translates to:
  /// **'Session Overview'**
  String get sessionOverview;

  /// No description provided for @status.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get status;

  /// No description provided for @progress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get progress;

  /// No description provided for @stepsProgress.
  ///
  /// In en, this message translates to:
  /// **'{completed}/{total} steps'**
  String stepsProgress(int completed, int total);

  /// No description provided for @created.
  ///
  /// In en, this message translates to:
  /// **'Created'**
  String get created;

  /// No description provided for @syncStatus.
  ///
  /// In en, this message translates to:
  /// **'Sync Status'**
  String get syncStatus;

  /// No description provided for @localOnly.
  ///
  /// In en, this message translates to:
  /// **'Local Only'**
  String get localOnly;

  /// No description provided for @pendingSync.
  ///
  /// In en, this message translates to:
  /// **'Pending Sync'**
  String get pendingSync;

  /// No description provided for @synced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get synced;

  /// No description provided for @syncError.
  ///
  /// In en, this message translates to:
  /// **'Sync Error'**
  String get syncError;

  /// No description provided for @completed.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get completed;

  /// No description provided for @cancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get cancelled;

  /// No description provided for @diagnosticTroubleCodesLabel.
  ///
  /// In en, this message translates to:
  /// **'Diagnostic Trouble Codes'**
  String get diagnosticTroubleCodesLabel;

  /// No description provided for @symptomsReported.
  ///
  /// In en, this message translates to:
  /// **'Symptoms Reported'**
  String get symptomsReported;

  /// No description provided for @diagnosticSteps.
  ///
  /// In en, this message translates to:
  /// **'Diagnostic Steps'**
  String get diagnosticSteps;

  /// No description provided for @expectedResult.
  ///
  /// In en, this message translates to:
  /// **'Expected result: {result}'**
  String expectedResult(String result);

  /// No description provided for @notes.
  ///
  /// In en, this message translates to:
  /// **'Notes: {notes}'**
  String notes(String notes);

  /// No description provided for @finalNotes.
  ///
  /// In en, this message translates to:
  /// **'Final Notes'**
  String get finalNotes;

  /// No description provided for @viewFullChat.
  ///
  /// In en, this message translates to:
  /// **'View Full Chat'**
  String get viewFullChat;

  /// No description provided for @chatHistory.
  ///
  /// In en, this message translates to:
  /// **'Chat History'**
  String get chatHistory;

  /// No description provided for @messagesCount.
  ///
  /// In en, this message translates to:
  /// **'{count} messages'**
  String messagesCount(int count);

  /// No description provided for @sessionReview.
  ///
  /// In en, this message translates to:
  /// **'Session Review'**
  String get sessionReview;

  /// No description provided for @overallRating.
  ///
  /// In en, this message translates to:
  /// **'Overall Rating: {rating}'**
  String overallRating(String rating);

  /// No description provided for @feedback.
  ///
  /// In en, this message translates to:
  /// **'Feedback:'**
  String get feedback;

  /// No description provided for @noRating.
  ///
  /// In en, this message translates to:
  /// **'No rating'**
  String get noRating;

  /// No description provided for @pending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get pending;

  /// No description provided for @passed.
  ///
  /// In en, this message translates to:
  /// **'Passed'**
  String get passed;

  /// No description provided for @failed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get failed;

  /// No description provided for @skipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get skipped;

  /// No description provided for @diagnosisSummary.
  ///
  /// In en, this message translates to:
  /// **'Diagnosis Summary'**
  String get diagnosisSummary;

  /// No description provided for @diagnosticSummaryScreen.
  ///
  /// In en, this message translates to:
  /// **'Diagnostic Summary Screen'**
  String get diagnosticSummaryScreen;

  /// No description provided for @comingInStep8.
  ///
  /// In en, this message translates to:
  /// **'Coming in Step 8'**
  String get comingInStep8;

  /// No description provided for @visualInspection.
  ///
  /// In en, this message translates to:
  /// **'Visual Inspection'**
  String get visualInspection;

  /// No description provided for @visualInspectionDesc.
  ///
  /// In en, this message translates to:
  /// **'Perform a visual inspection of the engine bay, looking for obvious signs of damage, loose connections, or fluid leaks.'**
  String get visualInspectionDesc;

  /// No description provided for @expectedResultVisual.
  ///
  /// In en, this message translates to:
  /// **'No visible damage or loose connections found'**
  String get expectedResultVisual;

  /// No description provided for @ensureEngineCool.
  ///
  /// In en, this message translates to:
  /// **'Ensure engine is cool before inspection'**
  String get ensureEngineCool;

  /// No description provided for @estimatedTime5to10.
  ///
  /// In en, this message translates to:
  /// **'5-10 minutes'**
  String get estimatedTime5to10;

  /// No description provided for @checkSparkPlugs.
  ///
  /// In en, this message translates to:
  /// **'Check Spark Plugs'**
  String get checkSparkPlugs;

  /// No description provided for @checkSparkPlugsDesc.
  ///
  /// In en, this message translates to:
  /// **'Remove and inspect spark plugs for wear, fouling, or damage. Check gap and condition.'**
  String get checkSparkPlugsDesc;

  /// No description provided for @sparkPlugsClean.
  ///
  /// In en, this message translates to:
  /// **'Spark plugs are clean, properly gapped, and in good condition'**
  String get sparkPlugsClean;

  /// No description provided for @engineMustBeCool.
  ///
  /// In en, this message translates to:
  /// **'Engine must be cool. Remove one plug at a time to avoid mixing up firing order.'**
  String get engineMustBeCool;

  /// No description provided for @crossThreadingRisk.
  ///
  /// In en, this message translates to:
  /// **'Cross-threading risk when reinstalling'**
  String get crossThreadingRisk;

  /// No description provided for @estimatedTime15to20.
  ///
  /// In en, this message translates to:
  /// **'15-20 minutes'**
  String get estimatedTime15to20;

  /// No description provided for @testIgnitionCoils.
  ///
  /// In en, this message translates to:
  /// **'Test Ignition Coils'**
  String get testIgnitionCoils;

  /// No description provided for @testIgnitionCoilsDesc.
  ///
  /// In en, this message translates to:
  /// **'Test the resistance of ignition coils and check for proper operation. Look for cracks or burn marks.'**
  String get testIgnitionCoilsDesc;

  /// No description provided for @coilsWithinSpec.
  ///
  /// In en, this message translates to:
  /// **'Ignition coils test within manufacturer specifications'**
  String get coilsWithinSpec;

  /// No description provided for @disconnectBattery.
  ///
  /// In en, this message translates to:
  /// **'Disconnect battery before testing electrical components'**
  String get disconnectBattery;

  /// No description provided for @estimatedTime10to15.
  ///
  /// In en, this message translates to:
  /// **'10-15 minutes'**
  String get estimatedTime10to15;

  /// No description provided for @checkFuelSystem.
  ///
  /// In en, this message translates to:
  /// **'Check Fuel System'**
  String get checkFuelSystem;

  /// No description provided for @checkFuelSystemDesc.
  ///
  /// In en, this message translates to:
  /// **'Inspect fuel injectors, fuel pressure, and fuel quality. Check for proper spray pattern.'**
  String get checkFuelSystemDesc;

  /// No description provided for @fuelPressureWithinSpec.
  ///
  /// In en, this message translates to:
  /// **'Fuel pressure within specification, injectors spraying properly'**
  String get fuelPressureWithinSpec;

  /// No description provided for @beCarefulAroundFuel.
  ///
  /// In en, this message translates to:
  /// **'Be extremely careful around fuel - no smoking or open flames'**
  String get beCarefulAroundFuel;

  /// No description provided for @fuelUnderPressure.
  ///
  /// In en, this message translates to:
  /// **'Fuel under pressure - wear safety glasses'**
  String get fuelUnderPressure;

  /// No description provided for @homeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get homeTooltip;

  /// No description provided for @settingsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTooltip;

  /// No description provided for @scanVinTooltip.
  ///
  /// In en, this message translates to:
  /// **'Scan VIN'**
  String get scanVinTooltip;

  /// No description provided for @sessionDeleted.
  ///
  /// In en, this message translates to:
  /// **'Session deleted'**
  String get sessionDeleted;

  /// No description provided for @sessionDeletedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Chat session deleted'**
  String get sessionDeletedSuccess;

  /// No description provided for @failedToDelete.
  ///
  /// In en, this message translates to:
  /// **'Failed to delete'**
  String get failedToDelete;

  /// No description provided for @errorOccurred.
  ///
  /// In en, this message translates to:
  /// **'An error occurred'**
  String get errorOccurred;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Please try again'**
  String get tryAgain;

  /// No description provided for @savedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Saved successfully'**
  String get savedSuccessfully;

  /// No description provided for @sendingMessage.
  ///
  /// In en, this message translates to:
  /// **'Sending message...'**
  String get sendingMessage;

  /// No description provided for @attachImage.
  ///
  /// In en, this message translates to:
  /// **'Attach Image'**
  String get attachImage;

  /// No description provided for @takePhoto.
  ///
  /// In en, this message translates to:
  /// **'Take Photo'**
  String get takePhoto;

  /// No description provided for @chooseFromGallery.
  ///
  /// In en, this message translates to:
  /// **'Choose from Gallery'**
  String get chooseFromGallery;

  /// No description provided for @maximumImagesPerMessage.
  ///
  /// In en, this message translates to:
  /// **'Maximum 10 images per message'**
  String get maximumImagesPerMessage;

  /// No description provided for @canAddMoreImages.
  ///
  /// In en, this message translates to:
  /// **'Can only add {count} more images (max 10)'**
  String canAddMoreImages(int count);

  /// No description provided for @failedToPickImage.
  ///
  /// In en, this message translates to:
  /// **'Failed to pick image'**
  String get failedToPickImage;

  /// No description provided for @errorLoadingSession.
  ///
  /// In en, this message translates to:
  /// **'Error loading session: {error}'**
  String errorLoadingSession(String error);

  /// No description provided for @markedAsHelpful.
  ///
  /// In en, this message translates to:
  /// **'Marked as: Helpful'**
  String get markedAsHelpful;

  /// No description provided for @markedAsNotHelpful.
  ///
  /// In en, this message translates to:
  /// **'Marked as: Not helpful'**
  String get markedAsNotHelpful;

  /// No description provided for @markedAsNA.
  ///
  /// In en, this message translates to:
  /// **'Marked as: N/A'**
  String get markedAsNA;

  /// No description provided for @vehicleInfoRemoved.
  ///
  /// In en, this message translates to:
  /// **'Vehicle info removed'**
  String get vehicleInfoRemoved;

  /// No description provided for @noChatSessionToReview.
  ///
  /// In en, this message translates to:
  /// **'No chat session to review yet'**
  String get noChatSessionToReview;

  /// No description provided for @sessionResumed.
  ///
  /// In en, this message translates to:
  /// **'Session resumed'**
  String get sessionResumed;

  /// No description provided for @unableToSaveReview.
  ///
  /// In en, this message translates to:
  /// **'Unable to save review: Not logged in'**
  String get unableToSaveReview;

  /// No description provided for @errorSavingSession.
  ///
  /// In en, this message translates to:
  /// **'Error saving session: {error}'**
  String errorSavingSession(String error);

  /// No description provided for @failedToUploadImages.
  ///
  /// In en, this message translates to:
  /// **'Failed to upload images'**
  String get failedToUploadImages;

  /// No description provided for @errorUploadingImages.
  ///
  /// In en, this message translates to:
  /// **'Error uploading images'**
  String get errorUploadingImages;

  /// No description provided for @errorSavingInformation.
  ///
  /// In en, this message translates to:
  /// **'Error saving information: {error}'**
  String errorSavingInformation(String error);

  /// No description provided for @sessionsSelected.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String sessionsSelected(int count);

  /// No description provided for @loadingSessions.
  ///
  /// In en, this message translates to:
  /// **'Loading sessions...'**
  String get loadingSessions;

  /// No description provided for @startDiagnosis.
  ///
  /// In en, this message translates to:
  /// **'Start Diagnosis'**
  String get startDiagnosis;

  /// No description provided for @clearSearch.
  ///
  /// In en, this message translates to:
  /// **'Clear Search'**
  String get clearSearch;

  /// No description provided for @filterSessions.
  ///
  /// In en, this message translates to:
  /// **'Filter Sessions'**
  String get filterSessions;

  /// No description provided for @chooseSessionsToDisplay.
  ///
  /// In en, this message translates to:
  /// **'Choose which sessions to display'**
  String get chooseSessionsToDisplay;

  /// No description provided for @deleteSessionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete Sessions'**
  String get deleteSessionsTitle;

  /// No description provided for @deleteSessionsConfirm.
  ///
  /// In en, this message translates to:
  /// **'Are you sure you want to delete {count} session(s)? This action cannot be undone.'**
  String deleteSessionsConfirm(int count);

  /// No description provided for @noDiagnosticSteps.
  ///
  /// In en, this message translates to:
  /// **'No diagnostic steps available'**
  String get noDiagnosticSteps;

  /// No description provided for @returnToHome.
  ///
  /// In en, this message translates to:
  /// **'Return to Home'**
  String get returnToHome;

  /// No description provided for @previous.
  ///
  /// In en, this message translates to:
  /// **'Previous'**
  String get previous;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get comingSoon;

  /// No description provided for @pageNotFoundTitle.
  ///
  /// In en, this message translates to:
  /// **'Page Not Found'**
  String get pageNotFoundTitle;

  /// No description provided for @goHomeButton.
  ///
  /// In en, this message translates to:
  /// **'Go Home'**
  String get goHomeButton;

  /// No description provided for @vinLabel.
  ///
  /// In en, this message translates to:
  /// **'VIN'**
  String get vinLabel;

  /// No description provided for @vinHintOptional.
  ///
  /// In en, this message translates to:
  /// **'Enter VIN (optional)'**
  String get vinHintOptional;

  /// No description provided for @yearLabel.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get yearLabel;

  /// No description provided for @makeLabel.
  ///
  /// In en, this message translates to:
  /// **'Make'**
  String get makeLabel;

  /// No description provided for @modelLabel.
  ///
  /// In en, this message translates to:
  /// **'Model'**
  String get modelLabel;

  /// No description provided for @engineLabel.
  ///
  /// In en, this message translates to:
  /// **'Engine'**
  String get engineLabel;

  /// No description provided for @engineHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., 2.0L 4-Cyl'**
  String get engineHint;

  /// No description provided for @mileageLabel.
  ///
  /// In en, this message translates to:
  /// **'Mileage'**
  String get mileageLabel;

  /// No description provided for @mileageHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., 45000'**
  String get mileageHint;

  /// No description provided for @vehicleInfoTooltip.
  ///
  /// In en, this message translates to:
  /// **'Vehicle Information'**
  String get vehicleInfoTooltip;

  /// No description provided for @markSessionCompleteTooltip.
  ///
  /// In en, this message translates to:
  /// **'Mark Session Complete'**
  String get markSessionCompleteTooltip;

  /// No description provided for @describeCarProblems.
  ///
  /// In en, this message translates to:
  /// **'Describe your car problems...'**
  String get describeCarProblems;

  /// No description provided for @manualEntryLabel.
  ///
  /// In en, this message translates to:
  /// **'Manual Entry'**
  String get manualEntryLabel;

  /// No description provided for @year2020Hint.
  ///
  /// In en, this message translates to:
  /// **'e.g., 2020'**
  String get year2020Hint;

  /// No description provided for @toyotaHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., Toyota'**
  String get toyotaHint;

  /// No description provided for @camryHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., Camry'**
  String get camryHint;

  /// No description provided for @searchChatsPlaceholder.
  ///
  /// In en, this message translates to:
  /// **'Search chats...'**
  String get searchChatsPlaceholder;

  /// No description provided for @registerPageError.
  ///
  /// In en, this message translates to:
  /// **'Error creating account'**
  String get registerPageError;

  /// No description provided for @invalidVinTitle.
  ///
  /// In en, this message translates to:
  /// **'Invalid VIN'**
  String get invalidVinTitle;

  /// No description provided for @submitButton.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get submitButton;

  /// No description provided for @addObservationsHint.
  ///
  /// In en, this message translates to:
  /// **'Add any observations or issues found...'**
  String get addObservationsHint;

  /// No description provided for @helpButton.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get helpButton;

  /// No description provided for @stepActionsHelpTitle.
  ///
  /// In en, this message translates to:
  /// **'Step Action Help'**
  String get stepActionsHelpTitle;

  /// No description provided for @gotItButton.
  ///
  /// In en, this message translates to:
  /// **'Got it'**
  String get gotItButton;

  /// No description provided for @pleaseEnterDtcCode.
  ///
  /// In en, this message translates to:
  /// **'Please enter a DTC code'**
  String get pleaseEnterDtcCode;

  /// No description provided for @invalidDtcCode.
  ///
  /// In en, this message translates to:
  /// **'Invalid DTC code'**
  String get invalidDtcCode;

  /// No description provided for @dtcCodeAlreadyAdded.
  ///
  /// In en, this message translates to:
  /// **'This DTC code is already added'**
  String get dtcCodeAlreadyAdded;

  /// No description provided for @pleaseEnterVehicleInformation.
  ///
  /// In en, this message translates to:
  /// **'Please enter vehicle information'**
  String get pleaseEnterVehicleInformation;

  /// No description provided for @pleaseAddAtLeastOneDtcCode.
  ///
  /// In en, this message translates to:
  /// **'Please add at least one DTC code or indicate no codes were found'**
  String get pleaseAddAtLeastOneDtcCode;

  /// No description provided for @noDtcCodesFound.
  ///
  /// In en, this message translates to:
  /// **'No DTC codes found'**
  String get noDtcCodesFound;

  /// No description provided for @noDtcCodesFoundDescription.
  ///
  /// In en, this message translates to:
  /// **'Scanner showed no trouble codes'**
  String get noDtcCodesFoundDescription;

  /// No description provided for @pleaseDescribeTheSymptoms.
  ///
  /// In en, this message translates to:
  /// **'Please describe the symptoms'**
  String get pleaseDescribeTheSymptoms;

  /// No description provided for @setupScreenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Let\'s identify your vehicle and the issues you\'re experiencing'**
  String get setupScreenSubtitle;

  /// No description provided for @scanOrEnterVin.
  ///
  /// In en, this message translates to:
  /// **'Scan or Enter VIN'**
  String get scanOrEnterVin;

  /// No description provided for @addDtcCodesOneByOne.
  ///
  /// In en, this message translates to:
  /// **'Add DTC Codes One by One'**
  String get addDtcCodesOneByOne;

  /// No description provided for @enterEachDtcIndividually.
  ///
  /// In en, this message translates to:
  /// **'Enter each DTC code individually (e.g., P0301, P0420)'**
  String get enterEachDtcIndividually;

  /// No description provided for @dtcCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'DTC Code'**
  String get dtcCodeLabel;

  /// No description provided for @addDtcCode.
  ///
  /// In en, this message translates to:
  /// **'Add DTC Code'**
  String get addDtcCode;

  /// No description provided for @quickAdd.
  ///
  /// In en, this message translates to:
  /// **'Quick Add:'**
  String get quickAdd;

  /// No description provided for @addedCodes.
  ///
  /// In en, this message translates to:
  /// **'Added Codes'**
  String get addedCodes;

  /// No description provided for @describeSymptomsHeader.
  ///
  /// In en, this message translates to:
  /// **'Symptoms / Additional Info'**
  String get describeSymptomsHeader;

  /// No description provided for @whatSymptomsExperiencing.
  ///
  /// In en, this message translates to:
  /// **'What symptoms or issues is the vehicle experiencing? Include any additional context that may help.'**
  String get whatSymptomsExperiencing;

  /// No description provided for @doneEnteringCarInfo.
  ///
  /// In en, this message translates to:
  /// **'Done Entering Car Info'**
  String get doneEnteringCarInfo;

  /// No description provided for @readyToDiagnose.
  ///
  /// In en, this message translates to:
  /// **'Ready to Diagnose'**
  String get readyToDiagnose;

  /// No description provided for @backToVinScan.
  ///
  /// In en, this message translates to:
  /// **'Back to VIN Scan'**
  String get backToVinScan;

  /// No description provided for @scanVinWithCamera.
  ///
  /// In en, this message translates to:
  /// **'Scan VIN with camera'**
  String get scanVinWithCamera;

  /// No description provided for @characters.
  ///
  /// In en, this message translates to:
  /// **'characters'**
  String get characters;

  /// No description provided for @symptomEngineRoughIdle.
  ///
  /// In en, this message translates to:
  /// **'Engine rough idle'**
  String get symptomEngineRoughIdle;

  /// No description provided for @symptomCheckEngineLight.
  ///
  /// In en, this message translates to:
  /// **'Check engine light'**
  String get symptomCheckEngineLight;

  /// No description provided for @symptomPoorAcceleration.
  ///
  /// In en, this message translates to:
  /// **'Poor acceleration'**
  String get symptomPoorAcceleration;

  /// No description provided for @symptomHardStarting.
  ///
  /// In en, this message translates to:
  /// **'Hard starting'**
  String get symptomHardStarting;

  /// No description provided for @codesAddedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} code(s) added'**
  String codesAddedCount(int count);

  /// No description provided for @symptoms.
  ///
  /// In en, this message translates to:
  /// **'Symptoms / Info'**
  String get symptoms;

  /// No description provided for @nextStep.
  ///
  /// In en, this message translates to:
  /// **'Next Step'**
  String get nextStep;

  /// No description provided for @getAiDiagnosis.
  ///
  /// In en, this message translates to:
  /// **'Get AI diagnosis'**
  String get getAiDiagnosis;

  /// No description provided for @notYetDescribed.
  ///
  /// In en, this message translates to:
  /// **'Not yet described'**
  String get notYetDescribed;

  /// No description provided for @editVehicleInformation.
  ///
  /// In en, this message translates to:
  /// **'Edit Vehicle Information'**
  String get editVehicleInformation;

  /// No description provided for @vehicleIdentifiedSuccessfully.
  ///
  /// In en, this message translates to:
  /// **'Vehicle identified successfully'**
  String get vehicleIdentifiedSuccessfully;

  /// No description provided for @scanVinWithCameraButton.
  ///
  /// In en, this message translates to:
  /// **'Scan VIN with Camera'**
  String get scanVinWithCameraButton;

  /// No description provided for @processingImage.
  ///
  /// In en, this message translates to:
  /// **'Processing image...'**
  String get processingImage;

  /// No description provided for @tryThisStep.
  ///
  /// In en, this message translates to:
  /// **'Try This Step'**
  String get tryThisStep;

  /// No description provided for @notHelpfulButton.
  ///
  /// In en, this message translates to:
  /// **'Not Helpful'**
  String get notHelpfulButton;

  /// No description provided for @markCompletedTooltip.
  ///
  /// In en, this message translates to:
  /// **'Mark Completed'**
  String get markCompletedTooltip;

  /// No description provided for @markNotHelpfulTooltip.
  ///
  /// In en, this message translates to:
  /// **'Mark Not Helpful'**
  String get markNotHelpfulTooltip;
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
      <String>['en', 'es'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
