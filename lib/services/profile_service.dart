import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Handles profile updates for all roles — writes to `users/{email}`.
class ProfileService {
  ProfileService()
      : _db = FirebaseFirestore.instance,
        _auth = FirebaseAuth.instance;

  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _email => _auth.currentUser?.email ?? '';

  Future<void> updateProfile({
    required String name,
    required String phoneNumber,
    String? department,
    String? bio,
    String? admissionNo,
    String? accommodationType,
    String? profilePictureUrl,
    bool? notificationsEnabled,
  }) async {
    if (_email.isEmpty) throw Exception('Not logged in');
    await _db.collection('users').doc(_email).set({
      'name': name.trim(),
      'phoneNumber': phoneNumber.trim(),
      if (department != null && department.trim().isNotEmpty)
        'department': department.trim(),
      if (bio != null && bio.trim().isNotEmpty) 'bio': bio.trim(),
      if (admissionNo != null && admissionNo.trim().isNotEmpty)
        'admissionNo': admissionNo.trim(),
      if (accommodationType != null && accommodationType.trim().isNotEmpty)
        'accommodationType': accommodationType.trim(),
      if (profilePictureUrl != null && profilePictureUrl.trim().isNotEmpty)
        'profilePictureUrl': profilePictureUrl.trim(),
      if (notificationsEnabled != null) 'notificationsEnabled': notificationsEnabled,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> changePassword(String newPassword) async {
    final user = _auth.currentUser;
    if (user == null) throw Exception('Not logged in');
    await user.updatePassword(newPassword);
  }

  Future<Map<String, dynamic>?> fetchProfile(String email) async {
    final doc = await _db.collection('users').doc(email).get();
    if (!doc.exists || doc.data() == null) return null;
    return {'email': email, ...doc.data()!};
  }
}
