enum AuthFormMode { signIn, signUp }

sealed class AuthLoginEvent {
  const AuthLoginEvent();
}

class AuthLoginSubmittedEvent extends AuthLoginEvent {
  const AuthLoginSubmittedEvent({
    required this.email,
    required this.password,
    required this.mode,
  });

  final String email;
  final String password;
  final AuthFormMode mode;
}

class AuthLoginErrorDismissedEvent extends AuthLoginEvent {
  const AuthLoginErrorDismissedEvent();
}
