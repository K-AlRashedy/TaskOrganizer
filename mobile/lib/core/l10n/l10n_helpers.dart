import 'generated/app_localizations.dart';

class L10nLabels {
  L10nLabels._();

  static String category(AppLocalizations l10n, String code) => switch (code) {
        'PROJECT' => l10n.catProject,
        'MAINTENANCE' => l10n.catMaintenance,
        'MODIFICATION' => l10n.catModification,
        'INSTALLATION' => l10n.catInstallation,
        _ => code,
      };

  static String projectStatus(AppLocalizations l10n, String code) =>
      switch (code) {
        'NEW' => l10n.statusNew,
        'IN_PROGRESS' => l10n.statusInProgress,
        'WAITING_PARTS' => l10n.statusWaitingParts,
        'WAITING_DECISION' => l10n.statusWaitingDecision,
        'COMPLETED' => l10n.statusCompleted,
        'CANCELLED' => l10n.statusCancelled,
        _ => code,
      };

  static String priority(AppLocalizations l10n, String code) => switch (code) {
        'LOW' => l10n.priorityLow,
        'MEDIUM' => l10n.priorityMedium,
        'HIGH' => l10n.priorityHigh,
        'URGENT' => l10n.priorityUrgent,
        _ => code,
      };

  static String taskStage(AppLocalizations l10n, String code) => switch (code) {
        'DESIGN' => l10n.stageDesign,
        'PROCUREMENT' => l10n.stageProcurement,
        'FABRICATION' => l10n.stageFabrication,
        'INSTALLATION' => l10n.stageInstallation,
        'TESTING' => l10n.stageTesting,
        _ => l10n.stageOther,
      };

  static String taskStatus(AppLocalizations l10n, String code) =>
      switch (code) {
        'TODO' => l10n.taskTodo,
        'IN_PROGRESS' => l10n.taskInProgress,
        'BLOCKED' => l10n.taskBlocked,
        'DONE' => l10n.taskDone,
        _ => code,
      };

  static String updateType(AppLocalizations l10n, String code) =>
      switch (code) {
        'PROGRESS' => l10n.updProgress,
        'ISSUE' => l10n.updIssue,
        'PARTS_REQUEST' => l10n.updPartsRequest,
        'MILESTONE' => l10n.updMilestone,
        'SAFETY' => l10n.updSafety,
        'HANDOVER' => l10n.updHandover,
        _ => code,
      };

  static String photoTag(AppLocalizations l10n, String code) => switch (code) {
        'BEFORE' => l10n.tagBefore,
        'DURING' => l10n.tagDuring,
        'AFTER' => l10n.tagAfter,
        'DEFECT' => l10n.tagDefect,
        'DRAWING' => l10n.tagDrawing,
        _ => l10n.tagGeneral,
      };

  static String attendanceStatus(AppLocalizations l10n, String code) =>
      switch (code) {
        'PRESENT' => l10n.attPresent,
        'ABSENT' => l10n.attAbsent,
        'LEAVE' => l10n.attLeave,
        'ERRAND' => l10n.attErrand,
        'LATE' => l10n.attLate,
        'DAY_OFF' => l10n.attDayOff,
        _ => code,
      };

  static String role(AppLocalizations l10n, String code) => switch (code) {
        'ADMIN' => l10n.roleAdmin,
        'ENGINEER' => l10n.roleEngineer,
        'TECHNICIAN' => l10n.roleTechnician,
        'MANAGER' => l10n.roleManager,
        _ => code,
      };

  static String syncStatus(AppLocalizations l10n, String code) =>
      switch (code) {
        'SYNCED' => l10n.syncStatusSynced,
        'SYNCING' => l10n.syncStatusSyncing,
        'FAILED' => l10n.syncStatusFailed,
        _ => l10n.syncStatusPending,
      };
}
