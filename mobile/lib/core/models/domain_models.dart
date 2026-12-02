class UserModel {
  const UserModel({
    required this.id,
    required this.username,
    required this.firstName,
    required this.lastName,
    required this.displayName,
    required this.role,
    required this.jobTitle,
    this.email = '',
    this.phone = '',
    this.telegramChatId = '',
    this.preferredLanguage = 'ar',
    this.isActiveFieldMember = true,
  });

  final int id;
  final String username;
  final String firstName;
  final String lastName;
  final String displayName;
  final String role;
  final String jobTitle;
  final String email;
  final String phone;
  final String telegramChatId;
  final String preferredLanguage;
  final bool isActiveFieldMember;

  bool get isAdmin => role == 'ADMIN';
  bool get isEngineer => role == 'ENGINEER';
  bool get isTechnician => role == 'TECHNICIAN';
  bool get isManager => role == 'MANAGER';

  bool get canManageProjects => isAdmin || isEngineer;
  bool get canManageAttendance => isAdmin || isEngineer;
  bool get canLogUpdates => isAdmin || isEngineer || isManager || isTechnician;
  bool get canEditUpdates => isAdmin || isEngineer || isManager;
  bool get canDeleteUpdates => isAdmin;
  bool get isSupervisor => isAdmin || isEngineer || isManager;
  bool get canAccessReports => isAdmin || isEngineer || isManager;
  bool get canViewQrSetup => isAdmin || isEngineer;
  bool get canUploadDocuments => isAdmin || isEngineer || isManager;
  bool get canReviewDocuments => isAdmin || isManager;
  bool get canRequestDocumentChanges => isAdmin || isEngineer || isManager;

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final first = (json['first_name'] ?? '').toString();
    final last = (json['last_name'] ?? '').toString();
    final uname = (json['username'] ?? '').toString();
    final computed = '$first $last'.trim();
    return UserModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      username: uname,
      firstName: first,
      lastName: last,
      displayName: (json['display_name'] ?? '').toString().isNotEmpty
          ? json['display_name'].toString()
          : (computed.isNotEmpty ? computed : uname),
      role: (json['role'] ?? 'TECHNICIAN').toString(),
      jobTitle: (json['job_title'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      telegramChatId: (json['telegram_chat_id'] ?? '').toString(),
      preferredLanguage: (json['preferred_language'] ?? 'ar').toString(),
      isActiveFieldMember: json['is_active_field_member'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'first_name': firstName,
        'last_name': lastName,
        'display_name': displayName,
        'role': role,
        'job_title': jobTitle,
        'email': email,
        'phone': phone,
        'telegram_chat_id': telegramChatId,
        'preferred_language': preferredLanguage,
        'is_active_field_member': isActiveFieldMember,
      };
}

class ProjectModel {
  const ProjectModel({
    required this.id,
    required this.code,
    required this.title,
    required this.description,
    required this.location,
    required this.category,
    required this.status,
    required this.priority,
    required this.progressPercent,
    required this.manualProgress,
    required this.blockerReason,
    required this.isOverdue,
    this.startDate,
    this.targetDate,
    this.completedAt,
    this.leadEngineerId,
    this.leadEngineer,
    this.assignedMembers = const [],
    this.tasksCount = 0,
    this.completedTasksCount = 0,
    this.updatesCount = 0,
    this.updatedAt,
  });

  final int id;
  final String code;
  final String title;
  final String description;
  final String location;
  final String category;
  final String status;
  final String priority;
  final int progressPercent;
  final bool manualProgress;
  final String blockerReason;
  final bool isOverdue;
  final String? startDate;
  final String? targetDate;
  final String? completedAt;
  final int? leadEngineerId;
  final UserModel? leadEngineer;
  final List<UserModel> assignedMembers;
  final int tasksCount;
  final int completedTasksCount;
  final int updatesCount;
  final String? updatedAt;

  bool get isBlocked =>
      status == 'WAITING_PARTS' || status == 'WAITING_DECISION';

  int get daysOverdue {
    if (!isOverdue || targetDate == null) return 0;
    final parsed = DateTime.tryParse(targetDate!);
    if (parsed == null) return 0;
    final today = DateTime.now();
    final diff = DateTime(today.year, today.month, today.day)
        .difference(DateTime(parsed.year, parsed.month, parsed.day))
        .inDays;
    return diff > 0 ? diff : 0;
  }

  factory ProjectModel.fromJson(Map<String, dynamic> json) {
    final membersRaw = json['assigned_members_detail'] as List<dynamic>? ?? [];
    return ProjectModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: (json['code'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      location: (json['location'] ?? '').toString(),
      category: (json['category'] ?? 'PROJECT').toString(),
      status: (json['status'] ?? 'NEW').toString(),
      priority: (json['priority'] ?? 'MEDIUM').toString(),
      progressPercent: (json['progress_percent'] as num?)?.toInt() ?? 0,
      manualProgress: json['manual_progress'] as bool? ?? false,
      blockerReason: (json['blocker_reason'] ?? '').toString(),
      isOverdue: json['is_overdue'] as bool? ?? false,
      startDate: json['start_date']?.toString(),
      targetDate: json['target_date']?.toString(),
      completedAt: json['completed_at']?.toString(),
      leadEngineerId: (json['lead_engineer'] as num?)?.toInt(),
      leadEngineer: json['lead_engineer_detail'] is Map<String, dynamic>
          ? UserModel.fromJson(
              json['lead_engineer_detail'] as Map<String, dynamic>,
            )
          : null,
      assignedMembers: membersRaw
          .whereType<Map<String, dynamic>>()
          .map(UserModel.fromJson)
          .toList(),
      tasksCount: (json['tasks_count'] as num?)?.toInt() ?? 0,
      completedTasksCount:
          (json['completed_tasks_count'] as num?)?.toInt() ?? 0,
      updatesCount: (json['updates_count'] as num?)?.toInt() ?? 0,
      updatedAt: json['updated_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'title': title,
        'description': description,
        'location': location,
        'category': category,
        'status': status,
        'priority': priority,
        'progress_percent': progressPercent,
        'manual_progress': manualProgress,
        'blocker_reason': blockerReason,
        'is_overdue': isOverdue,
        'start_date': startDate,
        'target_date': targetDate,
        'completed_at': completedAt,
        'lead_engineer': leadEngineerId,
        'lead_engineer_detail': leadEngineer?.toJson(),
        'assigned_members_detail':
            assignedMembers.map((e) => e.toJson()).toList(),
        'tasks_count': tasksCount,
        'completed_tasks_count': completedTasksCount,
        'updates_count': updatesCount,
        'updated_at': updatedAt,
      };
}

class TaskModel {
  const TaskModel({
    required this.id,
    required this.projectId,
    this.projectCode = '',
    this.projectTitle = '',
    this.projectLocation = '',
    required this.title,
    required this.description,
    required this.stage,
    required this.status,
    required this.weight,
    required this.order,
    this.clientUuid,
    this.dueDate,
    this.completedAt,
    this.assignedTo = const [],
    this.createdBy,
    this.completedBy,
    this.projectProgressPercent,
    this.syncStatus = 'SYNCED',
  });

  final int id;
  final String? clientUuid;
  final int projectId;
  final String projectCode;
  final String projectTitle;
  final String projectLocation;
  final String title;
  final String description;
  final String stage;
  final String status;
  final int weight;
  final int order;
  final String? dueDate;
  final String? completedAt;
  final List<UserModel> assignedTo;
  final UserModel? createdBy;
  final UserModel? completedBy;
  final int? projectProgressPercent;
  final String syncStatus;

  bool get isDone => status == 'DONE';

  TaskModel copyWith({
    int? id,
    String? status,
    UserModel? completedBy,
    bool clearCompletedBy = false,
    String? syncStatus,
  }) {
    return TaskModel(
      id: id ?? this.id,
      clientUuid: clientUuid,
      projectId: projectId,
      projectCode: projectCode,
      projectTitle: projectTitle,
      projectLocation: projectLocation,
      title: title,
      description: description,
      stage: stage,
      status: status ?? this.status,
      weight: weight,
      order: order,
      dueDate: dueDate,
      completedAt: completedAt,
      assignedTo: assignedTo,
      createdBy: createdBy,
      completedBy: clearCompletedBy ? null : (completedBy ?? this.completedBy),
      projectProgressPercent: projectProgressPercent,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  factory TaskModel.fromJson(
    Map<String, dynamic> json, {
    String syncStatus = 'SYNCED',
  }) {
    final assignees = json['assigned_to_detail'] as List<dynamic>? ?? [];
    return TaskModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      clientUuid: json['client_uuid']?.toString(),
      projectId: (json['project'] as num?)?.toInt() ?? 0,
      projectCode: (json['project_code'] ?? '').toString(),
      projectTitle: (json['project_title'] ?? '').toString(),
      projectLocation: (json['project_location'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      stage: (json['stage'] ?? 'OTHER').toString(),
      status: (json['status'] ?? 'TODO').toString(),
      weight: (json['weight'] as num?)?.toInt() ?? 1,
      order: (json['order'] as num?)?.toInt() ?? 0,
      dueDate: json['due_date']?.toString(),
      completedAt: json['completed_at']?.toString(),
      assignedTo: assignees
          .whereType<Map<String, dynamic>>()
          .map(UserModel.fromJson)
          .toList(),
      createdBy: json['created_by_detail'] is Map<String, dynamic>
          ? UserModel.fromJson(json['created_by_detail'] as Map<String, dynamic>)
          : null,
      completedBy: json['completed_by_detail'] is Map<String, dynamic>
          ? UserModel.fromJson(
              json['completed_by_detail'] as Map<String, dynamic>,
            )
          : null,
      projectProgressPercent:
          (json['project_progress_percent'] as num?)?.toInt(),
      syncStatus: (json['sync_status'] ?? syncStatus).toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'client_uuid': clientUuid,
        'project': projectId,
        'project_code': projectCode,
        'project_title': projectTitle,
        'project_location': projectLocation,
        'title': title,
        'description': description,
        'stage': stage,
        'status': status,
        'weight': weight,
        'order': order,
        'due_date': dueDate,
        'completed_at': completedAt,
        'assigned_to_detail': assignedTo.map((e) => e.toJson()).toList(),
        'created_by_detail': createdBy?.toJson(),
        'completed_by_detail': completedBy?.toJson(),
        'project_progress_percent': projectProgressPercent,
        'sync_status': syncStatus,
      };
}

class UpdatePhotoModel {
  const UpdatePhotoModel({
    this.id = 0,
    this.clientUuid,
    this.imageUrl = '',
    this.thumbnailUrl = '',
    this.localPath,
    required this.photoTag,
    this.caption = '',
    this.uploadedAt,
  });

  final int id;
  final String? clientUuid;
  final String imageUrl;
  final String thumbnailUrl;
  final String? localPath;
  final String photoTag;
  final String caption;
  final String? uploadedAt;

  bool get isLocalOnly => localPath != null && imageUrl.isEmpty;

  factory UpdatePhotoModel.fromJson(Map<String, dynamic> json) {
    return UpdatePhotoModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      clientUuid: json['client_uuid']?.toString(),
      imageUrl: (json['image_url'] ?? '').toString(),
      thumbnailUrl: (json['thumbnail_url'] ?? json['image_url'] ?? '').toString(),
      localPath: json['local_path']?.toString(),
      photoTag: (json['photo_tag'] ?? 'GENERAL').toString(),
      caption: (json['caption'] ?? '').toString(),
      uploadedAt: json['uploaded_at']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'client_uuid': clientUuid,
        'image_url': imageUrl,
        'thumbnail_url': thumbnailUrl,
        'local_path': localPath,
        'photo_tag': photoTag,
        'caption': caption,
        'uploaded_at': uploadedAt,
      };
}

class UpdateCommentModel {
  const UpdateCommentModel({
    required this.id,
    this.clientUuid,
    required this.updateId,
    this.author,
    required this.authorName,
    required this.body,
    this.mentionedUsers = const [],
    required this.createdAt,
    this.syncStatus = 'SYNCED',
  });

  final int id;
  final String? clientUuid;
  final int updateId;
  final UserModel? author;
  final String authorName;
  final String body;
  final List<UserModel> mentionedUsers;
  final String createdAt;
  final String syncStatus;

  factory UpdateCommentModel.fromJson(
    Map<String, dynamic> json, {
    String syncStatus = 'SYNCED',
  }) {
    final authorDetail = json['author_detail'] is Map<String, dynamic>
        ? UserModel.fromJson(json['author_detail'] as Map<String, dynamic>)
        : null;
    final mentions = json['mentioned_users_detail'] as List<dynamic>? ?? [];
    return UpdateCommentModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      clientUuid: json['client_uuid']?.toString(),
      updateId: (json['update'] as num?)?.toInt() ?? 0,
      author: authorDetail,
      authorName: authorDetail?.displayName ??
          (json['author_name'] ?? 'User').toString(),
      body: (json['body'] ?? '').toString(),
      mentionedUsers: mentions
          .whereType<Map<String, dynamic>>()
          .map(UserModel.fromJson)
          .toList(),
      createdAt: (json['created_at'] ?? DateTime.now().toIso8601String())
          .toString(),
      syncStatus: (json['sync_status'] ?? syncStatus).toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'client_uuid': clientUuid,
        'update': updateId,
        'author_detail': author?.toJson(),
        'author_name': authorName,
        'body': body,
        'mentioned_users_detail':
            mentionedUsers.map((e) => e.toJson()).toList(),
        'created_at': createdAt,
        'sync_status': syncStatus,
      };
}

class ProjectUpdateModel {
  const ProjectUpdateModel({
    required this.id,
    this.clientUuid,
    required this.projectId,
    required this.projectCode,
    required this.projectTitle,
    this.projectLocation = '',
    this.taskId,
    this.taskTitle,
    this.author,
    required this.authorName,
    this.editedBy,
    this.editedByName,
    required this.updateType,
    required this.description,
    this.locationNote = '',
    required this.happenedAt,
    this.createdAt,
    this.updatedAt,
    this.photos = const [],
    this.comments = const [],
    this.commentsCount = 0,
    this.syncStatus = 'SYNCED',
  });

  final int id;
  final String? clientUuid;
  final int projectId;
  final String projectCode;
  final String projectTitle;
  final String projectLocation;
  final int? taskId;
  final String? taskTitle;
  final UserModel? author;
  final String authorName;
  final UserModel? editedBy;
  final String? editedByName;
  final String updateType;
  final String description;
  final String locationNote;
  final String happenedAt;
  final String? createdAt;
  final String? updatedAt;
  final List<UpdatePhotoModel> photos;
  final List<UpdateCommentModel> comments;
  final int commentsCount;
  final String syncStatus;

  factory ProjectUpdateModel.fromJson(
    Map<String, dynamic> json, {
    String syncStatus = 'SYNCED',
  }) {
    final authorDetail = json['author_detail'] is Map<String, dynamic>
        ? UserModel.fromJson(json['author_detail'] as Map<String, dynamic>)
        : null;
    final editedByDetail = json['edited_by_detail'] is Map<String, dynamic>
        ? UserModel.fromJson(json['edited_by_detail'] as Map<String, dynamic>)
        : null;
    final photosRaw = json['photos'] as List<dynamic>? ?? [];
    final commentsRaw = json['comments'] as List<dynamic>? ?? [];
    return ProjectUpdateModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      clientUuid: json['client_uuid']?.toString(),
      projectId: (json['project'] as num?)?.toInt() ?? 0,
      projectCode: (json['project_code'] ?? '').toString(),
      projectTitle: (json['project_title'] ?? '').toString(),
      projectLocation: (json['project_location'] ?? '').toString(),
      taskId: (json['task'] as num?)?.toInt(),
      taskTitle: json['task_title']?.toString(),
      author: authorDetail,
      authorName: authorDetail?.displayName ??
          (json['author_name'] ?? '').toString(),
      editedBy: editedByDetail,
      editedByName: editedByDetail?.displayName,
      updateType: (json['update_type'] ?? 'PROGRESS').toString(),
      description: (json['description'] ?? '').toString(),
      locationNote: (json['location_note'] ?? '').toString(),
      happenedAt: (json['happened_at'] ?? DateTime.now().toIso8601String())
          .toString(),
      createdAt: json['created_at']?.toString(),
      updatedAt: json['updated_at']?.toString(),
      photos: photosRaw
          .whereType<Map<String, dynamic>>()
          .map(UpdatePhotoModel.fromJson)
          .toList(),
      comments: commentsRaw
          .whereType<Map<String, dynamic>>()
          .map(UpdateCommentModel.fromJson)
          .toList(),
      commentsCount: (json['comments_count'] as num?)?.toInt() ??
          commentsRaw.length,
      syncStatus: (json['sync_status'] ?? syncStatus).toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'client_uuid': clientUuid,
        'project': projectId,
        'project_code': projectCode,
        'project_title': projectTitle,
        'project_location': projectLocation,
        'task': taskId,
        'task_title': taskTitle,
        'author_detail': author?.toJson(),
        'author_name': authorName,
        'edited_by_detail': editedBy?.toJson(),
        'update_type': updateType,
        'description': description,
        'location_note': locationNote,
        'happened_at': happenedAt,
        'created_at': createdAt,
        'updated_at': updatedAt,
        'photos': photos.map((e) => e.toJson()).toList(),
        'comments': comments.map((e) => e.toJson()).toList(),
        'comments_count': commentsCount,
        'sync_status': syncStatus,
      };
}

class AttendanceRecordModel {
  const AttendanceRecordModel({
    this.id,
    this.clientUuid,
    required this.date,
    required this.technicianId,
    required this.technician,
    required this.status,
    this.checkInTime,
    this.assignedProjectId,
    this.assignedProjectCode,
    this.assignedProjectTitle,
    this.assignedProjectIds = const [],
    this.assignedProjectsDetail = const [],
    this.assignedTaskNote = '',
    this.notes = '',
    this.isRecorded = false,
    this.syncStatus = 'SYNCED',
  });

  final int? id;
  final String? clientUuid;
  final String date;
  final int technicianId;
  final UserModel technician;
  final String status;
  final String? checkInTime;
  final int? assignedProjectId;
  final String? assignedProjectCode;
  final String? assignedProjectTitle;
  final List<int> assignedProjectIds;
  final List<Map<String, dynamic>> assignedProjectsDetail;
  final String assignedTaskNote;
  final String notes;
  final bool isRecorded;
  final String syncStatus;

  AttendanceRecordModel copyWith({
    String? status,
    String? checkInTime,
    bool clearCheckInTime = false,
    int? assignedProjectId,
    bool clearAssignedProject = false,
    String? assignedProjectCode,
    String? assignedProjectTitle,
    List<int>? assignedProjectIds,
    List<Map<String, dynamic>>? assignedProjectsDetail,
    String? assignedTaskNote,
    String? notes,
    bool? isRecorded,
    String? syncStatus,
  }) {
    return AttendanceRecordModel(
      id: id,
      clientUuid: clientUuid,
      date: date,
      technicianId: technicianId,
      technician: technician,
      status: status ?? this.status,
      checkInTime: clearCheckInTime ? null : (checkInTime ?? this.checkInTime),
      assignedProjectId: clearAssignedProject
          ? null
          : (assignedProjectId ?? this.assignedProjectId),
      assignedProjectCode: clearAssignedProject
          ? null
          : (assignedProjectCode ?? this.assignedProjectCode),
      assignedProjectTitle: clearAssignedProject
          ? null
          : (assignedProjectTitle ?? this.assignedProjectTitle),
      assignedProjectIds: clearAssignedProject
          ? const []
          : (assignedProjectIds ?? this.assignedProjectIds),
      assignedProjectsDetail: clearAssignedProject
          ? const []
          : (assignedProjectsDetail ?? this.assignedProjectsDetail),
      assignedTaskNote: assignedTaskNote ?? this.assignedTaskNote,
      notes: notes ?? this.notes,
      isRecorded: isRecorded ?? this.isRecorded,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  factory AttendanceRecordModel.fromJson(
    Map<String, dynamic> json, {
    String syncStatus = 'SYNCED',
  }) {
    final techMap = json['technician_detail'] is Map<String, dynamic>
        ? json['technician_detail'] as Map<String, dynamic>
        : <String, dynamic>{
            'id': json['technician'] ?? 0,
            'username': 'tech',
            'display_name': 'Technician',
          };
    final singleProjId = (json['assigned_project'] as num?)?.toInt();
    final rawIds = (json['assigned_projects'] as List<dynamic>? ?? [])
        .whereType<num>()
        .map((n) => n.toInt())
        .toList();
    final resolvedIds = rawIds.isNotEmpty
        ? rawIds
        : (singleProjId != null ? [singleProjId] : <int>[]);
    final rawDetail = (json['assigned_projects_detail'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    final rawStatus = (json['status'] ?? 'PRESENT').toString();
    final normalizedStatus = (rawStatus == 'ABSENT' || rawStatus == 'LEAVE')
        ? rawStatus
        : (rawStatus == 'DAY_OFF' ? 'LEAVE' : 'PRESENT');
    return AttendanceRecordModel(
      id: (json['id'] as num?)?.toInt(),
      clientUuid: json['client_uuid']?.toString(),
      date: (json['date'] ?? '').toString(),
      technicianId: (json['technician'] as num?)?.toInt() ?? 0,
      technician: UserModel.fromJson(techMap),
      status: normalizedStatus,
      checkInTime: json['check_in_time']?.toString(),
      assignedProjectId:
          resolvedIds.isNotEmpty ? resolvedIds.first : singleProjId,
      assignedProjectCode: json['assigned_project_code']?.toString(),
      assignedProjectTitle: json['assigned_project_title']?.toString(),
      assignedProjectIds: resolvedIds,
      assignedProjectsDetail: rawDetail,
      assignedTaskNote: (json['assigned_task_note'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
      isRecorded: json['is_recorded'] as bool? ?? (json['id'] != null),
      syncStatus: (json['sync_status'] ?? syncStatus).toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'client_uuid': clientUuid,
        'date': date,
        'technician': technicianId,
        'technician_detail': technician.toJson(),
        'status': status,
        'check_in_time': checkInTime,
        'assigned_project': assignedProjectId,
        'assigned_project_code': assignedProjectCode,
        'assigned_project_title': assignedProjectTitle,
        'assigned_projects': assignedProjectIds,
        'assigned_projects_detail': assignedProjectsDetail,
        'assigned_task_note': assignedTaskNote,
        'notes': notes,
        'is_recorded': isRecorded,
        'sync_status': syncStatus,
      };
}

class MonthlyTechnicianReportModel {
  const MonthlyTechnicianReportModel({
    required this.technician,
    required this.present,
    required this.absent,
    required this.late,
    required this.leave,
    required this.errand,
    required this.dayOff,
    required this.totalRecordedDays,
    required this.distinctProjectsCount,
    required this.updatesLogged,
    this.distinctProjects = const [],
  });

  final UserModel technician;
  final int present;
  final int absent;
  final int late;
  final int leave;
  final int errand;
  final int dayOff;
  final int totalRecordedDays;
  final int distinctProjectsCount;
  final int updatesLogged;
  final List<Map<String, dynamic>> distinctProjects;

  factory MonthlyTechnicianReportModel.fromJson(Map<String, dynamic> json) {
    final techMap = json['technician_detail'] as Map<String, dynamic>? ?? {};
    final projs = (json['distinct_projects'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .toList();
    return MonthlyTechnicianReportModel(
      technician: UserModel.fromJson(techMap),
      present: (json['present'] as num?)?.toInt() ?? 0,
      absent: (json['absent'] as num?)?.toInt() ?? 0,
      late: (json['late'] as num?)?.toInt() ?? 0,
      leave: (json['leave'] as num?)?.toInt() ?? 0,
      errand: (json['errand'] as num?)?.toInt() ?? 0,
      dayOff: (json['day_off'] as num?)?.toInt() ?? 0,
      totalRecordedDays: (json['total_recorded_days'] as num?)?.toInt() ?? 0,
      distinctProjectsCount:
          (json['distinct_projects_count'] as num?)?.toInt() ?? 0,
      updatesLogged: (json['updates_logged'] as num?)?.toInt() ?? 0,
      distinctProjects: projs,
    );
  }
}

class DashboardSummaryModel {
  const DashboardSummaryModel({
    required this.date,
    required this.openProjectsCount,
    required this.inProgressCount,
    required this.waitingPartsCount,
    required this.waitingDecisionCount,
    required this.blockedCount,
    required this.overdueCount,
    required this.completedThisMonthCount,
    required this.totalFieldMembers,
    required this.onDutyCount,
    required this.presentCount,
    required this.recentUpdates,
  });

  final String date;
  final int openProjectsCount;
  final int inProgressCount;
  final int waitingPartsCount;
  final int waitingDecisionCount;
  final int blockedCount;
  final int overdueCount;
  final int completedThisMonthCount;
  final int totalFieldMembers;
  final int onDutyCount;
  final int presentCount;
  final List<ProjectUpdateModel> recentUpdates;

  factory DashboardSummaryModel.fromJson(Map<String, dynamic> json) {
    final att = json['attendance_today'] as Map<String, dynamic>? ?? {};
    final updates = (json['recent_updates'] as List<dynamic>? ?? [])
        .whereType<Map<String, dynamic>>()
        .map(ProjectUpdateModel.fromJson)
        .toList();
    return DashboardSummaryModel(
      date: (json['date'] ?? '').toString(),
      openProjectsCount: (json['open_projects_count'] as num?)?.toInt() ?? 0,
      inProgressCount: (json['in_progress_count'] as num?)?.toInt() ?? 0,
      waitingPartsCount: (json['waiting_parts_count'] as num?)?.toInt() ?? 0,
      waitingDecisionCount:
          (json['waiting_decision_count'] as num?)?.toInt() ?? 0,
      blockedCount: (json['blocked_count'] as num?)?.toInt() ?? 0,
      overdueCount: (json['overdue_count'] as num?)?.toInt() ?? 0,
      completedThisMonthCount:
          (json['completed_this_month_count'] as num?)?.toInt() ?? 0,
      totalFieldMembers: (att['total_field_members'] as num?)?.toInt() ?? 0,
      onDutyCount: (att['on_duty_count'] as num?)?.toInt() ?? 0,
      presentCount: (att['present_count'] as num?)?.toInt() ?? 0,
      recentUpdates: updates,
    );
  }
}

class DailySummaryReportModel {
  const DailySummaryReportModel({
    required this.date,
    required this.lang,
    required this.factoryName,
    required this.formattedText,
    required this.onDuty,
    required this.totalMembers,
    required this.updatesGroupsCount,
    required this.blockersCount,
    required this.overdueCount,
  });

  final String date;
  final String lang;
  final String factoryName;
  final String formattedText;
  final int onDuty;
  final int totalMembers;
  final int updatesGroupsCount;
  final int blockersCount;
  final int overdueCount;

  factory DailySummaryReportModel.fromJson(Map<String, dynamic> json) {
    final att = json['attendance'] as Map<String, dynamic>? ?? {};
    final updates = json['updates_by_project'] as List<dynamic>? ?? [];
    final blockers = json['active_blockers'] as List<dynamic>? ?? [];
    final overdue = json['overdue_projects'] as List<dynamic>? ?? [];
    return DailySummaryReportModel(
      date: (json['date'] ?? '').toString(),
      lang: (json['lang'] ?? 'ar').toString(),
      factoryName: (json['factory_name'] ?? '').toString(),
      formattedText: (json['formatted_text'] ?? '').toString(),
      onDuty: (att['on_duty'] as num?)?.toInt() ?? 0,
      totalMembers: (att['total_members'] as num?)?.toInt() ?? 0,
      updatesGroupsCount: updates.length,
      blockersCount: blockers.length,
      overdueCount: overdue.length,
    );
  }
}

class SideTaskPhotoModel {
  const SideTaskPhotoModel({
    required this.id,
    required this.imageUrl,
    required this.thumbnailUrl,
    this.caption = '',
  });

  final int id;
  final String imageUrl;
  final String thumbnailUrl;
  final String caption;

  factory SideTaskPhotoModel.fromJson(Map<String, dynamic> json) {
    return SideTaskPhotoModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      imageUrl: (json['image_url'] ?? '').toString(),
      thumbnailUrl: (json['thumbnail_url'] ?? json['image_url'] ?? '').toString(),
      caption: (json['caption'] ?? '').toString(),
    );
  }
}

class SideTaskUpdateModel {
  const SideTaskUpdateModel({
    required this.id,
    required this.sideTaskId,
    this.author,
    required this.authorName,
    this.editedByName,
    required this.body,
    this.photos = const [],
    required this.createdAt,
  });

  final int id;
  final int sideTaskId;
  final UserModel? author;
  final String authorName;
  final String? editedByName;
  final String body;
  final List<SideTaskPhotoModel> photos;
  final String createdAt;

  factory SideTaskUpdateModel.fromJson(Map<String, dynamic> json) {
    final authorDetail = json['author_detail'] is Map<String, dynamic>
        ? UserModel.fromJson(json['author_detail'] as Map<String, dynamic>)
        : null;
    final editedDetail = json['edited_by_detail'] is Map<String, dynamic>
        ? UserModel.fromJson(json['edited_by_detail'] as Map<String, dynamic>)
        : null;
    final photosRaw = json['photos'] as List<dynamic>? ?? [];
    return SideTaskUpdateModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      sideTaskId: (json['side_task'] as num?)?.toInt() ?? 0,
      author: authorDetail,
      authorName: authorDetail?.displayName ?? '',
      editedByName: editedDetail?.displayName,
      body: (json['body'] ?? '').toString(),
      photos: photosRaw
          .whereType<Map<String, dynamic>>()
          .map(SideTaskPhotoModel.fromJson)
          .toList(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class SideTaskModel {
  const SideTaskModel({
    required this.id,
    required this.code,
    required this.title,
    this.source = '',
    this.description = '',
    this.whatHappened = '',
    required this.status,
    required this.priority,
    this.progressPercent = 0,
    this.createdBy,
    this.assignedTo = const [],
    this.completedBy,
    this.dueDate,
    this.updates = const [],
    this.updatesCount = 0,
  });

  final int id;
  final String code;
  final String title;
  final String source;
  final String description;
  final String whatHappened;
  final String status;
  final String priority;
  final int progressPercent;
  final UserModel? createdBy;
  final List<UserModel> assignedTo;
  final UserModel? completedBy;
  final String? dueDate;
  final List<SideTaskUpdateModel> updates;
  final int updatesCount;

  bool get isDone => status == 'DONE';

  factory SideTaskModel.fromJson(Map<String, dynamic> json) {
    final assignees = json['assigned_to_detail'] as List<dynamic>? ?? [];
    final upds = json['updates'] as List<dynamic>? ?? [];
    return SideTaskModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: (json['code'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      source: (json['source'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      whatHappened: (json['what_happened'] ?? '').toString(),
      status: (json['status'] ?? 'TODO').toString(),
      priority: (json['priority'] ?? 'MEDIUM').toString(),
      progressPercent: (json['progress_percent'] as num?)?.toInt() ?? 0,
      createdBy: json['created_by_detail'] is Map<String, dynamic>
          ? UserModel.fromJson(json['created_by_detail'] as Map<String, dynamic>)
          : null,
      assignedTo: assignees
          .whereType<Map<String, dynamic>>()
          .map(UserModel.fromJson)
          .toList(),
      completedBy: json['completed_by_detail'] is Map<String, dynamic>
          ? UserModel.fromJson(
              json['completed_by_detail'] as Map<String, dynamic>,
            )
          : null,
      dueDate: json['due_date']?.toString(),
      updates: upds
          .whereType<Map<String, dynamic>>()
          .map(SideTaskUpdateModel.fromJson)
          .toList(),
      updatesCount: (json['updates_count'] as num?)?.toInt() ?? upds.length,
    );
  }
}
