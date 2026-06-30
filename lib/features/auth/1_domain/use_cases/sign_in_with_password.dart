import 'package:production_system_online/features/auth/1_domain/repositories/auth_repository.dart';

class SignInWithPassword {
  const SignInWithPassword({required AuthRepository repository})
    : _repository = repository;

  final AuthRepository _repository;

  Future<void> call({required String email, required String password}) {
    return _repository.signInWithPassword(email: email, password: password);
  }
}
