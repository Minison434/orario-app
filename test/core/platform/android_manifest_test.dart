import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the main activity is singleTask and has no taskAffinity', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    expect(manifest, contains('android:launchMode="singleTask"'));
    expect(manifest, isNot(contains('taskAffinity')));
  });
}
