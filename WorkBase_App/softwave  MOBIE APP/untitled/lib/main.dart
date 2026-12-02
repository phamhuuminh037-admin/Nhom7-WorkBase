import 'package:flutter/material.dart';
import 'screens/login_screen.dart';
import 'screens/station_list_screen.dart';
import 'screens/station_detail_screen.dart';
import 'screens/electricity_report_screen.dart';
import 'screens/device_maintenance_screen.dart';
import 'screens/station_history_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/edit_profile_screen.dart';
import 'screens/employees_screen.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/reset_password_screen.dart';
import 'screens/workspace_home_screen.dart';
import 'screens/partners_screen.dart';
import 'screens/archive_screen.dart';
import 'screens/equipment_library_screen.dart';
import 'screens/workspace_setup_screen.dart';
import 'services/session_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SessionService.prepareForAppStart(
    isPasswordResetRoute: _passwordResetToken != null,
  );
  runApp(const MyApp());
}

String? get _passwordResetToken {
  final directToken = Uri.base.queryParameters['token'];
  if (Uri.base.path.contains('/reset-password') && directToken != null) {
    return directToken;
  }
  final fragment = Uri.base.fragment;
  if (!fragment.contains('reset_password') &&
      !fragment.contains('reset-password')) {
    return null;
  }
  return Uri.parse(fragment).queryParameters['token'] ?? directToken;
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WorkBase',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primaryColor: const Color.fromARGB(255, 58, 146, 61)),
      initialRoute: _passwordResetToken != null ? '/reset_password' : '/login',
      onGenerateRoute: (settings) {
        if ((settings.name?.contains('/reset_password') ?? false) ||
            (settings.name?.contains('/reset-password') ?? false)) {
          return MaterialPageRoute(
            settings: settings,
            builder: (_) => ResetPasswordScreen(token: _passwordResetToken),
          );
        }
        return null;
      },
      routes: {
        '/login': (context) => const LoginScreen(),
        '/station_list': (context) => const WorkspaceHomeScreen(),
        '/stations': (context) => const StationListScreen(),
        '/home': (context) => const WorkspaceHomeScreen(),
        '/workspace_setup': (context) => const WorkspaceSetupScreen(),
        '/partners': (context) => const PartnersScreen(),
        '/archive': (context) => const ArchiveScreen(),
        '/equipment': (context) => const EquipmentLibraryScreen(),
        '/station_detail': (context) => const StationDetailScreen(),
        '/electricity_report': (context) => const ElectricityReportScreen(),
        '/device_maintenance': (context) => const DeviceMaintenanceScreen(),
        '/station_history': (context) => const StationHistoryScreen(),
        '/profile': (context) => const ProfileScreen(),
        '/edit_profile': (context) => const EditProfileScreen(),
        '/employees': (context) => const EmployeesScreen(),
        '/forgot_password': (context) => const ForgotPasswordScreen(),
        '/reset_password': (context) =>
            ResetPasswordScreen(token: _passwordResetToken),
      },
    );
  }
}
