import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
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
/// import 'generated/app_localizations.dart';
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
    Locale('ar'),
    Locale('en')
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Factory Ops & Maintenance'**
  String get appTitle;

  /// No description provided for @appSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Industrial Projects & Field Log'**
  String get appSubtitle;

  /// No description provided for @navDashboard.
  ///
  /// In en, this message translates to:
  /// **'Dashboard'**
  String get navDashboard;

  /// No description provided for @navProjects.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get navProjects;

  /// No description provided for @navAttendance.
  ///
  /// In en, this message translates to:
  /// **'Roster'**
  String get navAttendance;

  /// No description provided for @navReports.
  ///
  /// In en, this message translates to:
  /// **'Reports'**
  String get navReports;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @connLan.
  ///
  /// In en, this message translates to:
  /// **'LAN'**
  String get connLan;

  /// No description provided for @connRemote.
  ///
  /// In en, this message translates to:
  /// **'Remote'**
  String get connRemote;

  /// No description provided for @connOffline.
  ///
  /// In en, this message translates to:
  /// **'Offline'**
  String get connOffline;

  /// No description provided for @connChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking...'**
  String get connChecking;

  /// No description provided for @connOfflinePending.
  ///
  /// In en, this message translates to:
  /// **'Offline ({count} pending)'**
  String connOfflinePending(int count);

  /// No description provided for @connPendingBadge.
  ///
  /// In en, this message translates to:
  /// **'{count} pending'**
  String connPendingBadge(int count);

  /// No description provided for @loginTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get loginTitle;

  /// No description provided for @loginSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Connect to your factory server on LAN or Tailscale'**
  String get loginSubtitle;

  /// No description provided for @usernameLabel.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get usernameLabel;

  /// No description provided for @passwordLabel.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get passwordLabel;

  /// No description provided for @signInButton.
  ///
  /// In en, this message translates to:
  /// **'Sign In'**
  String get signInButton;

  /// No description provided for @signingIn.
  ///
  /// In en, this message translates to:
  /// **'Signing in...'**
  String get signingIn;

  /// No description provided for @invalidCredentials.
  ///
  /// In en, this message translates to:
  /// **'Invalid username or password.'**
  String get invalidCredentials;

  /// No description provided for @networkErrorLogin.
  ///
  /// In en, this message translates to:
  /// **'Cannot reach server. Verify LAN or Tailscale Remote URL.'**
  String get networkErrorLogin;

  /// No description provided for @fieldRequired.
  ///
  /// In en, this message translates to:
  /// **'This field is required'**
  String get fieldRequired;

  /// No description provided for @serverSettings.
  ///
  /// In en, this message translates to:
  /// **'Server Settings'**
  String get serverSettings;

  /// No description provided for @lanUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Factory LAN URL (HTTP)'**
  String get lanUrlLabel;

  /// No description provided for @remoteUrlLabel.
  ///
  /// In en, this message translates to:
  /// **'Tailscale Remote URL (HTTPS)'**
  String get remoteUrlLabel;

  /// No description provided for @saveServerUrls.
  ///
  /// In en, this message translates to:
  /// **'Save URLs'**
  String get saveServerUrls;

  /// No description provided for @testConnections.
  ///
  /// In en, this message translates to:
  /// **'Run Dual-Ping Test'**
  String get testConnections;

  /// No description provided for @scanQrSetup.
  ///
  /// In en, this message translates to:
  /// **'Scan Setup QR'**
  String get scanQrSetup;

  /// No description provided for @qrScanTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan Server Setup QR'**
  String get qrScanTitle;

  /// No description provided for @qrScanHint.
  ///
  /// In en, this message translates to:
  /// **'Point camera at the QR code on the engineer\'s phone or admin screen'**
  String get qrScanHint;

  /// No description provided for @qrAppliedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Server LAN & Remote URLs updated from QR!'**
  String get qrAppliedSuccess;

  /// No description provided for @qrInvalidPayload.
  ///
  /// In en, this message translates to:
  /// **'QR code does not contain valid server URLs.'**
  String get qrInvalidPayload;

  /// No description provided for @reachableMs.
  ///
  /// In en, this message translates to:
  /// **'Reachable ({ms} ms)'**
  String reachableMs(int ms);

  /// No description provided for @unreachable.
  ///
  /// In en, this message translates to:
  /// **'Unreachable'**
  String get unreachable;

  /// No description provided for @notConfigured.
  ///
  /// In en, this message translates to:
  /// **'Not configured'**
  String get notConfigured;

  /// No description provided for @dashboardGreeting.
  ///
  /// In en, this message translates to:
  /// **'Hello, {name}'**
  String dashboardGreeting(String name);

  /// No description provided for @kpiActive.
  ///
  /// In en, this message translates to:
  /// **'Active'**
  String get kpiActive;

  /// No description provided for @kpiBlocked.
  ///
  /// In en, this message translates to:
  /// **'Waiting / Blocked'**
  String get kpiBlocked;

  /// No description provided for @kpiOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get kpiOverdue;

  /// No description provided for @kpiPresence.
  ///
  /// In en, this message translates to:
  /// **'Today\'s Presence'**
  String get kpiPresence;

  /// No description provided for @kpiCompletedMonth.
  ///
  /// In en, this message translates to:
  /// **'Done This Month'**
  String get kpiCompletedMonth;

  /// No description provided for @quickActions.
  ///
  /// In en, this message translates to:
  /// **'Quick Actions'**
  String get quickActions;

  /// No description provided for @actionLogUpdate.
  ///
  /// In en, this message translates to:
  /// **'Log Update'**
  String get actionLogUpdate;

  /// No description provided for @actionDailyRoster.
  ///
  /// In en, this message translates to:
  /// **'Daily Roster'**
  String get actionDailyRoster;

  /// No description provided for @actionDailySummary.
  ///
  /// In en, this message translates to:
  /// **'Daily Summary'**
  String get actionDailySummary;

  /// No description provided for @actionNewProject.
  ///
  /// In en, this message translates to:
  /// **'New Project'**
  String get actionNewProject;

  /// No description provided for @recentActivity.
  ///
  /// In en, this message translates to:
  /// **'Recent Field Activity'**
  String get recentActivity;

  /// No description provided for @noRecentActivity.
  ///
  /// In en, this message translates to:
  /// **'No field updates logged yet.'**
  String get noRecentActivity;

  /// No description provided for @pullToRefresh.
  ///
  /// In en, this message translates to:
  /// **'Pull to refresh'**
  String get pullToRefresh;

  /// No description provided for @projectsTitle.
  ///
  /// In en, this message translates to:
  /// **'Projects & Maintenance'**
  String get projectsTitle;

  /// No description provided for @searchProjectsHint.
  ///
  /// In en, this message translates to:
  /// **'Search code, title, or location...'**
  String get searchProjectsHint;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterInProgress.
  ///
  /// In en, this message translates to:
  /// **'In Progress'**
  String get filterInProgress;

  /// No description provided for @filterBlocked.
  ///
  /// In en, this message translates to:
  /// **'Waiting / Blocked'**
  String get filterBlocked;

  /// No description provided for @filterOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get filterOverdue;

  /// No description provided for @filterCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get filterCompleted;

  /// No description provided for @noProjectsFound.
  ///
  /// In en, this message translates to:
  /// **'No matching projects found.'**
  String get noProjectsFound;

  /// No description provided for @createProjectTitle.
  ///
  /// In en, this message translates to:
  /// **'New Project'**
  String get createProjectTitle;

  /// No description provided for @projectTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Project Title'**
  String get projectTitleLabel;

  /// No description provided for @projectLocationLabel.
  ///
  /// In en, this message translates to:
  /// **'Factory Zone / Location'**
  String get projectLocationLabel;

  /// No description provided for @projectDescriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'Scope & Technical Description'**
  String get projectDescriptionLabel;

  /// No description provided for @projectCategoryLabel.
  ///
  /// In en, this message translates to:
  /// **'Category'**
  String get projectCategoryLabel;

  /// No description provided for @projectPriorityLabel.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get projectPriorityLabel;

  /// No description provided for @projectStatusLabel.
  ///
  /// In en, this message translates to:
  /// **'Status'**
  String get projectStatusLabel;

  /// No description provided for @projectTargetDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Target Date'**
  String get projectTargetDateLabel;

  /// No description provided for @projectBlockerReasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Blocker Reason'**
  String get projectBlockerReasonLabel;

  /// No description provided for @projectBlockerHint.
  ///
  /// In en, this message translates to:
  /// **'Specify waiting part or pending approval...'**
  String get projectBlockerHint;

  /// No description provided for @projectCreatedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Project created successfully.'**
  String get projectCreatedSuccess;

  /// No description provided for @projectUpdatedSuccess.
  ///
  /// In en, this message translates to:
  /// **'Project updated.'**
  String get projectUpdatedSuccess;

  /// No description provided for @tabOverview.
  ///
  /// In en, this message translates to:
  /// **'Overview'**
  String get tabOverview;

  /// No description provided for @tabTasks.
  ///
  /// In en, this message translates to:
  /// **'Tasks'**
  String get tabTasks;

  /// No description provided for @tabTimeline.
  ///
  /// In en, this message translates to:
  /// **'Site Log'**
  String get tabTimeline;

  /// No description provided for @statusSwitcher.
  ///
  /// In en, this message translates to:
  /// **'Change Status'**
  String get statusSwitcher;

  /// No description provided for @blockerBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Action Required / Blocker'**
  String get blockerBannerTitle;

  /// No description provided for @progressLabel.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get progressLabel;

  /// No description provided for @targetDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Target Date'**
  String get targetDateLabel;

  /// No description provided for @startDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Start Date'**
  String get startDateLabel;

  /// No description provided for @leadEngineerLabel.
  ///
  /// In en, this message translates to:
  /// **'Lead Engineer'**
  String get leadEngineerLabel;

  /// No description provided for @assignedTeamLabel.
  ///
  /// In en, this message translates to:
  /// **'Assigned Team'**
  String get assignedTeamLabel;

  /// No description provided for @overdueDaysBadge.
  ///
  /// In en, this message translates to:
  /// **'{days}d overdue'**
  String overdueDaysBadge(int days);

  /// No description provided for @addTaskButton.
  ///
  /// In en, this message translates to:
  /// **'Add Task'**
  String get addTaskButton;

  /// No description provided for @taskTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Task Title'**
  String get taskTitleLabel;

  /// No description provided for @taskStageLabel.
  ///
  /// In en, this message translates to:
  /// **'Stage'**
  String get taskStageLabel;

  /// No description provided for @taskWeightLabel.
  ///
  /// In en, this message translates to:
  /// **'Weight (1–10)'**
  String get taskWeightLabel;

  /// No description provided for @taskDueDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Due Date (Optional)'**
  String get taskDueDateLabel;

  /// No description provided for @noTasksYet.
  ///
  /// In en, this message translates to:
  /// **'No tasks created for this project yet.'**
  String get noTasksYet;

  /// No description provided for @noUpdatesYet.
  ///
  /// In en, this message translates to:
  /// **'No site updates logged for this project yet.'**
  String get noUpdatesYet;

  /// No description provided for @commentsCount.
  ///
  /// In en, this message translates to:
  /// **'{count} comments'**
  String commentsCount(int count);

  /// No description provided for @writeCommentHint.
  ///
  /// In en, this message translates to:
  /// **'Add a comment or @mention a teammate...'**
  String get writeCommentHint;

  /// No description provided for @sendComment.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get sendComment;

  /// No description provided for @commentQueuedOffline.
  ///
  /// In en, this message translates to:
  /// **'Comment saved offline and queued for sync.'**
  String get commentQueuedOffline;

  /// No description provided for @taskQueuedOffline.
  ///
  /// In en, this message translates to:
  /// **'Task update queued for sync.'**
  String get taskQueuedOffline;

  /// No description provided for @updateQueuedOffline.
  ///
  /// In en, this message translates to:
  /// **'Update & photos saved offline and queued for sync!'**
  String get updateQueuedOffline;

  /// No description provided for @updatePublishedOnline.
  ///
  /// In en, this message translates to:
  /// **'Site update published!'**
  String get updatePublishedOnline;

  /// No description provided for @composerTitle.
  ///
  /// In en, this message translates to:
  /// **'Log Field Update'**
  String get composerTitle;

  /// No description provided for @selectProjectLabel.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get selectProjectLabel;

  /// No description provided for @selectTaskOptionalLabel.
  ///
  /// In en, this message translates to:
  /// **'Related Task (Optional)'**
  String get selectTaskOptionalLabel;

  /// No description provided for @noTaskSelected.
  ///
  /// In en, this message translates to:
  /// **'General project update'**
  String get noTaskSelected;

  /// No description provided for @updateTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Update Type'**
  String get updateTypeLabel;

  /// No description provided for @locationNoteLabel.
  ///
  /// In en, this message translates to:
  /// **'Exact Location Note'**
  String get locationNoteLabel;

  /// No description provided for @locationNoteHint.
  ///
  /// In en, this message translates to:
  /// **'e.g., North Gearbox Pit, Panel #3'**
  String get locationNoteHint;

  /// No description provided for @descriptionLabel.
  ///
  /// In en, this message translates to:
  /// **'What was done & how?'**
  String get descriptionLabel;

  /// No description provided for @descriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Describe work performed, measurements, parts used, or findings...'**
  String get descriptionHint;

  /// No description provided for @attachPhotosTitle.
  ///
  /// In en, this message translates to:
  /// **'Site Photos (Auto-WebP)'**
  String get attachPhotosTitle;

  /// No description provided for @cameraButton.
  ///
  /// In en, this message translates to:
  /// **'Camera'**
  String get cameraButton;

  /// No description provided for @galleryButton.
  ///
  /// In en, this message translates to:
  /// **'Gallery'**
  String get galleryButton;

  /// No description provided for @photoTagLabel.
  ///
  /// In en, this message translates to:
  /// **'Tag'**
  String get photoTagLabel;

  /// No description provided for @photoCaptionHint.
  ///
  /// In en, this message translates to:
  /// **'Photo caption (optional)'**
  String get photoCaptionHint;

  /// No description provided for @compressionSavings.
  ///
  /// In en, this message translates to:
  /// **'{before} -> {after} WebP'**
  String compressionSavings(String before, String after);

  /// No description provided for @submitUpdateButton.
  ///
  /// In en, this message translates to:
  /// **'Submit Site Update'**
  String get submitUpdateButton;

  /// No description provided for @savingUpdate.
  ///
  /// In en, this message translates to:
  /// **'Saving...'**
  String get savingUpdate;

  /// No description provided for @attendanceTitle.
  ///
  /// In en, this message translates to:
  /// **'Attendance & Roster'**
  String get attendanceTitle;

  /// No description provided for @tabDailyRoster.
  ///
  /// In en, this message translates to:
  /// **'Daily Roster'**
  String get tabDailyRoster;

  /// No description provided for @tabMonthlyReport.
  ///
  /// In en, this message translates to:
  /// **'Monthly Report'**
  String get tabMonthlyReport;

  /// No description provided for @saveRosterButton.
  ///
  /// In en, this message translates to:
  /// **'Save Roster'**
  String get saveRosterButton;

  /// No description provided for @rosterSavedOnline.
  ///
  /// In en, this message translates to:
  /// **'Daily roster saved successfully!'**
  String get rosterSavedOnline;

  /// No description provided for @rosterSavedOffline.
  ///
  /// In en, this message translates to:
  /// **'Daily roster queued offline for sync.'**
  String get rosterSavedOffline;

  /// No description provided for @assignedProjectLabel.
  ///
  /// In en, this message translates to:
  /// **'Assigned Project'**
  String get assignedProjectLabel;

  /// No description provided for @unassignedProject.
  ///
  /// In en, this message translates to:
  /// **'No project assigned'**
  String get unassignedProject;

  /// No description provided for @taskNoteHint.
  ///
  /// In en, this message translates to:
  /// **'Today\'s assignment note...'**
  String get taskNoteHint;

  /// No description provided for @checkInLabel.
  ///
  /// In en, this message translates to:
  /// **'Check-in'**
  String get checkInLabel;

  /// No description provided for @notRecordedYet.
  ///
  /// In en, this message translates to:
  /// **'Not saved yet'**
  String get notRecordedYet;

  /// No description provided for @onDutySummary.
  ///
  /// In en, this message translates to:
  /// **'{onDuty} / {total} On Duty'**
  String onDutySummary(int onDuty, int total);

  /// No description provided for @monthlyProjectsWorked.
  ///
  /// In en, this message translates to:
  /// **'Projects'**
  String get monthlyProjectsWorked;

  /// No description provided for @monthlyUpdatesLogged.
  ///
  /// In en, this message translates to:
  /// **'Updates'**
  String get monthlyUpdatesLogged;

  /// No description provided for @monthlyRecordedDays.
  ///
  /// In en, this message translates to:
  /// **'Days'**
  String get monthlyRecordedDays;

  /// No description provided for @noAttendanceData.
  ///
  /// In en, this message translates to:
  /// **'No field technicians found.'**
  String get noAttendanceData;

  /// No description provided for @reportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Daily Summary Reports'**
  String get reportsTitle;

  /// No description provided for @reportDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Report Date'**
  String get reportDateLabel;

  /// No description provided for @reportLangLabel.
  ///
  /// In en, this message translates to:
  /// **'Report Language'**
  String get reportLangLabel;

  /// No description provided for @copyWhatsApp.
  ///
  /// In en, this message translates to:
  /// **'Copy for WhatsApp'**
  String get copyWhatsApp;

  /// No description provided for @copiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Summary copied to clipboard!'**
  String get copiedToClipboard;

  /// No description provided for @shareSummary.
  ///
  /// In en, this message translates to:
  /// **'Share Text'**
  String get shareSummary;

  /// No description provided for @downloadSharePdf.
  ///
  /// In en, this message translates to:
  /// **'Download / Share PDF'**
  String get downloadSharePdf;

  /// No description provided for @sendToTelegram.
  ///
  /// In en, this message translates to:
  /// **'Send to Telegram'**
  String get sendToTelegram;

  /// No description provided for @telegramSentSuccess.
  ///
  /// In en, this message translates to:
  /// **'Daily summary sent to Telegram group!'**
  String get telegramSentSuccess;

  /// No description provided for @telegramNotConfigured.
  ///
  /// In en, this message translates to:
  /// **'Telegram bot is not configured on the server.'**
  String get telegramNotConfigured;

  /// No description provided for @pdfGenerating.
  ///
  /// In en, this message translates to:
  /// **'Generating RTL/LTR PDF...'**
  String get pdfGenerating;

  /// No description provided for @reportsOfflineNotice.
  ///
  /// In en, this message translates to:
  /// **'Connect to LAN or Tailscale Remote to generate live Daily Summaries & PDFs.'**
  String get reportsOfflineNotice;

  /// No description provided for @reportsAccessDenied.
  ///
  /// In en, this message translates to:
  /// **'Daily Summary reports are restricted to Engineers, Managers, and Admins.'**
  String get reportsAccessDenied;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings & Sync'**
  String get settingsTitle;

  /// No description provided for @appearanceSection.
  ///
  /// In en, this message translates to:
  /// **'Language & Appearance'**
  String get appearanceSection;

  /// No description provided for @languageLabel.
  ///
  /// In en, this message translates to:
  /// **'App Language'**
  String get languageLabel;

  /// No description provided for @arabicOption.
  ///
  /// In en, this message translates to:
  /// **'العربية (RTL)'**
  String get arabicOption;

  /// No description provided for @englishOption.
  ///
  /// In en, this message translates to:
  /// **'English (LTR)'**
  String get englishOption;

  /// No description provided for @themeLabel.
  ///
  /// In en, this message translates to:
  /// **'Theme Mode'**
  String get themeLabel;

  /// No description provided for @themeSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get themeSystem;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get themeLight;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get themeDark;

  /// No description provided for @networkSection.
  ///
  /// In en, this message translates to:
  /// **'Smart Dual-URL Connection'**
  String get networkSection;

  /// No description provided for @activeModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Active Mode'**
  String get activeModeLabel;

  /// No description provided for @showQrForTeam.
  ///
  /// In en, this message translates to:
  /// **'Show Onboarding QR for Team'**
  String get showQrForTeam;

  /// No description provided for @syncQueueSection.
  ///
  /// In en, this message translates to:
  /// **'Offline Sync Queue'**
  String get syncQueueSection;

  /// No description provided for @syncNowButton.
  ///
  /// In en, this message translates to:
  /// **'Sync Now'**
  String get syncNowButton;

  /// No description provided for @retryAllFailed.
  ///
  /// In en, this message translates to:
  /// **'Retry Failed'**
  String get retryAllFailed;

  /// No description provided for @retryItem.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retryItem;

  /// No description provided for @syncQueueEmpty.
  ///
  /// In en, this message translates to:
  /// **'All changes are synced! Zero pending items.'**
  String get syncQueueEmpty;

  /// No description provided for @cacheSection.
  ///
  /// In en, this message translates to:
  /// **'Local Storage & Cache'**
  String get cacheSection;

  /// No description provided for @clearImageCache.
  ///
  /// In en, this message translates to:
  /// **'Clear Image Cache'**
  String get clearImageCache;

  /// No description provided for @cacheCleared.
  ///
  /// In en, this message translates to:
  /// **'Local image cache cleared.'**
  String get cacheCleared;

  /// No description provided for @accountSection.
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get accountSection;

  /// No description provided for @logoutButton.
  ///
  /// In en, this message translates to:
  /// **'Sign Out'**
  String get logoutButton;

  /// No description provided for @logoutConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign Out?'**
  String get logoutConfirmTitle;

  /// No description provided for @logoutConfirmMessage.
  ///
  /// In en, this message translates to:
  /// **'Pending offline items remain safely queued until you sign in again.'**
  String get logoutConfirmMessage;

  /// No description provided for @syncStatusSynced.
  ///
  /// In en, this message translates to:
  /// **'Synced'**
  String get syncStatusSynced;

  /// No description provided for @syncStatusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get syncStatusPending;

  /// No description provided for @syncStatusSyncing.
  ///
  /// In en, this message translates to:
  /// **'Syncing...'**
  String get syncStatusSyncing;

  /// No description provided for @syncStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed — Tap to Retry'**
  String get syncStatusFailed;

  /// No description provided for @catProject.
  ///
  /// In en, this message translates to:
  /// **'Project'**
  String get catProject;

  /// No description provided for @catMaintenance.
  ///
  /// In en, this message translates to:
  /// **'Maintenance'**
  String get catMaintenance;

  /// No description provided for @catModification.
  ///
  /// In en, this message translates to:
  /// **'Modification'**
  String get catModification;

  /// No description provided for @catInstallation.
  ///
  /// In en, this message translates to:
  /// **'Installation'**
  String get catInstallation;

  /// No description provided for @statusNew.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get statusNew;

  /// No description provided for @statusInProgress.
  ///
  /// In en, this message translates to:
  /// **'In Progress'**
  String get statusInProgress;

  /// No description provided for @statusWaitingParts.
  ///
  /// In en, this message translates to:
  /// **'Waiting Parts'**
  String get statusWaitingParts;

  /// No description provided for @statusWaitingDecision.
  ///
  /// In en, this message translates to:
  /// **'Waiting Decision'**
  String get statusWaitingDecision;

  /// No description provided for @statusCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get statusCompleted;

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @priorityLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get priorityLow;

  /// No description provided for @priorityMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get priorityMedium;

  /// No description provided for @priorityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get priorityHigh;

  /// No description provided for @priorityUrgent.
  ///
  /// In en, this message translates to:
  /// **'Urgent'**
  String get priorityUrgent;

  /// No description provided for @stageDesign.
  ///
  /// In en, this message translates to:
  /// **'Design'**
  String get stageDesign;

  /// No description provided for @stageProcurement.
  ///
  /// In en, this message translates to:
  /// **'Procurement'**
  String get stageProcurement;

  /// No description provided for @stageFabrication.
  ///
  /// In en, this message translates to:
  /// **'Fabrication'**
  String get stageFabrication;

  /// No description provided for @stageInstallation.
  ///
  /// In en, this message translates to:
  /// **'Installation'**
  String get stageInstallation;

  /// No description provided for @stageTesting.
  ///
  /// In en, this message translates to:
  /// **'Testing'**
  String get stageTesting;

  /// No description provided for @stageOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get stageOther;

  /// No description provided for @taskTodo.
  ///
  /// In en, this message translates to:
  /// **'To Do'**
  String get taskTodo;

  /// No description provided for @taskInProgress.
  ///
  /// In en, this message translates to:
  /// **'In Progress'**
  String get taskInProgress;

  /// No description provided for @taskBlocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked'**
  String get taskBlocked;

  /// No description provided for @taskDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get taskDone;

  /// No description provided for @updProgress.
  ///
  /// In en, this message translates to:
  /// **'Progress'**
  String get updProgress;

  /// No description provided for @updIssue.
  ///
  /// In en, this message translates to:
  /// **'Issue'**
  String get updIssue;

  /// No description provided for @updPartsRequest.
  ///
  /// In en, this message translates to:
  /// **'Parts Request'**
  String get updPartsRequest;

  /// No description provided for @updMilestone.
  ///
  /// In en, this message translates to:
  /// **'Milestone'**
  String get updMilestone;

  /// No description provided for @updSafety.
  ///
  /// In en, this message translates to:
  /// **'Safety'**
  String get updSafety;

  /// No description provided for @updHandover.
  ///
  /// In en, this message translates to:
  /// **'Handover'**
  String get updHandover;

  /// No description provided for @tagBefore.
  ///
  /// In en, this message translates to:
  /// **'Before'**
  String get tagBefore;

  /// No description provided for @tagDuring.
  ///
  /// In en, this message translates to:
  /// **'During'**
  String get tagDuring;

  /// No description provided for @tagAfter.
  ///
  /// In en, this message translates to:
  /// **'After'**
  String get tagAfter;

  /// No description provided for @tagDefect.
  ///
  /// In en, this message translates to:
  /// **'Defect'**
  String get tagDefect;

  /// No description provided for @tagDrawing.
  ///
  /// In en, this message translates to:
  /// **'Drawing'**
  String get tagDrawing;

  /// No description provided for @tagGeneral.
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get tagGeneral;

  /// No description provided for @attPresent.
  ///
  /// In en, this message translates to:
  /// **'Present'**
  String get attPresent;

  /// No description provided for @attAbsent.
  ///
  /// In en, this message translates to:
  /// **'Absent'**
  String get attAbsent;

  /// No description provided for @attLeave.
  ///
  /// In en, this message translates to:
  /// **'Leave'**
  String get attLeave;

  /// No description provided for @attErrand.
  ///
  /// In en, this message translates to:
  /// **'Errand'**
  String get attErrand;

  /// No description provided for @attLate.
  ///
  /// In en, this message translates to:
  /// **'Late'**
  String get attLate;

  /// No description provided for @attDayOff.
  ///
  /// In en, this message translates to:
  /// **'Day Off'**
  String get attDayOff;

  /// No description provided for @roleAdmin.
  ///
  /// In en, this message translates to:
  /// **'Admin'**
  String get roleAdmin;

  /// No description provided for @roleEngineer.
  ///
  /// In en, this message translates to:
  /// **'Lead Engineer'**
  String get roleEngineer;

  /// No description provided for @roleTechnician.
  ///
  /// In en, this message translates to:
  /// **'Technician'**
  String get roleTechnician;

  /// No description provided for @roleManager.
  ///
  /// In en, this message translates to:
  /// **'Dept. Manager'**
  String get roleManager;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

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

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @errorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong. Please try again.'**
  String get errorGeneric;

  /// No description provided for @tabDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get tabDocuments;

  /// No description provided for @docNew.
  ///
  /// In en, this message translates to:
  /// **'New Document'**
  String get docNew;

  /// No description provided for @docUploadVersion.
  ///
  /// In en, this message translates to:
  /// **'Upload New Version'**
  String get docUploadVersion;

  /// No description provided for @docEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'No design documents yet'**
  String get docEmptyTitle;

  /// No description provided for @docEmptySub.
  ///
  /// In en, this message translates to:
  /// **'Upload SolidWorks (.SLDPRT, .SLDASM, .SLDDRW), AutoCAD (.DWG, .DXF), STEP, GLB, or PDF files for QA review.'**
  String get docEmptySub;

  /// No description provided for @docTitle.
  ///
  /// In en, this message translates to:
  /// **'Document Title'**
  String get docTitle;

  /// No description provided for @docCode.
  ///
  /// In en, this message translates to:
  /// **'Drawing / Part Code (Optional)'**
  String get docCode;

  /// No description provided for @docDescription.
  ///
  /// In en, this message translates to:
  /// **'Engineering Notes / Specs'**
  String get docDescription;

  /// No description provided for @docChangeSummary.
  ///
  /// In en, this message translates to:
  /// **'Version Summary / What Changed'**
  String get docChangeSummary;

  /// No description provided for @docPackAndGoHint.
  ///
  /// In en, this message translates to:
  /// **'Tip: For SolidWorks assemblies (.SLDASM) & drawings (.SLDDRW), upload a Pack-and-Go .ZIP so referenced parts are included.'**
  String get docPackAndGoHint;

  /// No description provided for @docPickFile.
  ///
  /// In en, this message translates to:
  /// **'Select CAD / Design File'**
  String get docPickFile;

  /// No description provided for @docUploading.
  ///
  /// In en, this message translates to:
  /// **'Uploading...'**
  String get docUploading;

  /// No description provided for @docDownloadShare.
  ///
  /// In en, this message translates to:
  /// **'Download / Share Original'**
  String get docDownloadShare;

  /// No description provided for @qaApprove.
  ///
  /// In en, this message translates to:
  /// **'Approve'**
  String get qaApprove;

  /// No description provided for @qaRequestChanges.
  ///
  /// In en, this message translates to:
  /// **'Request Changes'**
  String get qaRequestChanges;

  /// No description provided for @qaDecisionNote.
  ///
  /// In en, this message translates to:
  /// **'Review Note / Feedback'**
  String get qaDecisionNote;

  /// No description provided for @qaPendingReview.
  ///
  /// In en, this message translates to:
  /// **'Pending Review'**
  String get qaPendingReview;

  /// No description provided for @qaApproved.
  ///
  /// In en, this message translates to:
  /// **'Approved'**
  String get qaApproved;

  /// No description provided for @qaChangesRequested.
  ///
  /// In en, this message translates to:
  /// **'Changes Requested'**
  String get qaChangesRequested;

  /// No description provided for @qaSuperseded.
  ///
  /// In en, this message translates to:
  /// **'Superseded'**
  String get qaSuperseded;

  /// No description provided for @qaOpenCrs.
  ///
  /// In en, this message translates to:
  /// **'Open Change Requests'**
  String get qaOpenCrs;

  /// No description provided for @docOpenStudio.
  ///
  /// In en, this message translates to:
  /// **'Open 3D/2D Studio'**
  String get docOpenStudio;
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
      <String>['ar', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
      'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
      'an issue with the localizations generation tool. Please file an issue '
      'on GitHub with a reproducible sample app and the gen-l10n configuration '
      'that was used.');
}
