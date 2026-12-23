import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recipes/presentation/cover/cover_painter.dart';
import 'package:my_app/features/recipes/presentation/cover/cover_spec.dart';
import 'package:my_app/features/recipes/presentation/cover/dish_cover.dart';
import 'package:my_app/features/recipes/presentation/cover/empty_plate.dart';
import 'package:my_app/features/recipes/presentation/cover/paint_kit.dart';
import 'package:my_app/features/recipes/presentation/cover/vessel_painters.dart';
import 'package:my_app/features/recipes/presentation/recipe_visual.dart';

void main() {
  final recipes = parseRecipes(File('assets/seed/recipes.json').readAsStringSync());

  void paint(CustomPainter painter, Size size) {
    final recorder = ui.PictureRecorder();
    painter.paint(Canvas(recorder), size);
    recorder.endRecording().dispose();
  }

  for (final size in const [Size(480, 300), Size(400, 300), Size(56, 56)]) {
    test('every seed recipe paints at ${size.width.round()}x${size.height.round()}', () {
      for (final r in recipes) {
        for (final brightness in Brightness.values) {
          paint(CoverPainter(spec: coverSpecFor(r), brightness: brightness), size);
        }
      }
    });
  }

  test('nothing edible is drawn that the recipe does not have', () {
    addTearDown(() => Brush.foodLog = null);
    final wrong = <String>{};
    for (final r in recipes) {
      final ids = {for (final i in r.ingredients) i.ingredientId};
      for (final size in const [Size(480, 300), Size(400, 300), Size(56, 56)]) {
        final drawn = Brush.foodLog = <String>{};
        paint(CoverPainter(spec: coverSpecFor(r), brightness: Brightness.light), size);
        for (final food in drawn) {
          if (!productsBehind(food).any(ids.contains)) wrong.add('${r.id}: $food');
        }
      }
    }
    expect(wrong, isEmpty);
  });

  test('a side is drawn only from the products of the recipe', () {
    addTearDown(() => Brush.foodLog = null);
    Set<String> drawn(String title, List<String> products) {
      final log = Brush.foodLog = <String>{};
      final recipe = Recipe(
        id: 'own_side',
        title: title,
        servings: 2,
        minutes: 10,
        ingredients: [
          for (final id in products) RecipeIngredient(ingredientId: id, quantity: Quantity.of(200, Unit.g)),
        ],
        steps: const [],
      );
      paint(CoverPainter(spec: coverSpecFor(recipe), brightness: Brightness.light), const Size(480, 300));
      return log;
    }

    for (final title in ['Котлети', 'Відбивні', 'Шніцель', 'Омлет', 'Нагетси']) {
      final log = drawn(title, ['pork', 'egg']);
      expect(log.intersection({'tomato', 'cucumber', 'potato', 'red_sauce'}), isEmpty, reason: title);
    }
    expect(drawn('Котлети', ['pork', 'tomato']), allOf(contains('tomato'), isNot(contains('cucumber'))));
  });

  test('a prop is drawn only whole and clear of the vessel', () {
    for (final r in recipes) {
      final spec = coverSpecFor(r);
      final painter = CoverPainter(spec: spec, brightness: Brightness.light);
      const size = Size(480, 300);
      final layout = VesselLayout.of(spec.vessel, compact: false);
      const scale = 1.3;
      final place = painter.propPlace(size, Offset(size.width / 2, size.height / 2), scale, layout);
      if (place == null) continue;
      final rad = CoverPainter.propRadius * place.k;
      expect(place.at.dx, inInclusiveRange(rad, size.width / scale - rad), reason: r.id);
      expect(place.at.dy, inInclusiveRange(rad, size.height / scale - rad), reason: r.id);
    }
  });

  test('repaints only when the cover changes', () {
    CoverPainter of(int i, [Brightness b = Brightness.light]) =>
        CoverPainter(spec: coverSpecFor(recipes[i]), brightness: b);
    expect(of(0).shouldRepaint(of(0)), isFalse);
    expect(of(0).shouldRepaint(of(1)), isTrue);
    expect(of(0).shouldRepaint(of(0, Brightness.dark)), isTrue);
  });

  test('the empty plate paints in both themes', () {
    for (final brightness in Brightness.values) {
      paint(EmptyPlatePainter(brightness), const Size(240, 160));
    }
  });

  Widget app(Recipe recipe) => MaterialApp(
        home: Scaffold(body: Center(child: RecipePicture(recipe: recipe, size: 56))),
      );

  testWidgets('a picture draws the cover and is labelled with the title', (tester) async {
    final semantics = tester.ensureSemantics();
    final recipe = recipes.first;
    await tester.pumpWidget(app(recipe));
    expect(find.byType(DishCover), findsOneWidget);
    expect(find.bySemanticsLabel(recipe.title), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a missing photo file falls back to the cover', (tester) async {
    const recipe = Recipe(
      id: 'own_photo',
      title: 'Мій суп',
      servings: 1,
      minutes: 5,
      ingredients: [],
      steps: [],
      photoPath: '/no/such/photo.jpg',
    );
    await tester.pumpWidget(app(recipe));
    // The file is read outside the fake clock.
    for (var i = 0; i < 20 && find.byType(DishCover).evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump();
    }
    expect(find.byType(DishCover), findsOneWidget);
  });
}
