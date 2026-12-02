class DocumentUserSummary {
  const DocumentUserSummary({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
  });

  final int id;
  final String username;
  final String displayName;
  final String role;

  factory DocumentUserSummary.fromJson(Map<String, dynamic> json) {
    return DocumentUserSummary(
      id: (json['id'] as num?)?.toInt() ?? 0,
      username: (json['username'] ?? '').toString(),
      displayName: (json['display_name'] ?? json['username'] ?? '').toString(),
      role: (json['role'] ?? '').toString(),
    );
  }
}

class DocumentVersionModel {
  const DocumentVersionModel({
    required this.id,
    required this.documentId,
    required this.versionNumber,
    required this.label,
    required this.originalFilename,
    required this.originalExt,
    required this.fileSizeBytes,
    required this.viewableFormat,
    required this.conversionStatus,
    required this.conversionLog,
    required this.changeSummary,
    required this.qaStatus,
    required this.isLocked,
    required this.createdAt,
    required this.downloadUrl,
    this.viewableUrl,
    this.uploadedBy,
    this.reviewedBy,
    this.reviewedAt,
    this.reviewNote = '',
    this.openChangeRequestsCount = 0,
    this.annotationsCount = 0,
  });

  final int id;
  final int documentId;
  final int versionNumber;
  final String label;
  final String originalFilename;
  final String originalExt;
  final int fileSizeBytes;
  final String viewableFormat;
  final String conversionStatus;
  final String conversionLog;
  final String changeSummary;
  final String qaStatus;
  final bool isLocked;
  final String createdAt;
  final String downloadUrl;
  final String? viewableUrl;
  final DocumentUserSummary? uploadedBy;
  final DocumentUserSummary? reviewedBy;
  final String? reviewedAt;
  final String reviewNote;
  final int openChangeRequestsCount;
  final int annotationsCount;

  bool get isReady => conversionStatus == 'READY';
  bool get isPending =>
      conversionStatus == 'PENDING' || conversionStatus == 'PROCESSING';

  factory DocumentVersionModel.fromJson(Map<String, dynamic> json) {
    return DocumentVersionModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      documentId: (json['document'] as num?)?.toInt() ?? 0,
      versionNumber: (json['version_number'] as num?)?.toInt() ?? 1,
      label: (json['label'] ?? 'v${json['version_number'] ?? 1}').toString(),
      originalFilename: (json['original_filename'] ?? '').toString(),
      originalExt: (json['original_ext'] ?? '').toString(),
      fileSizeBytes: (json['file_size_bytes'] as num?)?.toInt() ?? 0,
      viewableFormat: (json['viewable_format'] ?? 'NONE').toString(),
      conversionStatus: (json['conversion_status'] ?? 'PENDING').toString(),
      conversionLog: (json['conversion_log'] ?? '').toString(),
      changeSummary: (json['change_summary'] ?? '').toString(),
      qaStatus: (json['qa_status'] ?? 'PENDING_REVIEW').toString(),
      isLocked: json['is_locked'] as bool? ?? false,
      createdAt: (json['created_at'] ?? '').toString(),
      downloadUrl: (json['download_url'] ?? '').toString(),
      viewableUrl: json['viewable_url']?.toString(),
      uploadedBy: json['uploaded_by'] is Map<String, dynamic>
          ? DocumentUserSummary.fromJson(
              json['uploaded_by'] as Map<String, dynamic>,
            )
          : null,
      reviewedBy: json['reviewed_by'] is Map<String, dynamic>
          ? DocumentUserSummary.fromJson(
              json['reviewed_by'] as Map<String, dynamic>,
            )
          : null,
      reviewedAt: json['reviewed_at']?.toString(),
      reviewNote: (json['review_note'] ?? '').toString(),
      openChangeRequestsCount:
          (json['open_change_requests_count'] as num?)?.toInt() ?? 0,
      annotationsCount: (json['annotations_count'] as num?)?.toInt() ?? 0,
    );
  }
}

class ProjectDocumentModel {
  const ProjectDocumentModel({
    required this.id,
    required this.projectId,
    required this.docCode,
    required this.title,
    required this.description,
    required this.docType,
    required this.currentStatus,
    required this.latestVersionNumber,
    required this.createdAt,
    required this.updatedAt,
    required this.viewerUrl,
    this.openChangeRequestsCount = 0,
    this.createdBy,
    this.latestVersion,
    this.versions = const [],
  });

  final int id;
  final int projectId;
  final String docCode;
  final String title;
  final String description;
  final String docType;
  final String currentStatus;
  final int latestVersionNumber;
  final String createdAt;
  final String updatedAt;
  final String viewerUrl;
  final int openChangeRequestsCount;
  final DocumentUserSummary? createdBy;
  final DocumentVersionModel? latestVersion;
  final List<DocumentVersionModel> versions;

  factory ProjectDocumentModel.fromJson(Map<String, dynamic> json) {
    final versRaw = json['versions'] as List?;
    final parsedVersions = versRaw == null
        ? const <DocumentVersionModel>[]
        : versRaw
              .whereType<Map<String, dynamic>>()
              .map(DocumentVersionModel.fromJson)
              .toList();

    return ProjectDocumentModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      projectId: (json['project'] as num?)?.toInt() ?? 0,
      docCode: (json['doc_code'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      docType: (json['doc_type'] ?? 'OTHER').toString(),
      currentStatus: (json['current_status'] ?? 'PENDING_REVIEW').toString(),
      latestVersionNumber:
          (json['latest_version_number'] as num?)?.toInt() ?? 0,
      createdAt: (json['created_at'] ?? '').toString(),
      updatedAt: (json['updated_at'] ?? '').toString(),
      viewerUrl: (json['viewer_url'] ?? '').toString(),
      openChangeRequestsCount:
          (json['open_change_requests_count'] as num?)?.toInt() ?? 0,
      createdBy: json['created_by'] is Map<String, dynamic>
          ? DocumentUserSummary.fromJson(
              json['created_by'] as Map<String, dynamic>,
            )
          : null,
      latestVersion: json['latest_version'] is Map<String, dynamic>
          ? DocumentVersionModel.fromJson(
              json['latest_version'] as Map<String, dynamic>,
            )
          : (parsedVersions.isNotEmpty ? parsedVersions.first : null),
      versions: parsedVersions,
    );
  }
}

class DocumentAnnotationModel {
  const DocumentAnnotationModel({
    required this.id,
    required this.pinNumber,
    required this.kind,
    required this.status,
    required this.body,
    required this.anchorType,
    required this.createdAt,
  });

  final int id;
  final int pinNumber;
  final String kind;
  final String status;
  final String body;
  final String anchorType;
  final String createdAt;

  factory DocumentAnnotationModel.fromJson(Map<String, dynamic> json) {
    return DocumentAnnotationModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      pinNumber: (json['pin_number'] as num?)?.toInt() ?? 0,
      kind: (json['kind'] ?? 'COMMENT').toString(),
      status: (json['status'] ?? 'OPEN').toString(),
      body: (json['body'] ?? '').toString(),
      anchorType: (json['anchor_type'] ?? 'GENERAL').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }
}

class DocumentViewerTicket {
  const DocumentViewerTicket({
    required this.ticket,
    required this.viewerPath,
  });

  final String ticket;
  final String viewerPath;

  factory DocumentViewerTicket.fromJson(Map<String, dynamic> json) {
    return DocumentViewerTicket(
      ticket: (json['ticket'] ?? '').toString(),
      viewerPath: (json['viewer_path'] ?? '').toString(),
    );
  }
}
