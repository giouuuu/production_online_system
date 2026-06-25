import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:production_inventory_system/features/auth/1_domain/services/auth_post_login_service.dart';
import 'package:production_inventory_system/features/auth/1_domain/use_cases/sign_in_with_password.dart';
import 'package:production_inventory_system/features/auth/1_domain/use_cases/sign_up_with_password.dart';
import 'package:production_inventory_system/features/auth/2_presentation/bloc/auth_login_event.dart';
import 'package:production_inventory_system/features/auth/2_presentation/bloc/auth_login_state.dart';

class AuthLoginBloc extends Bloc<AuthLoginEvent, AuthLoginState> {
  AuthLoginBloc({
    required AuthPostLoginService authPostLoginService,
    required SignInWithPassword signInWithPassword,
    required SignUpWithPassword signUpWithPassword,
  }) : _authPostLoginService = authPostLoginService,
       _signInWithPassword = signInWithPassword,
       _signUpWithPassword = signUpWithPassword,
       super(const AuthLoginInitialState()) {
    on<AuthLoginSubmittedEvent>(_onSubmitted);
    on<AuthLoginErrorDismissedEvent>(_onErrorDismissed);
  }

  final AuthPostLoginService _authPostLoginService;
  final SignInWithPassword _signInWithPassword;
  final SignUpWithPassword _signUpWithPassword;

  Future<void> _onSubmitted(
    AuthLoginSubmittedEvent event,
    Emitter<AuthLoginState> emit,
  ) async {
    emit(const AuthLoginLoadingState());

    try {
      switch (event.mode) {
        case AuthFormMode.signIn:
          await _signInWithPassword(
            email: event.email.trim(),
            password: event.password,
          );
          await _authPostLoginService.cachePasswordForCurrentSession(
            email: event.email.trim(),
            password: event.password,
          );
        case AuthFormMode.signUp:
          await _signUpWithPassword(
            email: event.email.trim(),
            password: event.password,
          );
      }
      emit(AuthLoginSuccessState(event.mode));
    } catch (error) {
      if (event.mode == AuthFormMode.signIn) {
        final bool restoredOffline = await _authPostLoginService
            .tryRestoreOfflineSessionForCredentials(
              email: event.email.trim(),
              password: event.password,
            );
        if (restoredOffline) {
          emit(AuthLoginSuccessState(event.mode, usedOfflineAuth: true));
          return;
        }
      }
      emit(AuthLoginFailureState(error.toString()));
    }
  }

  void _onErrorDismissed(
    AuthLoginErrorDismissedEvent event,
    Emitter<AuthLoginState> emit,
  ) {
    emit(const AuthLoginInitialState());
  }
}
