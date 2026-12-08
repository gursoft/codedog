import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/ftp_profile.dart';

/// FTP profillerini şifreli saklar.
/// Android: EncryptedSharedPreferences (AES-256, anahtar Android Keystore'da)
/// iOS: Keychain
class SecureStore {
  static const _key = 'codedog_ftp_profiles_v1';

  final FlutterSecureStorage _storage = const FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );

  Future<List<FtpProfile>> loadProfiles() async {
    final raw = await _storage.read(key: _key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list.map((e) => FtpProfile.fromJson(e as Map<String, dynamic>)).toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveProfiles(List<FtpProfile> profiles) async {
    await _storage.write(
      key: _key,
      value: jsonEncode(profiles.map((p) => p.toJson()).toList()),
    );
  }
}
