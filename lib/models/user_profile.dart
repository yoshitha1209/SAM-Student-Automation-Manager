/// User profile loaded from Firestore after successful login.
/// Used for role-based access and class-scoped features.
class UserProfile {
  const UserProfile({
    required this.email,
    required this.name,
    this.phoneNumber,
    this.admissionNo,
    required this.roles,
    required this.classIds,
    this.section,
    this.mentorId,
    this.facultyId,
    this.accommodationType,
    this.profilePictureUrl,
    this.notificationsEnabled = true,
    required this.createdAt,
    required this.updatedAt,
  });

  final String email;
  final String name;
  final String? phoneNumber;
  final String? admissionNo;
  final List<String> roles;
  final List<String> classIds;
  final String? section;
  final String? mentorId;
  final String? facultyId;
  final String? accommodationType;
  final String? profilePictureUrl;
  final bool notificationsEnabled;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory UserProfile.fromFirestore(Map<String, dynamic> data, String email) {
    final rawRoles = data['roles'];

    List<String> roles = [];

    if (rawRoles is List) {
      roles = rawRoles.map((e) => e.toString().toLowerCase()).toList();
    } else if (rawRoles is String) {
      roles = [rawRoles.toLowerCase()];
    }

    final normalizedRoles = roles.map((r) {
      if (r == 'advisor') return 'fa';
      return r;
    }).toList();

    final rawClassIds = data['classIds'];
    final classIds = rawClassIds is List
        ? rawClassIds.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
        : <String>[];

    return UserProfile(
      email: email,
      name: (data['name'] as String?) ?? email.split('@').first,
      phoneNumber: data['phoneNumber'] as String?,
      admissionNo: data['admissionNo'] as String?,
      roles: normalizedRoles,
      classIds: classIds,
      section: data['section'] as String?,
      mentorId: data['mentorId'] as String?,
      facultyId: data['facultyId'] as String?,
      accommodationType: data['accommodationType'] as String?,
      profilePictureUrl: data['profilePictureUrl'] as String?,
      notificationsEnabled: data['notificationsEnabled'] as bool? ?? true,
      createdAt: (data['createdAt'] as dynamic)?.toDate(),
      updatedAt: (data['updatedAt'] as dynamic)?.toDate(),
    );
  }

  bool get isAdmin => roles.contains('admin');
  bool get isFA => roles.contains('fa');
  bool get isMentor => roles.contains('mentor');
  bool get isCR => roles.contains('cr');
  bool get isStudent => roles.contains('student');
  String? get primaryClassId => classIds.isEmpty ? null : classIds.first;

  // Backward compatibility for existing UI code.
  String? get classId => primaryClassId;

  bool hasRole(String role) {
    final r = role.toLowerCase();
    if (r == 'fa' || r == 'advisor' || r.contains('faculty')) {
      return isFA;
    }
    if (r.contains('mentor')) return isMentor;
    if (r == 'cr' || r.contains('class representative')) return isCR;
    if (r.contains('student')) return isStudent;
    if (r.contains('admin')) return isAdmin;
    return roles.contains(r);
  }

  /// Primary role for generic routing (highest privilege first).
  String get primaryRole {
    if (isAdmin) return 'admin';
    if (isFA) return 'fa';
    if (isMentor) return 'mentor';
    if (isCR) return 'cr';
    if (isStudent) return 'student';
    return roles.isNotEmpty ? roles.first : 'student';
  }
}
