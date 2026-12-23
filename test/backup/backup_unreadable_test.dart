import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/backup/data/backup_service.dart';
import 'package:my_app/features/backup/domain/backup.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _service = BackupService();

OwnRecipe _own(String id) => OwnRecipe(
      id: 'own_$id',
      title: 'Страва $id',
      servings: 1,
      minutes: 5,
      lines: [OwnLine(ingredientId: 'own_p_$id', amount: 100, unit: Unit.g)],
      steps: const ['Змішайте.'],
      customs: {'own_p_$id': 'Продукт $id'},
    );

String _file(Map<String, Object> data) => jsonEncode({
      'format': backupFormat,
      'version': backupVersion,
      'createdAt': '2026-12-01T10:00:00Z',
      'data': data,
    });

/// Two own recipes in the file: the first is readable, the second is broken.
String _brokenOwn() => jsonEncode([
      jsonDecode(encodeOwnRecipes([_own('a')])).single,
      {'id': 'broken'},
    ]);

void main() {
  test('a file with one broken own recipe is unreadable; an intact file is not', () {
    expect(backupHasUnreadable(_file({'own_recipes_v1': _brokenOwn()})), isTrue);
    expect(backupHasUnreadable(_file({'own_recipes_v1': encodeOwnRecipes([_own('a'), _own('b')])})), isFalse);
  });

  test('restore keeps the intact device value in a corrupt slot before filling from the file', () async {
    final deviceValue = encodeOwnRecipes([_own('dev')]);
    SharedPreferences.setMockInitialValues({'own_recipes_v1': deviceValue});
    await _service.restore(_file({'own_recipes_v1': _brokenOwn()}));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('own_recipes_v1_corrupt'), deviceValue);
    expect(prefs.getString('own_recipes_v1'), _brokenOwn());
  });

  test('an intact file makes no corrupt slot, even over an intact device value', () async {
    final deviceValue = encodeOwnRecipes([_own('dev')]);
    SharedPreferences.setMockInitialValues({'own_recipes_v1': deviceValue});
    final file = _file({'own_recipes_v1': encodeOwnRecipes([_own('a'), _own('b')])});
    expect(backupHasUnreadable(file), isFalse);
    await _service.restore(file);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('own_recipes_v1_corrupt'), isNull);
    expect(prefs.getString('own_recipes_v1'), encodeOwnRecipes([_own('a'), _own('b')]));
  });
}
