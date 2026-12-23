/// Own recipes (and their own products) exist only on the phone that made
/// them, so other people of a group could not open them in a shared plan.
bool isShareableRecipeId(String recipeId) => !recipeId.startsWith('own_');

/// An own recipe was put into the shared plan.
class OwnRecipeNotSharedException implements Exception {
  const OwnRecipeNotSharedException();

  @override
  String toString() => 'OwnRecipeNotSharedException';
}
