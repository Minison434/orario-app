import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/recipes/presentation/cover/cover_painter.dart';
import 'package:my_app/features/recipes/presentation/cover/cover_spec.dart';

void main() {
  OwnRecipe own(OwnVessel? vessel, [String title = 'Мій суп']) => OwnRecipe(
        id: 'own_1',
        title: title,
        servings: 2,
        minutes: 30,
        lines: const [OwnLine(ingredientId: 'potato', amount: 300, unit: Unit.g)],
        steps: const ['Зварити.'],
        vessel: vessel,
      );

  test('each vessel of an own recipe reaches the cover, a glass only for drinks', () {
    const expected = {
      OwnVessel.bowl: CoverVessel.bowl,
      OwnVessel.plate: CoverVessel.plate,
      OwnVessel.pan: CoverVessel.pan,
      OwnVessel.board: CoverVessel.board,
      OwnVessel.bakingDish: CoverVessel.bakingDish,
      OwnVessel.pot: CoverVessel.pot,
      OwnVessel.glass: CoverVessel.bowl,
    };
    expect(expected.keys, OwnVessel.values);
    for (final e in expected.entries) {
      final recipe = own(e.key, 'Щось').toRecipe();
      expect(recipe.vessel, e.key);
      expect(coverSpecFor(recipe).vessel, e.value, reason: e.key.name);
    }
    expect(coverSpecFor(own(OwnVessel.glass, 'Смузі').toRecipe()).vessel, CoverVessel.glass);
  });

  test('without a vessel the cover picks one itself', () {
    expect(own(null).toRecipe().vessel, isNull);
    expect(coverSpecFor(own(null).toRecipe()).vessel, CoverVessel.bowl);
    expect(coverSpecFor(own(null, 'Омлет').toRecipe()).vessel, CoverVessel.pan);
  });

  test('every dish paints in every said vessel', () {
    const titles = ['Суп', 'Бургер', 'Омлет', 'Пюре', 'Котлети', 'Бутерброд', 'Запіканка', 'Смузі', 'Щось'];
    for (final title in titles) {
      for (final vessel in OwnVessel.values) {
        for (final size in const [Size(480, 300), Size(56, 56)]) {
          final recorder = ui.PictureRecorder();
          CoverPainter(spec: coverSpecFor(own(vessel, title).toRecipe()), brightness: Brightness.light)
              .paint(Canvas(recorder), size);
          recorder.endRecording().dispose();
        }
      }
    }
  });
}
