import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../screens/admin/admin_main_screen.dart';
import '../screens/auth/login_screen.dart';
import '../screens/sales/sales_main_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final authRoute = context
        .select<
          AuthProvider,
          ({bool isChecking, bool isAuthenticated, bool isAdmin})
        >(
          (provider) => (
            isChecking: provider.isCheckingAuth,
            isAuthenticated: provider.isAuthenticated,
            isAdmin: provider.isAdmin,
          ),
        );

    if (authRoute.isChecking) {
      return const Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: Color(0xFF4E342E)),
              SizedBox(height: 16),
              Text(
                'Memuat Bacco Sales...',
                style: TextStyle(color: Colors.black54),
              ),
            ],
          ),
        ),
      );
    }

    if (!authRoute.isAuthenticated) {
      return const LoginScreen();
    }

    if (authRoute.isAdmin) {
      return const AdminMainScreen();
    }

    return const SalesMainScreen();
  }
}
