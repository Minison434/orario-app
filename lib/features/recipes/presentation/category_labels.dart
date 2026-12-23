import '../../../core/l10n/s_q1.dart';
import '../domain/recipe.dart';

/// Ukrainian names of recipe categories.
String categoryLabel(RecipeCategory c) => switch (c) {
      RecipeCategory.home => SQ1.categoryHome,
      RecipeCategory.ukrainian => SQ1.categoryUkrainian,
      RecipeCategory.burgers => SQ1.categoryBurgers,
      RecipeCategory.japanese => SQ1.categoryJapanese,
      RecipeCategory.chinese => SQ1.categoryChinese,
      RecipeCategory.italian => SQ1.categoryItalian,
      RecipeCategory.breakfast => SQ1.categoryBreakfast,
      RecipeCategory.soups => SQ1.categorySoups,
      RecipeCategory.salads => SQ1.categorySalads,
      RecipeCategory.sandwiches => SQ1.categorySandwiches,
      RecipeCategory.snacks => SQ1.categorySnacks,
      RecipeCategory.sides => SQ1.categorySides,
      RecipeCategory.desserts => SQ1.categoryDesserts,
      RecipeCategory.prep => SQ1.categoryPrep,
      RecipeCategory.trends => SQ1.categoryTrends,
    };
