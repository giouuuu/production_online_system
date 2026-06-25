import 'package:production_inventory_system/features/auth/1_domain/repositories/auth_repository.dart';

class SignUpWithPassword {
  const SignUpWithPassword({required AuthRepository repository})
    : _repository = repository;

  final AuthRepository _repository;

  Future<void> call({required String email, required String password}) {
    return _repository.signUpWithPassword(email: email, password: password);
  }
}
