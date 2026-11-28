import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../config/app_constants.dart';
import '../models/domain_models.dart';

class TokenStorage {
  TokenStorage({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  final FlutterSecureStorage _storage;

  Future<String?> getAccessToken() =>
      _storage.read(key: AppConstants.secureAccessToken);

  Future<String?> getRefreshToken() =>
      _storage.read(key: AppConstants.secureRefreshToken);

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await Future.wait([
      _storage.write(key: AppConstants.secureAccessToken, value: accessToken),
      _storage.write(key: AppConstants.secureRefreshToken, value: refreshToken),
    ]);
  }

  Future<void> saveCachedUser(UserModel user) async {
    await _storage.write(
      key: AppConstants.secureCachedUser,
      value: jsonEncode(user.toJson()),
    );
  }

  Future<UserModel?> getCachedUser() async {
    final raw = await _storage.read(key: AppConstants.secureCachedUser);
    if (raw == null || raw.isEmpty) return null;
    try {
      return UserModel.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearAll() async {
    await Future.wait([
      _storage.delete(key: AppConstants.secureAccessToken),
      _storage.delete(key: AppConstants.secureRefreshToken),
      _storage.delete(key: AppConstants.secureCachedUser),
    ]);
  }
}

final tokenStorageProvider = Provider<TokenStorage>((ref) => TokenStorage());
