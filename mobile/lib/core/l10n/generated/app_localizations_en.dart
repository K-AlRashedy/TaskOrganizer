// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Factory Ops & Maintenance';

  @override
  String get appSubtitle => 'Industrial Projects & Field Log';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get navProjects => 'Projects';

  @override
  String get navAttendance => 'Roster';

  @override
  String get navReports => 'Reports';

  @override
  String get navSettings => 'Settings';

  @override
  String get connLan => 'LAN';

  @override
  String get connRemote => 'Remote';

  @override
  String get connOffline => 'Offline';

  @override
  String get connChecking => 'Checking...';

  @override
  String connOfflinePending(int count) {
    return 'Offline ($count pending)';
  }

  @override
  String connPendingBadge(int count) {
    return '$count pending';
  }

  @override
  String get loginTitle => 'Sign In';

  @override
  String get loginSubtitle =>
      'Connect to your factory server on LAN or Tailscale';

  @override
  String get usernameLabel => 'Username';

  @override
  String get passwordLabel => 'Password';

  @override
  String get signInButton => 'Sign In';

  @override
  String get signingIn => 'Signing in...';

  @override
  String get invalidCredentials => 'Invalid username or password.';

  @override
  String get networkErrorLogin =>
      'Cannot reach server. Verify LAN or Tailscale Remote URL.';

  @override
  String get fieldRequired => 'This field is required';

  @override
  String get serverSettings => 'Server Settings';

  @override
  String get lanUrlLabel => 'Factory LAN URL (HTTP)';

  @override
  String get remoteUrlLabel => 'Tailscale Remote URL (HTTPS)';

  @override
  String get saveServerUrls => 'Save URLs';

  @override
  String get testConnections => 'Run Dual-Ping Test';

  @override
  String get scanQrSetup => 'Scan Setup QR';

  @override
  String get qrScanTitle => 'Scan Server Setup QR';

  @override
  String get qrScanHint =>
      'Point camera at the QR code on the engineer\'s phone or admin screen';

  @override
  String get qrAppliedSuccess => 'Server LAN & Remote URLs updated from QR!';

  @override
  String get qrInvalidPayload => 'QR code does not contain valid server URLs.';

  @override
  String reachableMs(int ms) {
    return 'Reachable ($ms ms)';
  }

  @override
  String get unreachable => 'Unreachable';

  @override
  String get notConfigured => 'Not configured';

  @override
  String dashboardGreeting(String name) {
    return 'Hello, $name';
  }

  @override
  String get kpiActive => 'Active';

  @override
  String get kpiBlocked => 'Waiting / Blocked';

  @override
  String get kpiOverdue => 'Overdue';

  @override
  String get kpiPresence => 'Today\'s Presence';

  @override
  String get kpiCompletedMonth => 'Done This Month';

  @override
  String get quickActions => 'Quick Actions';

  @override
  String get actionLogUpdate => 'Log Update';

  @override
  String get actionDailyRoster => 'Daily Roster';

  @override
  String get actionDailySummary => 'Daily Summary';

  @override
  String get actionNewProject => 'New Project';

  @override
  String get recentActivity => 'Recent Field Activity';

  @override
  String get noRecentActivity => 'No field updates logged yet.';

  @override
  String get pullToRefresh => 'Pull to refresh';

  @override
  String get projectsTitle => 'Projects & Maintenance';

  @override
  String get searchProjectsHint => 'Search code, title, or location...';

  @override
  String get filterAll => 'All';

  @override
  String get filterInProgress => 'In Progress';

  @override
  String get filterBlocked => 'Waiting / Blocked';

  @override
  String get filterOverdue => 'Overdue';

  @override
  String get filterCompleted => 'Completed';

  @override
  String get noProjectsFound => 'No matching projects found.';

  @override
  String get createProjectTitle => 'New Project';

  @override
  String get projectTitleLabel => 'Project Title';

  @override
  String get projectLocationLabel => 'Factory Zone / Location';

  @override
  String get projectDescriptionLabel => 'Scope & Technical Description';

  @override
  String get projectCategoryLabel => 'Category';

  @override
  String get projectPriorityLabel => 'Priority';

  @override
  String get projectStatusLabel => 'Status';

  @override
  String get projectTargetDateLabel => 'Target Date';

  @override
  String get projectBlockerReasonLabel => 'Blocker Reason';

  @override
  String get projectBlockerHint =>
      'Specify waiting part or pending approval...';

  @override
  String get projectCreatedSuccess => 'Project created successfully.';

  @override
  String get projectUpdatedSuccess => 'Project updated.';

  @override
  String get tabOverview => 'Overview';

  @override
  String get tabTasks => 'Tasks';

  @override
  String get tabTimeline => 'Site Log';

  @override
  String get statusSwitcher => 'Change Status';

  @override
  String get blockerBannerTitle => 'Action Required / Blocker';

  @override
  String get progressLabel => 'Progress';

  @override
  String get targetDateLabel => 'Target Date';

  @override
  String get startDateLabel => 'Start Date';

  @override
  String get leadEngineerLabel => 'Lead Engineer';

  @override
  String get assignedTeamLabel => 'Assigned Team';

  @override
  String overdueDaysBadge(int days) {
    return '${days}d overdue';
  }

  @override
  String get addTaskButton => 'Add Task';

  @override
  String get taskTitleLabel => 'Task Title';

  @override
  String get taskStageLabel => 'Stage';

  @override
  String get taskWeightLabel => 'Weight (1–10)';

  @override
  String get taskDueDateLabel => 'Due Date (Optional)';

  @override
  String get noTasksYet => 'No tasks created for this project yet.';

  @override
  String get noUpdatesYet => 'No site updates logged for this project yet.';

  @override
  String commentsCount(int count) {
    return '$count comments';
  }

  @override
  String get writeCommentHint => 'Add a comment or @mention a teammate...';

  @override
  String get sendComment => 'Send';

  @override
  String get commentQueuedOffline =>
      'Comment saved offline and queued for sync.';

  @override
  String get taskQueuedOffline => 'Task update queued for sync.';

  @override
  String get updateQueuedOffline =>
      'Update & photos saved offline and queued for sync!';

  @override
  String get updatePublishedOnline => 'Site update published!';

  @override
  String get composerTitle => 'Log Field Update';

  @override
  String get selectProjectLabel => 'Project';

  @override
  String get selectTaskOptionalLabel => 'Related Task (Optional)';

  @override
  String get noTaskSelected => 'General project update';

  @override
  String get updateTypeLabel => 'Update Type';

  @override
  String get locationNoteLabel => 'Exact Location Note';

  @override
  String get locationNoteHint => 'e.g., North Gearbox Pit, Panel #3';

  @override
  String get descriptionLabel => 'What was done & how?';

  @override
  String get descriptionHint =>
      'Describe work performed, measurements, parts used, or findings...';

  @override
  String get attachPhotosTitle => 'Site Photos (Auto-WebP)';

  @override
  String get cameraButton => 'Camera';

  @override
  String get galleryButton => 'Gallery';

  @override
  String get photoTagLabel => 'Tag';

  @override
  String get photoCaptionHint => 'Photo caption (optional)';

  @override
  String compressionSavings(String before, String after) {
    return '$before -> $after WebP';
  }

  @override
  String get submitUpdateButton => 'Submit Site Update';

  @override
  String get savingUpdate => 'Saving...';

  @override
  String get attendanceTitle => 'Attendance & Roster';

  @override
  String get tabDailyRoster => 'Daily Roster';

  @override
  String get tabMonthlyReport => 'Monthly Report';

  @override
  String get saveRosterButton => 'Save Roster';

  @override
  String get rosterSavedOnline => 'Daily roster saved successfully!';

  @override
  String get rosterSavedOffline => 'Daily roster queued offline for sync.';

  @override
  String get assignedProjectLabel => 'Assigned Project';

  @override
  String get unassignedProject => 'No project assigned';

  @override
  String get taskNoteHint => 'Today\'s assignment note...';

  @override
  String get checkInLabel => 'Check-in';

  @override
  String get notRecordedYet => 'Not saved yet';

  @override
  String onDutySummary(int onDuty, int total) {
    return '$onDuty / $total On Duty';
  }

  @override
  String get monthlyProjectsWorked => 'Projects';

  @override
  String get monthlyUpdatesLogged => 'Updates';

  @override
  String get monthlyRecordedDays => 'Days';

  @override
  String get noAttendanceData => 'No field technicians found.';

  @override
  String get reportsTitle => 'Daily Summary Reports';

  @override
  String get reportDateLabel => 'Report Date';

  @override
  String get reportLangLabel => 'Report Language';

  @override
  String get copyWhatsApp => 'Copy for WhatsApp';

  @override
  String get copiedToClipboard => 'Summary copied to clipboard!';

  @override
  String get shareSummary => 'Share Text';

  @override
  String get downloadSharePdf => 'Download / Share PDF';

  @override
  String get sendToTelegram => 'Send to Telegram';

  @override
  String get telegramSentSuccess => 'Daily summary sent to Telegram group!';

  @override
  String get telegramNotConfigured =>
      'Telegram bot is not configured on the server.';

  @override
  String get pdfGenerating => 'Generating RTL/LTR PDF...';

  @override
  String get reportsOfflineNotice =>
      'Connect to LAN or Tailscale Remote to generate live Daily Summaries & PDFs.';

  @override
  String get reportsAccessDenied =>
      'Daily Summary reports are restricted to Engineers, Managers, and Admins.';

  @override
  String get settingsTitle => 'Settings & Sync';

  @override
  String get appearanceSection => 'Language & Appearance';

  @override
  String get languageLabel => 'App Language';

  @override
  String get arabicOption => 'العربية (RTL)';

  @override
  String get englishOption => 'English (LTR)';

  @override
  String get themeLabel => 'Theme Mode';

  @override
  String get themeSystem => 'System';

  @override
  String get themeLight => 'Light';

  @override
  String get themeDark => 'Dark';

  @override
  String get networkSection => 'Smart Dual-URL Connection';

  @override
  String get activeModeLabel => 'Active Mode';

  @override
  String get showQrForTeam => 'Show Onboarding QR for Team';

  @override
  String get syncQueueSection => 'Offline Sync Queue';

  @override
  String get syncNowButton => 'Sync Now';

  @override
  String get retryAllFailed => 'Retry Failed';

  @override
  String get retryItem => 'Retry';

  @override
  String get syncQueueEmpty => 'All changes are synced! Zero pending items.';

  @override
  String get cacheSection => 'Local Storage & Cache';

  @override
  String get clearImageCache => 'Clear Image Cache';

  @override
  String get cacheCleared => 'Local image cache cleared.';

  @override
  String get accountSection => 'Account';

  @override
  String get logoutButton => 'Sign Out';

  @override
  String get logoutConfirmTitle => 'Sign Out?';

  @override
  String get logoutConfirmMessage =>
      'Pending offline items remain safely queued until you sign in again.';

  @override
  String get syncStatusSynced => 'Synced';

  @override
  String get syncStatusPending => 'Pending';

  @override
  String get syncStatusSyncing => 'Syncing...';

  @override
  String get syncStatusFailed => 'Failed — Tap to Retry';

  @override
  String get catProject => 'Project';

  @override
  String get catMaintenance => 'Maintenance';

  @override
  String get catModification => 'Modification';

  @override
  String get catInstallation => 'Installation';

  @override
  String get statusNew => 'New';

  @override
  String get statusInProgress => 'In Progress';

  @override
  String get statusWaitingParts => 'Waiting Parts';

  @override
  String get statusWaitingDecision => 'Waiting Decision';

  @override
  String get statusCompleted => 'Completed';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get priorityLow => 'Low';

  @override
  String get priorityMedium => 'Medium';

  @override
  String get priorityHigh => 'High';

  @override
  String get priorityUrgent => 'Urgent';

  @override
  String get stageDesign => 'Design';

  @override
  String get stageProcurement => 'Procurement';

  @override
  String get stageFabrication => 'Fabrication';

  @override
  String get stageInstallation => 'Installation';

  @override
  String get stageTesting => 'Testing';

  @override
  String get stageOther => 'Other';

  @override
  String get taskTodo => 'To Do';

  @override
  String get taskInProgress => 'In Progress';

  @override
  String get taskBlocked => 'Blocked';

  @override
  String get taskDone => 'Done';

  @override
  String get updProgress => 'Progress';

  @override
  String get updIssue => 'Issue';

  @override
  String get updPartsRequest => 'Parts Request';

  @override
  String get updMilestone => 'Milestone';

  @override
  String get updSafety => 'Safety';

  @override
  String get updHandover => 'Handover';

  @override
  String get tagBefore => 'Before';

  @override
  String get tagDuring => 'During';

  @override
  String get tagAfter => 'After';

  @override
  String get tagDefect => 'Defect';

  @override
  String get tagDrawing => 'Drawing';

  @override
  String get tagGeneral => 'General';

  @override
  String get attPresent => 'Present';

  @override
  String get attAbsent => 'Absent';

  @override
  String get attLeave => 'Leave';

  @override
  String get attErrand => 'Errand';

  @override
  String get attLate => 'Late';

  @override
  String get attDayOff => 'Day Off';

  @override
  String get roleAdmin => 'Admin';

  @override
  String get roleEngineer => 'Lead Engineer';

  @override
  String get roleTechnician => 'Technician';

  @override
  String get roleManager => 'Dept. Manager';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get close => 'Close';

  @override
  String get ok => 'OK';

  @override
  String get retry => 'Retry';

  @override
  String get delete => 'Delete';

  @override
  String get errorGeneric => 'Something went wrong. Please try again.';

  @override
  String get tabDocuments => 'Documents';

  @override
  String get docNew => 'New Document';

  @override
  String get docUploadVersion => 'Upload New Version';

  @override
  String get docEmptyTitle => 'No design documents yet';

  @override
  String get docEmptySub =>
      'Upload SolidWorks (.SLDPRT, .SLDASM, .SLDDRW), AutoCAD (.DWG, .DXF), STEP, GLB, or PDF files for QA review.';

  @override
  String get docTitle => 'Document Title';

  @override
  String get docCode => 'Drawing / Part Code (Optional)';

  @override
  String get docDescription => 'Engineering Notes / Specs';

  @override
  String get docChangeSummary => 'Version Summary / What Changed';

  @override
  String get docPackAndGoHint =>
      'Tip: For SolidWorks assemblies (.SLDASM) & drawings (.SLDDRW), upload a Pack-and-Go .ZIP so referenced parts are included.';

  @override
  String get docPickFile => 'Select CAD / Design File';

  @override
  String get docUploading => 'Uploading...';

  @override
  String get docDownloadShare => 'Download / Share Original';

  @override
  String get qaApprove => 'Approve';

  @override
  String get qaRequestChanges => 'Request Changes';

  @override
  String get qaDecisionNote => 'Review Note / Feedback';

  @override
  String get qaPendingReview => 'Pending Review';

  @override
  String get qaApproved => 'Approved';

  @override
  String get qaChangesRequested => 'Changes Requested';

  @override
  String get qaSuperseded => 'Superseded';

  @override
  String get qaOpenCrs => 'Open Change Requests';

  @override
  String get docOpenStudio => 'Open 3D/2D Studio';
}
