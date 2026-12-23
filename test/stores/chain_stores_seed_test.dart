import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/stores/data/location_providers.dart';
import 'package:my_app/features/stores/data/store_parser.dart';
import 'package:my_app/features/stores/domain/store_location.dart';

// The public copy has no store lists: only the id check over the (empty) seed is kept.
void main() {
  final all = <Store>[
    for (final file in storeSeedFiles) ...parseStores(File('assets/seed/$file').readAsStringSync()),
  ];

  test('ids are unique across all chains', () {
    expect(all.map((s) => s.id).toSet().length, all.length);
  });
}
