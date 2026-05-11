import '../models/user_profile.dart';
import '../services/auth_service.dart';

/// Arguments passed to dashboard screens after login.
class DashboardArgs {
  const DashboardArgs({
    required this.authService,
    required this.profile,
  });

  final AuthService authService;
  final UserProfile profile;
}
