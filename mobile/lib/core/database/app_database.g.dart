// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $CachedUsersTable extends CachedUsers
    with TableInfo<$CachedUsersTable, CachedUser> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedUsersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _usernameMeta =
      const VerificationMeta('username');
  @override
  late final GeneratedColumn<String> username = GeneratedColumn<String>(
      'username', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _displayNameMeta =
      const VerificationMeta('displayName');
  @override
  late final GeneratedColumn<String> displayName = GeneratedColumn<String>(
      'display_name', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _roleMeta = const VerificationMeta('role');
  @override
  late final GeneratedColumn<String> role = GeneratedColumn<String>(
      'role', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _isActiveFieldMemberMeta =
      const VerificationMeta('isActiveFieldMember');
  @override
  late final GeneratedColumn<bool> isActiveFieldMember = GeneratedColumn<bool>(
      'is_active_field_member', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("is_active_field_member" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _jsonPayloadMeta =
      const VerificationMeta('jsonPayload');
  @override
  late final GeneratedColumn<String> jsonPayload = GeneratedColumn<String>(
      'json_payload', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, username, displayName, role, isActiveFieldMember, jsonPayload];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_users';
  @override
  VerificationContext validateIntegrity(Insertable<CachedUser> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('username')) {
      context.handle(_usernameMeta,
          username.isAcceptableOrUnknown(data['username']!, _usernameMeta));
    } else if (isInserting) {
      context.missing(_usernameMeta);
    }
    if (data.containsKey('display_name')) {
      context.handle(
          _displayNameMeta,
          displayName.isAcceptableOrUnknown(
              data['display_name']!, _displayNameMeta));
    } else if (isInserting) {
      context.missing(_displayNameMeta);
    }
    if (data.containsKey('role')) {
      context.handle(
          _roleMeta, role.isAcceptableOrUnknown(data['role']!, _roleMeta));
    } else if (isInserting) {
      context.missing(_roleMeta);
    }
    if (data.containsKey('is_active_field_member')) {
      context.handle(
          _isActiveFieldMemberMeta,
          isActiveFieldMember.isAcceptableOrUnknown(
              data['is_active_field_member']!, _isActiveFieldMemberMeta));
    }
    if (data.containsKey('json_payload')) {
      context.handle(
          _jsonPayloadMeta,
          jsonPayload.isAcceptableOrUnknown(
              data['json_payload']!, _jsonPayloadMeta));
    } else if (isInserting) {
      context.missing(_jsonPayloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CachedUser map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedUser(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      username: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}username'])!,
      displayName: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}display_name'])!,
      role: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}role'])!,
      isActiveFieldMember: attachedDatabase.typeMapping.read(
          DriftSqlType.bool, data['${effectivePrefix}is_active_field_member'])!,
      jsonPayload: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}json_payload'])!,
    );
  }

  @override
  $CachedUsersTable createAlias(String alias) {
    return $CachedUsersTable(attachedDatabase, alias);
  }
}

class CachedUser extends DataClass implements Insertable<CachedUser> {
  final int id;
  final String username;
  final String displayName;
  final String role;
  final bool isActiveFieldMember;
  final String jsonPayload;
  const CachedUser(
      {required this.id,
      required this.username,
      required this.displayName,
      required this.role,
      required this.isActiveFieldMember,
      required this.jsonPayload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['username'] = Variable<String>(username);
    map['display_name'] = Variable<String>(displayName);
    map['role'] = Variable<String>(role);
    map['is_active_field_member'] = Variable<bool>(isActiveFieldMember);
    map['json_payload'] = Variable<String>(jsonPayload);
    return map;
  }

  CachedUsersCompanion toCompanion(bool nullToAbsent) {
    return CachedUsersCompanion(
      id: Value(id),
      username: Value(username),
      displayName: Value(displayName),
      role: Value(role),
      isActiveFieldMember: Value(isActiveFieldMember),
      jsonPayload: Value(jsonPayload),
    );
  }

  factory CachedUser.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedUser(
      id: serializer.fromJson<int>(json['id']),
      username: serializer.fromJson<String>(json['username']),
      displayName: serializer.fromJson<String>(json['displayName']),
      role: serializer.fromJson<String>(json['role']),
      isActiveFieldMember:
          serializer.fromJson<bool>(json['isActiveFieldMember']),
      jsonPayload: serializer.fromJson<String>(json['jsonPayload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'username': serializer.toJson<String>(username),
      'displayName': serializer.toJson<String>(displayName),
      'role': serializer.toJson<String>(role),
      'isActiveFieldMember': serializer.toJson<bool>(isActiveFieldMember),
      'jsonPayload': serializer.toJson<String>(jsonPayload),
    };
  }

  CachedUser copyWith(
          {int? id,
          String? username,
          String? displayName,
          String? role,
          bool? isActiveFieldMember,
          String? jsonPayload}) =>
      CachedUser(
        id: id ?? this.id,
        username: username ?? this.username,
        displayName: displayName ?? this.displayName,
        role: role ?? this.role,
        isActiveFieldMember: isActiveFieldMember ?? this.isActiveFieldMember,
        jsonPayload: jsonPayload ?? this.jsonPayload,
      );
  CachedUser copyWithCompanion(CachedUsersCompanion data) {
    return CachedUser(
      id: data.id.present ? data.id.value : this.id,
      username: data.username.present ? data.username.value : this.username,
      displayName:
          data.displayName.present ? data.displayName.value : this.displayName,
      role: data.role.present ? data.role.value : this.role,
      isActiveFieldMember: data.isActiveFieldMember.present
          ? data.isActiveFieldMember.value
          : this.isActiveFieldMember,
      jsonPayload:
          data.jsonPayload.present ? data.jsonPayload.value : this.jsonPayload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedUser(')
          ..write('id: $id, ')
          ..write('username: $username, ')
          ..write('displayName: $displayName, ')
          ..write('role: $role, ')
          ..write('isActiveFieldMember: $isActiveFieldMember, ')
          ..write('jsonPayload: $jsonPayload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, username, displayName, role, isActiveFieldMember, jsonPayload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedUser &&
          other.id == this.id &&
          other.username == this.username &&
          other.displayName == this.displayName &&
          other.role == this.role &&
          other.isActiveFieldMember == this.isActiveFieldMember &&
          other.jsonPayload == this.jsonPayload);
}

class CachedUsersCompanion extends UpdateCompanion<CachedUser> {
  final Value<int> id;
  final Value<String> username;
  final Value<String> displayName;
  final Value<String> role;
  final Value<bool> isActiveFieldMember;
  final Value<String> jsonPayload;
  const CachedUsersCompanion({
    this.id = const Value.absent(),
    this.username = const Value.absent(),
    this.displayName = const Value.absent(),
    this.role = const Value.absent(),
    this.isActiveFieldMember = const Value.absent(),
    this.jsonPayload = const Value.absent(),
  });
  CachedUsersCompanion.insert({
    this.id = const Value.absent(),
    required String username,
    required String displayName,
    required String role,
    this.isActiveFieldMember = const Value.absent(),
    required String jsonPayload,
  })  : username = Value(username),
        displayName = Value(displayName),
        role = Value(role),
        jsonPayload = Value(jsonPayload);
  static Insertable<CachedUser> custom({
    Expression<int>? id,
    Expression<String>? username,
    Expression<String>? displayName,
    Expression<String>? role,
    Expression<bool>? isActiveFieldMember,
    Expression<String>? jsonPayload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (username != null) 'username': username,
      if (displayName != null) 'display_name': displayName,
      if (role != null) 'role': role,
      if (isActiveFieldMember != null)
        'is_active_field_member': isActiveFieldMember,
      if (jsonPayload != null) 'json_payload': jsonPayload,
    });
  }

  CachedUsersCompanion copyWith(
      {Value<int>? id,
      Value<String>? username,
      Value<String>? displayName,
      Value<String>? role,
      Value<bool>? isActiveFieldMember,
      Value<String>? jsonPayload}) {
    return CachedUsersCompanion(
      id: id ?? this.id,
      username: username ?? this.username,
      displayName: displayName ?? this.displayName,
      role: role ?? this.role,
      isActiveFieldMember: isActiveFieldMember ?? this.isActiveFieldMember,
      jsonPayload: jsonPayload ?? this.jsonPayload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (username.present) {
      map['username'] = Variable<String>(username.value);
    }
    if (displayName.present) {
      map['display_name'] = Variable<String>(displayName.value);
    }
    if (role.present) {
      map['role'] = Variable<String>(role.value);
    }
    if (isActiveFieldMember.present) {
      map['is_active_field_member'] = Variable<bool>(isActiveFieldMember.value);
    }
    if (jsonPayload.present) {
      map['json_payload'] = Variable<String>(jsonPayload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedUsersCompanion(')
          ..write('id: $id, ')
          ..write('username: $username, ')
          ..write('displayName: $displayName, ')
          ..write('role: $role, ')
          ..write('isActiveFieldMember: $isActiveFieldMember, ')
          ..write('jsonPayload: $jsonPayload')
          ..write(')'))
        .toString();
  }
}

class $CachedProjectsTable extends CachedProjects
    with TableInfo<$CachedProjectsTable, CachedProject> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedProjectsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _codeMeta = const VerificationMeta('code');
  @override
  late final GeneratedColumn<String> code = GeneratedColumn<String>(
      'code', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
      'title', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _locationMeta =
      const VerificationMeta('location');
  @override
  late final GeneratedColumn<String> location = GeneratedColumn<String>(
      'location', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _priorityMeta =
      const VerificationMeta('priority');
  @override
  late final GeneratedColumn<String> priority = GeneratedColumn<String>(
      'priority', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _progressPercentMeta =
      const VerificationMeta('progressPercent');
  @override
  late final GeneratedColumn<int> progressPercent = GeneratedColumn<int>(
      'progress_percent', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _isOverdueMeta =
      const VerificationMeta('isOverdue');
  @override
  late final GeneratedColumn<bool> isOverdue = GeneratedColumn<bool>(
      'is_overdue', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_overdue" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _updatedAtMeta =
      const VerificationMeta('updatedAt');
  @override
  late final GeneratedColumn<String> updatedAt = GeneratedColumn<String>(
      'updated_at', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _jsonPayloadMeta =
      const VerificationMeta('jsonPayload');
  @override
  late final GeneratedColumn<String> jsonPayload = GeneratedColumn<String>(
      'json_payload', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        code,
        title,
        location,
        status,
        priority,
        progressPercent,
        isOverdue,
        updatedAt,
        jsonPayload
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_projects';
  @override
  VerificationContext validateIntegrity(Insertable<CachedProject> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('code')) {
      context.handle(
          _codeMeta, code.isAcceptableOrUnknown(data['code']!, _codeMeta));
    } else if (isInserting) {
      context.missing(_codeMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
          _titleMeta, title.isAcceptableOrUnknown(data['title']!, _titleMeta));
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('location')) {
      context.handle(_locationMeta,
          location.isAcceptableOrUnknown(data['location']!, _locationMeta));
    } else if (isInserting) {
      context.missing(_locationMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('priority')) {
      context.handle(_priorityMeta,
          priority.isAcceptableOrUnknown(data['priority']!, _priorityMeta));
    } else if (isInserting) {
      context.missing(_priorityMeta);
    }
    if (data.containsKey('progress_percent')) {
      context.handle(
          _progressPercentMeta,
          progressPercent.isAcceptableOrUnknown(
              data['progress_percent']!, _progressPercentMeta));
    }
    if (data.containsKey('is_overdue')) {
      context.handle(_isOverdueMeta,
          isOverdue.isAcceptableOrUnknown(data['is_overdue']!, _isOverdueMeta));
    }
    if (data.containsKey('updated_at')) {
      context.handle(_updatedAtMeta,
          updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta));
    }
    if (data.containsKey('json_payload')) {
      context.handle(
          _jsonPayloadMeta,
          jsonPayload.isAcceptableOrUnknown(
              data['json_payload']!, _jsonPayloadMeta));
    } else if (isInserting) {
      context.missing(_jsonPayloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  CachedProject map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedProject(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      code: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}code'])!,
      title: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}title'])!,
      location: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}location'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      priority: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}priority'])!,
      progressPercent: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}progress_percent'])!,
      isOverdue: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_overdue'])!,
      updatedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}updated_at'])!,
      jsonPayload: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}json_payload'])!,
    );
  }

  @override
  $CachedProjectsTable createAlias(String alias) {
    return $CachedProjectsTable(attachedDatabase, alias);
  }
}

class CachedProject extends DataClass implements Insertable<CachedProject> {
  final int id;
  final String code;
  final String title;
  final String location;
  final String status;
  final String priority;
  final int progressPercent;
  final bool isOverdue;
  final String updatedAt;
  final String jsonPayload;
  const CachedProject(
      {required this.id,
      required this.code,
      required this.title,
      required this.location,
      required this.status,
      required this.priority,
      required this.progressPercent,
      required this.isOverdue,
      required this.updatedAt,
      required this.jsonPayload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['code'] = Variable<String>(code);
    map['title'] = Variable<String>(title);
    map['location'] = Variable<String>(location);
    map['status'] = Variable<String>(status);
    map['priority'] = Variable<String>(priority);
    map['progress_percent'] = Variable<int>(progressPercent);
    map['is_overdue'] = Variable<bool>(isOverdue);
    map['updated_at'] = Variable<String>(updatedAt);
    map['json_payload'] = Variable<String>(jsonPayload);
    return map;
  }

  CachedProjectsCompanion toCompanion(bool nullToAbsent) {
    return CachedProjectsCompanion(
      id: Value(id),
      code: Value(code),
      title: Value(title),
      location: Value(location),
      status: Value(status),
      priority: Value(priority),
      progressPercent: Value(progressPercent),
      isOverdue: Value(isOverdue),
      updatedAt: Value(updatedAt),
      jsonPayload: Value(jsonPayload),
    );
  }

  factory CachedProject.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedProject(
      id: serializer.fromJson<int>(json['id']),
      code: serializer.fromJson<String>(json['code']),
      title: serializer.fromJson<String>(json['title']),
      location: serializer.fromJson<String>(json['location']),
      status: serializer.fromJson<String>(json['status']),
      priority: serializer.fromJson<String>(json['priority']),
      progressPercent: serializer.fromJson<int>(json['progressPercent']),
      isOverdue: serializer.fromJson<bool>(json['isOverdue']),
      updatedAt: serializer.fromJson<String>(json['updatedAt']),
      jsonPayload: serializer.fromJson<String>(json['jsonPayload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'code': serializer.toJson<String>(code),
      'title': serializer.toJson<String>(title),
      'location': serializer.toJson<String>(location),
      'status': serializer.toJson<String>(status),
      'priority': serializer.toJson<String>(priority),
      'progressPercent': serializer.toJson<int>(progressPercent),
      'isOverdue': serializer.toJson<bool>(isOverdue),
      'updatedAt': serializer.toJson<String>(updatedAt),
      'jsonPayload': serializer.toJson<String>(jsonPayload),
    };
  }

  CachedProject copyWith(
          {int? id,
          String? code,
          String? title,
          String? location,
          String? status,
          String? priority,
          int? progressPercent,
          bool? isOverdue,
          String? updatedAt,
          String? jsonPayload}) =>
      CachedProject(
        id: id ?? this.id,
        code: code ?? this.code,
        title: title ?? this.title,
        location: location ?? this.location,
        status: status ?? this.status,
        priority: priority ?? this.priority,
        progressPercent: progressPercent ?? this.progressPercent,
        isOverdue: isOverdue ?? this.isOverdue,
        updatedAt: updatedAt ?? this.updatedAt,
        jsonPayload: jsonPayload ?? this.jsonPayload,
      );
  CachedProject copyWithCompanion(CachedProjectsCompanion data) {
    return CachedProject(
      id: data.id.present ? data.id.value : this.id,
      code: data.code.present ? data.code.value : this.code,
      title: data.title.present ? data.title.value : this.title,
      location: data.location.present ? data.location.value : this.location,
      status: data.status.present ? data.status.value : this.status,
      priority: data.priority.present ? data.priority.value : this.priority,
      progressPercent: data.progressPercent.present
          ? data.progressPercent.value
          : this.progressPercent,
      isOverdue: data.isOverdue.present ? data.isOverdue.value : this.isOverdue,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
      jsonPayload:
          data.jsonPayload.present ? data.jsonPayload.value : this.jsonPayload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedProject(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('title: $title, ')
          ..write('location: $location, ')
          ..write('status: $status, ')
          ..write('priority: $priority, ')
          ..write('progressPercent: $progressPercent, ')
          ..write('isOverdue: $isOverdue, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('jsonPayload: $jsonPayload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, code, title, location, status, priority,
      progressPercent, isOverdue, updatedAt, jsonPayload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedProject &&
          other.id == this.id &&
          other.code == this.code &&
          other.title == this.title &&
          other.location == this.location &&
          other.status == this.status &&
          other.priority == this.priority &&
          other.progressPercent == this.progressPercent &&
          other.isOverdue == this.isOverdue &&
          other.updatedAt == this.updatedAt &&
          other.jsonPayload == this.jsonPayload);
}

class CachedProjectsCompanion extends UpdateCompanion<CachedProject> {
  final Value<int> id;
  final Value<String> code;
  final Value<String> title;
  final Value<String> location;
  final Value<String> status;
  final Value<String> priority;
  final Value<int> progressPercent;
  final Value<bool> isOverdue;
  final Value<String> updatedAt;
  final Value<String> jsonPayload;
  const CachedProjectsCompanion({
    this.id = const Value.absent(),
    this.code = const Value.absent(),
    this.title = const Value.absent(),
    this.location = const Value.absent(),
    this.status = const Value.absent(),
    this.priority = const Value.absent(),
    this.progressPercent = const Value.absent(),
    this.isOverdue = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.jsonPayload = const Value.absent(),
  });
  CachedProjectsCompanion.insert({
    this.id = const Value.absent(),
    required String code,
    required String title,
    required String location,
    required String status,
    required String priority,
    this.progressPercent = const Value.absent(),
    this.isOverdue = const Value.absent(),
    this.updatedAt = const Value.absent(),
    required String jsonPayload,
  })  : code = Value(code),
        title = Value(title),
        location = Value(location),
        status = Value(status),
        priority = Value(priority),
        jsonPayload = Value(jsonPayload);
  static Insertable<CachedProject> custom({
    Expression<int>? id,
    Expression<String>? code,
    Expression<String>? title,
    Expression<String>? location,
    Expression<String>? status,
    Expression<String>? priority,
    Expression<int>? progressPercent,
    Expression<bool>? isOverdue,
    Expression<String>? updatedAt,
    Expression<String>? jsonPayload,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (code != null) 'code': code,
      if (title != null) 'title': title,
      if (location != null) 'location': location,
      if (status != null) 'status': status,
      if (priority != null) 'priority': priority,
      if (progressPercent != null) 'progress_percent': progressPercent,
      if (isOverdue != null) 'is_overdue': isOverdue,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (jsonPayload != null) 'json_payload': jsonPayload,
    });
  }

  CachedProjectsCompanion copyWith(
      {Value<int>? id,
      Value<String>? code,
      Value<String>? title,
      Value<String>? location,
      Value<String>? status,
      Value<String>? priority,
      Value<int>? progressPercent,
      Value<bool>? isOverdue,
      Value<String>? updatedAt,
      Value<String>? jsonPayload}) {
    return CachedProjectsCompanion(
      id: id ?? this.id,
      code: code ?? this.code,
      title: title ?? this.title,
      location: location ?? this.location,
      status: status ?? this.status,
      priority: priority ?? this.priority,
      progressPercent: progressPercent ?? this.progressPercent,
      isOverdue: isOverdue ?? this.isOverdue,
      updatedAt: updatedAt ?? this.updatedAt,
      jsonPayload: jsonPayload ?? this.jsonPayload,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (code.present) {
      map['code'] = Variable<String>(code.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (location.present) {
      map['location'] = Variable<String>(location.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (priority.present) {
      map['priority'] = Variable<String>(priority.value);
    }
    if (progressPercent.present) {
      map['progress_percent'] = Variable<int>(progressPercent.value);
    }
    if (isOverdue.present) {
      map['is_overdue'] = Variable<bool>(isOverdue.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<String>(updatedAt.value);
    }
    if (jsonPayload.present) {
      map['json_payload'] = Variable<String>(jsonPayload.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedProjectsCompanion(')
          ..write('id: $id, ')
          ..write('code: $code, ')
          ..write('title: $title, ')
          ..write('location: $location, ')
          ..write('status: $status, ')
          ..write('priority: $priority, ')
          ..write('progressPercent: $progressPercent, ')
          ..write('isOverdue: $isOverdue, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('jsonPayload: $jsonPayload')
          ..write(')'))
        .toString();
  }
}

class $CachedTasksTable extends CachedTasks
    with TableInfo<$CachedTasksTable, CachedTask> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedTasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _localKeyMeta =
      const VerificationMeta('localKey');
  @override
  late final GeneratedColumn<String> localKey = GeneratedColumn<String>(
      'local_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _serverIdMeta =
      const VerificationMeta('serverId');
  @override
  late final GeneratedColumn<int> serverId = GeneratedColumn<int>(
      'server_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _clientUuidMeta =
      const VerificationMeta('clientUuid');
  @override
  late final GeneratedColumn<String> clientUuid = GeneratedColumn<String>(
      'client_uuid', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _projectIdMeta =
      const VerificationMeta('projectId');
  @override
  late final GeneratedColumn<int> projectId = GeneratedColumn<int>(
      'project_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _stageMeta = const VerificationMeta('stage');
  @override
  late final GeneratedColumn<String> stage = GeneratedColumn<String>(
      'stage', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _orderIndexMeta =
      const VerificationMeta('orderIndex');
  @override
  late final GeneratedColumn<int> orderIndex = GeneratedColumn<int>(
      'order_index', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _syncStatusMeta =
      const VerificationMeta('syncStatus');
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
      'sync_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('SYNCED'));
  static const VerificationMeta _jsonPayloadMeta =
      const VerificationMeta('jsonPayload');
  @override
  late final GeneratedColumn<String> jsonPayload = GeneratedColumn<String>(
      'json_payload', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        localKey,
        serverId,
        clientUuid,
        projectId,
        stage,
        status,
        orderIndex,
        syncStatus,
        jsonPayload
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_tasks';
  @override
  VerificationContext validateIntegrity(Insertable<CachedTask> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('local_key')) {
      context.handle(_localKeyMeta,
          localKey.isAcceptableOrUnknown(data['local_key']!, _localKeyMeta));
    } else if (isInserting) {
      context.missing(_localKeyMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(_serverIdMeta,
          serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta));
    }
    if (data.containsKey('client_uuid')) {
      context.handle(
          _clientUuidMeta,
          clientUuid.isAcceptableOrUnknown(
              data['client_uuid']!, _clientUuidMeta));
    }
    if (data.containsKey('project_id')) {
      context.handle(_projectIdMeta,
          projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta));
    } else if (isInserting) {
      context.missing(_projectIdMeta);
    }
    if (data.containsKey('stage')) {
      context.handle(
          _stageMeta, stage.isAcceptableOrUnknown(data['stage']!, _stageMeta));
    } else if (isInserting) {
      context.missing(_stageMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('order_index')) {
      context.handle(
          _orderIndexMeta,
          orderIndex.isAcceptableOrUnknown(
              data['order_index']!, _orderIndexMeta));
    }
    if (data.containsKey('sync_status')) {
      context.handle(
          _syncStatusMeta,
          syncStatus.isAcceptableOrUnknown(
              data['sync_status']!, _syncStatusMeta));
    }
    if (data.containsKey('json_payload')) {
      context.handle(
          _jsonPayloadMeta,
          jsonPayload.isAcceptableOrUnknown(
              data['json_payload']!, _jsonPayloadMeta));
    } else if (isInserting) {
      context.missing(_jsonPayloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {localKey};
  @override
  CachedTask map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedTask(
      localKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}local_key'])!,
      serverId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}server_id']),
      clientUuid: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}client_uuid']),
      projectId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}project_id'])!,
      stage: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}stage'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      orderIndex: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}order_index'])!,
      syncStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sync_status'])!,
      jsonPayload: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}json_payload'])!,
    );
  }

  @override
  $CachedTasksTable createAlias(String alias) {
    return $CachedTasksTable(attachedDatabase, alias);
  }
}

class CachedTask extends DataClass implements Insertable<CachedTask> {
  final String localKey;
  final int? serverId;
  final String? clientUuid;
  final int projectId;
  final String stage;
  final String status;
  final int orderIndex;
  final String syncStatus;
  final String jsonPayload;
  const CachedTask(
      {required this.localKey,
      this.serverId,
      this.clientUuid,
      required this.projectId,
      required this.stage,
      required this.status,
      required this.orderIndex,
      required this.syncStatus,
      required this.jsonPayload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['local_key'] = Variable<String>(localKey);
    if (!nullToAbsent || serverId != null) {
      map['server_id'] = Variable<int>(serverId);
    }
    if (!nullToAbsent || clientUuid != null) {
      map['client_uuid'] = Variable<String>(clientUuid);
    }
    map['project_id'] = Variable<int>(projectId);
    map['stage'] = Variable<String>(stage);
    map['status'] = Variable<String>(status);
    map['order_index'] = Variable<int>(orderIndex);
    map['sync_status'] = Variable<String>(syncStatus);
    map['json_payload'] = Variable<String>(jsonPayload);
    return map;
  }

  CachedTasksCompanion toCompanion(bool nullToAbsent) {
    return CachedTasksCompanion(
      localKey: Value(localKey),
      serverId: serverId == null && nullToAbsent
          ? const Value.absent()
          : Value(serverId),
      clientUuid: clientUuid == null && nullToAbsent
          ? const Value.absent()
          : Value(clientUuid),
      projectId: Value(projectId),
      stage: Value(stage),
      status: Value(status),
      orderIndex: Value(orderIndex),
      syncStatus: Value(syncStatus),
      jsonPayload: Value(jsonPayload),
    );
  }

  factory CachedTask.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedTask(
      localKey: serializer.fromJson<String>(json['localKey']),
      serverId: serializer.fromJson<int?>(json['serverId']),
      clientUuid: serializer.fromJson<String?>(json['clientUuid']),
      projectId: serializer.fromJson<int>(json['projectId']),
      stage: serializer.fromJson<String>(json['stage']),
      status: serializer.fromJson<String>(json['status']),
      orderIndex: serializer.fromJson<int>(json['orderIndex']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      jsonPayload: serializer.fromJson<String>(json['jsonPayload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'localKey': serializer.toJson<String>(localKey),
      'serverId': serializer.toJson<int?>(serverId),
      'clientUuid': serializer.toJson<String?>(clientUuid),
      'projectId': serializer.toJson<int>(projectId),
      'stage': serializer.toJson<String>(stage),
      'status': serializer.toJson<String>(status),
      'orderIndex': serializer.toJson<int>(orderIndex),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'jsonPayload': serializer.toJson<String>(jsonPayload),
    };
  }

  CachedTask copyWith(
          {String? localKey,
          Value<int?> serverId = const Value.absent(),
          Value<String?> clientUuid = const Value.absent(),
          int? projectId,
          String? stage,
          String? status,
          int? orderIndex,
          String? syncStatus,
          String? jsonPayload}) =>
      CachedTask(
        localKey: localKey ?? this.localKey,
        serverId: serverId.present ? serverId.value : this.serverId,
        clientUuid: clientUuid.present ? clientUuid.value : this.clientUuid,
        projectId: projectId ?? this.projectId,
        stage: stage ?? this.stage,
        status: status ?? this.status,
        orderIndex: orderIndex ?? this.orderIndex,
        syncStatus: syncStatus ?? this.syncStatus,
        jsonPayload: jsonPayload ?? this.jsonPayload,
      );
  CachedTask copyWithCompanion(CachedTasksCompanion data) {
    return CachedTask(
      localKey: data.localKey.present ? data.localKey.value : this.localKey,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      clientUuid:
          data.clientUuid.present ? data.clientUuid.value : this.clientUuid,
      projectId: data.projectId.present ? data.projectId.value : this.projectId,
      stage: data.stage.present ? data.stage.value : this.stage,
      status: data.status.present ? data.status.value : this.status,
      orderIndex:
          data.orderIndex.present ? data.orderIndex.value : this.orderIndex,
      syncStatus:
          data.syncStatus.present ? data.syncStatus.value : this.syncStatus,
      jsonPayload:
          data.jsonPayload.present ? data.jsonPayload.value : this.jsonPayload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedTask(')
          ..write('localKey: $localKey, ')
          ..write('serverId: $serverId, ')
          ..write('clientUuid: $clientUuid, ')
          ..write('projectId: $projectId, ')
          ..write('stage: $stage, ')
          ..write('status: $status, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('jsonPayload: $jsonPayload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(localKey, serverId, clientUuid, projectId,
      stage, status, orderIndex, syncStatus, jsonPayload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedTask &&
          other.localKey == this.localKey &&
          other.serverId == this.serverId &&
          other.clientUuid == this.clientUuid &&
          other.projectId == this.projectId &&
          other.stage == this.stage &&
          other.status == this.status &&
          other.orderIndex == this.orderIndex &&
          other.syncStatus == this.syncStatus &&
          other.jsonPayload == this.jsonPayload);
}

class CachedTasksCompanion extends UpdateCompanion<CachedTask> {
  final Value<String> localKey;
  final Value<int?> serverId;
  final Value<String?> clientUuid;
  final Value<int> projectId;
  final Value<String> stage;
  final Value<String> status;
  final Value<int> orderIndex;
  final Value<String> syncStatus;
  final Value<String> jsonPayload;
  final Value<int> rowid;
  const CachedTasksCompanion({
    this.localKey = const Value.absent(),
    this.serverId = const Value.absent(),
    this.clientUuid = const Value.absent(),
    this.projectId = const Value.absent(),
    this.stage = const Value.absent(),
    this.status = const Value.absent(),
    this.orderIndex = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.jsonPayload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedTasksCompanion.insert({
    required String localKey,
    this.serverId = const Value.absent(),
    this.clientUuid = const Value.absent(),
    required int projectId,
    required String stage,
    required String status,
    this.orderIndex = const Value.absent(),
    this.syncStatus = const Value.absent(),
    required String jsonPayload,
    this.rowid = const Value.absent(),
  })  : localKey = Value(localKey),
        projectId = Value(projectId),
        stage = Value(stage),
        status = Value(status),
        jsonPayload = Value(jsonPayload);
  static Insertable<CachedTask> custom({
    Expression<String>? localKey,
    Expression<int>? serverId,
    Expression<String>? clientUuid,
    Expression<int>? projectId,
    Expression<String>? stage,
    Expression<String>? status,
    Expression<int>? orderIndex,
    Expression<String>? syncStatus,
    Expression<String>? jsonPayload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (localKey != null) 'local_key': localKey,
      if (serverId != null) 'server_id': serverId,
      if (clientUuid != null) 'client_uuid': clientUuid,
      if (projectId != null) 'project_id': projectId,
      if (stage != null) 'stage': stage,
      if (status != null) 'status': status,
      if (orderIndex != null) 'order_index': orderIndex,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (jsonPayload != null) 'json_payload': jsonPayload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedTasksCompanion copyWith(
      {Value<String>? localKey,
      Value<int?>? serverId,
      Value<String?>? clientUuid,
      Value<int>? projectId,
      Value<String>? stage,
      Value<String>? status,
      Value<int>? orderIndex,
      Value<String>? syncStatus,
      Value<String>? jsonPayload,
      Value<int>? rowid}) {
    return CachedTasksCompanion(
      localKey: localKey ?? this.localKey,
      serverId: serverId ?? this.serverId,
      clientUuid: clientUuid ?? this.clientUuid,
      projectId: projectId ?? this.projectId,
      stage: stage ?? this.stage,
      status: status ?? this.status,
      orderIndex: orderIndex ?? this.orderIndex,
      syncStatus: syncStatus ?? this.syncStatus,
      jsonPayload: jsonPayload ?? this.jsonPayload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (localKey.present) {
      map['local_key'] = Variable<String>(localKey.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<int>(serverId.value);
    }
    if (clientUuid.present) {
      map['client_uuid'] = Variable<String>(clientUuid.value);
    }
    if (projectId.present) {
      map['project_id'] = Variable<int>(projectId.value);
    }
    if (stage.present) {
      map['stage'] = Variable<String>(stage.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (orderIndex.present) {
      map['order_index'] = Variable<int>(orderIndex.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (jsonPayload.present) {
      map['json_payload'] = Variable<String>(jsonPayload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedTasksCompanion(')
          ..write('localKey: $localKey, ')
          ..write('serverId: $serverId, ')
          ..write('clientUuid: $clientUuid, ')
          ..write('projectId: $projectId, ')
          ..write('stage: $stage, ')
          ..write('status: $status, ')
          ..write('orderIndex: $orderIndex, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('jsonPayload: $jsonPayload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedUpdatesTable extends CachedUpdates
    with TableInfo<$CachedUpdatesTable, CachedUpdate> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedUpdatesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _localKeyMeta =
      const VerificationMeta('localKey');
  @override
  late final GeneratedColumn<String> localKey = GeneratedColumn<String>(
      'local_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _serverIdMeta =
      const VerificationMeta('serverId');
  @override
  late final GeneratedColumn<int> serverId = GeneratedColumn<int>(
      'server_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _clientUuidMeta =
      const VerificationMeta('clientUuid');
  @override
  late final GeneratedColumn<String> clientUuid = GeneratedColumn<String>(
      'client_uuid', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _projectIdMeta =
      const VerificationMeta('projectId');
  @override
  late final GeneratedColumn<int> projectId = GeneratedColumn<int>(
      'project_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _happenedAtMeta =
      const VerificationMeta('happenedAt');
  @override
  late final GeneratedColumn<String> happenedAt = GeneratedColumn<String>(
      'happened_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _syncStatusMeta =
      const VerificationMeta('syncStatus');
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
      'sync_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('SYNCED'));
  static const VerificationMeta _jsonPayloadMeta =
      const VerificationMeta('jsonPayload');
  @override
  late final GeneratedColumn<String> jsonPayload = GeneratedColumn<String>(
      'json_payload', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        localKey,
        serverId,
        clientUuid,
        projectId,
        happenedAt,
        syncStatus,
        jsonPayload
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_updates';
  @override
  VerificationContext validateIntegrity(Insertable<CachedUpdate> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('local_key')) {
      context.handle(_localKeyMeta,
          localKey.isAcceptableOrUnknown(data['local_key']!, _localKeyMeta));
    } else if (isInserting) {
      context.missing(_localKeyMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(_serverIdMeta,
          serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta));
    }
    if (data.containsKey('client_uuid')) {
      context.handle(
          _clientUuidMeta,
          clientUuid.isAcceptableOrUnknown(
              data['client_uuid']!, _clientUuidMeta));
    }
    if (data.containsKey('project_id')) {
      context.handle(_projectIdMeta,
          projectId.isAcceptableOrUnknown(data['project_id']!, _projectIdMeta));
    } else if (isInserting) {
      context.missing(_projectIdMeta);
    }
    if (data.containsKey('happened_at')) {
      context.handle(
          _happenedAtMeta,
          happenedAt.isAcceptableOrUnknown(
              data['happened_at']!, _happenedAtMeta));
    } else if (isInserting) {
      context.missing(_happenedAtMeta);
    }
    if (data.containsKey('sync_status')) {
      context.handle(
          _syncStatusMeta,
          syncStatus.isAcceptableOrUnknown(
              data['sync_status']!, _syncStatusMeta));
    }
    if (data.containsKey('json_payload')) {
      context.handle(
          _jsonPayloadMeta,
          jsonPayload.isAcceptableOrUnknown(
              data['json_payload']!, _jsonPayloadMeta));
    } else if (isInserting) {
      context.missing(_jsonPayloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {localKey};
  @override
  CachedUpdate map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedUpdate(
      localKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}local_key'])!,
      serverId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}server_id']),
      clientUuid: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}client_uuid']),
      projectId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}project_id'])!,
      happenedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}happened_at'])!,
      syncStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sync_status'])!,
      jsonPayload: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}json_payload'])!,
    );
  }

  @override
  $CachedUpdatesTable createAlias(String alias) {
    return $CachedUpdatesTable(attachedDatabase, alias);
  }
}

class CachedUpdate extends DataClass implements Insertable<CachedUpdate> {
  final String localKey;
  final int? serverId;
  final String? clientUuid;
  final int projectId;
  final String happenedAt;
  final String syncStatus;
  final String jsonPayload;
  const CachedUpdate(
      {required this.localKey,
      this.serverId,
      this.clientUuid,
      required this.projectId,
      required this.happenedAt,
      required this.syncStatus,
      required this.jsonPayload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['local_key'] = Variable<String>(localKey);
    if (!nullToAbsent || serverId != null) {
      map['server_id'] = Variable<int>(serverId);
    }
    if (!nullToAbsent || clientUuid != null) {
      map['client_uuid'] = Variable<String>(clientUuid);
    }
    map['project_id'] = Variable<int>(projectId);
    map['happened_at'] = Variable<String>(happenedAt);
    map['sync_status'] = Variable<String>(syncStatus);
    map['json_payload'] = Variable<String>(jsonPayload);
    return map;
  }

  CachedUpdatesCompanion toCompanion(bool nullToAbsent) {
    return CachedUpdatesCompanion(
      localKey: Value(localKey),
      serverId: serverId == null && nullToAbsent
          ? const Value.absent()
          : Value(serverId),
      clientUuid: clientUuid == null && nullToAbsent
          ? const Value.absent()
          : Value(clientUuid),
      projectId: Value(projectId),
      happenedAt: Value(happenedAt),
      syncStatus: Value(syncStatus),
      jsonPayload: Value(jsonPayload),
    );
  }

  factory CachedUpdate.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedUpdate(
      localKey: serializer.fromJson<String>(json['localKey']),
      serverId: serializer.fromJson<int?>(json['serverId']),
      clientUuid: serializer.fromJson<String?>(json['clientUuid']),
      projectId: serializer.fromJson<int>(json['projectId']),
      happenedAt: serializer.fromJson<String>(json['happenedAt']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      jsonPayload: serializer.fromJson<String>(json['jsonPayload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'localKey': serializer.toJson<String>(localKey),
      'serverId': serializer.toJson<int?>(serverId),
      'clientUuid': serializer.toJson<String?>(clientUuid),
      'projectId': serializer.toJson<int>(projectId),
      'happenedAt': serializer.toJson<String>(happenedAt),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'jsonPayload': serializer.toJson<String>(jsonPayload),
    };
  }

  CachedUpdate copyWith(
          {String? localKey,
          Value<int?> serverId = const Value.absent(),
          Value<String?> clientUuid = const Value.absent(),
          int? projectId,
          String? happenedAt,
          String? syncStatus,
          String? jsonPayload}) =>
      CachedUpdate(
        localKey: localKey ?? this.localKey,
        serverId: serverId.present ? serverId.value : this.serverId,
        clientUuid: clientUuid.present ? clientUuid.value : this.clientUuid,
        projectId: projectId ?? this.projectId,
        happenedAt: happenedAt ?? this.happenedAt,
        syncStatus: syncStatus ?? this.syncStatus,
        jsonPayload: jsonPayload ?? this.jsonPayload,
      );
  CachedUpdate copyWithCompanion(CachedUpdatesCompanion data) {
    return CachedUpdate(
      localKey: data.localKey.present ? data.localKey.value : this.localKey,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      clientUuid:
          data.clientUuid.present ? data.clientUuid.value : this.clientUuid,
      projectId: data.projectId.present ? data.projectId.value : this.projectId,
      happenedAt:
          data.happenedAt.present ? data.happenedAt.value : this.happenedAt,
      syncStatus:
          data.syncStatus.present ? data.syncStatus.value : this.syncStatus,
      jsonPayload:
          data.jsonPayload.present ? data.jsonPayload.value : this.jsonPayload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedUpdate(')
          ..write('localKey: $localKey, ')
          ..write('serverId: $serverId, ')
          ..write('clientUuid: $clientUuid, ')
          ..write('projectId: $projectId, ')
          ..write('happenedAt: $happenedAt, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('jsonPayload: $jsonPayload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(localKey, serverId, clientUuid, projectId,
      happenedAt, syncStatus, jsonPayload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedUpdate &&
          other.localKey == this.localKey &&
          other.serverId == this.serverId &&
          other.clientUuid == this.clientUuid &&
          other.projectId == this.projectId &&
          other.happenedAt == this.happenedAt &&
          other.syncStatus == this.syncStatus &&
          other.jsonPayload == this.jsonPayload);
}

class CachedUpdatesCompanion extends UpdateCompanion<CachedUpdate> {
  final Value<String> localKey;
  final Value<int?> serverId;
  final Value<String?> clientUuid;
  final Value<int> projectId;
  final Value<String> happenedAt;
  final Value<String> syncStatus;
  final Value<String> jsonPayload;
  final Value<int> rowid;
  const CachedUpdatesCompanion({
    this.localKey = const Value.absent(),
    this.serverId = const Value.absent(),
    this.clientUuid = const Value.absent(),
    this.projectId = const Value.absent(),
    this.happenedAt = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.jsonPayload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedUpdatesCompanion.insert({
    required String localKey,
    this.serverId = const Value.absent(),
    this.clientUuid = const Value.absent(),
    required int projectId,
    required String happenedAt,
    this.syncStatus = const Value.absent(),
    required String jsonPayload,
    this.rowid = const Value.absent(),
  })  : localKey = Value(localKey),
        projectId = Value(projectId),
        happenedAt = Value(happenedAt),
        jsonPayload = Value(jsonPayload);
  static Insertable<CachedUpdate> custom({
    Expression<String>? localKey,
    Expression<int>? serverId,
    Expression<String>? clientUuid,
    Expression<int>? projectId,
    Expression<String>? happenedAt,
    Expression<String>? syncStatus,
    Expression<String>? jsonPayload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (localKey != null) 'local_key': localKey,
      if (serverId != null) 'server_id': serverId,
      if (clientUuid != null) 'client_uuid': clientUuid,
      if (projectId != null) 'project_id': projectId,
      if (happenedAt != null) 'happened_at': happenedAt,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (jsonPayload != null) 'json_payload': jsonPayload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedUpdatesCompanion copyWith(
      {Value<String>? localKey,
      Value<int?>? serverId,
      Value<String?>? clientUuid,
      Value<int>? projectId,
      Value<String>? happenedAt,
      Value<String>? syncStatus,
      Value<String>? jsonPayload,
      Value<int>? rowid}) {
    return CachedUpdatesCompanion(
      localKey: localKey ?? this.localKey,
      serverId: serverId ?? this.serverId,
      clientUuid: clientUuid ?? this.clientUuid,
      projectId: projectId ?? this.projectId,
      happenedAt: happenedAt ?? this.happenedAt,
      syncStatus: syncStatus ?? this.syncStatus,
      jsonPayload: jsonPayload ?? this.jsonPayload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (localKey.present) {
      map['local_key'] = Variable<String>(localKey.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<int>(serverId.value);
    }
    if (clientUuid.present) {
      map['client_uuid'] = Variable<String>(clientUuid.value);
    }
    if (projectId.present) {
      map['project_id'] = Variable<int>(projectId.value);
    }
    if (happenedAt.present) {
      map['happened_at'] = Variable<String>(happenedAt.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (jsonPayload.present) {
      map['json_payload'] = Variable<String>(jsonPayload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedUpdatesCompanion(')
          ..write('localKey: $localKey, ')
          ..write('serverId: $serverId, ')
          ..write('clientUuid: $clientUuid, ')
          ..write('projectId: $projectId, ')
          ..write('happenedAt: $happenedAt, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('jsonPayload: $jsonPayload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedCommentsTable extends CachedComments
    with TableInfo<$CachedCommentsTable, CachedComment> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedCommentsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _localKeyMeta =
      const VerificationMeta('localKey');
  @override
  late final GeneratedColumn<String> localKey = GeneratedColumn<String>(
      'local_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _serverIdMeta =
      const VerificationMeta('serverId');
  @override
  late final GeneratedColumn<int> serverId = GeneratedColumn<int>(
      'server_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _clientUuidMeta =
      const VerificationMeta('clientUuid');
  @override
  late final GeneratedColumn<String> clientUuid = GeneratedColumn<String>(
      'client_uuid', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _updateIdMeta =
      const VerificationMeta('updateId');
  @override
  late final GeneratedColumn<int> updateId = GeneratedColumn<int>(
      'update_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _updateClientUuidMeta =
      const VerificationMeta('updateClientUuid');
  @override
  late final GeneratedColumn<String> updateClientUuid = GeneratedColumn<String>(
      'update_client_uuid', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<String> createdAt = GeneratedColumn<String>(
      'created_at', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _syncStatusMeta =
      const VerificationMeta('syncStatus');
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
      'sync_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('SYNCED'));
  static const VerificationMeta _jsonPayloadMeta =
      const VerificationMeta('jsonPayload');
  @override
  late final GeneratedColumn<String> jsonPayload = GeneratedColumn<String>(
      'json_payload', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        localKey,
        serverId,
        clientUuid,
        updateId,
        updateClientUuid,
        createdAt,
        syncStatus,
        jsonPayload
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_comments';
  @override
  VerificationContext validateIntegrity(Insertable<CachedComment> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('local_key')) {
      context.handle(_localKeyMeta,
          localKey.isAcceptableOrUnknown(data['local_key']!, _localKeyMeta));
    } else if (isInserting) {
      context.missing(_localKeyMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(_serverIdMeta,
          serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta));
    }
    if (data.containsKey('client_uuid')) {
      context.handle(
          _clientUuidMeta,
          clientUuid.isAcceptableOrUnknown(
              data['client_uuid']!, _clientUuidMeta));
    }
    if (data.containsKey('update_id')) {
      context.handle(_updateIdMeta,
          updateId.isAcceptableOrUnknown(data['update_id']!, _updateIdMeta));
    }
    if (data.containsKey('update_client_uuid')) {
      context.handle(
          _updateClientUuidMeta,
          updateClientUuid.isAcceptableOrUnknown(
              data['update_client_uuid']!, _updateClientUuidMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('sync_status')) {
      context.handle(
          _syncStatusMeta,
          syncStatus.isAcceptableOrUnknown(
              data['sync_status']!, _syncStatusMeta));
    }
    if (data.containsKey('json_payload')) {
      context.handle(
          _jsonPayloadMeta,
          jsonPayload.isAcceptableOrUnknown(
              data['json_payload']!, _jsonPayloadMeta));
    } else if (isInserting) {
      context.missing(_jsonPayloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {localKey};
  @override
  CachedComment map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedComment(
      localKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}local_key'])!,
      serverId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}server_id']),
      clientUuid: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}client_uuid']),
      updateId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}update_id']),
      updateClientUuid: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}update_client_uuid']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}created_at'])!,
      syncStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sync_status'])!,
      jsonPayload: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}json_payload'])!,
    );
  }

  @override
  $CachedCommentsTable createAlias(String alias) {
    return $CachedCommentsTable(attachedDatabase, alias);
  }
}

class CachedComment extends DataClass implements Insertable<CachedComment> {
  final String localKey;
  final int? serverId;
  final String? clientUuid;
  final int? updateId;
  final String? updateClientUuid;
  final String createdAt;
  final String syncStatus;
  final String jsonPayload;
  const CachedComment(
      {required this.localKey,
      this.serverId,
      this.clientUuid,
      this.updateId,
      this.updateClientUuid,
      required this.createdAt,
      required this.syncStatus,
      required this.jsonPayload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['local_key'] = Variable<String>(localKey);
    if (!nullToAbsent || serverId != null) {
      map['server_id'] = Variable<int>(serverId);
    }
    if (!nullToAbsent || clientUuid != null) {
      map['client_uuid'] = Variable<String>(clientUuid);
    }
    if (!nullToAbsent || updateId != null) {
      map['update_id'] = Variable<int>(updateId);
    }
    if (!nullToAbsent || updateClientUuid != null) {
      map['update_client_uuid'] = Variable<String>(updateClientUuid);
    }
    map['created_at'] = Variable<String>(createdAt);
    map['sync_status'] = Variable<String>(syncStatus);
    map['json_payload'] = Variable<String>(jsonPayload);
    return map;
  }

  CachedCommentsCompanion toCompanion(bool nullToAbsent) {
    return CachedCommentsCompanion(
      localKey: Value(localKey),
      serverId: serverId == null && nullToAbsent
          ? const Value.absent()
          : Value(serverId),
      clientUuid: clientUuid == null && nullToAbsent
          ? const Value.absent()
          : Value(clientUuid),
      updateId: updateId == null && nullToAbsent
          ? const Value.absent()
          : Value(updateId),
      updateClientUuid: updateClientUuid == null && nullToAbsent
          ? const Value.absent()
          : Value(updateClientUuid),
      createdAt: Value(createdAt),
      syncStatus: Value(syncStatus),
      jsonPayload: Value(jsonPayload),
    );
  }

  factory CachedComment.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedComment(
      localKey: serializer.fromJson<String>(json['localKey']),
      serverId: serializer.fromJson<int?>(json['serverId']),
      clientUuid: serializer.fromJson<String?>(json['clientUuid']),
      updateId: serializer.fromJson<int?>(json['updateId']),
      updateClientUuid: serializer.fromJson<String?>(json['updateClientUuid']),
      createdAt: serializer.fromJson<String>(json['createdAt']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      jsonPayload: serializer.fromJson<String>(json['jsonPayload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'localKey': serializer.toJson<String>(localKey),
      'serverId': serializer.toJson<int?>(serverId),
      'clientUuid': serializer.toJson<String?>(clientUuid),
      'updateId': serializer.toJson<int?>(updateId),
      'updateClientUuid': serializer.toJson<String?>(updateClientUuid),
      'createdAt': serializer.toJson<String>(createdAt),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'jsonPayload': serializer.toJson<String>(jsonPayload),
    };
  }

  CachedComment copyWith(
          {String? localKey,
          Value<int?> serverId = const Value.absent(),
          Value<String?> clientUuid = const Value.absent(),
          Value<int?> updateId = const Value.absent(),
          Value<String?> updateClientUuid = const Value.absent(),
          String? createdAt,
          String? syncStatus,
          String? jsonPayload}) =>
      CachedComment(
        localKey: localKey ?? this.localKey,
        serverId: serverId.present ? serverId.value : this.serverId,
        clientUuid: clientUuid.present ? clientUuid.value : this.clientUuid,
        updateId: updateId.present ? updateId.value : this.updateId,
        updateClientUuid: updateClientUuid.present
            ? updateClientUuid.value
            : this.updateClientUuid,
        createdAt: createdAt ?? this.createdAt,
        syncStatus: syncStatus ?? this.syncStatus,
        jsonPayload: jsonPayload ?? this.jsonPayload,
      );
  CachedComment copyWithCompanion(CachedCommentsCompanion data) {
    return CachedComment(
      localKey: data.localKey.present ? data.localKey.value : this.localKey,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      clientUuid:
          data.clientUuid.present ? data.clientUuid.value : this.clientUuid,
      updateId: data.updateId.present ? data.updateId.value : this.updateId,
      updateClientUuid: data.updateClientUuid.present
          ? data.updateClientUuid.value
          : this.updateClientUuid,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      syncStatus:
          data.syncStatus.present ? data.syncStatus.value : this.syncStatus,
      jsonPayload:
          data.jsonPayload.present ? data.jsonPayload.value : this.jsonPayload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedComment(')
          ..write('localKey: $localKey, ')
          ..write('serverId: $serverId, ')
          ..write('clientUuid: $clientUuid, ')
          ..write('updateId: $updateId, ')
          ..write('updateClientUuid: $updateClientUuid, ')
          ..write('createdAt: $createdAt, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('jsonPayload: $jsonPayload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(localKey, serverId, clientUuid, updateId,
      updateClientUuid, createdAt, syncStatus, jsonPayload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedComment &&
          other.localKey == this.localKey &&
          other.serverId == this.serverId &&
          other.clientUuid == this.clientUuid &&
          other.updateId == this.updateId &&
          other.updateClientUuid == this.updateClientUuid &&
          other.createdAt == this.createdAt &&
          other.syncStatus == this.syncStatus &&
          other.jsonPayload == this.jsonPayload);
}

class CachedCommentsCompanion extends UpdateCompanion<CachedComment> {
  final Value<String> localKey;
  final Value<int?> serverId;
  final Value<String?> clientUuid;
  final Value<int?> updateId;
  final Value<String?> updateClientUuid;
  final Value<String> createdAt;
  final Value<String> syncStatus;
  final Value<String> jsonPayload;
  final Value<int> rowid;
  const CachedCommentsCompanion({
    this.localKey = const Value.absent(),
    this.serverId = const Value.absent(),
    this.clientUuid = const Value.absent(),
    this.updateId = const Value.absent(),
    this.updateClientUuid = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.jsonPayload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedCommentsCompanion.insert({
    required String localKey,
    this.serverId = const Value.absent(),
    this.clientUuid = const Value.absent(),
    this.updateId = const Value.absent(),
    this.updateClientUuid = const Value.absent(),
    required String createdAt,
    this.syncStatus = const Value.absent(),
    required String jsonPayload,
    this.rowid = const Value.absent(),
  })  : localKey = Value(localKey),
        createdAt = Value(createdAt),
        jsonPayload = Value(jsonPayload);
  static Insertable<CachedComment> custom({
    Expression<String>? localKey,
    Expression<int>? serverId,
    Expression<String>? clientUuid,
    Expression<int>? updateId,
    Expression<String>? updateClientUuid,
    Expression<String>? createdAt,
    Expression<String>? syncStatus,
    Expression<String>? jsonPayload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (localKey != null) 'local_key': localKey,
      if (serverId != null) 'server_id': serverId,
      if (clientUuid != null) 'client_uuid': clientUuid,
      if (updateId != null) 'update_id': updateId,
      if (updateClientUuid != null) 'update_client_uuid': updateClientUuid,
      if (createdAt != null) 'created_at': createdAt,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (jsonPayload != null) 'json_payload': jsonPayload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedCommentsCompanion copyWith(
      {Value<String>? localKey,
      Value<int?>? serverId,
      Value<String?>? clientUuid,
      Value<int?>? updateId,
      Value<String?>? updateClientUuid,
      Value<String>? createdAt,
      Value<String>? syncStatus,
      Value<String>? jsonPayload,
      Value<int>? rowid}) {
    return CachedCommentsCompanion(
      localKey: localKey ?? this.localKey,
      serverId: serverId ?? this.serverId,
      clientUuid: clientUuid ?? this.clientUuid,
      updateId: updateId ?? this.updateId,
      updateClientUuid: updateClientUuid ?? this.updateClientUuid,
      createdAt: createdAt ?? this.createdAt,
      syncStatus: syncStatus ?? this.syncStatus,
      jsonPayload: jsonPayload ?? this.jsonPayload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (localKey.present) {
      map['local_key'] = Variable<String>(localKey.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<int>(serverId.value);
    }
    if (clientUuid.present) {
      map['client_uuid'] = Variable<String>(clientUuid.value);
    }
    if (updateId.present) {
      map['update_id'] = Variable<int>(updateId.value);
    }
    if (updateClientUuid.present) {
      map['update_client_uuid'] = Variable<String>(updateClientUuid.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<String>(createdAt.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (jsonPayload.present) {
      map['json_payload'] = Variable<String>(jsonPayload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedCommentsCompanion(')
          ..write('localKey: $localKey, ')
          ..write('serverId: $serverId, ')
          ..write('clientUuid: $clientUuid, ')
          ..write('updateId: $updateId, ')
          ..write('updateClientUuid: $updateClientUuid, ')
          ..write('createdAt: $createdAt, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('jsonPayload: $jsonPayload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CachedAttendanceTable extends CachedAttendance
    with TableInfo<$CachedAttendanceTable, CachedAttendanceData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CachedAttendanceTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _localKeyMeta =
      const VerificationMeta('localKey');
  @override
  late final GeneratedColumn<String> localKey = GeneratedColumn<String>(
      'local_key', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _dateStrMeta =
      const VerificationMeta('dateStr');
  @override
  late final GeneratedColumn<String> dateStr = GeneratedColumn<String>(
      'date_str', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _technicianIdMeta =
      const VerificationMeta('technicianId');
  @override
  late final GeneratedColumn<int> technicianId = GeneratedColumn<int>(
      'technician_id', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _syncStatusMeta =
      const VerificationMeta('syncStatus');
  @override
  late final GeneratedColumn<String> syncStatus = GeneratedColumn<String>(
      'sync_status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('SYNCED'));
  static const VerificationMeta _jsonPayloadMeta =
      const VerificationMeta('jsonPayload');
  @override
  late final GeneratedColumn<String> jsonPayload = GeneratedColumn<String>(
      'json_payload', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [localKey, dateStr, technicianId, status, syncStatus, jsonPayload];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'cached_attendance';
  @override
  VerificationContext validateIntegrity(
      Insertable<CachedAttendanceData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('local_key')) {
      context.handle(_localKeyMeta,
          localKey.isAcceptableOrUnknown(data['local_key']!, _localKeyMeta));
    } else if (isInserting) {
      context.missing(_localKeyMeta);
    }
    if (data.containsKey('date_str')) {
      context.handle(_dateStrMeta,
          dateStr.isAcceptableOrUnknown(data['date_str']!, _dateStrMeta));
    } else if (isInserting) {
      context.missing(_dateStrMeta);
    }
    if (data.containsKey('technician_id')) {
      context.handle(
          _technicianIdMeta,
          technicianId.isAcceptableOrUnknown(
              data['technician_id']!, _technicianIdMeta));
    } else if (isInserting) {
      context.missing(_technicianIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('sync_status')) {
      context.handle(
          _syncStatusMeta,
          syncStatus.isAcceptableOrUnknown(
              data['sync_status']!, _syncStatusMeta));
    }
    if (data.containsKey('json_payload')) {
      context.handle(
          _jsonPayloadMeta,
          jsonPayload.isAcceptableOrUnknown(
              data['json_payload']!, _jsonPayloadMeta));
    } else if (isInserting) {
      context.missing(_jsonPayloadMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {localKey};
  @override
  CachedAttendanceData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CachedAttendanceData(
      localKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}local_key'])!,
      dateStr: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}date_str'])!,
      technicianId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}technician_id'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      syncStatus: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}sync_status'])!,
      jsonPayload: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}json_payload'])!,
    );
  }

  @override
  $CachedAttendanceTable createAlias(String alias) {
    return $CachedAttendanceTable(attachedDatabase, alias);
  }
}

class CachedAttendanceData extends DataClass
    implements Insertable<CachedAttendanceData> {
  final String localKey;
  final String dateStr;
  final int technicianId;
  final String status;
  final String syncStatus;
  final String jsonPayload;
  const CachedAttendanceData(
      {required this.localKey,
      required this.dateStr,
      required this.technicianId,
      required this.status,
      required this.syncStatus,
      required this.jsonPayload});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['local_key'] = Variable<String>(localKey);
    map['date_str'] = Variable<String>(dateStr);
    map['technician_id'] = Variable<int>(technicianId);
    map['status'] = Variable<String>(status);
    map['sync_status'] = Variable<String>(syncStatus);
    map['json_payload'] = Variable<String>(jsonPayload);
    return map;
  }

  CachedAttendanceCompanion toCompanion(bool nullToAbsent) {
    return CachedAttendanceCompanion(
      localKey: Value(localKey),
      dateStr: Value(dateStr),
      technicianId: Value(technicianId),
      status: Value(status),
      syncStatus: Value(syncStatus),
      jsonPayload: Value(jsonPayload),
    );
  }

  factory CachedAttendanceData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CachedAttendanceData(
      localKey: serializer.fromJson<String>(json['localKey']),
      dateStr: serializer.fromJson<String>(json['dateStr']),
      technicianId: serializer.fromJson<int>(json['technicianId']),
      status: serializer.fromJson<String>(json['status']),
      syncStatus: serializer.fromJson<String>(json['syncStatus']),
      jsonPayload: serializer.fromJson<String>(json['jsonPayload']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'localKey': serializer.toJson<String>(localKey),
      'dateStr': serializer.toJson<String>(dateStr),
      'technicianId': serializer.toJson<int>(technicianId),
      'status': serializer.toJson<String>(status),
      'syncStatus': serializer.toJson<String>(syncStatus),
      'jsonPayload': serializer.toJson<String>(jsonPayload),
    };
  }

  CachedAttendanceData copyWith(
          {String? localKey,
          String? dateStr,
          int? technicianId,
          String? status,
          String? syncStatus,
          String? jsonPayload}) =>
      CachedAttendanceData(
        localKey: localKey ?? this.localKey,
        dateStr: dateStr ?? this.dateStr,
        technicianId: technicianId ?? this.technicianId,
        status: status ?? this.status,
        syncStatus: syncStatus ?? this.syncStatus,
        jsonPayload: jsonPayload ?? this.jsonPayload,
      );
  CachedAttendanceData copyWithCompanion(CachedAttendanceCompanion data) {
    return CachedAttendanceData(
      localKey: data.localKey.present ? data.localKey.value : this.localKey,
      dateStr: data.dateStr.present ? data.dateStr.value : this.dateStr,
      technicianId: data.technicianId.present
          ? data.technicianId.value
          : this.technicianId,
      status: data.status.present ? data.status.value : this.status,
      syncStatus:
          data.syncStatus.present ? data.syncStatus.value : this.syncStatus,
      jsonPayload:
          data.jsonPayload.present ? data.jsonPayload.value : this.jsonPayload,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CachedAttendanceData(')
          ..write('localKey: $localKey, ')
          ..write('dateStr: $dateStr, ')
          ..write('technicianId: $technicianId, ')
          ..write('status: $status, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('jsonPayload: $jsonPayload')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      localKey, dateStr, technicianId, status, syncStatus, jsonPayload);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CachedAttendanceData &&
          other.localKey == this.localKey &&
          other.dateStr == this.dateStr &&
          other.technicianId == this.technicianId &&
          other.status == this.status &&
          other.syncStatus == this.syncStatus &&
          other.jsonPayload == this.jsonPayload);
}

class CachedAttendanceCompanion extends UpdateCompanion<CachedAttendanceData> {
  final Value<String> localKey;
  final Value<String> dateStr;
  final Value<int> technicianId;
  final Value<String> status;
  final Value<String> syncStatus;
  final Value<String> jsonPayload;
  final Value<int> rowid;
  const CachedAttendanceCompanion({
    this.localKey = const Value.absent(),
    this.dateStr = const Value.absent(),
    this.technicianId = const Value.absent(),
    this.status = const Value.absent(),
    this.syncStatus = const Value.absent(),
    this.jsonPayload = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CachedAttendanceCompanion.insert({
    required String localKey,
    required String dateStr,
    required int technicianId,
    required String status,
    this.syncStatus = const Value.absent(),
    required String jsonPayload,
    this.rowid = const Value.absent(),
  })  : localKey = Value(localKey),
        dateStr = Value(dateStr),
        technicianId = Value(technicianId),
        status = Value(status),
        jsonPayload = Value(jsonPayload);
  static Insertable<CachedAttendanceData> custom({
    Expression<String>? localKey,
    Expression<String>? dateStr,
    Expression<int>? technicianId,
    Expression<String>? status,
    Expression<String>? syncStatus,
    Expression<String>? jsonPayload,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (localKey != null) 'local_key': localKey,
      if (dateStr != null) 'date_str': dateStr,
      if (technicianId != null) 'technician_id': technicianId,
      if (status != null) 'status': status,
      if (syncStatus != null) 'sync_status': syncStatus,
      if (jsonPayload != null) 'json_payload': jsonPayload,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CachedAttendanceCompanion copyWith(
      {Value<String>? localKey,
      Value<String>? dateStr,
      Value<int>? technicianId,
      Value<String>? status,
      Value<String>? syncStatus,
      Value<String>? jsonPayload,
      Value<int>? rowid}) {
    return CachedAttendanceCompanion(
      localKey: localKey ?? this.localKey,
      dateStr: dateStr ?? this.dateStr,
      technicianId: technicianId ?? this.technicianId,
      status: status ?? this.status,
      syncStatus: syncStatus ?? this.syncStatus,
      jsonPayload: jsonPayload ?? this.jsonPayload,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (localKey.present) {
      map['local_key'] = Variable<String>(localKey.value);
    }
    if (dateStr.present) {
      map['date_str'] = Variable<String>(dateStr.value);
    }
    if (technicianId.present) {
      map['technician_id'] = Variable<int>(technicianId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (syncStatus.present) {
      map['sync_status'] = Variable<String>(syncStatus.value);
    }
    if (jsonPayload.present) {
      map['json_payload'] = Variable<String>(jsonPayload.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CachedAttendanceCompanion(')
          ..write('localKey: $localKey, ')
          ..write('dateStr: $dateStr, ')
          ..write('technicianId: $technicianId, ')
          ..write('status: $status, ')
          ..write('syncStatus: $syncStatus, ')
          ..write('jsonPayload: $jsonPayload, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncQueueTable extends SyncQueue
    with TableInfo<$SyncQueueTable, SyncQueueData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncQueueTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _entityUuidMeta =
      const VerificationMeta('entityUuid');
  @override
  late final GeneratedColumn<String> entityUuid = GeneratedColumn<String>(
      'entity_uuid', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _actionTypeMeta =
      const VerificationMeta('actionType');
  @override
  late final GeneratedColumn<String> actionType = GeneratedColumn<String>(
      'action_type', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _parentEntityUuidMeta =
      const VerificationMeta('parentEntityUuid');
  @override
  late final GeneratedColumn<String> parentEntityUuid = GeneratedColumn<String>(
      'parent_entity_uuid', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _resolvedParentIdMeta =
      const VerificationMeta('resolvedParentId');
  @override
  late final GeneratedColumn<int> resolvedParentId = GeneratedColumn<int>(
      'resolved_parent_id', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _payloadJsonMeta =
      const VerificationMeta('payloadJson');
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
      'payload_json', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _localFilePathMeta =
      const VerificationMeta('localFilePath');
  @override
  late final GeneratedColumn<String> localFilePath = GeneratedColumn<String>(
      'local_file_path', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('PENDING'));
  static const VerificationMeta _retryCountMeta =
      const VerificationMeta('retryCount');
  @override
  late final GeneratedColumn<int> retryCount = GeneratedColumn<int>(
      'retry_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _lastErrorMeta =
      const VerificationMeta('lastError');
  @override
  late final GeneratedColumn<String> lastError = GeneratedColumn<String>(
      'last_error', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime,
      requiredDuringInsert: false,
      defaultValue: currentDateAndTime);
  static const VerificationMeta _nextRetryAtMeta =
      const VerificationMeta('nextRetryAt');
  @override
  late final GeneratedColumn<DateTime> nextRetryAt = GeneratedColumn<DateTime>(
      'next_retry_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        entityUuid,
        actionType,
        parentEntityUuid,
        resolvedParentId,
        payloadJson,
        localFilePath,
        status,
        retryCount,
        lastError,
        createdAt,
        nextRetryAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_queue';
  @override
  VerificationContext validateIntegrity(Insertable<SyncQueueData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('entity_uuid')) {
      context.handle(
          _entityUuidMeta,
          entityUuid.isAcceptableOrUnknown(
              data['entity_uuid']!, _entityUuidMeta));
    } else if (isInserting) {
      context.missing(_entityUuidMeta);
    }
    if (data.containsKey('action_type')) {
      context.handle(
          _actionTypeMeta,
          actionType.isAcceptableOrUnknown(
              data['action_type']!, _actionTypeMeta));
    } else if (isInserting) {
      context.missing(_actionTypeMeta);
    }
    if (data.containsKey('parent_entity_uuid')) {
      context.handle(
          _parentEntityUuidMeta,
          parentEntityUuid.isAcceptableOrUnknown(
              data['parent_entity_uuid']!, _parentEntityUuidMeta));
    }
    if (data.containsKey('resolved_parent_id')) {
      context.handle(
          _resolvedParentIdMeta,
          resolvedParentId.isAcceptableOrUnknown(
              data['resolved_parent_id']!, _resolvedParentIdMeta));
    }
    if (data.containsKey('payload_json')) {
      context.handle(
          _payloadJsonMeta,
          payloadJson.isAcceptableOrUnknown(
              data['payload_json']!, _payloadJsonMeta));
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('local_file_path')) {
      context.handle(
          _localFilePathMeta,
          localFilePath.isAcceptableOrUnknown(
              data['local_file_path']!, _localFilePathMeta));
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('retry_count')) {
      context.handle(
          _retryCountMeta,
          retryCount.isAcceptableOrUnknown(
              data['retry_count']!, _retryCountMeta));
    }
    if (data.containsKey('last_error')) {
      context.handle(_lastErrorMeta,
          lastError.isAcceptableOrUnknown(data['last_error']!, _lastErrorMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    }
    if (data.containsKey('next_retry_at')) {
      context.handle(
          _nextRetryAtMeta,
          nextRetryAt.isAcceptableOrUnknown(
              data['next_retry_at']!, _nextRetryAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncQueueData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncQueueData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      entityUuid: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}entity_uuid'])!,
      actionType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}action_type'])!,
      parentEntityUuid: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}parent_entity_uuid']),
      resolvedParentId: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}resolved_parent_id']),
      payloadJson: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payload_json'])!,
      localFilePath: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}local_file_path']),
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      retryCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}retry_count'])!,
      lastError: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}last_error']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      nextRetryAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}next_retry_at']),
    );
  }

  @override
  $SyncQueueTable createAlias(String alias) {
    return $SyncQueueTable(attachedDatabase, alias);
  }
}

class SyncQueueData extends DataClass implements Insertable<SyncQueueData> {
  final int id;
  final String entityUuid;
  final String actionType;
  final String? parentEntityUuid;
  final int? resolvedParentId;
  final String payloadJson;
  final String? localFilePath;
  final String status;
  final int retryCount;
  final String? lastError;
  final DateTime createdAt;
  final DateTime? nextRetryAt;
  const SyncQueueData(
      {required this.id,
      required this.entityUuid,
      required this.actionType,
      this.parentEntityUuid,
      this.resolvedParentId,
      required this.payloadJson,
      this.localFilePath,
      required this.status,
      required this.retryCount,
      this.lastError,
      required this.createdAt,
      this.nextRetryAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['entity_uuid'] = Variable<String>(entityUuid);
    map['action_type'] = Variable<String>(actionType);
    if (!nullToAbsent || parentEntityUuid != null) {
      map['parent_entity_uuid'] = Variable<String>(parentEntityUuid);
    }
    if (!nullToAbsent || resolvedParentId != null) {
      map['resolved_parent_id'] = Variable<int>(resolvedParentId);
    }
    map['payload_json'] = Variable<String>(payloadJson);
    if (!nullToAbsent || localFilePath != null) {
      map['local_file_path'] = Variable<String>(localFilePath);
    }
    map['status'] = Variable<String>(status);
    map['retry_count'] = Variable<int>(retryCount);
    if (!nullToAbsent || lastError != null) {
      map['last_error'] = Variable<String>(lastError);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || nextRetryAt != null) {
      map['next_retry_at'] = Variable<DateTime>(nextRetryAt);
    }
    return map;
  }

  SyncQueueCompanion toCompanion(bool nullToAbsent) {
    return SyncQueueCompanion(
      id: Value(id),
      entityUuid: Value(entityUuid),
      actionType: Value(actionType),
      parentEntityUuid: parentEntityUuid == null && nullToAbsent
          ? const Value.absent()
          : Value(parentEntityUuid),
      resolvedParentId: resolvedParentId == null && nullToAbsent
          ? const Value.absent()
          : Value(resolvedParentId),
      payloadJson: Value(payloadJson),
      localFilePath: localFilePath == null && nullToAbsent
          ? const Value.absent()
          : Value(localFilePath),
      status: Value(status),
      retryCount: Value(retryCount),
      lastError: lastError == null && nullToAbsent
          ? const Value.absent()
          : Value(lastError),
      createdAt: Value(createdAt),
      nextRetryAt: nextRetryAt == null && nullToAbsent
          ? const Value.absent()
          : Value(nextRetryAt),
    );
  }

  factory SyncQueueData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncQueueData(
      id: serializer.fromJson<int>(json['id']),
      entityUuid: serializer.fromJson<String>(json['entityUuid']),
      actionType: serializer.fromJson<String>(json['actionType']),
      parentEntityUuid: serializer.fromJson<String?>(json['parentEntityUuid']),
      resolvedParentId: serializer.fromJson<int?>(json['resolvedParentId']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      localFilePath: serializer.fromJson<String?>(json['localFilePath']),
      status: serializer.fromJson<String>(json['status']),
      retryCount: serializer.fromJson<int>(json['retryCount']),
      lastError: serializer.fromJson<String?>(json['lastError']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      nextRetryAt: serializer.fromJson<DateTime?>(json['nextRetryAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'entityUuid': serializer.toJson<String>(entityUuid),
      'actionType': serializer.toJson<String>(actionType),
      'parentEntityUuid': serializer.toJson<String?>(parentEntityUuid),
      'resolvedParentId': serializer.toJson<int?>(resolvedParentId),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'localFilePath': serializer.toJson<String?>(localFilePath),
      'status': serializer.toJson<String>(status),
      'retryCount': serializer.toJson<int>(retryCount),
      'lastError': serializer.toJson<String?>(lastError),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'nextRetryAt': serializer.toJson<DateTime?>(nextRetryAt),
    };
  }

  SyncQueueData copyWith(
          {int? id,
          String? entityUuid,
          String? actionType,
          Value<String?> parentEntityUuid = const Value.absent(),
          Value<int?> resolvedParentId = const Value.absent(),
          String? payloadJson,
          Value<String?> localFilePath = const Value.absent(),
          String? status,
          int? retryCount,
          Value<String?> lastError = const Value.absent(),
          DateTime? createdAt,
          Value<DateTime?> nextRetryAt = const Value.absent()}) =>
      SyncQueueData(
        id: id ?? this.id,
        entityUuid: entityUuid ?? this.entityUuid,
        actionType: actionType ?? this.actionType,
        parentEntityUuid: parentEntityUuid.present
            ? parentEntityUuid.value
            : this.parentEntityUuid,
        resolvedParentId: resolvedParentId.present
            ? resolvedParentId.value
            : this.resolvedParentId,
        payloadJson: payloadJson ?? this.payloadJson,
        localFilePath:
            localFilePath.present ? localFilePath.value : this.localFilePath,
        status: status ?? this.status,
        retryCount: retryCount ?? this.retryCount,
        lastError: lastError.present ? lastError.value : this.lastError,
        createdAt: createdAt ?? this.createdAt,
        nextRetryAt: nextRetryAt.present ? nextRetryAt.value : this.nextRetryAt,
      );
  SyncQueueData copyWithCompanion(SyncQueueCompanion data) {
    return SyncQueueData(
      id: data.id.present ? data.id.value : this.id,
      entityUuid:
          data.entityUuid.present ? data.entityUuid.value : this.entityUuid,
      actionType:
          data.actionType.present ? data.actionType.value : this.actionType,
      parentEntityUuid: data.parentEntityUuid.present
          ? data.parentEntityUuid.value
          : this.parentEntityUuid,
      resolvedParentId: data.resolvedParentId.present
          ? data.resolvedParentId.value
          : this.resolvedParentId,
      payloadJson:
          data.payloadJson.present ? data.payloadJson.value : this.payloadJson,
      localFilePath: data.localFilePath.present
          ? data.localFilePath.value
          : this.localFilePath,
      status: data.status.present ? data.status.value : this.status,
      retryCount:
          data.retryCount.present ? data.retryCount.value : this.retryCount,
      lastError: data.lastError.present ? data.lastError.value : this.lastError,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      nextRetryAt:
          data.nextRetryAt.present ? data.nextRetryAt.value : this.nextRetryAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueData(')
          ..write('id: $id, ')
          ..write('entityUuid: $entityUuid, ')
          ..write('actionType: $actionType, ')
          ..write('parentEntityUuid: $parentEntityUuid, ')
          ..write('resolvedParentId: $resolvedParentId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('localFilePath: $localFilePath, ')
          ..write('status: $status, ')
          ..write('retryCount: $retryCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('nextRetryAt: $nextRetryAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      entityUuid,
      actionType,
      parentEntityUuid,
      resolvedParentId,
      payloadJson,
      localFilePath,
      status,
      retryCount,
      lastError,
      createdAt,
      nextRetryAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncQueueData &&
          other.id == this.id &&
          other.entityUuid == this.entityUuid &&
          other.actionType == this.actionType &&
          other.parentEntityUuid == this.parentEntityUuid &&
          other.resolvedParentId == this.resolvedParentId &&
          other.payloadJson == this.payloadJson &&
          other.localFilePath == this.localFilePath &&
          other.status == this.status &&
          other.retryCount == this.retryCount &&
          other.lastError == this.lastError &&
          other.createdAt == this.createdAt &&
          other.nextRetryAt == this.nextRetryAt);
}

class SyncQueueCompanion extends UpdateCompanion<SyncQueueData> {
  final Value<int> id;
  final Value<String> entityUuid;
  final Value<String> actionType;
  final Value<String?> parentEntityUuid;
  final Value<int?> resolvedParentId;
  final Value<String> payloadJson;
  final Value<String?> localFilePath;
  final Value<String> status;
  final Value<int> retryCount;
  final Value<String?> lastError;
  final Value<DateTime> createdAt;
  final Value<DateTime?> nextRetryAt;
  const SyncQueueCompanion({
    this.id = const Value.absent(),
    this.entityUuid = const Value.absent(),
    this.actionType = const Value.absent(),
    this.parentEntityUuid = const Value.absent(),
    this.resolvedParentId = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.localFilePath = const Value.absent(),
    this.status = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.nextRetryAt = const Value.absent(),
  });
  SyncQueueCompanion.insert({
    this.id = const Value.absent(),
    required String entityUuid,
    required String actionType,
    this.parentEntityUuid = const Value.absent(),
    this.resolvedParentId = const Value.absent(),
    required String payloadJson,
    this.localFilePath = const Value.absent(),
    this.status = const Value.absent(),
    this.retryCount = const Value.absent(),
    this.lastError = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.nextRetryAt = const Value.absent(),
  })  : entityUuid = Value(entityUuid),
        actionType = Value(actionType),
        payloadJson = Value(payloadJson);
  static Insertable<SyncQueueData> custom({
    Expression<int>? id,
    Expression<String>? entityUuid,
    Expression<String>? actionType,
    Expression<String>? parentEntityUuid,
    Expression<int>? resolvedParentId,
    Expression<String>? payloadJson,
    Expression<String>? localFilePath,
    Expression<String>? status,
    Expression<int>? retryCount,
    Expression<String>? lastError,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? nextRetryAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (entityUuid != null) 'entity_uuid': entityUuid,
      if (actionType != null) 'action_type': actionType,
      if (parentEntityUuid != null) 'parent_entity_uuid': parentEntityUuid,
      if (resolvedParentId != null) 'resolved_parent_id': resolvedParentId,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (localFilePath != null) 'local_file_path': localFilePath,
      if (status != null) 'status': status,
      if (retryCount != null) 'retry_count': retryCount,
      if (lastError != null) 'last_error': lastError,
      if (createdAt != null) 'created_at': createdAt,
      if (nextRetryAt != null) 'next_retry_at': nextRetryAt,
    });
  }

  SyncQueueCompanion copyWith(
      {Value<int>? id,
      Value<String>? entityUuid,
      Value<String>? actionType,
      Value<String?>? parentEntityUuid,
      Value<int?>? resolvedParentId,
      Value<String>? payloadJson,
      Value<String?>? localFilePath,
      Value<String>? status,
      Value<int>? retryCount,
      Value<String?>? lastError,
      Value<DateTime>? createdAt,
      Value<DateTime?>? nextRetryAt}) {
    return SyncQueueCompanion(
      id: id ?? this.id,
      entityUuid: entityUuid ?? this.entityUuid,
      actionType: actionType ?? this.actionType,
      parentEntityUuid: parentEntityUuid ?? this.parentEntityUuid,
      resolvedParentId: resolvedParentId ?? this.resolvedParentId,
      payloadJson: payloadJson ?? this.payloadJson,
      localFilePath: localFilePath ?? this.localFilePath,
      status: status ?? this.status,
      retryCount: retryCount ?? this.retryCount,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt ?? this.createdAt,
      nextRetryAt: nextRetryAt ?? this.nextRetryAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (entityUuid.present) {
      map['entity_uuid'] = Variable<String>(entityUuid.value);
    }
    if (actionType.present) {
      map['action_type'] = Variable<String>(actionType.value);
    }
    if (parentEntityUuid.present) {
      map['parent_entity_uuid'] = Variable<String>(parentEntityUuid.value);
    }
    if (resolvedParentId.present) {
      map['resolved_parent_id'] = Variable<int>(resolvedParentId.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (localFilePath.present) {
      map['local_file_path'] = Variable<String>(localFilePath.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (retryCount.present) {
      map['retry_count'] = Variable<int>(retryCount.value);
    }
    if (lastError.present) {
      map['last_error'] = Variable<String>(lastError.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (nextRetryAt.present) {
      map['next_retry_at'] = Variable<DateTime>(nextRetryAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueCompanion(')
          ..write('id: $id, ')
          ..write('entityUuid: $entityUuid, ')
          ..write('actionType: $actionType, ')
          ..write('parentEntityUuid: $parentEntityUuid, ')
          ..write('resolvedParentId: $resolvedParentId, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('localFilePath: $localFilePath, ')
          ..write('status: $status, ')
          ..write('retryCount: $retryCount, ')
          ..write('lastError: $lastError, ')
          ..write('createdAt: $createdAt, ')
          ..write('nextRetryAt: $nextRetryAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $CachedUsersTable cachedUsers = $CachedUsersTable(this);
  late final $CachedProjectsTable cachedProjects = $CachedProjectsTable(this);
  late final $CachedTasksTable cachedTasks = $CachedTasksTable(this);
  late final $CachedUpdatesTable cachedUpdates = $CachedUpdatesTable(this);
  late final $CachedCommentsTable cachedComments = $CachedCommentsTable(this);
  late final $CachedAttendanceTable cachedAttendance =
      $CachedAttendanceTable(this);
  late final $SyncQueueTable syncQueue = $SyncQueueTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        cachedUsers,
        cachedProjects,
        cachedTasks,
        cachedUpdates,
        cachedComments,
        cachedAttendance,
        syncQueue
      ];
}

typedef $$CachedUsersTableCreateCompanionBuilder = CachedUsersCompanion
    Function({
  Value<int> id,
  required String username,
  required String displayName,
  required String role,
  Value<bool> isActiveFieldMember,
  required String jsonPayload,
});
typedef $$CachedUsersTableUpdateCompanionBuilder = CachedUsersCompanion
    Function({
  Value<int> id,
  Value<String> username,
  Value<String> displayName,
  Value<String> role,
  Value<bool> isActiveFieldMember,
  Value<String> jsonPayload,
});

class $$CachedUsersTableFilterComposer
    extends Composer<_$AppDatabase, $CachedUsersTable> {
  $$CachedUsersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get username => $composableBuilder(
      column: $table.username, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get displayName => $composableBuilder(
      column: $table.displayName, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get role => $composableBuilder(
      column: $table.role, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isActiveFieldMember => $composableBuilder(
      column: $table.isActiveFieldMember,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => ColumnFilters(column));
}

class $$CachedUsersTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedUsersTable> {
  $$CachedUsersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get username => $composableBuilder(
      column: $table.username, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get displayName => $composableBuilder(
      column: $table.displayName, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get role => $composableBuilder(
      column: $table.role, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isActiveFieldMember => $composableBuilder(
      column: $table.isActiveFieldMember,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => ColumnOrderings(column));
}

class $$CachedUsersTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedUsersTable> {
  $$CachedUsersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get username =>
      $composableBuilder(column: $table.username, builder: (column) => column);

  GeneratedColumn<String> get displayName => $composableBuilder(
      column: $table.displayName, builder: (column) => column);

  GeneratedColumn<String> get role =>
      $composableBuilder(column: $table.role, builder: (column) => column);

  GeneratedColumn<bool> get isActiveFieldMember => $composableBuilder(
      column: $table.isActiveFieldMember, builder: (column) => column);

  GeneratedColumn<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => column);
}

class $$CachedUsersTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CachedUsersTable,
    CachedUser,
    $$CachedUsersTableFilterComposer,
    $$CachedUsersTableOrderingComposer,
    $$CachedUsersTableAnnotationComposer,
    $$CachedUsersTableCreateCompanionBuilder,
    $$CachedUsersTableUpdateCompanionBuilder,
    (CachedUser, BaseReferences<_$AppDatabase, $CachedUsersTable, CachedUser>),
    CachedUser,
    PrefetchHooks Function()> {
  $$CachedUsersTableTableManager(_$AppDatabase db, $CachedUsersTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedUsersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedUsersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedUsersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> username = const Value.absent(),
            Value<String> displayName = const Value.absent(),
            Value<String> role = const Value.absent(),
            Value<bool> isActiveFieldMember = const Value.absent(),
            Value<String> jsonPayload = const Value.absent(),
          }) =>
              CachedUsersCompanion(
            id: id,
            username: username,
            displayName: displayName,
            role: role,
            isActiveFieldMember: isActiveFieldMember,
            jsonPayload: jsonPayload,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String username,
            required String displayName,
            required String role,
            Value<bool> isActiveFieldMember = const Value.absent(),
            required String jsonPayload,
          }) =>
              CachedUsersCompanion.insert(
            id: id,
            username: username,
            displayName: displayName,
            role: role,
            isActiveFieldMember: isActiveFieldMember,
            jsonPayload: jsonPayload,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CachedUsersTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CachedUsersTable,
    CachedUser,
    $$CachedUsersTableFilterComposer,
    $$CachedUsersTableOrderingComposer,
    $$CachedUsersTableAnnotationComposer,
    $$CachedUsersTableCreateCompanionBuilder,
    $$CachedUsersTableUpdateCompanionBuilder,
    (CachedUser, BaseReferences<_$AppDatabase, $CachedUsersTable, CachedUser>),
    CachedUser,
    PrefetchHooks Function()>;
typedef $$CachedProjectsTableCreateCompanionBuilder = CachedProjectsCompanion
    Function({
  Value<int> id,
  required String code,
  required String title,
  required String location,
  required String status,
  required String priority,
  Value<int> progressPercent,
  Value<bool> isOverdue,
  Value<String> updatedAt,
  required String jsonPayload,
});
typedef $$CachedProjectsTableUpdateCompanionBuilder = CachedProjectsCompanion
    Function({
  Value<int> id,
  Value<String> code,
  Value<String> title,
  Value<String> location,
  Value<String> status,
  Value<String> priority,
  Value<int> progressPercent,
  Value<bool> isOverdue,
  Value<String> updatedAt,
  Value<String> jsonPayload,
});

class $$CachedProjectsTableFilterComposer
    extends Composer<_$AppDatabase, $CachedProjectsTable> {
  $$CachedProjectsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get code => $composableBuilder(
      column: $table.code, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get location => $composableBuilder(
      column: $table.location, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get priority => $composableBuilder(
      column: $table.priority, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get progressPercent => $composableBuilder(
      column: $table.progressPercent,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isOverdue => $composableBuilder(
      column: $table.isOverdue, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => ColumnFilters(column));
}

class $$CachedProjectsTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedProjectsTable> {
  $$CachedProjectsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get code => $composableBuilder(
      column: $table.code, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get title => $composableBuilder(
      column: $table.title, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get location => $composableBuilder(
      column: $table.location, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get priority => $composableBuilder(
      column: $table.priority, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get progressPercent => $composableBuilder(
      column: $table.progressPercent,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isOverdue => $composableBuilder(
      column: $table.isOverdue, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get updatedAt => $composableBuilder(
      column: $table.updatedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => ColumnOrderings(column));
}

class $$CachedProjectsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedProjectsTable> {
  $$CachedProjectsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get code =>
      $composableBuilder(column: $table.code, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get location =>
      $composableBuilder(column: $table.location, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get priority =>
      $composableBuilder(column: $table.priority, builder: (column) => column);

  GeneratedColumn<int> get progressPercent => $composableBuilder(
      column: $table.progressPercent, builder: (column) => column);

  GeneratedColumn<bool> get isOverdue =>
      $composableBuilder(column: $table.isOverdue, builder: (column) => column);

  GeneratedColumn<String> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);

  GeneratedColumn<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => column);
}

class $$CachedProjectsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CachedProjectsTable,
    CachedProject,
    $$CachedProjectsTableFilterComposer,
    $$CachedProjectsTableOrderingComposer,
    $$CachedProjectsTableAnnotationComposer,
    $$CachedProjectsTableCreateCompanionBuilder,
    $$CachedProjectsTableUpdateCompanionBuilder,
    (
      CachedProject,
      BaseReferences<_$AppDatabase, $CachedProjectsTable, CachedProject>
    ),
    CachedProject,
    PrefetchHooks Function()> {
  $$CachedProjectsTableTableManager(
      _$AppDatabase db, $CachedProjectsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedProjectsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedProjectsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedProjectsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> code = const Value.absent(),
            Value<String> title = const Value.absent(),
            Value<String> location = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String> priority = const Value.absent(),
            Value<int> progressPercent = const Value.absent(),
            Value<bool> isOverdue = const Value.absent(),
            Value<String> updatedAt = const Value.absent(),
            Value<String> jsonPayload = const Value.absent(),
          }) =>
              CachedProjectsCompanion(
            id: id,
            code: code,
            title: title,
            location: location,
            status: status,
            priority: priority,
            progressPercent: progressPercent,
            isOverdue: isOverdue,
            updatedAt: updatedAt,
            jsonPayload: jsonPayload,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String code,
            required String title,
            required String location,
            required String status,
            required String priority,
            Value<int> progressPercent = const Value.absent(),
            Value<bool> isOverdue = const Value.absent(),
            Value<String> updatedAt = const Value.absent(),
            required String jsonPayload,
          }) =>
              CachedProjectsCompanion.insert(
            id: id,
            code: code,
            title: title,
            location: location,
            status: status,
            priority: priority,
            progressPercent: progressPercent,
            isOverdue: isOverdue,
            updatedAt: updatedAt,
            jsonPayload: jsonPayload,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CachedProjectsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CachedProjectsTable,
    CachedProject,
    $$CachedProjectsTableFilterComposer,
    $$CachedProjectsTableOrderingComposer,
    $$CachedProjectsTableAnnotationComposer,
    $$CachedProjectsTableCreateCompanionBuilder,
    $$CachedProjectsTableUpdateCompanionBuilder,
    (
      CachedProject,
      BaseReferences<_$AppDatabase, $CachedProjectsTable, CachedProject>
    ),
    CachedProject,
    PrefetchHooks Function()>;
typedef $$CachedTasksTableCreateCompanionBuilder = CachedTasksCompanion
    Function({
  required String localKey,
  Value<int?> serverId,
  Value<String?> clientUuid,
  required int projectId,
  required String stage,
  required String status,
  Value<int> orderIndex,
  Value<String> syncStatus,
  required String jsonPayload,
  Value<int> rowid,
});
typedef $$CachedTasksTableUpdateCompanionBuilder = CachedTasksCompanion
    Function({
  Value<String> localKey,
  Value<int?> serverId,
  Value<String?> clientUuid,
  Value<int> projectId,
  Value<String> stage,
  Value<String> status,
  Value<int> orderIndex,
  Value<String> syncStatus,
  Value<String> jsonPayload,
  Value<int> rowid,
});

class $$CachedTasksTableFilterComposer
    extends Composer<_$AppDatabase, $CachedTasksTable> {
  $$CachedTasksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get localKey => $composableBuilder(
      column: $table.localKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get serverId => $composableBuilder(
      column: $table.serverId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientUuid => $composableBuilder(
      column: $table.clientUuid, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get projectId => $composableBuilder(
      column: $table.projectId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get stage => $composableBuilder(
      column: $table.stage, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => ColumnFilters(column));
}

class $$CachedTasksTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedTasksTable> {
  $$CachedTasksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get localKey => $composableBuilder(
      column: $table.localKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get serverId => $composableBuilder(
      column: $table.serverId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientUuid => $composableBuilder(
      column: $table.clientUuid, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get projectId => $composableBuilder(
      column: $table.projectId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get stage => $composableBuilder(
      column: $table.stage, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => ColumnOrderings(column));
}

class $$CachedTasksTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedTasksTable> {
  $$CachedTasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get localKey =>
      $composableBuilder(column: $table.localKey, builder: (column) => column);

  GeneratedColumn<int> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get clientUuid => $composableBuilder(
      column: $table.clientUuid, builder: (column) => column);

  GeneratedColumn<int> get projectId =>
      $composableBuilder(column: $table.projectId, builder: (column) => column);

  GeneratedColumn<String> get stage =>
      $composableBuilder(column: $table.stage, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get orderIndex => $composableBuilder(
      column: $table.orderIndex, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => column);

  GeneratedColumn<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => column);
}

class $$CachedTasksTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CachedTasksTable,
    CachedTask,
    $$CachedTasksTableFilterComposer,
    $$CachedTasksTableOrderingComposer,
    $$CachedTasksTableAnnotationComposer,
    $$CachedTasksTableCreateCompanionBuilder,
    $$CachedTasksTableUpdateCompanionBuilder,
    (CachedTask, BaseReferences<_$AppDatabase, $CachedTasksTable, CachedTask>),
    CachedTask,
    PrefetchHooks Function()> {
  $$CachedTasksTableTableManager(_$AppDatabase db, $CachedTasksTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedTasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedTasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedTasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> localKey = const Value.absent(),
            Value<int?> serverId = const Value.absent(),
            Value<String?> clientUuid = const Value.absent(),
            Value<int> projectId = const Value.absent(),
            Value<String> stage = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<int> orderIndex = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<String> jsonPayload = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CachedTasksCompanion(
            localKey: localKey,
            serverId: serverId,
            clientUuid: clientUuid,
            projectId: projectId,
            stage: stage,
            status: status,
            orderIndex: orderIndex,
            syncStatus: syncStatus,
            jsonPayload: jsonPayload,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String localKey,
            Value<int?> serverId = const Value.absent(),
            Value<String?> clientUuid = const Value.absent(),
            required int projectId,
            required String stage,
            required String status,
            Value<int> orderIndex = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            required String jsonPayload,
            Value<int> rowid = const Value.absent(),
          }) =>
              CachedTasksCompanion.insert(
            localKey: localKey,
            serverId: serverId,
            clientUuid: clientUuid,
            projectId: projectId,
            stage: stage,
            status: status,
            orderIndex: orderIndex,
            syncStatus: syncStatus,
            jsonPayload: jsonPayload,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CachedTasksTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CachedTasksTable,
    CachedTask,
    $$CachedTasksTableFilterComposer,
    $$CachedTasksTableOrderingComposer,
    $$CachedTasksTableAnnotationComposer,
    $$CachedTasksTableCreateCompanionBuilder,
    $$CachedTasksTableUpdateCompanionBuilder,
    (CachedTask, BaseReferences<_$AppDatabase, $CachedTasksTable, CachedTask>),
    CachedTask,
    PrefetchHooks Function()>;
typedef $$CachedUpdatesTableCreateCompanionBuilder = CachedUpdatesCompanion
    Function({
  required String localKey,
  Value<int?> serverId,
  Value<String?> clientUuid,
  required int projectId,
  required String happenedAt,
  Value<String> syncStatus,
  required String jsonPayload,
  Value<int> rowid,
});
typedef $$CachedUpdatesTableUpdateCompanionBuilder = CachedUpdatesCompanion
    Function({
  Value<String> localKey,
  Value<int?> serverId,
  Value<String?> clientUuid,
  Value<int> projectId,
  Value<String> happenedAt,
  Value<String> syncStatus,
  Value<String> jsonPayload,
  Value<int> rowid,
});

class $$CachedUpdatesTableFilterComposer
    extends Composer<_$AppDatabase, $CachedUpdatesTable> {
  $$CachedUpdatesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get localKey => $composableBuilder(
      column: $table.localKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get serverId => $composableBuilder(
      column: $table.serverId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientUuid => $composableBuilder(
      column: $table.clientUuid, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get projectId => $composableBuilder(
      column: $table.projectId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get happenedAt => $composableBuilder(
      column: $table.happenedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => ColumnFilters(column));
}

class $$CachedUpdatesTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedUpdatesTable> {
  $$CachedUpdatesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get localKey => $composableBuilder(
      column: $table.localKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get serverId => $composableBuilder(
      column: $table.serverId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientUuid => $composableBuilder(
      column: $table.clientUuid, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get projectId => $composableBuilder(
      column: $table.projectId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get happenedAt => $composableBuilder(
      column: $table.happenedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => ColumnOrderings(column));
}

class $$CachedUpdatesTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedUpdatesTable> {
  $$CachedUpdatesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get localKey =>
      $composableBuilder(column: $table.localKey, builder: (column) => column);

  GeneratedColumn<int> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get clientUuid => $composableBuilder(
      column: $table.clientUuid, builder: (column) => column);

  GeneratedColumn<int> get projectId =>
      $composableBuilder(column: $table.projectId, builder: (column) => column);

  GeneratedColumn<String> get happenedAt => $composableBuilder(
      column: $table.happenedAt, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => column);

  GeneratedColumn<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => column);
}

class $$CachedUpdatesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CachedUpdatesTable,
    CachedUpdate,
    $$CachedUpdatesTableFilterComposer,
    $$CachedUpdatesTableOrderingComposer,
    $$CachedUpdatesTableAnnotationComposer,
    $$CachedUpdatesTableCreateCompanionBuilder,
    $$CachedUpdatesTableUpdateCompanionBuilder,
    (
      CachedUpdate,
      BaseReferences<_$AppDatabase, $CachedUpdatesTable, CachedUpdate>
    ),
    CachedUpdate,
    PrefetchHooks Function()> {
  $$CachedUpdatesTableTableManager(_$AppDatabase db, $CachedUpdatesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedUpdatesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedUpdatesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedUpdatesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> localKey = const Value.absent(),
            Value<int?> serverId = const Value.absent(),
            Value<String?> clientUuid = const Value.absent(),
            Value<int> projectId = const Value.absent(),
            Value<String> happenedAt = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<String> jsonPayload = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CachedUpdatesCompanion(
            localKey: localKey,
            serverId: serverId,
            clientUuid: clientUuid,
            projectId: projectId,
            happenedAt: happenedAt,
            syncStatus: syncStatus,
            jsonPayload: jsonPayload,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String localKey,
            Value<int?> serverId = const Value.absent(),
            Value<String?> clientUuid = const Value.absent(),
            required int projectId,
            required String happenedAt,
            Value<String> syncStatus = const Value.absent(),
            required String jsonPayload,
            Value<int> rowid = const Value.absent(),
          }) =>
              CachedUpdatesCompanion.insert(
            localKey: localKey,
            serverId: serverId,
            clientUuid: clientUuid,
            projectId: projectId,
            happenedAt: happenedAt,
            syncStatus: syncStatus,
            jsonPayload: jsonPayload,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CachedUpdatesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CachedUpdatesTable,
    CachedUpdate,
    $$CachedUpdatesTableFilterComposer,
    $$CachedUpdatesTableOrderingComposer,
    $$CachedUpdatesTableAnnotationComposer,
    $$CachedUpdatesTableCreateCompanionBuilder,
    $$CachedUpdatesTableUpdateCompanionBuilder,
    (
      CachedUpdate,
      BaseReferences<_$AppDatabase, $CachedUpdatesTable, CachedUpdate>
    ),
    CachedUpdate,
    PrefetchHooks Function()>;
typedef $$CachedCommentsTableCreateCompanionBuilder = CachedCommentsCompanion
    Function({
  required String localKey,
  Value<int?> serverId,
  Value<String?> clientUuid,
  Value<int?> updateId,
  Value<String?> updateClientUuid,
  required String createdAt,
  Value<String> syncStatus,
  required String jsonPayload,
  Value<int> rowid,
});
typedef $$CachedCommentsTableUpdateCompanionBuilder = CachedCommentsCompanion
    Function({
  Value<String> localKey,
  Value<int?> serverId,
  Value<String?> clientUuid,
  Value<int?> updateId,
  Value<String?> updateClientUuid,
  Value<String> createdAt,
  Value<String> syncStatus,
  Value<String> jsonPayload,
  Value<int> rowid,
});

class $$CachedCommentsTableFilterComposer
    extends Composer<_$AppDatabase, $CachedCommentsTable> {
  $$CachedCommentsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get localKey => $composableBuilder(
      column: $table.localKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get serverId => $composableBuilder(
      column: $table.serverId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientUuid => $composableBuilder(
      column: $table.clientUuid, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get updateId => $composableBuilder(
      column: $table.updateId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get updateClientUuid => $composableBuilder(
      column: $table.updateClientUuid,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => ColumnFilters(column));
}

class $$CachedCommentsTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedCommentsTable> {
  $$CachedCommentsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get localKey => $composableBuilder(
      column: $table.localKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get serverId => $composableBuilder(
      column: $table.serverId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientUuid => $composableBuilder(
      column: $table.clientUuid, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get updateId => $composableBuilder(
      column: $table.updateId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get updateClientUuid => $composableBuilder(
      column: $table.updateClientUuid,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => ColumnOrderings(column));
}

class $$CachedCommentsTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedCommentsTable> {
  $$CachedCommentsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get localKey =>
      $composableBuilder(column: $table.localKey, builder: (column) => column);

  GeneratedColumn<int> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get clientUuid => $composableBuilder(
      column: $table.clientUuid, builder: (column) => column);

  GeneratedColumn<int> get updateId =>
      $composableBuilder(column: $table.updateId, builder: (column) => column);

  GeneratedColumn<String> get updateClientUuid => $composableBuilder(
      column: $table.updateClientUuid, builder: (column) => column);

  GeneratedColumn<String> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => column);

  GeneratedColumn<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => column);
}

class $$CachedCommentsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CachedCommentsTable,
    CachedComment,
    $$CachedCommentsTableFilterComposer,
    $$CachedCommentsTableOrderingComposer,
    $$CachedCommentsTableAnnotationComposer,
    $$CachedCommentsTableCreateCompanionBuilder,
    $$CachedCommentsTableUpdateCompanionBuilder,
    (
      CachedComment,
      BaseReferences<_$AppDatabase, $CachedCommentsTable, CachedComment>
    ),
    CachedComment,
    PrefetchHooks Function()> {
  $$CachedCommentsTableTableManager(
      _$AppDatabase db, $CachedCommentsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedCommentsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedCommentsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedCommentsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> localKey = const Value.absent(),
            Value<int?> serverId = const Value.absent(),
            Value<String?> clientUuid = const Value.absent(),
            Value<int?> updateId = const Value.absent(),
            Value<String?> updateClientUuid = const Value.absent(),
            Value<String> createdAt = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<String> jsonPayload = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CachedCommentsCompanion(
            localKey: localKey,
            serverId: serverId,
            clientUuid: clientUuid,
            updateId: updateId,
            updateClientUuid: updateClientUuid,
            createdAt: createdAt,
            syncStatus: syncStatus,
            jsonPayload: jsonPayload,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String localKey,
            Value<int?> serverId = const Value.absent(),
            Value<String?> clientUuid = const Value.absent(),
            Value<int?> updateId = const Value.absent(),
            Value<String?> updateClientUuid = const Value.absent(),
            required String createdAt,
            Value<String> syncStatus = const Value.absent(),
            required String jsonPayload,
            Value<int> rowid = const Value.absent(),
          }) =>
              CachedCommentsCompanion.insert(
            localKey: localKey,
            serverId: serverId,
            clientUuid: clientUuid,
            updateId: updateId,
            updateClientUuid: updateClientUuid,
            createdAt: createdAt,
            syncStatus: syncStatus,
            jsonPayload: jsonPayload,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CachedCommentsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CachedCommentsTable,
    CachedComment,
    $$CachedCommentsTableFilterComposer,
    $$CachedCommentsTableOrderingComposer,
    $$CachedCommentsTableAnnotationComposer,
    $$CachedCommentsTableCreateCompanionBuilder,
    $$CachedCommentsTableUpdateCompanionBuilder,
    (
      CachedComment,
      BaseReferences<_$AppDatabase, $CachedCommentsTable, CachedComment>
    ),
    CachedComment,
    PrefetchHooks Function()>;
typedef $$CachedAttendanceTableCreateCompanionBuilder
    = CachedAttendanceCompanion Function({
  required String localKey,
  required String dateStr,
  required int technicianId,
  required String status,
  Value<String> syncStatus,
  required String jsonPayload,
  Value<int> rowid,
});
typedef $$CachedAttendanceTableUpdateCompanionBuilder
    = CachedAttendanceCompanion Function({
  Value<String> localKey,
  Value<String> dateStr,
  Value<int> technicianId,
  Value<String> status,
  Value<String> syncStatus,
  Value<String> jsonPayload,
  Value<int> rowid,
});

class $$CachedAttendanceTableFilterComposer
    extends Composer<_$AppDatabase, $CachedAttendanceTable> {
  $$CachedAttendanceTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get localKey => $composableBuilder(
      column: $table.localKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get dateStr => $composableBuilder(
      column: $table.dateStr, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get technicianId => $composableBuilder(
      column: $table.technicianId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => ColumnFilters(column));
}

class $$CachedAttendanceTableOrderingComposer
    extends Composer<_$AppDatabase, $CachedAttendanceTable> {
  $$CachedAttendanceTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get localKey => $composableBuilder(
      column: $table.localKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get dateStr => $composableBuilder(
      column: $table.dateStr, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get technicianId => $composableBuilder(
      column: $table.technicianId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => ColumnOrderings(column));
}

class $$CachedAttendanceTableAnnotationComposer
    extends Composer<_$AppDatabase, $CachedAttendanceTable> {
  $$CachedAttendanceTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get localKey =>
      $composableBuilder(column: $table.localKey, builder: (column) => column);

  GeneratedColumn<String> get dateStr =>
      $composableBuilder(column: $table.dateStr, builder: (column) => column);

  GeneratedColumn<int> get technicianId => $composableBuilder(
      column: $table.technicianId, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get syncStatus => $composableBuilder(
      column: $table.syncStatus, builder: (column) => column);

  GeneratedColumn<String> get jsonPayload => $composableBuilder(
      column: $table.jsonPayload, builder: (column) => column);
}

class $$CachedAttendanceTableTableManager extends RootTableManager<
    _$AppDatabase,
    $CachedAttendanceTable,
    CachedAttendanceData,
    $$CachedAttendanceTableFilterComposer,
    $$CachedAttendanceTableOrderingComposer,
    $$CachedAttendanceTableAnnotationComposer,
    $$CachedAttendanceTableCreateCompanionBuilder,
    $$CachedAttendanceTableUpdateCompanionBuilder,
    (
      CachedAttendanceData,
      BaseReferences<_$AppDatabase, $CachedAttendanceTable,
          CachedAttendanceData>
    ),
    CachedAttendanceData,
    PrefetchHooks Function()> {
  $$CachedAttendanceTableTableManager(
      _$AppDatabase db, $CachedAttendanceTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CachedAttendanceTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CachedAttendanceTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CachedAttendanceTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> localKey = const Value.absent(),
            Value<String> dateStr = const Value.absent(),
            Value<int> technicianId = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String> syncStatus = const Value.absent(),
            Value<String> jsonPayload = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              CachedAttendanceCompanion(
            localKey: localKey,
            dateStr: dateStr,
            technicianId: technicianId,
            status: status,
            syncStatus: syncStatus,
            jsonPayload: jsonPayload,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String localKey,
            required String dateStr,
            required int technicianId,
            required String status,
            Value<String> syncStatus = const Value.absent(),
            required String jsonPayload,
            Value<int> rowid = const Value.absent(),
          }) =>
              CachedAttendanceCompanion.insert(
            localKey: localKey,
            dateStr: dateStr,
            technicianId: technicianId,
            status: status,
            syncStatus: syncStatus,
            jsonPayload: jsonPayload,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$CachedAttendanceTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $CachedAttendanceTable,
    CachedAttendanceData,
    $$CachedAttendanceTableFilterComposer,
    $$CachedAttendanceTableOrderingComposer,
    $$CachedAttendanceTableAnnotationComposer,
    $$CachedAttendanceTableCreateCompanionBuilder,
    $$CachedAttendanceTableUpdateCompanionBuilder,
    (
      CachedAttendanceData,
      BaseReferences<_$AppDatabase, $CachedAttendanceTable,
          CachedAttendanceData>
    ),
    CachedAttendanceData,
    PrefetchHooks Function()>;
typedef $$SyncQueueTableCreateCompanionBuilder = SyncQueueCompanion Function({
  Value<int> id,
  required String entityUuid,
  required String actionType,
  Value<String?> parentEntityUuid,
  Value<int?> resolvedParentId,
  required String payloadJson,
  Value<String?> localFilePath,
  Value<String> status,
  Value<int> retryCount,
  Value<String?> lastError,
  Value<DateTime> createdAt,
  Value<DateTime?> nextRetryAt,
});
typedef $$SyncQueueTableUpdateCompanionBuilder = SyncQueueCompanion Function({
  Value<int> id,
  Value<String> entityUuid,
  Value<String> actionType,
  Value<String?> parentEntityUuid,
  Value<int?> resolvedParentId,
  Value<String> payloadJson,
  Value<String?> localFilePath,
  Value<String> status,
  Value<int> retryCount,
  Value<String?> lastError,
  Value<DateTime> createdAt,
  Value<DateTime?> nextRetryAt,
});

class $$SyncQueueTableFilterComposer
    extends Composer<_$AppDatabase, $SyncQueueTable> {
  $$SyncQueueTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get entityUuid => $composableBuilder(
      column: $table.entityUuid, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get actionType => $composableBuilder(
      column: $table.actionType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get parentEntityUuid => $composableBuilder(
      column: $table.parentEntityUuid,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get resolvedParentId => $composableBuilder(
      column: $table.resolvedParentId,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get localFilePath => $composableBuilder(
      column: $table.localFilePath, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get retryCount => $composableBuilder(
      column: $table.retryCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get lastError => $composableBuilder(
      column: $table.lastError, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get nextRetryAt => $composableBuilder(
      column: $table.nextRetryAt, builder: (column) => ColumnFilters(column));
}

class $$SyncQueueTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncQueueTable> {
  $$SyncQueueTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get entityUuid => $composableBuilder(
      column: $table.entityUuid, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get actionType => $composableBuilder(
      column: $table.actionType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get parentEntityUuid => $composableBuilder(
      column: $table.parentEntityUuid,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get resolvedParentId => $composableBuilder(
      column: $table.resolvedParentId,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get localFilePath => $composableBuilder(
      column: $table.localFilePath,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get retryCount => $composableBuilder(
      column: $table.retryCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get lastError => $composableBuilder(
      column: $table.lastError, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get nextRetryAt => $composableBuilder(
      column: $table.nextRetryAt, builder: (column) => ColumnOrderings(column));
}

class $$SyncQueueTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncQueueTable> {
  $$SyncQueueTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get entityUuid => $composableBuilder(
      column: $table.entityUuid, builder: (column) => column);

  GeneratedColumn<String> get actionType => $composableBuilder(
      column: $table.actionType, builder: (column) => column);

  GeneratedColumn<String> get parentEntityUuid => $composableBuilder(
      column: $table.parentEntityUuid, builder: (column) => column);

  GeneratedColumn<int> get resolvedParentId => $composableBuilder(
      column: $table.resolvedParentId, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
      column: $table.payloadJson, builder: (column) => column);

  GeneratedColumn<String> get localFilePath => $composableBuilder(
      column: $table.localFilePath, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get retryCount => $composableBuilder(
      column: $table.retryCount, builder: (column) => column);

  GeneratedColumn<String> get lastError =>
      $composableBuilder(column: $table.lastError, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get nextRetryAt => $composableBuilder(
      column: $table.nextRetryAt, builder: (column) => column);
}

class $$SyncQueueTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SyncQueueTable,
    SyncQueueData,
    $$SyncQueueTableFilterComposer,
    $$SyncQueueTableOrderingComposer,
    $$SyncQueueTableAnnotationComposer,
    $$SyncQueueTableCreateCompanionBuilder,
    $$SyncQueueTableUpdateCompanionBuilder,
    (
      SyncQueueData,
      BaseReferences<_$AppDatabase, $SyncQueueTable, SyncQueueData>
    ),
    SyncQueueData,
    PrefetchHooks Function()> {
  $$SyncQueueTableTableManager(_$AppDatabase db, $SyncQueueTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncQueueTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncQueueTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncQueueTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> entityUuid = const Value.absent(),
            Value<String> actionType = const Value.absent(),
            Value<String?> parentEntityUuid = const Value.absent(),
            Value<int?> resolvedParentId = const Value.absent(),
            Value<String> payloadJson = const Value.absent(),
            Value<String?> localFilePath = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<int> retryCount = const Value.absent(),
            Value<String?> lastError = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime?> nextRetryAt = const Value.absent(),
          }) =>
              SyncQueueCompanion(
            id: id,
            entityUuid: entityUuid,
            actionType: actionType,
            parentEntityUuid: parentEntityUuid,
            resolvedParentId: resolvedParentId,
            payloadJson: payloadJson,
            localFilePath: localFilePath,
            status: status,
            retryCount: retryCount,
            lastError: lastError,
            createdAt: createdAt,
            nextRetryAt: nextRetryAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String entityUuid,
            required String actionType,
            Value<String?> parentEntityUuid = const Value.absent(),
            Value<int?> resolvedParentId = const Value.absent(),
            required String payloadJson,
            Value<String?> localFilePath = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<int> retryCount = const Value.absent(),
            Value<String?> lastError = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime?> nextRetryAt = const Value.absent(),
          }) =>
              SyncQueueCompanion.insert(
            id: id,
            entityUuid: entityUuid,
            actionType: actionType,
            parentEntityUuid: parentEntityUuid,
            resolvedParentId: resolvedParentId,
            payloadJson: payloadJson,
            localFilePath: localFilePath,
            status: status,
            retryCount: retryCount,
            lastError: lastError,
            createdAt: createdAt,
            nextRetryAt: nextRetryAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SyncQueueTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SyncQueueTable,
    SyncQueueData,
    $$SyncQueueTableFilterComposer,
    $$SyncQueueTableOrderingComposer,
    $$SyncQueueTableAnnotationComposer,
    $$SyncQueueTableCreateCompanionBuilder,
    $$SyncQueueTableUpdateCompanionBuilder,
    (
      SyncQueueData,
      BaseReferences<_$AppDatabase, $SyncQueueTable, SyncQueueData>
    ),
    SyncQueueData,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$CachedUsersTableTableManager get cachedUsers =>
      $$CachedUsersTableTableManager(_db, _db.cachedUsers);
  $$CachedProjectsTableTableManager get cachedProjects =>
      $$CachedProjectsTableTableManager(_db, _db.cachedProjects);
  $$CachedTasksTableTableManager get cachedTasks =>
      $$CachedTasksTableTableManager(_db, _db.cachedTasks);
  $$CachedUpdatesTableTableManager get cachedUpdates =>
      $$CachedUpdatesTableTableManager(_db, _db.cachedUpdates);
  $$CachedCommentsTableTableManager get cachedComments =>
      $$CachedCommentsTableTableManager(_db, _db.cachedComments);
  $$CachedAttendanceTableTableManager get cachedAttendance =>
      $$CachedAttendanceTableTableManager(_db, _db.cachedAttendance);
  $$SyncQueueTableTableManager get syncQueue =>
      $$SyncQueueTableTableManager(_db, _db.syncQueue);
}
