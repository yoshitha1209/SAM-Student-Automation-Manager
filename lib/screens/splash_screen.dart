import 'package:flutter/material.dart';

import '../models/dashboard_args.dart';
import '../services/auth_service.dart';
import '../services/session_service.dart';
import 'role_selection_screen.dart';
import 'admin_dashboard.dart';
import 'student_dashboard.dart';
import 'cr_dashboard.dart';
import 'faculty_dashboard.dart';
import 'mentor_dashboard.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  static const String routeName = '/';

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _fade;
  late final Animation<double> _scale;
  late final Animation<double> _slideUp;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        duration: const Duration(milliseconds: 1800), vsync: this)
      ..forward();

    _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeIn);
    _scale = Tween<double>(begin: 0.85, end: 1.0).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack));
    _slideUp = Tween<double>(begin: 30, end: 0).animate(
        CurvedAnimation(parent: _ctrl, curve: Curves.easeOut));

    _checkSessionAndNavigate();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: FadeTransition(
          opacity: _fade,
          child: AnimatedBuilder(
            animation: _ctrl,
            builder: (_, child) => Transform.translate(
              offset: Offset(0, _slideUp.value),
              child: Transform.scale(scale: _scale.value, child: child),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // ── Robot logo ──────────────────────────────────────────
                _SamLogo(size: 140),
                const SizedBox(height: 28),

                // ── SAM wordmark ────────────────────────────────────────
                RichText(
                  text: const TextSpan(
                    children: [
                      TextSpan(
                        text: 'sam',
                        style: TextStyle(
                          fontSize: 52,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF0D1B2A),
                          letterSpacing: -1,
                          height: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),

                // ── Tagline ─────────────────────────────────────────────
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _TagWord('smart', const Color(0xFF00A896)),
                    _dot(),
                    _TagWord('simple', const Color(0xFF5CB85C)),
                    _dot(),
                    _TagWord('automated', const Color(0xFF00A896)),
                  ],
                ),
                const SizedBox(height: 48),

                // ── Loading indicator ───────────────────────────────────
                SizedBox(
                  width: 36,
                  height: 36,
                  child: CircularProgressIndicator(
                    strokeWidth: 3,
                    valueColor: const AlwaysStoppedAnimation(Color(0xFF00A896)),
                    backgroundColor:
                        const Color(0xFF00A896).withValues(alpha: 0.15),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Check for existing session and navigate accordingly
  Future<void> _checkSessionAndNavigate() async {
    try {
      // Initialize session service
      await SessionService.instance.initialize();
      
      // Wait for animation to complete
      await Future.delayed(const Duration(milliseconds: 2000));
      
      if (!mounted) return;
      
      // Check if there's a valid session
      final isValidSession = await SessionService.instance.validateSession();
      
      if (isValidSession) {
        // Session exists - get user profile and navigate to correct dashboard
        final authService = AuthService();
        final profile = await authService.fetchCurrentUserProfile();
        
        if (profile != null) {
          final selectedRole = SessionService.instance.selectedRole ?? profile.primaryRole;
          final args = DashboardArgs(authService: authService, profile: profile);
          
          _navigateToDashboard(selectedRole, args);
        } else {
          // Session exists but profile couldn't be fetched - clear session and show login
          await SessionService.instance.clearSession();
          _navigateToRoleSelection();
        }
      } else {
        // No valid session - show role selection
        _navigateToRoleSelection();
      }
    } catch (e) {
      debugPrint('Error checking session: $e');
      // On error, default to role selection
      if (mounted) {
        _navigateToRoleSelection();
      }
    }
  }
  
  void _navigateToRoleSelection() {
    Navigator.pushReplacementNamed(context, RoleSelectionScreen.routeName);
  }
  
  void _navigateToDashboard(String role, DashboardArgs args) {
    switch (role.toLowerCase()) {
      case 'admin':
        Navigator.pushReplacementNamed(context, AdminDashboard.routeName, arguments: args);
        break;
      case 'student':
        Navigator.pushReplacementNamed(context, StudentDashboard.routeName, arguments: args);
        break;
      case 'cr':
        Navigator.pushReplacementNamed(context, CRDashboard.routeName, arguments: args);
        break;
      case 'fa':
      case 'advisor':
      case 'faculty':
        Navigator.pushReplacementNamed(context, FacultyDashboard.routeName, arguments: args);
        break;
      case 'mentor':
      case 'course mentor':
        Navigator.pushReplacementNamed(context, MentorDashboard.routeName, arguments: args);
        break;
      default:
        // Fallback to role selection if role is not recognized
        _navigateToRoleSelection();
    }
  }
  
  Widget _dot() => const Padding(
        padding: EdgeInsets.symmetric(horizontal: 6),
        child: Text('•',
            style: TextStyle(
                color: Color(0xFF5CB85C),
                fontSize: 14,
                fontWeight: FontWeight.bold)),
      );
}

Widget _TagWord(String text, Color color) => Text(
      text,
      style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: color,
          letterSpacing: 0.3),
    );

// ─── SAM Robot logo drawn in Flutter ─────────────────────────────────────────
class _SamLogo extends StatelessWidget {
  const _SamLogo({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 1.1,
      child: CustomPaint(painter: _RobotPainter()),
    );
  }
}

class _RobotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final teal = const Color(0xFF00A896);
    final navy = const Color(0xFF0D1B2A);
    final green = const Color(0xFF5CB85C);
    final white = Colors.white;

    // ── Antennas ──────────────────────────────────────────────────────────
    final antennaPaint = Paint()
      ..color = teal
      ..strokeWidth = w * 0.045
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Left antenna
    canvas.drawLine(
        Offset(w * 0.32, h * 0.28), Offset(w * 0.22, h * 0.08), antennaPaint);
    // Right antenna
    canvas.drawLine(
        Offset(w * 0.68, h * 0.28), Offset(w * 0.78, h * 0.08), antennaPaint);

    // Antenna balls
    final ballPaint = Paint()..color = teal;
    canvas.drawCircle(Offset(w * 0.21, h * 0.07), w * 0.055, ballPaint);
    canvas.drawCircle(Offset(w * 0.79, h * 0.07), w * 0.055, ballPaint);

    // ── Outer teal ring ───────────────────────────────────────────────────
    final outerRingPaint = Paint()
      ..color = teal
      ..style = PaintingStyle.fill;
    final outerRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.08, h * 0.22, w * 0.84, h * 0.58),
      Radius.circular(w * 0.28),
    );
    canvas.drawRRect(outerRect, outerRingPaint);

    // ── White gap ─────────────────────────────────────────────────────────
    final whitePaint = Paint()..color = white;
    final whiteRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.115, h * 0.255, w * 0.77, h * 0.51),
      Radius.circular(w * 0.25),
    );
    canvas.drawRRect(whiteRect, whitePaint);

    // ── Navy face ─────────────────────────────────────────────────────────
    final navyPaint = Paint()..color = navy;
    final faceRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.14, h * 0.285, w * 0.72, h * 0.45),
      Radius.circular(w * 0.22),
    );
    canvas.drawRRect(faceRect, navyPaint);

    // ── Graduation cap ────────────────────────────────────────────────────
    final capPaint = Paint()..color = green;
    final capPath = Path()
      ..moveTo(w * 0.28, h * 0.30)
      ..lineTo(w * 0.72, h * 0.30)
      ..lineTo(w * 0.72, h * 0.36)
      ..quadraticBezierTo(w * 0.5, h * 0.42, w * 0.28, h * 0.36)
      ..close();
    canvas.drawPath(capPath, capPaint);

    // ── Eyes ──────────────────────────────────────────────────────────────
    final eyePaint = Paint()..color = white;
    canvas.drawCircle(Offset(w * 0.37, h * 0.54), w * 0.085, eyePaint);
    canvas.drawCircle(Offset(w * 0.63, h * 0.54), w * 0.085, eyePaint);

    // ── Smile ─────────────────────────────────────────────────────────────
    final smilePaint = Paint()
      ..color = white
      ..strokeWidth = w * 0.04
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final smilePath = Path()
      ..moveTo(w * 0.38, h * 0.67)
      ..quadraticBezierTo(w * 0.5, h * 0.74, w * 0.62, h * 0.67);
    canvas.drawPath(smilePath, smilePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
