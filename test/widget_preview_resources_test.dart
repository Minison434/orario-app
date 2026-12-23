import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _res = 'android/app/src/main/res';

void main() {
  test('the widget has a preview layout the launcher can draw', () {
    final info = File('$_res/xml/shopping_widget_info.xml').readAsStringSync();
    expect(info, contains('android:previewLayout="@layout/shopping_widget_preview"'));

    final layout = File('$_res/layout/shopping_widget_preview.xml').readAsStringSync();
    final tags = {
      for (final m in RegExp(r'<([A-Za-z][\w.]*)').allMatches(layout)) m.group(1)!,
    };
    // RemoteViews draws only some of the views.
    expect(tags, {'LinearLayout', 'TextView'});

    final strings = File('$_res/values/strings.xml').readAsStringSync();
    for (final m in RegExp(r'@string/(\w+)').allMatches(layout)) {
      expect(strings, contains('<string name="${m.group(1)}">'));
    }
  });
}
