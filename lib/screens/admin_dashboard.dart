import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../widgets/editable_profile_tab.dart';
import '../widgets/sam_app_shell.dart';
import 'admin/admin_add_users_screen.dart';
import 'admin/admin_assign_classes_screen.dart';
import 'admin/admin_assign_fa_screen.dart';
import 'admin/admin_assign_mentors_screen.dart';
import 'admin/admin_home_screen.dart';
import 'admin/admin_manage_users_screen.dart';

/// Admin area — uses the same global [SamAppShell] as the rest of the app.
class AdminDashboard extends StatelessWidget {
  const AdminDashboard({
    super.key,
    required this.authService,
    required this.profile,
  });

  static const String routeName = '/dashboard/admin';

  final AuthService authService;
  final UserProfile profile;

  @override
  Widget build(BuildContext context) {
    return SamAppShell(
      profile: profile,
      authService: authService,
      roleLabel: 'Administrator',
      avatarIcon: Icons.admin_panel_settings_rounded,
      headerGradientColors: [
        Theme.of(context).colorScheme.errorContainer,
        Theme.of(context).colorScheme.primary.withValues(alpha: 0.85),
      ],
      pages: [
        SamShellPage(
          title: 'Dashboard',
          icon: Icons.dashboard_rounded,
          child: AdminHomeScreen(profile: profile),
        ),
        SamShellPage(
          title: 'Manage Users',
          icon: Icons.manage_accounts_rounded,
          child: const AdminManageUsersScreen(),
        ),
        const SamShellPage(
          title: 'Add users',
          icon: Icons.person_add_rounded,
          child: AdminAddUsersScreen(),
        ),
        const SamShellPage(
          title: 'Assign classes',
          icon: Icons.category_rounded,
          child: AdminAssignClassesScreen(),
        ),
        const SamShellPage(
          title: 'Assign mentors',
          icon: Icons.groups_rounded,
          child: AdminAssignMentorsScreen(),
        ),
        const SamShellPage(
          title: 'Assign faculty advisor',
          icon: Icons.school_rounded,
          child: AdminAssignFaScreen(),
        ),
        SamShellPage(
          title: 'Profile',
          icon: Icons.person_rounded,
          child: EditableProfileTab(
            profile: profile,
            accentColor: Color(0xFF4F46E5),
            showDepartment: true,
          ),
        ),
      ],
    );
  }
}
