import '../../../core/l10n/strings.dart';
import '../domain/food_preferences.dart';

String allergenLabel(Allergen a) => switch (a) {
      Allergen.lactose => S.allergenLactose,
      Allergen.gluten => S.allergenGluten,
      Allergen.nuts => S.allergenNuts,
      Allergen.seafood => S.allergenSeafood,
      Allergen.pork => S.allergenPork,
      Allergen.eggs => S.allergenEggs,
      Allergen.soy => S.allergenSoy,
      Allergen.mushrooms => S.allergenMushrooms,
    };

String equipmentLabel(Equipment e) => switch (e) {
      Equipment.oven => S.equipmentOven,
      Equipment.microwave => S.equipmentMicrowave,
      Equipment.airfryer => S.equipmentAirfryer,
      Equipment.multicooker => S.equipmentMulticooker,
      Equipment.blender => S.equipmentBlender,
      Equipment.grill => S.equipmentGrill,
    };

String goalLabel(DietGoal g) => switch (g) {
      DietGoal.healthy => S.foodGoalHealthy,
      DietGoal.maintain => S.foodGoalMaintain,
      DietGoal.lose => S.foodGoalLose,
      DietGoal.gain => S.foodGoalGain,
    };

String goalHint(DietGoal g) => switch (g) {
      DietGoal.healthy => S.foodGoalHealthyHint,
      DietGoal.maintain => S.foodGoalMaintainHint,
      DietGoal.lose => S.foodGoalLoseHint,
      DietGoal.gain => S.foodGoalGainHint,
    };
