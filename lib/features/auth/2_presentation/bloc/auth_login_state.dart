import 'package:production_inventory_system/features/auth/2_presentation/bloc/auth_login_event.dart';

sealed class AuthLoginState {
  const AuthLoginState();
}

class AuthLoginInitialState extends AuthLoginState {
  const AuthLoginInitialState();
}

class AuthLoginLoadingState extends AuthLoginState {
  const AuthLoginLoadingState();
}

class AuthLoginSuccessState extends AuthLoginState {
  const AuthLoginSuccessState(this.mode, {this.usedOfflineAuth = false});

  final AuthFormMode mode;
  final bool usedOfflineAuth;
}

class AuthLoginFailureState extends AuthLoginState {
  const AuthLoginFailureState(this.message);

  final String message;
}
