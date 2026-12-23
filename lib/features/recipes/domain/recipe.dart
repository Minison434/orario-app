import '../../planner/domain/meal_plan.dart';
import '../../portion/domain/portion_profile.dart';
import '../../preferences/domain/food_tags.dart';
import 'cooking.dart';
import 'ingredient.dart';
import 'storage.dart';

/// Group a dish belongs to (a recipe can have several).
enum RecipeCategory {
  home,
  ukrainian,
  burgers,
  japanese,
  chinese,
  italian,
  breakfast,
  soups,
  salads,
  sandwiches,
  snacks,
  sides,
  desserts,

  /// Dishes made ahead that keep for days (see [Recipe.storage]).
  prep,

  /// Dishes that went viral on social media (a recipe also keeps its usual category).
  trends,
}

/// What the dish is cooked or served in, as said by the person.
enum OwnVessel { bowl, plate, pan, board, bakingDish, pot, glass }

class Recipe {
  const Recipe({
    required this.id,
    required this.title,
    required this.servings,
    required this.minutes,
    required this.ingredients,
    required this.steps,
    this.imageAsset,
    this.imageCredit,
    this.vessels = const [],
    this.storage,
    this.emoji,
    this.videoUrl,
    this.isOwn = false,
    this.photoPath,
    this.categories = const [],
    this.portionGroup,
    this.equipment = const {},
    this.meals = const {},
    this.vessel,
    this.hasUnreadLines = false,
  }) : assert(servings > 0);

  /// When the dish is eaten, as said by the person (own recipes); empty when not said.
  final Set<MealType> meals;

  /// What the person said the dish is served in (own recipes); null when not said.
  final OwnVessel? vessel;

  final List<RecipeCategory> categories;

  /// Equipment the dish needs besides the stove (an oven, a blender); empty when none.
  final Set<Equipment> equipment;

  /// The picture group of the dish for the personal portion; null when none fits.
  final DishGroup? portionGroup;

  final String id;
  final String title;

  /// Number of servings the ingredient quantities are written for.
  final int servings;
  final int minutes;
  final List<RecipeIngredient> ingredients;
  final List<String> steps;

  /// Own photo bundled with the app (for example `assets/images/borscht.webp`).
  /// While null, the app shows its own illustration card instead.
  final String? imageAsset;

  /// Author and licence of [imageAsset], shown under the photo when required.
  final String? imageCredit;

  /// Everything the dish is cooked in (sizes for [servings]); empty when it needs none.
  final List<Vessel> vessels;

  /// How long the cooked dish keeps; null for dishes eaten at once.
  final Storage? storage;

  /// The picture of a recipe of one's own (there is no photo).
  final String? emoji;

  /// A link to a video; opened in the browser, never downloaded.
  final String? videoUrl;

  /// Written by the person, kept on the device.
  final bool isOwn;

  /// Some lines of the import could not be read, so the allergens are not fully known.
  final bool hasUnreadLines;

  /// The full path of the photo of a recipe of one's own, on the device.
  final String? photoPath;
}
