import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform, kIsWeb, kReleaseMode;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/config/flavor.dart';
import 'core/platform/timer_alerts.dart';
import 'core/router/app_router.dart';
import 'features/own_recipes/data/share_intake.dart';
import 'core/theme/app_theme.dart';
import 'package:firebase_core/firebase_core.dart';

import 'features/auth/data/auth_providers.dart';
import 'features/auth/data/firebase_auth_repository.dart';
import 'features/auth/domain/auth.dart';
import 'features/family_group/data/data_scope.dart';
import 'features/family_group/data/firestore_group_data.dart';
import 'features/family_group/data/firestore_group_repository.dart';
import 'features/family_group/data/group_providers.dart';
import 'features/family_group/domain/group_repository.dart';
import 'features/legal/data/consent.dart';
import 'features/onboarding/data/onboarding.dart';
import 'features/prices/domain/price.dart';
import 'features/recipes/data/cooking_timers_store.dart';
import 'features/recipes/presentation/cooking/running_timers_notice.dart';
import 'features/stores/data/location_providers.dart';
import 'features/settings/presentation/theme_mode_provider.dart';
import 'features/shopping/data/widget_sync.dart';

// iOS has no Firebase config yet (GoogleService-Info.plist comes later, then
// the build passes --dart-define=FIREBASE_IOS=true). Without the file the iOS
// Firebase start-up would crash, so the app runs as a guest there.
const _firebaseOnIos = bool.fromEnvironment('FIREBASE_IOS');
// Family groups use Firestore only when the build passes
// --dart-define=FIRESTORE_GROUPS=true (after Firestore is enabled and the rules
// are published). Otherwise the in-memory stub is used, nothing leaves the device.
const _firestoreGroups = bool.fromEnvironment('FIRESTORE_GROUPS');
// Development only: --dart-define=FIREBASE_EMULATORS=true talks to the local
// Firebase emulators (tools/rules-test, `npm run emulators`), never to the real
// project. Ignored in release builds.
const _firebaseEmulators = bool.fromEnvironment('FIREBASE_EMULATORS');
final bool _useFirebase =!kIsWeb && (defaultTargetPlatform != TargetPlatform.iOS || _firebaseOnIos);

/// Starts the app for the given [flavor]. Called from the main_*.dart files.
Future<void> bootstrap(Flavor flavor) async {
  WidgetsFlutterBinding.ensureInitialized();
  // Sign-in needs the Firebase config of the flavor (not in Git). Without it
  // the app simply runs as a guest.
  final acceptedVersion = await loadAcceptedVersion();
  final onboardingDone = await loadOnboardingDone();
  // Timers of cooking mode survive a restart only while the phone has not rebooted.
  final boot = await (!kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? ChannelTimerAlerts()
          : NoTimerAlerts())
      .bootCount();
  final restoredTimers = await loadCookingTimers(now: DateTime.now(), boot: boot);
  AuthRepository auth = const UnavailableAuthRepository();
  FamilyGroupRepository? groups;
  if (_useFirebase) {
    try {
      await Firebase.initializeApp();
      if (_firebaseEmulators && !kReleaseMode) {
        // 10.0.2.2 is the host computer as seen from the Android emulator.
        await FirebaseAuth.instance.useAuthEmulator('10.0.2.2', 9099);
        FirebaseFirestore.instance.useFirestoreEmulator('10.0.2.2', 8080);
      }
      auth = FirebaseAuthRepository();
      if (_firestoreGroups) groups = FirestoreGroupRepository();
    } catch (_) {
      // No config: guest mode only.
    }
  }
  runApp(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        if (groups != null) familyGroupRepositoryProvider.overrideWithValue(groups),
        if (groups != null) groupDataFactoryProvider.overrideWithValue(FirestoreGroupData()),
        locationPromptEnabledProvider.overrideWithValue(true),
        consentRequiredProvider.overrideWithValue(true),
        initialConsentProvider.overrideWithValue(acceptedVersion),
        onboardingRequiredProvider.overrideWithValue(true),
        initialOnboardingDoneProvider.overrideWithValue(onboardingDone),
        restoredCookingTimersProvider.overrideWithValue(restoredTimers),
        appConfigProvider.overrideWithValue(AppConfig(flavor: flavor, priceSource: PriceSourceType.siteCollection)),
      ],
      child: const OrarioApp(),
    ),
  );
}

class OrarioApp extends ConsumerWidget {
  const OrarioApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    return MaterialApp.router(
      title: config.appName,
      debugShowCheckedModeBanner: config.isDev,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themeModeProvider),
      // A very large system font would break the layout: allow up to 130 %.
      builder: (context, child) {
        final media = MediaQuery.of(context);
        // The base for every page: without it the white icons of the dark cooking
        // screen would stay on the light pages after it is closed.
        final scheme = Theme.of(context).colorScheme;
        final icons = scheme.brightness == Brightness.dark ? Brightness.light : Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: icons,
            statusBarBrightness: scheme.brightness,
            systemNavigationBarColor: scheme.surface,
            systemNavigationBarIconBrightness: icons,
          ),
          child: MediaQuery(
            data: media.copyWith(textScaler: media.textScaler.clamp(minScaleFactor: 1.0, maxScaleFactor: 1.3)),
            child: ShoppingWidgetSync(
              child: ShareIntake(
                child: RunningTimersNotice(child: child ?? const SizedBox.shrink()),
              ),
            ),
          ),
        );
      },
      routerConfig: ref.watch(routerProvider),
      locale: const Locale('uk'),
      supportedLocales: const [Locale('uk')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
