import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:production_inventory_system/app/config/app_router.dart';
import 'package:production_inventory_system/app/state/app_session_controller.dart';
import 'package:production_inventory_system/app/theme/app_theme.dart';
import 'package:production_inventory_system/dependencies_injection.dart';
import 'package:production_inventory_system/features/auth/1_domain/services/auth_post_login_service.dart';

class AuthCompleteProfileScreenProvider extends StatelessWidget {
  const AuthCompleteProfileScreenProvider({super.key});

  @override
  Widget build(BuildContext context) {
    return const AuthCompleteProfileScreen();
  }
}

class AuthCompleteProfileScreen extends StatefulWidget {
  const AuthCompleteProfileScreen({super.key});

  @override
  State<AuthCompleteProfileScreen> createState() =>
      _AuthCompleteProfileScreenState();
}

class _AuthCompleteProfileScreenState extends State<AuthCompleteProfileScreen> {
  late final TextEditingController _firstNameController;
  late final TextEditingController _middleNameController;
  late final TextEditingController _lastNameController;
  bool _isSaving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final AppSessionController session = getIt<AppSessionController>();
    _firstNameController = TextEditingController(
      text: session.userProfile?.firstName ?? '',
    );
    _middleNameController = TextEditingController(
      text: session.userProfile?.middleName ?? '',
    );
    _lastNameController = TextEditingController(
      text: session.userProfile?.lastName ?? '',
    );
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _middleNameController.dispose();
    _lastNameController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final String firstName = _firstNameController.text.trim();
    final String middleName = _middleNameController.text.trim();
    final String lastName = _lastNameController.text.trim();

    if (firstName.isEmpty || lastName.isEmpty) {
      setState(() {
        _errorText = 'First name and last name are required before continuing.';
      });
      return;
    }

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    try {
      await getIt<AuthPostLoginService>().completeProfile(
        firstName: firstName,
        middleName: middleName.isEmpty ? null : middleName,
        lastName: lastName,
      );

      if (!mounted) {
        return;
      }
      context.go(AppRoutePaths.authWarehouseSelection);
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _errorText = error.toString();
      });
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.theme;
    final tokens = context.tokens;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: context.shellScaffoldColor,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Padding(
                padding: EdgeInsets.all(tokens.pagePadding),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: context.tokens.heroGradient,
                    borderRadius: BorderRadius.circular(tokens.cardRadius + 8),
                    border: Border.all(color: context.shellBorderColor),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: context.shellPanelColor,
                        borderRadius: BorderRadius.circular(tokens.cardRadius),
                        border: Border.all(color: context.shellBorderColor),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'Complete Your Name',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              color: context.shellPrimaryTextColor,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Before you continue to warehouse access, enter the name that will appear across dashboards, assignments, and approvals.',
                            style: theme.textTheme.bodyLarge?.copyWith(
                              color: context.shellMutedTextColor,
                            ),
                          ),
                          const SizedBox(height: 24),
                          _ProfileField(
                            controller: _firstNameController,
                            label: 'First Name',
                            hintText: 'Enter your first name',
                            icon: Icons.badge_outlined,
                          ),
                          const SizedBox(height: 16),
                          _ProfileField(
                            controller: _middleNameController,
                            label: 'Middle Name',
                            hintText: 'Optional middle name',
                            icon: Icons.person_outline_rounded,
                          ),
                          const SizedBox(height: 16),
                          _ProfileField(
                            controller: _lastNameController,
                            label: 'Last Name',
                            hintText: 'Enter your last name',
                            icon: Icons.assignment_ind_outlined,
                            onSubmitted: (_) => _saveProfile(),
                          ),
                          if (_errorText != null) ...<Widget>[
                            const SizedBox(height: 16),
                            Text(
                              _errorText!,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: 24),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: _isSaving ? null : _saveProfile,
                              child: Text(
                                _isSaving ? 'Saving Profile...' : 'Continue',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileField extends StatelessWidget {
  const _ProfileField({
    required this.controller,
    required this.label,
    required this.hintText,
    required this.icon,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final String hintText;
  final IconData icon;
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
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          onSubmitted: onSubmitted,
          decoration: InputDecoration(
            hintText: hintText,
            prefixIcon: Icon(icon),
          ),
        ),
      ],
    );
  }
}
