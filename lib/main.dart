import 'package:flutter/widgets.dart';
import 'package:production_system_online/app/app.dart';
import 'package:production_system_online/dependencies_injection.dart';
import 'package:production_system_online/features/auth/1_domain/services/auth_post_login_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDependencies();
  await getIt<AuthPostLoginService>().restoreSession();
  runApp(const ProductionInventorySystemApp());
}
