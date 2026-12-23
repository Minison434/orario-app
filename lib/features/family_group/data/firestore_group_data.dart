import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../../../core/money/money.dart';
import '../../budget/domain/budget_plan.dart';
import '../../budget/domain/budget_store.dart';
import '../../planner/data/plan_codec.dart';
import '../../planner/domain/meal_plan.dart';
import '../../planner/domain/plan_store.dart';
import '../../shopping/domain/checked_store.dart';
import 'data_scope.dart';

/// Shared plan, budget and bought marks of a group in Cloud Firestore, laid
/// out as in docs/firestore-model.md and guarded by firestore.rules. The
/// rules decide who may write; these classes only build requests they accept.
class FirestoreGroupData implements GroupDataFactory {
  FirestoreGroupData({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  @override
  PlanStore plan(String groupId) => FirestorePlanStore(_db, groupId);

  @override
  BudgetStore budget(String groupId) => FirestoreBudgetStore(_db, groupId);

  @override
  CheckedStore checked(String groupId) => FirestoreCheckedStore(_db, groupId);
}

// Firestore accepts at most 500 writes in one batch.
const _batchLimit = 400;

class FirestorePlanStore implements PlanStore {
  FirestorePlanStore(this._db, this._groupId);

  final FirebaseFirestore _db;
  final String _groupId;

  /// What the server (plus this device's own pending writes) holds now, so
  /// [save] writes only the difference.
  Map<String, Map<String, Object>> _known = {};

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('groups').doc(_groupId).collection('plan');

  @override
  Stream<List<PlanEntry>> watch() => _col.snapshots().map((snap) {
    final entries = <PlanEntry>[];
    for (final d in snap.docs) {
      final e = planEntryFromMap(d.id, d.data());
      if (e != null) entries.add(e);
    }
    _known = {for (final e in entries) e.id: planEntryToMap(e)};
    return entries;
  });

  @override
  Future<void> save(List<PlanEntry> entries) async {
    final next = {for (final e in entries) e.id: planEntryToMap(e)};
    final writes = <void Function(WriteBatch)>[];
    next.forEach((id, data) {
      final old = _known[id];
      if (old == null || !mapEquals(old, data)) {
        writes.add((b) => b.set(_col.doc(id), data));
      }
    });
    for (final id in _known.keys) {
      if (!next.containsKey(id)) writes.add((b) => b.delete(_col.doc(id)));
    }
    for (var i = 0; i < writes.length; i += _batchLimit) {
      final batch = _db.batch();
      for (final w in writes.skip(i).take(_batchLimit)) {
        w(batch);
      }
      await batch.commit();
    }
  }
}

class FirestoreBudgetStore implements BudgetStore {
  FirestoreBudgetStore(this._db, this._groupId);

  final FirebaseFirestore _db;
  final String _groupId;

  DocumentReference<Map<String, dynamic>> get _doc =>
      _db.collection('groups').doc(_groupId).collection('budget').doc('main');

  @override
  Stream<BudgetSetting?> watch() => _doc.snapshots().map((snap) {
    final m = snap.data();
    if (m == null) return null;
    final period = PlanPeriod.values
        .where((p) => p.name == m['period'])
        .firstOrNull;
    final kopecks = m['kopecks'];
    if (period == null || kopecks is! int || kopecks <= 0) return null;
    return BudgetSetting(period: period, amount: Money(kopecks));
  });

  @override
  Future<void> save(PlanPeriod period, Money amount) =>
      _doc.set({'period': period.name, 'kopecks': amount.kopecks});

  @override
  Future<void> clear() => _doc.delete();
}

class FirestoreCheckedStore implements CheckedStore {
  FirestoreCheckedStore(this._db, this._groupId);

  final FirebaseFirestore _db;
  final String _groupId;

  CollectionReference<Map<String, dynamic>> get _col =>
      _db.collection('groups').doc(_groupId).collection('shopping');

  @override
  Stream<Set<String>> watch() => _col.snapshots().map(
    (snap) => {
      for (final d in snap.docs)
        if (d.data()['purchased'] == true) d.id,
    },
  );

  /// Unmarking writes false instead of deleting: the child role may not
  /// delete (see firestore.rules).
  @override
  Future<void> setChecked(String key, bool checked) =>
      _col.doc(key).set({'purchased': checked});
}
