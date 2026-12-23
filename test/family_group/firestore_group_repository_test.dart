import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/family_group/data/firestore_group_repository.dart';
import 'package:my_app/features/family_group/data/group_locator.dart';
import 'package:my_app/features/family_group/domain/family_group.dart';
import 'package:my_app/features/family_group/domain/group_repository.dart';

/// Hand-written Firestore: only what watchGroupOf touches. Each collection
/// path has one stream the test drives.
// ignore: subtype_of_sealed_class
class FakeFirestore implements FirebaseFirestore {
  final _streams = <String, StreamController<QuerySnapshot<Map<String, dynamic>>>>{};

  StreamController<QuerySnapshot<Map<String, dynamic>>> streamOf(String path) =>
      _streams.putIfAbsent(path, () => StreamController<QuerySnapshot<Map<String, dynamic>>>.broadcast());

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) => FakeCollection(this, path);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ignore: subtype_of_sealed_class
class FakeCollection implements CollectionReference<Map<String, dynamic>> {
  FakeCollection(this.db, this.path);

  final FakeFirestore db;
  @override
  final String path;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) => FakeDocument(db, '${this.path}/$path');

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) =>
      db.streamOf(path).stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ignore: subtype_of_sealed_class
class FakeDocument implements DocumentReference<Map<String, dynamic>> {
  FakeDocument(this.db, this.path);

  final FakeFirestore db;
  @override
  final String path;

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) => FakeCollection(db, '${this.path}/$path');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeMetadata implements SnapshotMetadata {
  FakeMetadata({required this.isFromCache});

  @override
  final bool isFromCache;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ignore: subtype_of_sealed_class
class FakeDocSnapshot implements QueryDocumentSnapshot<Map<String, dynamic>> {
  FakeDocSnapshot(this.id, this._data);

  @override
  final String id;

  final Map<String, dynamic> _data;

  @override
  Map<String, dynamic> data() => _data;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class FakeQuerySnapshot implements QuerySnapshot<Map<String, dynamic>> {
  FakeQuerySnapshot(this.docs, {required bool fromCache}) : metadata = FakeMetadata(isFromCache: fromCache);

  @override
  final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;

  @override
  final SnapshotMetadata metadata;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Members snapshot with the given (userId -> role name) entries.
FakeQuerySnapshot members(Map<String, String> roles, {required bool fromCache}) => FakeQuerySnapshot(
      [for (final e in roles.entries) FakeDocSnapshot(e.key, {'role': e.value})],
      fromCache: fromCache,
    );

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  const membersPath = 'groups/g1/members';

  late FakeFirestore db;
  late MemoryGroupLocator locator;
  late FirestoreGroupRepository repo;
  late List<GroupView?> values;
  late List<Object> errors;
  late StreamSubscription<GroupView?> sub;

  setUp(() async {
    db = FakeFirestore();
    locator = MemoryGroupLocator();
    repo = FirestoreGroupRepository(db: db, locator: locator);
    await locator.write('u1', 'g1');
    values = [];
    errors = [];
    sub = repo.watchGroupOf('u1').listen(values.add, onError: errors.add);
    await settle();
  });

  tearDown(() async {
    await sub.cancel();
  });

  test('a connection error keeps the pointer and reports the group unavailable', () async {
    db.streamOf(membersPath).addError(FirebaseException(plugin: 'cloud_firestore', code: 'unavailable'));
    await settle();

    expect(await locator.read('u1'), 'g1');
    expect(errors, hasLength(1));
    expect(errors.single, isA<GroupUnavailableException>());
  });

  test('permission denied clears the pointer and emits no group', () async {
    db.streamOf(membersPath).addError(FirebaseException(plugin: 'cloud_firestore', code: 'permission-denied'));
    await settle();

    expect(await locator.read('u1'), isNull);
    expect(values.last, isNull);
    expect(errors, isEmpty);
  });

  test('cached answers without me keep the pointer; the server answer decides', () async {
    final stream = db.streamOf(membersPath);

    // Cache says I am not in the group: nothing is decided yet.
    stream.add(members({}, fromCache: true));
    await settle();
    expect(await locator.read('u1'), 'g1');
    expect(values, isEmpty);

    // Server confirms I am a member: the group is shown.
    stream.add(members({'boss': 'owner', 'u1': 'member'}, fromCache: false));
    await settle();
    expect(values.last, isNotNull);
    expect(values.last!.group.roleOf('u1'), GroupRole.member);
    expect(await locator.read('u1'), 'g1');

    // Server says I am not there any more: the pointer goes.
    stream.add(members({}, fromCache: false));
    await settle();
    expect(await locator.read('u1'), isNull);
    expect(values.last, isNull);
  });
}
