import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_profile.dart';

/// Result of login: either success with profile, or failure with message.
class LoginResult {
  const LoginResult.success(this.profile) : message = null;
  const LoginResult.failure(this.message) : profile = null;

  final UserProfile? profile;
  final String? message;

  bool get isSuccess => profile != null;
}

class AuthService {
  AuthService() {
    _auth = FirebaseAuth.instance;
    _firestore = FirebaseFirestore.instance;
  }

  late final FirebaseAuth _auth;
  late final FirebaseFirestore _firestore;

  User? get currentUser => _auth.currentUser;

  Future<void> logout() async {
    await _auth.signOut();
  }

  /// Authenticates via Firebase Auth, then authorizes via Firestore.
  /// If user doc does not exist, signs out immediately (security check).
  /// No public signup - only Admin-added users can log in.
  Future<LoginResult> login(String email, String password) async {
    try {
      final userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      if (userCredential.user == null) {
        return const LoginResult.failure('Login failed');
      }

      final doc = await _firestore.collection('users').doc(email).get();

      if (!doc.exists) {
        await _auth.signOut();
        return const LoginResult.failure(
          'Not authorized. Your account is not registered. Contact admin.',
        );
      }

      final data = doc.data();
      if (data == null || !data.containsKey('roles')) {
        await _auth.signOut();
        return const LoginResult.failure(
          'Not authorized. Missing role assignment. Contact admin.',
        );
      }

      final roles = List<String>.from(
        (data['roles'] as List?)?.map((e) => _normalizeRoleAlias(e.toString())) ?? [],
      );

      if (roles.isEmpty) {
        await _auth.signOut();
        return const LoginResult.failure(
          'Not authorized. No roles assigned. Contact admin.',
        );
      }

      final profile = UserProfile.fromFirestore(data, email);
      return LoginResult.success(profile);
    } on FirebaseAuthException catch (e) {
      String message = 'Login failed';
      if (e.code == 'user-not-found' || e.code == 'wrong-password') {
        message = 'Invalid email or password';
      } else if (e.code == 'invalid-email') {
        message = 'Invalid email address';
      } else if (e.code == 'user-disabled') {
        message = 'This account has been disabled';
      } else if (e.code == 'too-many-requests') {
        message = 'Too many attempts. Please try again later.';
      } else {
        message = 'Login failed: ${e.message ?? e.code}';
      }
      return LoginResult.failure(message);
    } catch (e) {
      return LoginResult.failure('Login failed: $e');
    }
  }

  /// Login with role check: verifies user has [requestedRole] before allowing access.
  Future<LoginResult> loginWithRoleCheck({
    required String email,
    required String password,
    required String requestedRole,
  }) async {
    final result = await login(email, password);
    if (!result.isSuccess) return result;

    final profile = result.profile!;
    if (!profile.hasRole(requestedRole)) {
      await logout();
      return LoginResult.failure(
        'You are not authorized for $requestedRole. Your roles: ${profile.roles.join(", ")}.',
      );
    }

    return result;
  }

  /// Fetch current user profile from Firestore (e.g. after app restart).
  Future<UserProfile?> fetchCurrentUserProfile() async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) return null;

    final doc = await _firestore.collection('users').doc(user.email).get();
    if (!doc.exists || doc.data() == null) return null;

    return UserProfile.fromFirestore(doc.data()!, user.email!);
  }

  Future<void> sendPasswordResetEmail(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  Future<void> updateNotificationSettings(String email, bool enabled) async {
    try {
      await _firestore.collection('users').doc(email).update({
        'notificationsEnabled': enabled,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      print('Error updating notification settings: $e');
    }
  }

  String _normalizeRoleAlias(String role) {
    final r = role.toLowerCase();
    if (r == 'advisor') return 'fa';
    return r;
  }

  /// Map UI role label to Firestore role key for hasRole check.
  static String uiLabelToRoleKey(String label) {
    final r = label.toLowerCase();
    if (r.contains('student')) return 'student';
    if (r.contains('cr') || r.contains('class representative')) return 'cr';
    if (r.contains('mentor')) return 'mentor';
    if (r.contains('advisor') || r.contains('faculty')) return 'fa';
    if (r.contains('admin')) return 'admin';
    return r;
  }
}
