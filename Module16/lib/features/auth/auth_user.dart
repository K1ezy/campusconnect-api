class AuthUser {
  final int id;
  final String name;
  final String email;
  final String role;
  final String? studentId;

  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.studentId,
  });

  bool get isAdmin => role.toLowerCase() == 'admin';
  bool get isFaculty => role.toLowerCase() == 'faculty';
  bool get isStudent => role.toLowerCase() == 'student';

  /// Only Admin can create, edit, or delete Announcements.
  bool get canManageAnnouncements => isAdmin;

  /// Both Admin and Faculty can create, edit, or delete Events.
  bool get canManageEvents => isAdmin || isFaculty;

  String get roleLabel {
    if (isAdmin) return 'Admin';
    if (isFaculty) return 'Faculty';
    return 'Student';
  }

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
        id: (json['id'] as num?)?.toInt() ?? 0,
        name: (json['name'] ?? '') as String,
        email: (json['email'] ?? '') as String,
        role: (json['role'] ?? 'student') as String,
        studentId: json['student_id'] as String?,
      );
}
