/// User types for admin creation flows (single + bulk Excel).
enum AdminUserType {
  student,
  mentor,
  fa,
  admin,
}

extension AdminUserTypeLabel on AdminUserType {
  String get label => switch (this) {
        AdminUserType.student => 'Student',
        AdminUserType.mentor => 'Mentor',
        AdminUserType.fa => 'Faculty Advisor',
        AdminUserType.admin => 'Admin',
      };
}
