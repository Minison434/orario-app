# Orario

[Русская версия](README.ru.md)

![Orario cover](docs/images/cover.png)

Orario is a meal planner for a day, a week or a month. It shows the price of one portion, of a day and of a week, and it builds a shopping list from the plan.
It is for people in Ukraine who plan what to cook and want to know what it costs. The interface is in Ukrainian only.

## Screenshots

| Week plan with prices | Auto plan | Shopping list | Recipe |
|---|---|---|---|
| ![Week plan](docs/images/plan-week.png) | ![Auto plan](docs/images/autoplan.png) | ![Shopping list](docs/images/shopping.png) | ![Recipe](docs/images/recipe.png) |

The prices on the screenshots are demo prices. The app marks them as demo.

## What it does

- **Plan.** Day, week and month views. Each day has two or three main meals, your choice (by default breakfast, lunch and dinner). You can add a dish by hand or remove it.
- **Prices.** The price of one portion, of a day and of a week. Every price has a label that says where it comes from and that it is a demo price.
- **Shopping list.** Built from the plan. Items are grouped by section. You can tick what you bought. The list also shows what you already have at home and what you can cook from leftovers.
- **Auto plan ("Скласти тиждень").** Fills the week with dishes by rules: calories per day, meals in your settings, and a budget if you set one. You can ask for another variant. "Скласти заново" replaces the dishes from today on and keeps the past days.
- **Own recipe.** Adds a recipe in three ways: from a link to a recipe page (https), from pasted text, or by hand. You can add a dish photo from the gallery.
- **Cooking mode.** Steps one by one, with timers for the steps.
- **Family and portions.** Each recipe is scaled to the number of portions. Each family member has a type (adult, teen, child, toddler, senior) and a share of an adult portion in percent, and dish portions can be set from 50 to 200 percent.
- **No internet needed for the main part.** The plan, the recipes, the prices, the shopping list and cooking work offline. Importing a recipe from a link needs internet, because the app downloads the page.

## What works / what is missing / not verified

### What works

- The app passes `flutter analyze` and `flutter test` in this copy.
- The version of 22.12.2026 was checked on a Samsung Galaxy A26 (Android 17).
- The version of 23.12.2026 was checked on an Android emulator only.

### What is missing

- The app is not in any store.
- There is no Firebase config in this copy. Sign-in is off, and the app runs in guest mode.
- Cloud family groups are off.
- Store lists are empty. The copy has no store addresses.
- All prices are demo prices. They are invented, not store prices.
- The copy has 15 recipes only.
- Calorie and nutrition values are approximate. They come from USDA data, and not every value is checked again.
- iOS is not built.
- There is no signing key of our own: builds are signed with the debug key.

### Not verified

- The APK from this copy was not run while the copy was prepared.
- Tests for the full catalog and store chain prices are not part of this copy.
- Offline work was not checked on a device with the network switched off.

## Requirements

- Flutter stable with Dart `^3.13.5`. Checked with Flutter 3.47.7.
- Android SDK.
- JDK 17.

## Build

```sh
git clone https://github.com/Minison434/orario-app.git orario
cd orario
flutter pub get
flutter run --flavor dev -t lib/main_dev.dart
```

APK for a phone:

```sh
flutter build apk --debug --flavor dev -t lib/main_dev.dart
adb install -r build/app/outputs/flutter-apk/app-dev-debug.apk
```

Checks:

```sh
flutter analyze
flutter test
```

## Uninstall

```sh
adb uninstall com.example.my_app.dev
```

For the prod flavor the package is `com.example.my_app`. The package id is a placeholder. Then delete the repository folder.

## How the code is organised

- `lib/core`: config, theme, routes (go_router), texts, money, units, storage, platform channels.
- `lib/features/<name>/{presentation,domain,data}`: one folder per feature. Riverpod holds the state.
- `assets/seed`: the bundled data (recipes, demo price tables, empty store lists).
- `docs/firestore-model.md`: the data model for family groups.

## Common problems

- **Missing `--flavor` or `-t`.** The app does not start the dev build. Always pass both.
- **"Вхід у цій збірці недоступний" on sign-in.** This is normal without Firebase. The app works as a guest.
- **Prices say "demo".** This is by design. The copy has demo prices only.
- **Release misbehaves (R8).** Release builds have R8 code and resource shrinking on. It once broke saving of settings; this is fixed by keep rules in `android/app/proguard-rules.pro`. If a release build behaves strangely, build without shrinking: add the line `orario.shrink=false` to `android/gradle.properties`.
- **iOS.** Not checked. There is no iOS Firebase config here.

## License

Proprietary software. All rights reserved. Copyright 2026 ФОП Ліщенко В.В.

You can read the code. You cannot copy, change, distribute or sell it, or use it to make a profit, without written permission. GitHub's terms let other GitHub users view and fork this repository inside GitHub.

See [LICENSE](LICENSE), [NOTICE](NOTICE) and [THIRD-PARTY.md](THIRD-PARTY.md).

Made with Claude, an AI model by Anthropic. Not affiliated with or endorsed by Anthropic.
