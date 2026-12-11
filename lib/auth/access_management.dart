class UserAccessRecord {
  const UserAccessRecord({
    required this.uid,
    required this.email,
    required this.role,
    required this.disabled,
    required this.updatedAt,
  });

  final String uid;
  final String email;
  final String role; // 'student' or 'admin'
  final bool disabled;
  final DateTime updatedAt;

  bool get isAdmin => role == 'admin';

  static UserAccessRecord fromMap(String uid, Map<String, Object?> data) {
    final email = data['email'];
    final role = data['role'];
    final disabled = data['disabled'];
    final updatedAt = data['updatedAt'];

    if (email is! String) {
      throw const FormatException('UserAccessRecord.email must be a String');
    }
    if (role is! String || (role != 'student' && role != 'admin')) {
      throw const FormatException('UserAccessRecord.role must be student or admin');
    }
    if (disabled is! bool) {
      throw const FormatException('UserAccessRecord.disabled must be a bool');
    }
    if (updatedAt is! DateTime) {
      throw const FormatException('UserAccessRecord.updatedAt must be a DateTime');
    }

    return UserAccessRecord(
      uid: uid,
      email: email,
      role: role,
      disabled: disabled,
      updatedAt: updatedAt,
    );
  }
}

abstract class AccessManagementRepository {
  Future<void> syncOwnProfile({required String uid, required String email});
  Future<bool> isDisabled(String uid);
  Future<List<UserAccessRecord>> listUsers();
  Future<void> setRole({required String uid, required String role});
  Future<void> setDisabled({required String uid, required bool disabled});
}
