import 'package:flutter/material.dart';

import '../widgets/role_card.dart';
import 'login_screen.dart';

class RoleSelectionScreen extends StatelessWidget {
  const RoleSelectionScreen({super.key});

  static const String routeName = '/roles';

  static const List<Map<String, dynamic>> _roles = [
    {'label': 'Student', 'icon': Icons.school_rounded},
    {'label': 'CR (Class Representative)', 'icon': Icons.badge_rounded},
    {'label': 'Mentor', 'icon': Icons.smart_toy_rounded},
    {'label': 'Faculty Advisor', 'icon': Icons.person_pin_rounded},
    {'label': 'Admin', 'icon': Icons.admin_panel_settings_rounded},
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
              Theme.of(context).colorScheme.surface,
            ],
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 32),
                Text(
                  'Continue as',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.5,
                      ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Select your role to sign in',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 28),
                Expanded(
                  child: ListView.separated(
                    itemCount: _roles.length,
                    separatorBuilder: (_, i) => const SizedBox(height: 12),
                    itemBuilder: (_, index) {
                      final role = _roles[index];
                      return RoleCard(
                        role: role['label'] as String,
                        icon: role['icon'] as IconData,
                        onTap: () {
                          Navigator.pushNamed(
                            context,
                            LoginScreen.routeName,
                            arguments: role['label'],
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
