import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:production_inventory_system/app/theme/app_colors.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/features/auth/2_presentation/bloc/auth_login_event.dart';

class AuthLoginForm extends StatelessWidget {
  const AuthLoginForm({
    this.onSignIn,
    this.onDummyAccess,
    this.errorText,
    this.connectionStatusText,
    this.isLoading = false,
    this.showDummyAccess = kDebugMode,
    this.initialEmail,
    this.initialPassword,
    super.key,
  });

  final ValueChanged<({String email, String password, AuthFormMode mode})>?
  onSignIn;
  final VoidCallback? onDummyAccess;
  final String? errorText;
  final String? connectionStatusText;
  final bool isLoading;
  final bool showDummyAccess;
  final String? initialEmail;
  final String? initialPassword;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Card(
      color: context.shellPanelMutedColor,
      child: _AuthLoginFormBody(
        onSignIn: onSignIn,
        onDummyAccess: onDummyAccess,
        errorText: errorText,
        connectionStatusText: connectionStatusText,
        isLoading: isLoading,
        showDummyAccess: showDummyAccess,
        initialEmail: initialEmail,
        initialPassword: initialPassword,
        theme: theme,
      ),
    );
  }
}

class _AuthLoginFormBody extends StatefulWidget {
  const _AuthLoginFormBody({
    required this.onSignIn,
    required this.onDummyAccess,
    required this.errorText,
    required this.connectionStatusText,
    required this.isLoading,
    required this.showDummyAccess,
    required this.initialEmail,
    required this.initialPassword,
    required this.theme,
  });

  final ValueChanged<({String email, String password, AuthFormMode mode})>?
  onSignIn;
  final VoidCallback? onDummyAccess;
  final String? errorText;
  final String? connectionStatusText;
  final bool isLoading;
  final bool showDummyAccess;
  final String? initialEmail;
  final String? initialPassword;
  final ThemeData theme;

  @override
  State<_AuthLoginFormBody> createState() => _AuthLoginFormBodyState();
}

class _AuthLoginFormBodyState extends State<_AuthLoginFormBody> {
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  bool _isPasswordObscured = true;

  @override
  void initState() {
    super.initState();
    _emailController = TextEditingController(text: widget.initialEmail ?? '');
    _passwordController = TextEditingController(
      text: widget.initialPassword ?? '',
    );
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit() {
    widget.onSignIn?.call((
      email: _emailController.text,
      password: _passwordController.text,
      mode: AuthFormMode.signIn,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Sign in',
            style: theme.textTheme.titleMedium?.copyWith(
              color: context.shellPrimaryTextColor,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Enter your company email and password.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: context.shellMutedTextColor,
            ),
          ),
          const SizedBox(height: 20),
          _FormFieldBlock(
            controller: _emailController,
            label: 'Email',
            hintText: 'name@company.com',
            prefixIcon: Icons.person_outline_rounded,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 16),
          _FormFieldBlock(
            controller: _passwordController,
            label: 'Password',
            hintText: 'Enter your password',
            prefixIcon: Icons.lock_outline_rounded,
            obscureText: _isPasswordObscured,
            suffixIcon: IconButton(
              onPressed: () {
                setState(() {
                  _isPasswordObscured = !_isPasswordObscured;
                });
              },
              icon: Icon(
                _isPasswordObscured
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: context.shellMutedTextColor,
              ),
            ),
            onSubmitted: (_) => _submit(),
          ),
          if (widget.errorText != null && widget.errorText!.isNotEmpty) ...<
            Widget
          >[
            const SizedBox(height: 10),
            _InlineErrorText(errorText: widget.errorText!),
          ],
          const SizedBox(height: 16),
          _StatusMessage(connectionStatusText: widget.connectionStatusText),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: widget.isLoading ? null : _submit,
              child: Text(widget.isLoading ? 'Signing In...' : 'Sign In'),
            ),
          ),
          if (widget.showDummyAccess) ...<Widget>[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: widget.isLoading ? null : widget.onDummyAccess,
                icon: const Icon(Icons.login_rounded),
                label: const Text('Dummy Access'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusMessage extends StatelessWidget {
  const _StatusMessage({this.connectionStatusText});

  final String? connectionStatusText;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final String statusText =
        connectionStatusText?.trim().isNotEmpty == true
        ? connectionStatusText!.trim()
        : 'Checking Supabase connection...';
    final bool isSuccess = statusText.toLowerCase().contains('successful');
    final bool isFailure = statusText.toLowerCase().contains('failed');
    final Color iconColor = isSuccess
        ? Colors.green.shade600
        : isFailure
        ? Colors.red.shade600
        : AppColors.steel;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.shellPanelColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: context.shellBorderColor),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            isSuccess
                ? Icons.cloud_done_outlined
                : isFailure
                ? Icons.cloud_off_outlined
                : Icons.cloud_sync_outlined,
            color: iconColor,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              statusText,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: isFailure
                    ? context.shellPrimaryTextColor
                    : context.shellMutedTextColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineErrorText extends StatelessWidget {
  const _InlineErrorText({required this.errorText});

  final String errorText;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Icon(
          Icons.error_outline_rounded,
          size: 18,
          color: Colors.red.shade600,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            errorText,
            style: context.theme.textTheme.bodySmall?.copyWith(
              color: Colors.red.shade700,
            ),
          ),
        ),
      ],
    );
  }
}

class _FormFieldBlock extends StatelessWidget {
  const _FormFieldBlock({
    required this.controller,
    required this.label,
    required this.hintText,
    required this.prefixIcon,
    this.obscureText = false,
    this.suffixIcon,
    this.keyboardType,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String hintText;
  final IconData prefixIcon;
  final bool obscureText;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: theme.textTheme.labelLarge?.copyWith(
            color: context.shellPrimaryTextColor,
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: controller,
          obscureText: obscureText,
          keyboardType: keyboardType,
          onSubmitted: onSubmitted,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(color: context.shellSoftTextColor),
            prefixIcon: Icon(prefixIcon, color: context.shellMutedTextColor),
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: context.shellPanelColor,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 18,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: context.shellBorderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: context.shellBorderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(
                color: context.shellAccentColor,
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
