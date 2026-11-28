class AppConstants {
  AppConstants._();

  static const String defaultLanUrl = 'http://10.3.16.11:8000';
  static const String defaultRemoteUrl = 'https://sr-test.tail49059a.ts.net';

  static const Duration lanProbeTimeout = Duration(milliseconds: 1000);
  static const Duration remoteProbeTimeout = Duration(milliseconds: 3500);
  static const Duration apiConnectTimeout = Duration(seconds: 8);
  static const Duration apiReceiveTimeout = Duration(seconds: 25);

  static const String prefLanUrl = 'server_lan_url';
  static const String prefRemoteUrl = 'server_remote_url';
  static const String prefLocale = 'app_locale_code';
  static const String prefThemeMode = 'app_theme_mode';

  static const String secureAccessToken = 'jwt_access_token';
  static const String secureRefreshToken = 'jwt_refresh_token';
  static const String secureCachedUser = 'cached_current_user_json';

  static const List<String> projectCategories = [
    'PROJECT',
    'MAINTENANCE',
    'MODIFICATION',
    'INSTALLATION',
  ];

  static const List<String> projectStatuses = [
    'NEW',
    'IN_PROGRESS',
    'WAITING_PARTS',
    'WAITING_DECISION',
    'COMPLETED',
    'CANCELLED',
  ];

  static const List<String> projectPriorities = [
    'LOW',
    'MEDIUM',
    'HIGH',
    'URGENT',
  ];

  static const List<String> taskStages = [
    'DESIGN',
    'PROCUREMENT',
    'FABRICATION',
    'INSTALLATION',
    'TESTING',
    'OTHER',
  ];

  static const List<String> taskStatuses = [
    'TODO',
    'IN_PROGRESS',
    'BLOCKED',
    'DONE',
  ];

  static const List<String> updateTypes = [
    'PROGRESS',
    'ISSUE',
    'PARTS_REQUEST',
    'MILESTONE',
    'SAFETY',
    'HANDOVER',
  ];

  static const List<String> photoTags = [
    'BEFORE',
    'DURING',
    'AFTER',
    'DEFECT',
    'DRAWING',
    'GENERAL',
  ];

  static const List<String> attendanceStatuses = [
    'PRESENT',
    'LATE',
    'ABSENT',
    'LEAVE',
    'ERRAND',
    'DAY_OFF',
  ];
}
