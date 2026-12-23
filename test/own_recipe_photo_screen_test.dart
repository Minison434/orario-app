import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/own_recipes/data/photo_store.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/recipes/presentation/catalog/recipe_list_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 250)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

/// File work takes several turns between the real event loop and the fake one.
Future<void> _fileWork(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 60)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// A real 1x1 PNG (it can be shown) with a text block that tells the place where
/// the picture was taken, put in front of the picture data like a phone would.
Uint8List photoWithPlace() {
  final png = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==');
  // After the signature (8) and the header chunk (4 + 4 + 13 + 4 = 25 bytes).
  final text = utf8.encode('GPSLatitude=50.45,30.52');
  final chunk = [0, 0, 0, text.length, ...'tEXt'.codeUnits, ...text, 0, 0, 0, 0];
  return Uint8List.fromList([...png.sublist(0, 33), ...chunk, ...png.sublist(33)]);
}

class FakePicker implements PhotoPicker {
  @override
  Future<Uint8List?> pick() async => photoWithPlace();
}

void main() {
  // Single widget test per file on purpose: asset loading in the fake async
  // zone works only in the first test of a file.
  late Directory dir;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('orario_screen_photos_');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  testWidgets('choose a photo, the place is removed, it shows, deleting the recipe deletes it', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
        photoPickerProvider.overrideWithValue(FakePicker()),
        photoDirProvider.overrideWith((ref) async => dir.path),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);

    await tester.tap(find.text(S.recipes).last);
    await _settle(tester);
    await tester.tap(find.byTooltip(S.ownAdd));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('choose_manual')));
    await _settle(tester);

    await tester.enterText(find.byType(TextField).first, 'Борщ з фото');
    await tester.tap(find.text(S.ownAddIngredient));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).last, 'Кінза');
    await _settle(tester);
    await tester.tap(find.text(S.ownCustom('Кінза')));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).at(1), '20');
    await tester.enterText(
        find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == S.ownStepHint(1)), 'Зваріть.');

    // The photo: chosen, shown as a preview in the form.
    await tester.tap(find.byKey(const ValueKey('form_more')));
    await _settle(tester);
    expect(find.text(S.ownPhotoPick), findsOneWidget);
    await tester.tap(find.text(S.ownPhotoPick));
    await _settle(tester);
    expect(find.text(S.ownPhotoChange), findsOneWidget);
    expect(find.text(S.ownPhotoRemove), findsOneWidget);
    expect(find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage), findsOneWidget);

    await tester.tap(find.text(S.ownSave));
    await _settle(tester);
    // Saving the photo is real file work: give it time.
    await _fileWork(tester);
    await _settle(tester);
    final errors = tester.widgetList<Text>(find.byType(Text)).map((w) => w.data ?? '').where((s) => s.contains('Додайте') || s.contains('має бути') || s.contains('Не вдалося')).toList();
    expect(errors, isEmpty, reason: errors.join(' | '));
    expect(find.text(S.ownNewTitle), findsNothing);

    // One file in the private folder, without the place.
    final files = dir.listSync().whereType<File>().toList();
    expect(files.length, 1);
    final saved = files.single.readAsBytesSync();
    expect(latin1.decode(saved, allowInvalid: true).contains('GPS'), isFalse);
    expect(latin1.decode(saved, allowInvalid: true).contains('tEXt'), isFalse);
    expect(latin1.decode(saved, allowInvalid: true).contains('IEND'), isTrue);

    // In the list and on the page the photo is shown instead of the emoji.
    await tester.enterText(find.byType(SearchBar), 'Борщ з фото');
    await _settle(tester);
    final tile = find.descendant(of: find.byType(RecipeListCard), matching: find.text('Борщ з фото'));
    expect(find.byWidgetPredicate((w) => w is Image && w.image is ResizeImage), findsWidgets);
    await tester.tap(tile);
    await _settle(tester);
    expect(find.byWidgetPredicate((w) => w is Image && w.image is ResizeImage), findsWidgets);

    // Delete the recipe: the file goes too.
    await tester.tap(find.byType(PopupMenuButton<String>));
    await _settle(tester);
    await tester.tap(find.text(S.ownDelete));
    await _settle(tester);
    await tester.tap(find.text(S.ownDelete).last);
    await _fileWork(tester);
    await _settle(tester);
    await _fileWork(tester);
    expect(dir.listSync().whereType<File>(), isEmpty);
  });
}
