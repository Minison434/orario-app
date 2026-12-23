import 'dart:io';

import 'package:flutter/material.dart';

import '../domain/recipe.dart';
import 'cover/dish_cover.dart';

/// Picture of a dish: own photo if present, otherwise the drawn cover.
class RecipePicture extends StatelessWidget {
  const RecipePicture({
    super.key,
    required this.recipe,
    this.size,
    this.height,
    this.radius = 12,
    this.hero = false,
  });

  final Recipe recipe;

  /// Flies from the list to the recipe page: only where the same picture is
  /// on both pages (a tag must be unique on a page).
  final bool hero;

  /// Square size (list thumbnail). Use [height] for a full-width banner.
  final double? size;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final h = height ?? size ?? 56;
    final photo = recipe.imageAsset;
    final file = recipe.photoPath;
    final cover = DishCover(recipe: recipe);
    Widget fallback(BuildContext context, Object error, StackTrace? stack) => cover;

    final picture = Semantics(
      label: recipe.title,
      image: true,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: size,
          height: h,
          child: file != null
              // The photo of a recipe of one's own; the drawn cover if the file is gone.
              ? Image.file(File(file), fit: BoxFit.cover, cacheWidth: 800, errorBuilder: fallback)
              : photo != null
                  ? Image.asset(photo, fit: BoxFit.cover, errorBuilder: fallback)
                  : cover,
        ),
      ),
    );
    return hero ? Hero(tag: 'recipe-${recipe.id}', child: picture) : picture;
  }
}
