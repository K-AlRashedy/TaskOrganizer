// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'إدارة المشاريع والصيانة';

  @override
  String get appSubtitle => 'النظام الصناعي الميداني للمشاريع والصيانة';

  @override
  String get navDashboard => 'الرئيسية';

  @override
  String get navProjects => 'المشاريع';

  @override
  String get navAttendance => 'الحضور';

  @override
  String get navReports => 'التقارير';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get connLan => 'شبكة محلية';

  @override
  String get connRemote => 'اتصال خارجي';

  @override
  String get connOffline => 'أوفلاين';

  @override
  String get connChecking => 'جاري الفحص...';

  @override
  String connOfflinePending(int count) {
    return 'أوفلاين (بانتظار رفع $count)';
  }

  @override
  String connPendingBadge(int count) {
    return 'بانتظار رفع $count';
  }

  @override
  String get loginTitle => 'تسجيل الدخول';

  @override
  String get loginSubtitle =>
      'اتصل بسيرفر المصنع عبر الشبكة المحلية أو Tailscale';

  @override
  String get usernameLabel => 'اسم المستخدم';

  @override
  String get passwordLabel => 'كلمة المرور';

  @override
  String get signInButton => 'دخول';

  @override
  String get signingIn => 'جاري تسجيل الدخول...';

  @override
  String get invalidCredentials => 'اسم المستخدم أو كلمة المرور غير صحيحة.';

  @override
  String get networkErrorLogin =>
      'تعذر الوصول للسيرفر. تأكد من رابط الشبكة المحلية أو الرابط الخارجي.';

  @override
  String get fieldRequired => 'هذا الحقل مطلوب';

  @override
  String get serverSettings => 'إعدادات السيرفر';

  @override
  String get lanUrlLabel => 'رابط الشبكة المحلية (LAN HTTP)';

  @override
  String get remoteUrlLabel => 'الرابط الخارجي (Tailscale HTTPS)';

  @override
  String get saveServerUrls => 'حفظ الروابط';

  @override
  String get testConnections => 'اختبار الاتصال المزدوج';

  @override
  String get scanQrSetup => 'مسح QR للإعداد';

  @override
  String get qrScanTitle => 'مسح رمز إعداد السيرفر';

  @override
  String get qrScanHint =>
      'وجّه الكاميرا نحو رمز QR على هاتف المهندس أو شاشة الإدارة';

  @override
  String get qrAppliedSuccess =>
      'تم تحديث رابط الشبكة المحلية والرابط الخارجي بنجاح!';

  @override
  String get qrInvalidPayload => 'رمز QR لا يحتوي على روابط سيرفر صالحة.';

  @override
  String reachableMs(int ms) {
    return 'متصل ($ms مللي ثانية)';
  }

  @override
  String get unreachable => 'غير متصل';

  @override
  String get notConfigured => 'غير مُعد';

  @override
  String dashboardGreeting(String name) {
    return 'أهلاً، $name';
  }

  @override
  String get kpiActive => 'مشاريع نشطة';

  @override
  String get kpiBlocked => 'بانتظار قطع/قرار';

  @override
  String get kpiOverdue => 'متأخرة';

  @override
  String get kpiPresence => 'حضور اليوم';

  @override
  String get kpiCompletedMonth => 'مكتمل هذا الشهر';

  @override
  String get quickActions => 'إجراءات سريعة';

  @override
  String get actionLogUpdate => 'تسجيل تحديث';

  @override
  String get actionDailyRoster => 'حضور الفريق';

  @override
  String get actionDailySummary => 'الملخص اليومي';

  @override
  String get actionNewProject => 'مشروع جديد';

  @override
  String get recentActivity => 'أحدث التحديثات الميدانية';

  @override
  String get noRecentActivity => 'لم يتم تسجيل أي تحديثات ميدانية بعد.';

  @override
  String get pullToRefresh => 'اسحب للتحديث';

  @override
  String get projectsTitle => 'المشاريع والصيانة';

  @override
  String get searchProjectsHint => 'ابحث بالكود أو الاسم أو الموقع...';

  @override
  String get filterAll => 'الكل';

  @override
  String get filterInProgress => 'قيد التنفيذ';

  @override
  String get filterBlocked => 'متوقف / بانتظار';

  @override
  String get filterOverdue => 'متأخرة';

  @override
  String get filterCompleted => 'مكتملة';

  @override
  String get noProjectsFound => 'لا توجد مشاريع مطابقة للبحث.';

  @override
  String get createProjectTitle => 'إنشاء مشروع جديد';

  @override
  String get projectTitleLabel => 'اسم المشروع';

  @override
  String get projectLocationLabel => 'المنطقة / خط الإنتاج';

  @override
  String get projectDescriptionLabel => 'نطاق العمل والوصف الفني';

  @override
  String get projectCategoryLabel => 'التصنيف';

  @override
  String get projectPriorityLabel => 'الأولوية';

  @override
  String get projectStatusLabel => 'الحالة';

  @override
  String get projectTargetDateLabel => 'تاريخ الانتهاء المستهدف';

  @override
  String get projectBlockerReasonLabel => 'سبب التوقف / الانتظار';

  @override
  String get projectBlockerHint =>
      'اذكر قطعة الغيار المطلوبة أو القرار المنتظر...';

  @override
  String get projectCreatedSuccess => 'تم إنشاء المشروع بنجاح.';

  @override
  String get projectUpdatedSuccess => 'تم تحديث بيانات المشروع.';

  @override
  String get tabOverview => 'نظرة عامة';

  @override
  String get tabTasks => 'المهام';

  @override
  String get tabTimeline => 'سجل الموقع';

  @override
  String get statusSwitcher => 'تغيير الحالة';

  @override
  String get blockerBannerTitle => 'سبب التوقف / مطلوب إجراء';

  @override
  String get progressLabel => 'نسبة الإنجاز';

  @override
  String get targetDateLabel => 'الموعد المستهدف';

  @override
  String get startDateLabel => 'تاريخ البداية';

  @override
  String get leadEngineerLabel => 'المهندس المسؤول';

  @override
  String get assignedTeamLabel => 'الفريق المكلف';

  @override
  String overdueDaysBadge(int days) {
    return 'متأخر $days يوم';
  }

  @override
  String get addTaskButton => 'إضافة مهمة';

  @override
  String get taskTitleLabel => 'عنوان المهمة';

  @override
  String get taskStageLabel => 'المرحلة';

  @override
  String get taskWeightLabel => 'الوزن النسبي (1–10)';

  @override
  String get taskDueDateLabel => 'تاريخ الاستحقاق (اختياري)';

  @override
  String get noTasksYet => 'لا توجد مهام مضافة لهذا المشروع بعد.';

  @override
  String get noUpdatesYet => 'لا توجد تحديثات ميدانية لهذا المشروع بعد.';

  @override
  String commentsCount(int count) {
    return '$count تعليق';
  }

  @override
  String get writeCommentHint => 'اكتب تعليقاً أو اذكر زميلاً باستخدام @...';

  @override
  String get sendComment => 'إرسال';

  @override
  String get commentQueuedOffline =>
      'تم حفظ التعليق محلياً وسيتم رفعه تلقائياً.';

  @override
  String get taskQueuedOffline => 'تم حفظ حالة المهمة للمزامنة تلقائياً.';

  @override
  String get updateQueuedOffline =>
      'تم حفظ التحديث والصور أوفلاين في طابور المزامنة!';

  @override
  String get updatePublishedOnline => 'تم نشر التحديث الميداني بنجاح!';

  @override
  String get composerTitle => 'تسجيل تحديث ميداني';

  @override
  String get selectProjectLabel => 'المشروع';

  @override
  String get selectTaskOptionalLabel => 'المهمة المرتبطة (اختياري)';

  @override
  String get noTaskSelected => 'تحديث عام على المشروع';

  @override
  String get updateTypeLabel => 'نوع التحديث';

  @override
  String get locationNoteLabel => 'تفاصيل الموقع الدقيق';

  @override
  String get locationNoteHint => 'مثال: حفرة الجيربوكس الشمالية، لوحة رقم 3';

  @override
  String get descriptionLabel => 'ما الذي تم تنفيذه وكيف؟';

  @override
  String get descriptionHint =>
      'سجّل خطوات العمل والقياسات وقطع الغيار المستخدمة أو الملاحظات...';

  @override
  String get attachPhotosTitle => 'صور الموقع (ضغط WebP تلقائي)';

  @override
  String get cameraButton => 'كاميرا';

  @override
  String get galleryButton => 'المعرض';

  @override
  String get photoTagLabel => 'تصنيف الصورة';

  @override
  String get photoCaptionHint => 'وصف الصورة (اختياري)';

  @override
  String compressionSavings(String before, String after) {
    return '$before ← $after WebP';
  }

  @override
  String get submitUpdateButton => 'حفظ ونشر التحديث';

  @override
  String get savingUpdate => 'جاري الحفظ...';

  @override
  String get attendanceTitle => 'الحضور وتوزيع الفريق';

  @override
  String get tabDailyRoster => 'كشف اليوم';

  @override
  String get tabMonthlyReport => 'التقرير الشهري';

  @override
  String get saveRosterButton => 'حفظ كشف الحضور';

  @override
  String get rosterSavedOnline => 'تم حفظ كشف الحضور بنجاح!';

  @override
  String get rosterSavedOffline => 'تم حفظ كشف الحضور محلياً للمزامنة.';

  @override
  String get assignedProjectLabel => 'المشروع المكلف به اليوم';

  @override
  String get unassignedProject => 'بدون مشروع محدد';

  @override
  String get taskNoteHint => 'ملاحظة مهمة اليوم...';

  @override
  String get checkInLabel => 'الحضور';

  @override
  String get notRecordedYet => 'لم يُحفظ بعد';

  @override
  String onDutySummary(int onDuty, int total) {
    return '$onDuty / $total على رأس العمل';
  }

  @override
  String get monthlyProjectsWorked => 'المشاريع';

  @override
  String get monthlyUpdatesLogged => 'التحديثات';

  @override
  String get monthlyRecordedDays => 'الأيام';

  @override
  String get noAttendanceData => 'لا يوجد فنيون ميدانيون مسجلون.';

  @override
  String get reportsTitle => 'التقرير اليومي والملخصات';

  @override
  String get reportDateLabel => 'تاريخ التقرير';

  @override
  String get reportLangLabel => 'لغة التقرير';

  @override
  String get copyWhatsApp => 'نسخ لواتساب';

  @override
  String get copiedToClipboard => 'تم نسخ التقرير للحافظة!';

  @override
  String get shareSummary => 'مشاركة النص';

  @override
  String get downloadSharePdf => 'تحميل / مشاركة PDF';

  @override
  String get sendToTelegram => 'إرسال إلى تيليجرام';

  @override
  String get telegramSentSuccess =>
      'تم إرسال التقرير اليومي لمجموعة تيليجرام بنجاح!';

  @override
  String get telegramNotConfigured =>
      'بوت تيليجرام غير مُعد على السيرفر حالياً.';

  @override
  String get pdfGenerating => 'جاري تجهيز ملف PDF...';

  @override
  String get reportsOfflineNotice =>
      'اتصل بالشبكة المحلية أو الرابط الخارجي لتوليد التقرير اليومي وملف PDF.';

  @override
  String get reportsAccessDenied =>
      'التقارير اليومية متاحة للمهندسين ومديري الأقسام والإدارة فقط.';

  @override
  String get settingsTitle => 'الإعدادات والمزامنة';

  @override
  String get appearanceSection => 'اللغة والمظهر';

  @override
  String get languageLabel => 'لغة التطبيق';

  @override
  String get arabicOption => 'العربية (من اليمين لليسار)';

  @override
  String get englishOption => 'English (LTR)';

  @override
  String get themeLabel => 'السمة اللونية';

  @override
  String get themeSystem => 'النظام';

  @override
  String get themeLight => 'فاتح';

  @override
  String get themeDark => 'داكن';

  @override
  String get networkSection => 'الاتصال الذكي (LAN / Tailscale)';

  @override
  String get activeModeLabel => 'وضع الاتصال الحالي';

  @override
  String get showQrForTeam => 'عرض رمز QR لإعداد هواتف الفريق';

  @override
  String get syncQueueSection => 'طابور المزامنة أوفلاين';

  @override
  String get syncNowButton => 'مزامنة الآن';

  @override
  String get retryAllFailed => 'إعادة محاولة الفاشلة';

  @override
  String get retryItem => 'إعادة المحاولة';

  @override
  String get syncQueueEmpty =>
      'جميع البيانات متزامنة بالكامل! لا توجد عناصر معلقة.';

  @override
  String get cacheSection => 'التخزين المؤقت للصور';

  @override
  String get clearImageCache => 'مسح ذاكرة الصور المؤقتة';

  @override
  String get cacheCleared => 'تم مسح ذاكرة الصور المؤقتة.';

  @override
  String get accountSection => 'الحساب';

  @override
  String get logoutButton => 'تسجيل الخروج';

  @override
  String get logoutConfirmTitle => 'تسجيل الخروج؟';

  @override
  String get logoutConfirmMessage =>
      'ستظل العناصر غير المتزامنة محفوظة بأمان حتى تسجل الدخول مجدداً.';

  @override
  String get syncStatusSynced => 'تمت المزامنة';

  @override
  String get syncStatusPending => 'قيد الانتظار';

  @override
  String get syncStatusSyncing => 'جاري الرفع...';

  @override
  String get syncStatusFailed => 'فشل الرفع — اضغط للإعادة';

  @override
  String get catProject => 'مشروع';

  @override
  String get catMaintenance => 'صيانة';

  @override
  String get catModification => 'تعديل';

  @override
  String get catInstallation => 'تركيب';

  @override
  String get statusNew => 'جديد';

  @override
  String get statusInProgress => 'قيد التنفيذ';

  @override
  String get statusWaitingParts => 'بانتظار قطع غيار';

  @override
  String get statusWaitingDecision => 'بانتظار قرار';

  @override
  String get statusCompleted => 'مكتمل';

  @override
  String get statusCancelled => 'ملغي';

  @override
  String get priorityLow => 'منخفضة';

  @override
  String get priorityMedium => 'متوسطة';

  @override
  String get priorityHigh => 'عالية';

  @override
  String get priorityUrgent => 'عاجلة';

  @override
  String get stageDesign => 'التصميم';

  @override
  String get stageProcurement => 'المشتريات';

  @override
  String get stageFabrication => 'التصنيع';

  @override
  String get stageInstallation => 'التركيب';

  @override
  String get stageTesting => 'الاختبار';

  @override
  String get stageOther => 'أخرى';

  @override
  String get taskTodo => 'لم تبدأ';

  @override
  String get taskInProgress => 'قيد العمل';

  @override
  String get taskBlocked => 'متوقفة';

  @override
  String get taskDone => 'منجزة';

  @override
  String get updProgress => 'تقدم عمل';

  @override
  String get updIssue => 'عطل / مشكلة';

  @override
  String get updPartsRequest => 'طلب قطع غيار';

  @override
  String get updMilestone => 'إنجاز رئيسي';

  @override
  String get updSafety => 'سلامة مهنية';

  @override
  String get updHandover => 'تسليم';

  @override
  String get tagBefore => 'قبل';

  @override
  String get tagDuring => 'أثناء';

  @override
  String get tagAfter => 'بعد';

  @override
  String get tagDefect => 'عيب / عطل';

  @override
  String get tagDrawing => 'مخطط';

  @override
  String get tagGeneral => 'عام';

  @override
  String get attPresent => 'حاضر';

  @override
  String get attAbsent => 'غائب';

  @override
  String get attLeave => 'إجازة';

  @override
  String get attErrand => 'مأمورية';

  @override
  String get attLate => 'متأخر';

  @override
  String get attDayOff => 'راحة';

  @override
  String get roleAdmin => 'مدير النظام';

  @override
  String get roleEngineer => 'مهندس المشاريع والصيانة';

  @override
  String get roleTechnician => 'فني ميداني';

  @override
  String get roleManager => 'مدير القسم';

  @override
  String get cancel => 'إلغاء';

  @override
  String get save => 'حفظ';

  @override
  String get close => 'إغلاق';

  @override
  String get ok => 'حسناً';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get delete => 'حذف';

  @override
  String get errorGeneric => 'حدث خطأ غير متوقع. يرجى المحاولة مرة أخرى.';

  @override
  String get tabDocuments => 'ملفات التصميم';

  @override
  String get docNew => 'وثيقة تصميم جديدة';

  @override
  String get docUploadVersion => 'رفع إصدار جديد';

  @override
  String get docEmptyTitle => 'لا توجد ملفات تصميم حتى الآن';

  @override
  String get docEmptySub =>
      'ارفع ملفات SolidWorks (.SLDPRT, .SLDASM, .SLDDRW) أو AutoCAD (.DWG, .DXF) أو STEP/GLB/PDF لبدء المراجعة والاعتماد.';

  @override
  String get docTitle => 'اسم الرسمة / القطعة';

  @override
  String get docCode => 'كود اللوحة / القطعة (اختياري)';

  @override
  String get docDescription => 'ملاحظات هندسية / مواصفات';

  @override
  String get docChangeSummary => 'ملخص التعديلات في هذا الإصدار';

  @override
  String get docPackAndGoHint =>
      'نصيحة: للتجميعات (.SLDASM) ولوحات SolidWorks (.SLDDRW)، يُفضل رفع ملف Pack-and-Go .ZIP لتضمين كل القطع المرتبطة.';

  @override
  String get docPickFile => 'اختر ملف التصميم الأصلي';

  @override
  String get docUploading => 'جاري الرفع...';

  @override
  String get docDownloadShare => 'تحميل / مشاركة الملف الأصلي';

  @override
  String get qaApprove => 'اعتماد الإصدار';

  @override
  String get qaRequestChanges => 'رفض وطلب تعديل';

  @override
  String get qaDecisionNote => 'ملاحظات المراجعة / الاعتماد';

  @override
  String get qaPendingReview => 'قيد المراجعة';

  @override
  String get qaApproved => 'معتمد';

  @override
  String get qaChangesRequested => 'مطلوب تعديل';

  @override
  String get qaSuperseded => 'نسخة قديمة';

  @override
  String get qaOpenCrs => 'طلبات تعديل مفتوحة';

  @override
  String get docOpenStudio => 'فتح العارض الهندسي 3D/2D';
}
