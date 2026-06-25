abstract class AuthRepository {
  Future<void> signInWithPassword({
    required String email,
    required String password,
  });

  Future<void> signUpWithPassword({
    required String email,
    required String password,
  });

  Future<void> saveCurrentDevice({
    required String deviceName,
    required String platform,
    required String? androidId,
    required String? verificationCode,
    required String? notes,
  });
}
