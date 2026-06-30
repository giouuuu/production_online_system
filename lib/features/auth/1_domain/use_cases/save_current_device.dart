import 'package:production_system_online/features/auth/1_domain/repositories/auth_repository.dart';

class SaveCurrentDevice {
  const SaveCurrentDevice({required AuthRepository repository})
    : _repository = repository;

  final AuthRepository _repository;

  Future<void> call({
    required String deviceName,
    required String platform,
    required String? androidId,
    required String? verificationCode,
    required String? notes,
  }) {
    return _repository.saveCurrentDevice(
      deviceName: deviceName,
      platform: platform,
      androidId: androidId,
      verificationCode: verificationCode,
      notes: notes,
    );
  }
}
