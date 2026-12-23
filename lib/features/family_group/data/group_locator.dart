import 'package:cloud_firestore/cloud_firestore.dart';

/// Remembers which group a person is in. Firestore cannot answer "in which
/// groups am I" across all groups, so the id is kept in a document of the
/// person: `users/{uid}` with `{ groupId }` (see firestore.rules).
abstract class GroupLocator {
  Future<String?> read(String userId);
  Future<void> write(String userId, String groupId);
  Future<void> clear(String userId);
}

/// The pointer in Firestore: it follows the account to any device.
class FirestoreGroupLocator implements GroupLocator {
  FirestoreGroupLocator([FirebaseFirestore? db]) : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _ref(String userId) => _db.collection('users').doc(userId);

  @override
  Future<String?> read(String userId) async {
    final value = (await _ref(userId).get()).data()?['groupId'];
    return value is String && value.isNotEmpty ? value : null;
  }

  /// Call after the membership exists: the rules accept the pointer only for
  /// a group where the person is a member.
  @override
  Future<void> write(String userId, String groupId) => _ref(userId).set({'groupId': groupId});

  @override
  Future<void> clear(String userId) => _ref(userId).delete();
}

/// For tests.
class MemoryGroupLocator implements GroupLocator {
  final Map<String, String> _map = {};

  @override
  Future<String?> read(String userId) async => _map[userId];

  @override
  Future<void> write(String userId, String groupId) async => _map[userId] = groupId;

  @override
  Future<void> clear(String userId) async => _map.remove(userId);
}
