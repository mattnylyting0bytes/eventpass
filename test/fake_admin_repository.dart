import 'package:eventpass/admin_repository.dart';

class FakeAdminRepository implements AdminRepository {
  FakeAdminRepository({Set<String> adminUids = const {}, this.fail = false})
      : _adminUids = adminUids;

  final Set<String> _adminUids;
  bool fail;

  @override
  Future<bool> isAdmin(String uid) async {
    if (fail) throw StateError('lookup failed');
    return _adminUids.contains(uid);
  }
}