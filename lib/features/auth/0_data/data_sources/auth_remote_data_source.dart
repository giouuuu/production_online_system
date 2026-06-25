import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:production_inventory_system/core/config/app_env.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:production_inventory_system/features/auth/0_data/models/auth_user_profile.dart';

class AuthRemoteDataSource {
  const AuthRemoteDataSource({required SupabaseClient supabaseClient})
    : _supabaseClient = supabaseClient;

  final SupabaseClient _supabaseClient;

  bool get hasActiveSession => _supabaseClient.auth.currentSession != null;
  String? get currentUserId => _supabaseClient.auth.currentUser?.id;

  Future<void> signInWithPassword({
    required String email,
    required String password,
  }) async {
    try {
      debugPrint('🔐 Attempting login for: $email');

      final response = await _supabaseClient.auth.signInWithPassword(
        email: email,
        password: password,
      );

      if (response.session == null || response.user == null) {
        debugPrint(
          '❌ Login did not create an authenticated session. '
          'session=${response.session != null} user=${response.user != null}',
        );
        throw const AuthException(
          'Login did not create an authenticated session. '
          'Check your email confirmation status and Supabase auth settings.',
        );
      }

      debugPrint('✅ Login successful');
      debugPrint('User ID: ${response.user?.id}');
    } on AuthException catch (e) {
      debugPrint('❌ Auth error: ${e.message}');
      debugPrint('Status code: ${e.statusCode}');
      rethrow;
    } catch (e) {
      debugPrint('❌ Unexpected error: $e');
      rethrow;
    }
  }

  Future<void> signUpWithPassword({
    required String email,
    required String password,
  }) async {
    await _supabaseClient.auth.signUp(email: email, password: password);
  }

  Future<String> checkConnectionStatus() async {
    final HttpClient client = HttpClient();
    try {
      final Uri uri = Uri.parse('${AppEnv.supabaseUrl}/auth/v1/settings');
      final HttpClientRequest request = await client.getUrl(uri);
      request.headers.set('apikey', AppEnv.supabaseAnonKey);
      final HttpClientResponse response = await request.close();
      await response.drain<void>();
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return 'Supabase connection successful.';
      }
      return 'Supabase connection failed (${response.statusCode}).';
    } catch (error) {
      return 'Supabase connection failed: $error';
    } finally {
      client.close(force: true);
    }
  }

  Future<void> saveCurrentDevice({
    required String deviceName,
    required String platform,
    required String? androidId,
    required String? verificationCode,
    required String? notes,
  }) async {
    final User user = _requireCurrentUser();
    _logDeviceEnrollment(
      'Starting saveCurrentDevice',
      details: <String, Object?>{
        'authUserId': user.id,
        'deviceName': deviceName.trim(),
        'platform': platform.trim(),
        'androidId': _maskValue(androidId),
        'verificationCode': verificationCode,
        'notesPresent': (_normalizeNullableValue(notes) != null),
      },
    );

    try {
      final String appUserId = await _requireCurrentAppUserId(user.id);

      final Map<String, dynamic> payload = <String, dynamic>{
        'user_id': appUserId,
        'device_name': deviceName.trim(),
        'platform': platform.trim(),
        'android_id': _normalizeNullableValue(androidId),
        'verification_code': _normalizeNullableValue(verificationCode),
        'notes': _normalizeNullableValue(notes),
      };

      final String? normalizedAndroidId = _normalizeNullableValue(androidId);
      _logDeviceEnrollment(
        'Prepared device payload',
        details: <String, Object?>{
          'appUserId': appUserId,
          'hasAndroidId': normalizedAndroidId != null,
          'payloadKeys': payload.keys.toList(),
          'deviceName': payload['device_name'],
          'platform': payload['platform'],
        },
      );

      if (normalizedAndroidId != null) {
        _logDeviceEnrollment('Inserting device without android_id');
        final Map<String, dynamic>? existingDevice = await _supabaseClient
            .from('devices')
            .select('id, user_id, approval_status')
            .eq('android_id', normalizedAndroidId)
            .maybeSingle();

        if (existingDevice != null) {
          final String existingDeviceId = existingDevice['id'] as String;
          _logDeviceEnrollment(
            'Updating existing device by android_id',
            details: <String, Object?>{
              'deviceId': existingDeviceId,
              'androidId': _maskValue(normalizedAndroidId),
              'existingUserId': existingDevice['user_id'],
              'approvalStatus': existingDevice['approval_status'],
            },
          );
          await _supabaseClient
              .from('devices')
              .update(payload)
              .eq('id', existingDeviceId);
        } else {
          _logDeviceEnrollment(
            'Inserting new device with android_id',
            details: <String, Object?>{
              'androidId': _maskValue(normalizedAndroidId),
            },
          );
          await _supabaseClient.from('devices').insert(payload);
        }
      } else {
        _logDeviceEnrollment('Inserting device without android_id');
        await _supabaseClient.from('devices').insert(payload);
      }

      _logDeviceEnrollment(
        'Device enrollment saved successfully',
        details: <String, Object?>{
          'appUserId': appUserId,
          'androidId': _maskValue(normalizedAndroidId),
        },
      );
    } on PostgrestException catch (error, stackTrace) {
      _logDeviceEnrollmentError(
        'PostgrestException while saving device',
        error,
        stackTrace,
      );
      rethrow;
    } on AuthException catch (error, stackTrace) {
      _logDeviceEnrollmentError(
        'AuthException while saving device',
        error,
        stackTrace,
      );
      rethrow;
    } catch (error, stackTrace) {
      _logDeviceEnrollmentError(
        'Unexpected error while saving device',
        error,
        stackTrace,
      );
      rethrow;
    }
  }

  Future<bool> isCurrentDeviceEnrolled({required String androidId}) async {
    final String normalizedAndroidId = androidId.trim();
    if (normalizedAndroidId.isEmpty) {
      return false;
    }

    final Map<String, dynamic>? device = await _supabaseClient
        .from('devices')
        .select('id')
        .eq('android_id', normalizedAndroidId)
        .maybeSingle();

    return device != null;
  }

  Future<AuthUserProfile> getOrCreateCurrentUserProfile() async {
    final User user = _requireCurrentUser();

    for (int attempt = 0; attempt < 4; attempt++) {
      final Map<String, dynamic>? existingProfile = await _supabaseClient
          .from('Users')
          .select('id, email, first_name, middle_name, last_name')
          .eq('id', user.id)
          .maybeSingle();

      if (existingProfile != null) {
        return AuthUserProfile.fromMap(existingProfile);
      }

      if (attempt < 3) {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }
    }

    try {
      final Map<String, dynamic> createdProfile = await _supabaseClient
          .from('Users')
          .insert(<String, dynamic>{'id': user.id, 'email': user.email})
          .select('id, email, first_name, middle_name, last_name')
          .single();

      return AuthUserProfile.fromMap(createdProfile);
    } on PostgrestException catch (error) {
      if (error.code == '23503') {
        throw StateError(
          'Your account is still being prepared. If email confirmation is enabled, verify your email first, then sign in again.',
        );
      }
      rethrow;
    }
  }

  Future<AuthUserProfile> updateCurrentUserName({
    required String firstName,
    required String? middleName,
    required String lastName,
  }) async {
    final User user = _requireCurrentUser();

    final Map<String, dynamic> updatedProfile = await _supabaseClient
        .from('Users')
        .update(<String, dynamic>{
          'first_name': firstName.trim(),
          'middle_name': middleName?.trim().isEmpty ?? true
              ? null
              : middleName!.trim(),
          'last_name': lastName.trim(),
        })
        .eq('id', user.id)
        .select('id, email, first_name, middle_name, last_name')
        .single();

    return AuthUserProfile.fromMap(updatedProfile);
  }

  Future<void> signOut() {
    return _supabaseClient.auth.signOut();
  }

  User _requireCurrentUser() {
    final User? user = _supabaseClient.auth.currentUser;

    if (user == null) {
      throw const AuthException('No authenticated user found.');
    }

    return user;
  }

  Future<String> _requireCurrentAppUserId(String authUserId) async {
    _logDeviceEnrollment(
      'Resolving application user id',
      details: <String, Object?>{'authUserId': authUserId},
    );

    final Map<String, dynamic>? matchingById = await _supabaseClient
        .from('Users')
        .select('id')
        .eq('id', authUserId)
        .maybeSingle();

    if (matchingById != null) {
      _logDeviceEnrollment('Matched Users.id directly');
      return matchingById['id'] as String;
    }

    try {
      final Map<String, dynamic>? matchingByAuthId = await _supabaseClient
          .from('Users')
          .select('id')
          .eq('auth_id', authUserId)
          .maybeSingle();

      if (matchingByAuthId != null) {
        _logDeviceEnrollment('Matched Users.auth_id');
        return matchingByAuthId['id'] as String;
      }
    } on PostgrestException catch (error) {
      // Some environments have already migrated Users.id to auth.users.id
      // and no longer keep a separate auth_id column.
      if (error.code != '42703') {
        _logDeviceEnrollment(
          'Users.auth_id lookup failed with unexpected PostgrestException',
          details: <String, Object?>{
            'code': error.code,
            'message': error.message,
            'details': error.details,
            'hint': error.hint,
          },
        );
        rethrow;
      }

      _logDeviceEnrollment(
        'Users.auth_id column is unavailable; falling back to Users.id only',
      );
    }

    _logDeviceEnrollment(
      'No application user record found for auth user',
      details: <String, Object?>{'authUserId': authUserId},
    );
    throw StateError('No application user record was found for this account.');
  }

  String? _normalizeNullableValue(String? value) {
    final String normalized = value?.trim() ?? '';
    return normalized.isEmpty ? null : normalized;
  }

  String _maskValue(String? value) {
    final String normalized = value?.trim() ?? '';
    if (normalized.isEmpty) {
      return 'null';
    }
    if (normalized.length <= 8) {
      return normalized;
    }
    return '${normalized.substring(0, 4)}...${normalized.substring(normalized.length - 4)}';
  }

  void _logDeviceEnrollment(
    String message, {
    Map<String, Object?> details = const <String, Object?>{},
  }) {
    debugPrint(
      '[AuthRemoteDataSource.saveCurrentDevice] $message'
      '${details.isEmpty ? '' : ' | $details'}',
    );
  }

  void _logDeviceEnrollmentError(
    String message,
    Object error,
    StackTrace stackTrace,
  ) {
    debugPrint(
      '[AuthRemoteDataSource.saveCurrentDevice] $message | error=$error',
    );
    debugPrint(stackTrace.toString());
  }
}
