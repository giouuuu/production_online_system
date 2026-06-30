import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:production_system_online/features/auth/0_data/models/remembered_auth_credentials.dart';

class AuthLocalDataSource {
  const AuthLocalDataSource({required FlutterSecureStorage secureStorage})
    : _secureStorage = secureStorage;

  final FlutterSecureStorage _secureStorage;

  static const String _emailStorageKey = 'remembered_auth_email';
  static const String _passwordStorageKey = 'remembered_auth_password';

  Future<RememberedAuthCredentials?> loadRememberedCredentials() async {
    final String? email = await _readStoredValue(_emailStorageKey);
    if (email == null || email.trim().isEmpty) {
      return null;
    }

    final String? password = await _readStoredValue(_passwordStorageKey);
    return RememberedAuthCredentials(email: email, password: password ?? '');
  }

  Future<void> saveRememberedCredentials({
    required String accountId,
    required String email,
    required String password,
  }) async {
    await _writeStoredValue(_emailStorageKey, email.trim());
    await _writeStoredValue(_passwordStorageKey, password);
  }

  Future<void> clearRememberedCredentials() async {
    await _deleteStoredValue(_emailStorageKey);
    await _deleteStoredValue(_passwordStorageKey);
  }

  Future<bool> matchesRememberedCredentials({
    required String email,
    required String password,
  }) async {
    final RememberedAuthCredentials? remembered =
        await loadRememberedCredentials();
    if (remembered == null) {
      return false;
    }

    final String normalizedEmail = email.trim().toLowerCase();
    final String rememberedEmail = remembered.email.trim().toLowerCase();
    if (normalizedEmail.isEmpty ||
        rememberedEmail.isEmpty ||
        normalizedEmail != rememberedEmail) {
      return false;
    }

    return remembered.password == password;
  }

  Future<String?> _readStoredValue(String key) async {
    try {
      return await _secureStorage.read(key: key);
    } on MissingPluginException {
      debugPrint(
        'flutter_secure_storage is not registered yet. Returning null for $key.',
      );
      return null;
    }
  }

  Future<void> _writeStoredValue(String key, String value) async {
    try {
      await _secureStorage.write(key: key, value: value);
    } on MissingPluginException {
      debugPrint(
        'flutter_secure_storage is not registered yet. Value for $key was not saved.',
      );
    }
  }

  Future<void> _deleteStoredValue(String key) async {
    try {
      await _secureStorage.delete(key: key);
    } on MissingPluginException {
      debugPrint(
        'flutter_secure_storage is not registered yet. Nothing to clear for $key.',
      );
    }
  }
}
