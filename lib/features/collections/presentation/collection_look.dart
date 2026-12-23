import 'package:flutter/material.dart';

import '../../recipes/presentation/cover/cover_spec.dart';
import '../../recipes/presentation/cover/vessel_painters.dart';

/// Stored colour of the system collection (the rose cloth).
const savedCollectionColor = 4;

/// Number of colours offered to the person.
final collectionSwatchCount = ClothTone.values.length;

/// Fill colour of a collection with the stored colour index [color].
Color collectionColor(int color, Brightness brightness) =>
    clothColor(ClothTone.values[color % ClothTone.values.length], brightness);

/// Icon of a key of `collectionIconKeys`.
IconData collectionIcon(String key) => switch (key) {
      'heart' => Icons.favorite_rounded,
      'star' => Icons.star_rounded,
      'soup' => Icons.soup_kitchen_rounded,
      'salad' => Icons.eco_rounded,
      'cake' => Icons.cake_rounded,
      'breakfast' => Icons.free_breakfast_rounded,
      'fire' => Icons.local_fire_department_rounded,
      _ => Icons.menu_book_rounded,
    };
