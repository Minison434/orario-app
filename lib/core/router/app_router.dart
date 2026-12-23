import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/auth_screens.dart';
import '../../features/backup/presentation/backup_screen.dart';
import '../../features/collections/presentation/collection_pick_screen.dart';
import '../../features/collections/presentation/collection_screen.dart';
import '../../features/collections/presentation/collections_screen.dart';
import '../../features/share_card/presentation/share_card_screen.dart';
import '../../features/family/presentation/family_screen.dart';
import '../../features/family_group/presentation/group_screen.dart';
import '../../features/portion/presentation/portion_screen.dart';
import '../../features/recipes/domain/recipe.dart';
import '../../features/recipes/presentation/catalog/recipe_catalog.dart';
import '../../features/recipes/presentation/cooking_mode_screen.dart';
import '../../features/preferences/presentation/food_preferences_screen.dart';
import '../../features/own_recipes/domain/shared_link.dart';
import '../../features/own_recipes/presentation/add_recipe_screen.dart';
import '../../features/own_recipes/presentation/own_recipe_form.dart';
import '../../features/legal/data/consent.dart';
import '../../features/onboarding/data/onboarding.dart';
import '../../features/onboarding/presentation/welcome_screen.dart';
import '../../features/legal/domain/legal_info.dart';
import '../../features/legal/presentation/legal_screens.dart';
import '../../features/budget/presentation/budget_screen.dart';
import '../../features/planner/presentation/planner_screen.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../features/recipes/presentation/recipe_detail_screen.dart';
import '../../features/recipes/presentation/recipes_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/shopping/presentation/shopping_screen.dart';
import '../../features/stores/presentation/my_location_screen.dart';
import '../../features/today/presentation/today_screen.dart';
import '../config/flavor.dart';
import '../l10n/strings.dart';
import '../theme/app_colors.dart';
import 'route_params.dart';

/// Creates the router. Each router owns its navigator key, so tests and
/// hot restarts never share one GlobalKey between two widget trees.
GoRouter createRouter({
  GoRouterRedirect? redirect,
  Listenable? refreshListenable,
  String appName = 'Orario',
}) {
  final rootKey = GlobalKey<NavigatorState>(debugLabel: 'root');
  return GoRouter(
    navigatorKey: rootKey,
    initialLocation: '/today',
    redirect: (context, state) {
      // go_router decodes the query itself; a bad percent-encoding throws inside
      // the framework. Such a query is dropped before go_router reads it.
      final clean = _withoutBadQuery(state.uri);
      if (clean != null) return clean;
      return redirect?.call(context, state);
    },
    refreshListenable: refreshListenable,
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => _ScaffoldWithNav(shell: shell),
        branches: [
          _branch('/today', const TodayScreen()),
          _branch('/planner', const PlannerScreen()),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/recipes',
                builder: (context, state) => const RecipesScreen(),
                routes: [
                  GoRoute(
                    path: 'category/:name',
                    builder: (context, state) {
                      final category = RecipeCategory.values.asNameMap()[state.pathParameters['name']];
                      if (category == null) return _nothingFound();
                      return RecipeCatalog(category: category);
                    },
                  ),
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: rootKey,
                    builder: (context, state) =>
                        RecipeDetailScreen(recipeId: state.pathParameters['id']!),
                  ),
                ],
              ),
            ],
          ),
          _branch('/shopping', const ShoppingScreen()),
          _branch('/profile', const ProfileScreen()),
        ],
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/own-recipe/new',
        parentNavigatorKey: rootKey,
        builder: (context, state) => OwnRecipeForm(
          // Link from the Share menu; checked again here, the query can be edited by anyone.
          initialVideo: extractTikTokUrl(state.uri.queryParameters['video'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/own-recipe/:id',
        parentNavigatorKey: rootKey,
        builder: (context, state) => OwnRecipeForm(editId: state.pathParameters['id']),
      ),
      GoRoute(
        path: '/portion',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const PortionScreen(),
      ),
      GoRoute(
        path: '/cook/:id',
        parentNavigatorKey: rootKey,
        builder: (context, state) => CookingModeScreen(
          recipeId: state.pathParameters['id']!,
          portions: int.tryParse(state.uri.queryParameters['p'] ?? ''),
        ),
      ),
      GoRoute(
        path: '/welcome',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/food',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const FoodPreferencesScreen(),
      ),
      GoRoute(
        path: '/family',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const FamilyScreen(),
      ),
      GoRoute(
        path: '/group',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const GroupScreen(),
      ),
      GoRoute(
        path: '/budget',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const BudgetScreen(),
      ),
      GoRoute(
        path: '/auth/sign-in',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const SignInScreen(),
      ),
      GoRoute(
        path: '/auth/sign-up',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const SignUpScreen(),
      ),
      GoRoute(
        path: '/auth/reset',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const ResetPasswordScreen(),
      ),
      GoRoute(
        path: '/consent',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const ConsentScreen(),
      ),
      GoRoute(
        path: '/legal/:slug',
        parentNavigatorKey: rootKey,
        builder: (context, state) {
          final doc = LegalDoc.bySlug(state.pathParameters['slug'] ?? '');
          return doc == null ? const Scaffold(body: Center(child: Text(S.nothingFound))) : LegalDocScreen(doc: doc);
        },
      ),
      // '/collections/pick' must stay before '/collections/:id'.
      GoRoute(
        path: '/collections',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const CollectionsScreen(),
      ),
      GoRoute(
        path: '/collections/pick',
        parentNavigatorKey: rootKey,
        builder: (context, state) => CollectionPickScreen(
          recipeId: cleanRouteId(routeQuery(state.uri, 'recipe')),
        ),
      ),
      GoRoute(
        path: '/collections/:id',
        parentNavigatorKey: rootKey,
        builder: (context, state) {
          final id = cleanRouteId(state.pathParameters['id']);
          return id == null ? _nothingFound() : CollectionScreen(collectionId: id);
        },
      ),
      GoRoute(
        path: '/add-recipe',
        parentNavigatorKey: rootKey,
        builder: (context, state) => AddRecipeScreen(
          initialUrl: cleanRouteUrl(routeQuery(state.uri, 'url')),
          initialText: cleanRouteText(routeQuery(state.uri, 'text')),
        ),
      ),
      GoRoute(
        path: '/share-card/:id',
        parentNavigatorKey: rootKey,
        builder: (context, state) {
          final id = cleanRouteId(state.pathParameters['id']);
          if (id == null) return _nothingFound();
          return ShareCardScreen(
            recipeId: id,
            portions: cleanPortions(routeQuery(state.uri, 'p')),
          );
        },
      ),
      GoRoute(
        path: '/backup',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const BackupScreen(),
      ),
      GoRoute(
        path: '/about',
        parentNavigatorKey: rootKey,
        builder: (context, state) => AboutScreen(appName: appName),
      ),
      GoRoute(
        path: '/location',
        parentNavigatorKey: rootKey,
        builder: (context, state) => const MyLocationScreen(),
      ),
    ],
  );
}

/// Shown for a route whose id or name is not valid.
Widget _nothingFound() => const Scaffold(body: Center(child: Text(S.nothingFound)));

/// Tab paths: a pending address for these opens with go (keeps the tab bar), not push.
const _tabPaths = ['/planner', '/recipes', '/shopping', '/profile'];

/// The address without its query if the query cannot be decoded, else null.
String? _withoutBadQuery(Uri uri) {
  try {
    final _ = uri.queryParameters;
    return null;
  } catch (_) {
    return Uri(path: uri.path).toString();
  }
}

StatefulShellBranch _branch(String path, Widget screen) => StatefulShellBranch(
      routes: [GoRoute(path: path, builder: (context, state) => screen)],
    );

/// Tells the router to look again when the accepted version changes.
class _ConsentRefresh extends ChangeNotifier {
  void poke() => notifyListeners();
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _ConsentRefresh();
  ref.listen(consentProvider, (_, _) => refresh.poke());
  ref.listen(onboardingDoneProvider, (_, _) => refresh.poke());
  // Contract for a pending address: while consent or the first-run questions
  // block the app, an address asked for (not Today, consent, welcome, legal) is
  // kept in [pending] and the person is sent to the gate as before. When the
  // gate is passed and the person lands on Today, the address is opened once.
  // The consent and welcome screens go to Today themselves; that restores it.
  String? pending;
  late final GoRouter router;
  router = createRouter(
    refreshListenable: refresh,
    redirect: (context, state) {
      // The consent screen is shown only in the real app, until the current
      // version of the documents is accepted; the documents stay readable.
      final at = state.matchedLocation;
      final free = at == '/consent' || at.startsWith('/legal/');
      final consentBlocks = ref.read(consentRequiredProvider) &&
          ref.read(consentProvider) != LegalInfo.documentsVersion;
      final onboardingBlocks =
          ref.read(onboardingRequiredProvider) && !ref.read(onboardingDoneProvider);
      final blocked = consentBlocks || onboardingBlocks;
      if (blocked) {
        final path = state.uri.path;
        final wanted = path != '/' &&
            path != '/today' &&
            path != '/consent' &&
            path != '/welcome' &&
            !path.startsWith('/legal/');
        final location = state.uri.toString();
        if (wanted && location.length <= 8192) pending = location;
      } else if (pending != null) {
        if (at == '/consent' || at == '/welcome') return null;
        if (at == '/today') {
          final take = pending!;
          pending = null;
          final path = Uri.parse(take).path;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (_tabPaths.any((tab) => path.startsWith(tab))) {
              router.go(take);
            } else {
              router.push(take);
            }
          });
          WidgetsBinding.instance.ensureVisualUpdate();
          return null;
        }
      }
      var consentOk = true;
      if (ref.read(consentRequiredProvider)) {
        consentOk = ref.read(consentProvider) == LegalInfo.documentsVersion;
        if (!consentOk && !free) return '/consent';
        if (consentOk && at == '/consent') return '/today';
      }
      // The first-run questions come right after the documents, once, and can be skipped.
      if (ref.read(onboardingRequiredProvider)) {
        final done = ref.read(onboardingDoneProvider);
        if (!done && consentOk && !free && at != '/welcome') return '/welcome';
        if (done && at == '/welcome') return '/today';
      }
      return null;
    },
    appName: ref.read(appConfigProvider).appName,
  );
  ref.onDispose(router.dispose);
  return router;
});

class _ScaffoldWithNav extends StatelessWidget {
  const _ScaffoldWithNav({required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: AppColors.of(context).hairline)),
        ),
        child: MediaQuery.withClampedTextScaling(
          maxScaleFactor: MediaQuery.sizeOf(context).width < 400 ? 1.0 : 1.3,
          child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: (i) =>
              shell.goBranch(i, initialLocation: i == shell.currentIndex),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.today_outlined),
              selectedIcon: Icon(Icons.today),
              label: S.navToday,
            ),
            NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month),
              label: S.planner,
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: S.recipes,
            ),
            NavigationDestination(
              icon: Icon(Icons.shopping_cart_outlined),
              selectedIcon: Icon(Icons.shopping_cart),
              label: S.shopping,
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: S.profile,
            ),
          ],
          ),
        ),
      ),
    );
  }
}
