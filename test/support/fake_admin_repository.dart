import 'package:eventpass/auth/admin_repository.dart';

class FakeAdminRepository implements AdminRepository {
  FakeAdminRepository({this._adminUids = const {}, this.fail = false});

  final Set<String> _adminUids;
  bool fail;

  @override
  Future<bool> isAdmin(String uid) async {
    if (fail) throw StateError('lookup failed');
    return _adminUids.contains(uid);
  }
}