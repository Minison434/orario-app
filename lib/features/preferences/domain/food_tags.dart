/// Foods a person avoids. Matching is by ingredient, so the app can only say a
/// dish "may contain" it; the label on the pack is the final word.
enum Allergen { lactose, gluten, nuts, seafood, pork, eggs, soy, mushrooms }

/// Kitchen equipment besides the stove, which every kitchen is assumed to have.
enum Equipment { oven, microwave, airfryer, multicooker, blender, grill }

/// Everything: the default, so no dish is hidden until the person says what the kitchen lacks.
const allEquipment = <Equipment>{
  Equipment.oven,
  Equipment.microwave,
  Equipment.airfryer,
  Equipment.multicooker,
  Equipment.blender,
  Equipment.grill,
};
