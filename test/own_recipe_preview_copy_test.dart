import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s7.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/own_recipes/presentation/recipe_draft.dart';
import 'package:my_app/features/own_recipes/presentation/recipe_preview.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

const _url = 'https://www.tiktok.com/@u/video/1';

Widget _app(String title) => ProviderScope(
      key: UniqueKey(),
      overrides: [appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev))],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: RecipePreview(
            draft: RecipeDraft(
              id: 'own_new',
              source: const RecipeSource(SourceKind.video, url: _url),
              video: _url,
              title: title,
              steps: const ['Зваріть.'],
              lines: [DraftLine(id: 'beet', name: 'Буряк', amount: 100, unit: Unit.g)],
            ),
            onEdit: () {},
          ),
        ),
      ),
    );

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('with a link it is a copy only when the title is the same too', (tester) async {
    SharedPreferences.setMockInitialValues({
      'own_recipes_v1': jsonEncode([
        {
          'id': 'own_1',
          'title': 'Борщ',
          'servings': 2,
          'minutes': 20,
          'lines': [
            {'id': 'beet', 'amount': 100, 'unit': 'g'},
          ],
          'steps': ['Зваріть.'],
          'source': {'kind': 'video', 'url': _url},
        },
      ]),
    });
    await tester.binding.setSurfaceSize(const Size(420, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_app(' Борщ '));
    await _settle(tester);
    expect(find.text(SS7.alreadySaved), findsOneWidget);

    await tester.pumpWidget(_app('Вінегрет'));
    await _settle(tester);
    expect(find.text(SS7.alreadySaved), findsNothing);
    expect(find.byKey(const ValueKey('preview_save')), findsOneWidget);
  });
}
