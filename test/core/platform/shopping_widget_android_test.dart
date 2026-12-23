// Nothing compiles the Android part in the tests, so the parts of the widget
// that must agree with each other are checked as text.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/shopping/data/widget_snapshot.dart';

const _main = 'android/app/src/main';
const _kotlin = '$_main/kotlin/com/example/my_app';
const _res = '$_main/res';

const _widgetXml = [
  '$_res/layout/shopping_widget.xml',
  '$_res/layout/shopping_widget_row.xml',
  '$_res/xml/shopping_widget_info.xml',
  '$_res/drawable/widget_background.xml',
];

String _read(String path) => File(path).readAsStringSync();

Set<String> _names(String path, String tag) =>
    {for (final m in RegExp('<$tag name="(\\w+)"').allMatches(_read(path))) m.group(1)!};

bool _defined(String type, String name) => switch (type) {
      'id' => _widgetXml.any((f) => _read(f).contains('@+id/$name"')),
      'string' => _names('$_res/values/strings.xml', 'string').contains(name),
      'color' => _names('$_res/values/colors.xml', 'color').contains(name),
      _ => File('$_res/$type/$name.xml').existsSync(),
    };

void main() {
  final provider = _read('$_kotlin/ShoppingWidgetProvider.kt');

  test('the manifest declares the receiver, not exported', () {
    final manifest = _read('$_main/AndroidManifest.xml');
    final receiver = RegExp(r'<receiver\s+android:name="\.ShoppingWidgetProvider".*?</receiver>', dotAll: true)
        .firstMatch(manifest)!
        .group(0)!;
    expect(receiver, contains('android:exported="false"'));
    expect(receiver, contains('android.appwidget.action.APPWIDGET_UPDATE'));
    expect(receiver, contains('android:resource="@xml/shopping_widget_info"'));
    expect(_defined('xml', 'shopping_widget_info'), isTrue);
  });

  test('the widget is not woken more often than Android allows', () {
    final period = RegExp(r'updatePeriodMillis="(\d+)"')
        .firstMatch(_read('$_res/xml/shopping_widget_info.xml'))!
        .group(1)!;
    expect(int.parse(period), greaterThanOrEqualTo(21600000));
  });

  test('layouts use only views that RemoteViews allows', () {
    for (final file in _widgetXml.take(2)) {
      final tags = RegExp(r'<([A-Za-z][\w.]*)').allMatches(_read(file)).map((m) => m.group(1));
      expect(tags, everyElement(isIn(['LinearLayout', 'FrameLayout', 'TextView'])), reason: file);
    }
  });

  test('every resource the widget uses is defined', () {
    final used = [
      for (final m in RegExp(r'\bR\.(id|layout|string|color|drawable|xml)\.(\w+)').allMatches(provider))
        (m.group(1)!, m.group(2)!),
      for (final file in _widgetXml)
        for (final m in RegExp(r'@(string|color|layout|drawable)/(\w+)').allMatches(_read(file)))
          (m.group(1)!, m.group(2)!),
    ];
    expect(used, isNotEmpty);
    for (final (type, name) in used) {
      expect(_defined(type, name), isTrue, reason: '$type/$name');
    }
  });

  test('dark colours have the same names as light ones', () {
    expect(_names('$_res/values-night/colors.xml', 'color'), _names('$_res/values/colors.xml', 'color'));
  });

  test('the tap intent is immutable', () {
    expect(provider, contains('PendingIntent.FLAG_IMMUTABLE'));
  });

  test('no package name is written as a literal', () {
    for (final file in Directory(_kotlin).listSync().whereType<File>()) {
      final code = file
          .readAsLinesSync()
          .where((l) => !l.startsWith('package ') && !l.startsWith('import '))
          .join('\n');
      expect(code, isNot(contains('com.example')), reason: file.path);
    }
  });

  test('Kotlin reads the key that Dart writes', () {
    final key = RegExp(r'SNAPSHOT_KEY = "([^"]+)"').firstMatch(provider)!.group(1);
    expect(key, 'flutter.$widgetSnapshotKey');
  });
}
