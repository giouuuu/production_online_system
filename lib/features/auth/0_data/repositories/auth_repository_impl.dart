import 'package:production_inventory_system/features/auth/0_data/data_sources/auth_remote_data_source.dart';
import 'package:production_inventory_system/features/auth/1_domain/repositories/auth_repository.dart';

class AuthRepositoryImpl implements AuthRepository {
  const AuthRepositoryImpl({required AuthRemoteDataSource remoteDataSource})
    : _remoteDataSource = remoteDataSource;

  final AuthRemoteDataSource _remoteDataSource;

  @override
  Future<void> signInWithPassword({
    required String email,
    required String password,
  }) {
    return _remoteDataSource.signInWithPassword(
      email: email,
      password: password,
    );
  }

  @override
  Future<void> signUpWithPassword({
    required String email,
    required String password,
  }) {
    return _remoteDataSource.signUpWithPassword(
      email: email,
      password: password,
    );
  }

  @override
  Future<void> saveCurrentDevice({
    required String deviceName,
    required String platform,
    required String? androidId,
    required String? verificationCode,
    required String? notes,
  }) {
    return _remoteDataSource.saveCurrentDevice(
      deviceName: deviceName,
      platform: platform,
      androidId: androidId,
      verificationCode: verificationCode,
      notes: notes,
    );
  }
}
