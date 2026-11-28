class ChatMutePrefs {
  const ChatMutePrefs({
    this.muteAllChat = false,
    this.muteGroupChat = false,
    this.muteDirectChat = false,
    this.muteSystemAlerts = false,
  });

  final bool muteAllChat;
  final bool muteGroupChat;
  final bool muteDirectChat;
  final bool muteSystemAlerts;

  factory ChatMutePrefs.fromJson(Map<String, dynamic> json) {
    return ChatMutePrefs(
      muteAllChat: json['mute_all_chat'] == true,
      muteGroupChat: json['mute_group_chat'] == true,
      muteDirectChat: json['mute_direct_chat'] == true,
      muteSystemAlerts: json['mute_system_alerts'] == true,
    );
  }

  ChatMutePrefs copyWith({
    bool? muteAllChat,
    bool? muteGroupChat,
    bool? muteDirectChat,
    bool? muteSystemAlerts,
  }) {
    return ChatMutePrefs(
      muteAllChat: muteAllChat ?? this.muteAllChat,
      muteGroupChat: muteGroupChat ?? this.muteGroupChat,
      muteDirectChat: muteDirectChat ?? this.muteDirectChat,
      muteSystemAlerts: muteSystemAlerts ?? this.muteSystemAlerts,
    );
  }
}

class ChatMemberModel {
  const ChatMemberModel({
    required this.id,
    required this.username,
    required this.displayName,
    required this.role,
    this.jobTitle = '',
  });

  final int id;
  final String username;
  final String displayName;
  final String role;
  final String jobTitle;

  factory ChatMemberModel.fromJson(Map<String, dynamic> json) {
    return ChatMemberModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      username: json['username']?.toString() ?? '',
      displayName: json['display_name']?.toString() ?? json['username']?.toString() ?? '',
      role: json['role']?.toString() ?? '',
      jobTitle: json['job_title']?.toString() ?? '',
    );
  }
}

class ChatRoomModel {
  const ChatRoomModel({
    required this.id,
    required this.roomType,
    required this.titleAr,
    required this.titleEn,
    required this.membersCount,
    required this.isMuted,
    required this.unreadCount,
    required this.lastMessageId,
    required this.lastMessageSender,
    required this.lastMessagePreview,
    required this.lastMessageAt,
    this.otherUser,
  });

  final int id;
  final String roomType; // GROUP | DIRECT
  final String titleAr;
  final String titleEn;
  final ChatMemberModel? otherUser;
  final int membersCount;
  final bool isMuted;
  final int unreadCount;
  final int lastMessageId;
  final String lastMessageSender;
  final String lastMessagePreview;
  final String lastMessageAt;

  bool get isGroup => roomType == 'GROUP';

  String localizedTitle(bool isArabic) =>
      isArabic ? (titleAr.isNotEmpty ? titleAr : titleEn) : (titleEn.isNotEmpty ? titleEn : titleAr);

  ChatRoomModel copyWith({
    bool? isMuted,
    int? unreadCount,
    int? lastMessageId,
    String? lastMessageSender,
    String? lastMessagePreview,
    String? lastMessageAt,
  }) {
    return ChatRoomModel(
      id: id,
      roomType: roomType,
      titleAr: titleAr,
      titleEn: titleEn,
      otherUser: otherUser,
      membersCount: membersCount,
      isMuted: isMuted ?? this.isMuted,
      unreadCount: unreadCount ?? this.unreadCount,
      lastMessageId: lastMessageId ?? this.lastMessageId,
      lastMessageSender: lastMessageSender ?? this.lastMessageSender,
      lastMessagePreview: lastMessagePreview ?? this.lastMessagePreview,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
    );
  }

  factory ChatRoomModel.fromJson(Map<String, dynamic> json) {
    final other = json['other_user'] is Map<String, dynamic>
        ? ChatMemberModel.fromJson(json['other_user'] as Map<String, dynamic>)
        : null;
    return ChatRoomModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      roomType: json['room_type']?.toString() ?? 'DIRECT',
      titleAr: json['title_ar']?.toString() ?? '',
      titleEn: json['title_en']?.toString() ?? '',
      otherUser: other,
      membersCount: (json['members_count'] as num?)?.toInt() ?? 0,
      isMuted: json['is_muted'] == true,
      unreadCount: (json['unread_count'] as num?)?.toInt() ?? 0,
      lastMessageId: (json['last_message_id'] as num?)?.toInt() ?? 0,
      lastMessageSender: json['last_message_sender']?.toString() ?? '',
      lastMessagePreview: json['last_message_preview']?.toString() ?? '',
      lastMessageAt: json['last_message_at']?.toString() ?? '',
    );
  }
}

class ChatRefProject {
  const ChatRefProject({
    required this.id,
    required this.code,
    required this.title,
    required this.status,
    required this.progressPercent,
  });

  final int id;
  final String code;
  final String title;
  final String status;
  final int progressPercent;

  factory ChatRefProject.fromJson(Map<String, dynamic> json) {
    return ChatRefProject(
      id: (json['id'] as num?)?.toInt() ?? 0,
      code: json['code']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      progressPercent: (json['progress_percent'] as num?)?.toInt() ?? 0,
    );
  }
}

class ChatRefUpdate {
  const ChatRefUpdate({
    required this.id,
    required this.projectId,
    required this.projectCode,
    required this.projectTitle,
    required this.updateType,
    required this.authorName,
    required this.description,
  });

  final int id;
  final int projectId;
  final String projectCode;
  final String projectTitle;
  final String updateType;
  final String authorName;
  final String description;

  factory ChatRefUpdate.fromJson(Map<String, dynamic> json) {
    return ChatRefUpdate(
      id: (json['id'] as num?)?.toInt() ?? 0,
      projectId: (json['project_id'] as num?)?.toInt() ?? 0,
      projectCode: json['project_code']?.toString() ?? '',
      projectTitle: json['project_title']?.toString() ?? '',
      updateType: json['update_type']?.toString() ?? 'PROGRESS',
      authorName: json['author_name']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
    );
  }
}

class ChatReplyPreview {
  const ChatReplyPreview({
    required this.id,
    required this.senderName,
    required this.body,
  });

  final int id;
  final String senderName;
  final String body;

  factory ChatReplyPreview.fromJson(Map<String, dynamic> json) {
    return ChatReplyPreview(
      id: (json['id'] as num?)?.toInt() ?? 0,
      senderName: json['sender_name']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
    );
  }
}

class ChatMessageModel {
  const ChatMessageModel({
    required this.id,
    required this.roomId,
    required this.senderId,
    required this.senderUsername,
    required this.senderName,
    required this.senderRole,
    required this.body,
    required this.imageUrl,
    required this.createdAt,
    this.referencedProject,
    this.referencedUpdate,
    this.replyTo,
    this.mentionedUsernames = const [],
    this.isPending = false,
  });

  final int id;
  final int roomId;
  final int senderId;
  final String senderUsername;
  final String senderName;
  final String senderRole;
  final String body;
  final String imageUrl;
  final ChatRefProject? referencedProject;
  final ChatRefUpdate? referencedUpdate;
  final ChatReplyPreview? replyTo;
  final List<String> mentionedUsernames;
  final String createdAt;
  final bool isPending;

  Map<String, dynamic> toJson() => {
        'id': id,
        'room_id': roomId,
        'sender_id': senderId,
        'sender_username': senderUsername,
        'sender_name': senderName,
        'sender_role': senderRole,
        'body': body,
        'image_url': imageUrl,
        'referenced_project': referencedProject == null
            ? null
            : {
                'id': referencedProject!.id,
                'code': referencedProject!.code,
                'title': referencedProject!.title,
                'status': referencedProject!.status,
                'progress_percent': referencedProject!.progressPercent,
              },
        'referenced_update': referencedUpdate == null
            ? null
            : {
                'id': referencedUpdate!.id,
                'project_id': referencedUpdate!.projectId,
                'project_code': referencedUpdate!.projectCode,
                'project_title': referencedUpdate!.projectTitle,
                'update_type': referencedUpdate!.updateType,
                'author_name': referencedUpdate!.authorName,
                'description': referencedUpdate!.description,
              },
        'reply_to': replyTo == null
            ? null
            : {
                'id': replyTo!.id,
                'sender_name': replyTo!.senderName,
                'body': replyTo!.body,
              },
        'mentioned_usernames': mentionedUsernames,
        'created_at': createdAt,
        'is_pending': isPending,
      };

  factory ChatMessageModel.fromJson(Map<String, dynamic> json) {
    return ChatMessageModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      roomId: (json['room_id'] as num?)?.toInt() ?? 0,
      senderId: (json['sender_id'] as num?)?.toInt() ?? 0,
      senderUsername: json['sender_username']?.toString() ?? '',
      senderName: json['sender_name']?.toString() ?? '',
      senderRole: json['sender_role']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      imageUrl: json['image_url']?.toString() ?? '',
      referencedProject: json['referenced_project'] is Map<String, dynamic>
          ? ChatRefProject.fromJson(json['referenced_project'] as Map<String, dynamic>)
          : null,
      referencedUpdate: json['referenced_update'] is Map<String, dynamic>
          ? ChatRefUpdate.fromJson(json['referenced_update'] as Map<String, dynamic>)
          : null,
      replyTo: json['reply_to'] is Map<String, dynamic>
          ? ChatReplyPreview.fromJson(json['reply_to'] as Map<String, dynamic>)
          : null,
      mentionedUsernames: ((json['mentioned_usernames'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      createdAt: json['created_at']?.toString() ?? '',
      isPending: json['is_pending'] == true,
    );
  }
}

class ChatReferenceOptions {
  const ChatReferenceOptions({
    this.projects = const [],
    this.updates = const [],
    this.users = const [],
  });

  final List<ChatRefProject> projects;
  final List<ChatRefUpdate> updates;
  final List<ChatMemberModel> users;

  factory ChatReferenceOptions.fromJson(Map<String, dynamic> json) {
    return ChatReferenceOptions(
      projects: ((json['projects'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ChatRefProject.fromJson)
          .toList(),
      updates: ((json['updates'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ChatRefUpdate.fromJson)
          .toList(),
      users: ((json['users'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(ChatMemberModel.fromJson)
          .toList(),
    );
  }
}
