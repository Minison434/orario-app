// Nothing builds the Android release in the tests, so its configuration is
// checked as text: permissions, shrinking and the keep rules.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _app = 'android/app';
const _main = '$_app/src/main';

String _read(String path) => File(path).readAsStringSync();

/// The file without XML comments.
String _xml(String path) => _read(path).replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');

void main() {
  test('biometric permissions are removed, the others are the expected five', () {
    final manifest = _xml('$_main/AndroidManifest.xml');
    final kept = <String>{};
    final removed = <String>{};
    for (final m in RegExp(r'<uses-permission\b[^>]*>').allMatches(manifest)) {
      final tag = m.group(0)!;
      final name = RegExp(r'android:name="android\.permission\.(\w+)"').firstMatch(tag)!.group(1)!;
      (tag.contains('tools:node="remove"') ? removed : kept).add(name);
    }
    expect(manifest, contains('xmlns:tools="http://schemas.android.com/tools"'));
    expect(removed, {'USE_BIOMETRIC', 'USE_FINGERPRINT'});
    expect(kept, {
      'ACCESS_FINE_LOCATION',
      'ACCESS_COARSE_LOCATION',
      'INTERNET',
      'POST_NOTIFICATIONS',
      'SCHEDULE_EXACT_ALARM',
    });
  });

  test('release builds are shrunk unless orario.shrink=false', () {
    final gradle = _read('$_app/build.gradle.kts');
    expect(gradle, contains('providers.gradleProperty("orario.shrink").orNull != "false"'));
    expect(gradle, contains('isMinifyEnabled = shrink'));
    expect(gradle, contains('isShrinkResources = shrink'));
    expect(gradle, contains('"proguard-rules.pro"'));
    expect(gradle, isNot(matches(RegExp(r'isMinifyEnabled\s*=\s*true'))));
  });

  test('keep rules cover the classes used by name', () {
    final rules = _read('$_app/proguard-rules.pro')
        .split('\n')
        .where((line) => line.startsWith('-keep'))
        .join('\n');
    expect(rules, contains('-keep class io.flutter.plugins.sharedpreferences.** { *; }'));
    expect(rules, contains('-keep class kotlin.coroutines.Continuation'));
    for (final name in ['ShoppingWidgetProvider', 'TimerReceiver', 'ShareFileProvider', 'BackupChannel']) {
      expect(rules, contains('-keep class com.example.my_app.$name '), reason: name);
    }
    expect(rules, isNot(contains('class kotlin.**')));
  });

  test('resources looked up by name are kept', () {
    final keep = _xml('$_main/res/raw/keep.xml');
    final used = <String>{'@string/default_web_client_id'}; // read by google_sign_in
    for (final file in Directory('$_main/kotlin').listSync(recursive: true).whereType<File>()) {
      final source = file.readAsStringSync();
      for (final m in RegExp(r'getIdentifier\("(\w+)",\s*"(\w+)"').allMatches(source)) {
        used.add('@${m.group(2)}/${m.group(1)}');
      }
      for (final m in RegExp(r'android\.resource://[^"]*/(raw)/(\w+)').allMatches(source)) {
        used.add('@${m.group(1)}/${m.group(2)}');
      }
    }
    expect(used, containsAll(['@drawable/ic_stat_timer', '@string/timer_channel_name', '@raw/timer_done']));
    for (final resource in used) {
      expect(keep, contains(resource), reason: resource);
    }
  });
}
