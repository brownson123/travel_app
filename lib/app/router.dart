import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/plan.dart';
import '../data/providers.dart';
import '../features/auth/sign_in_screen.dart';
import '../features/booking/booking_confirmed_screen.dart';
import '../features/booking/booking_flow_screen.dart';
import '../features/collection/collection_screen.dart';
import '../features/discover/discover_screen.dart';
import '../features/explore/explore_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/planner/composing_screen.dart';
import '../features/planner/plan_result_screen.dart';
import '../features/planner/planner_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/saved/saved_screen.dart';
import '../features/trip/trip_detail_screen.dart';
import '../features/trips/trip_pass_screen.dart';
import '../features/trips/trips_screen.dart';
import 'shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

/// Tab roots, in the order they appear in the navigation bar.
const tabRoots = ['/discover', '/explore', '/plan', '/saved', '/trips'];

/// Trip pages live inside whichever tab you opened them from, so the tab
/// keeps its own back stack (and the hero photo can fly between pages).
GoRoute _tripRoute() => GoRoute(
  path: 'trip/:id',
  builder: (context, state) => TripDetailScreen(
    tripId: state.pathParameters['id']!,
    heroTag: state.extra is String ? state.extra! as String : null,
  ),
);

/// Opens a trip on top of the current tab. Pass the [heroTag] of the photo
/// that was tapped so it can fly into the trip's header.
void openTrip(BuildContext context, String tripId, {String? heroTag}) {
  final path = GoRouterState.of(context).uri.path;
  final root = tabRoots.firstWhere((r) => path.startsWith(r), orElse: () => '/discover');
  context.push('$root/trip/$tripId', extra: heroTag);
}

void openCollection(BuildContext context, String collectionId) =>
    context.push('/discover/collection/$collectionId');

/// Pops the current page or, when it was opened straight from a link and
/// there's nothing under it, goes to [fallback] instead of leaving the app.
void goBack(BuildContext context, {String fallback = '/discover'}) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}

/// Re-runs redirects when onboarding or sign-in state changes.
class _RouterRefresh extends ChangeNotifier {
  _RouterRefresh(Ref ref) {
    ref.listen(settingsProvider.select((s) => s.onboarded), (_, _) => notifyListeners());
    // A guest who creates an account keeps their uid, so watch both.
    ref.listen(currentUserProvider.select((u) => (u?.uid, u?.isGuest)), (_, _) => notifyListeners());
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refresh = _RouterRefresh(ref);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: '/discover',
    refreshListenable: refresh,
    debugLogDiagnostics: false,
    redirect: (context, state) {
      // Links from outside arrive whole (elsewhere://trip/kenya). Turn them
      // into app paths first, so the gates below can carry them through.
      final outside = appLocationFor(state.uri);
      if (outside != null) return outside;

      final uri = state.uri;
      final path = uri.path;
      final onboarded = ref.read(settingsProvider).onboarded;
      final user = ref.read(currentUserProvider);
      final gate = path == '/onboarding' || path == '/sign-in';

      // A link opened before onboarding or sign-in is carried through both
      // as ?next= and opened once they're done.
      String withNext(String to) {
        final next = gate ? uri.queryParameters['next'] : uri.toString();
        final keep = next != null && _isAppLink(next) && next != '/discover';
        return Uri(path: to, queryParameters: keep ? {'next': next} : null).toString();
      }

      String next() {
        final next = uri.queryParameters['next'];
        return next != null && _isAppLink(next) ? next : '/discover';
      }

      if (!onboarded) return path == '/onboarding' ? null : withNext('/onboarding');
      if (user == null) return path == '/sign-in' ? null : withNext('/sign-in');
      // Guests can open sign-in from Profile to turn into a full account.
      if (path == '/sign-in' && user.isGuest && uri.queryParameters['upgrade'] == '1') return null;
      if (gate) return next();
      if (path == '/' || path.isEmpty) return '/discover';
      return null;
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        pageBuilder: (context, state) => _fadePage(state, const OnboardingScreen()),
      ),
      GoRoute(
        path: '/sign-in',
        pageBuilder: (context, state) =>
            _fadePage(state, SignInScreen(upgrade: state.uri.queryParameters['upgrade'] == '1')),
      ),
      // Deep links: elsewhere://trip/kenya → the trip inside Discover.
      GoRoute(
        path: '/trip/:id',
        redirect: (context, state) => '/discover/trip/${state.pathParameters['id']}',
      ),
      GoRoute(
        path: '/collection/:cid',
        redirect: (context, state) => '/discover/collection/${state.pathParameters['cid']}',
      ),
      GoRoute(path: '/booking/:ref', redirect: (context, state) => '/trips/${state.pathParameters['ref']}'),
      StatefulShellRoute(
        builder: (context, state, shell) => AppShell(shell: shell),
        navigatorContainerBuilder: (context, shell, children) =>
            FadeThroughBranches(index: shell.currentIndex, children: children),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/discover',
                pageBuilder: (context, state) => const NoTransitionPage(child: DiscoverScreen()),
                routes: [
                  _tripRoute(),
                  GoRoute(
                    path: 'collection/:cid',
                    builder: (context, state) => CollectionScreen(collectionId: state.pathParameters['cid']!),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/explore',
                pageBuilder: (context, state) => NoTransitionPage(
                  child: ExploreScreen(
                    initialCategory: state.uri.queryParameters['category'],
                    focusSearch: state.uri.queryParameters['search'] == '1',
                  ),
                ),
                routes: [_tripRoute()],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/plan',
                pageBuilder: (context, state) => NoTransitionPage(
                  child: PlannerScreen(initialPrompt: state.uri.queryParameters['prompt']),
                ),
                routes: [
                  _tripRoute(),
                  // The request travels as `extra`; without one (a reload or
                  // a link) there's nothing to plan, so go back to the form.
                  GoRoute(
                    path: 'composing',
                    redirect: (context, state) => state.extra is PlanRequest ? null : '/plan',
                    pageBuilder: (context, state) =>
                        _fadePage(state, ComposingScreen(request: state.extra! as PlanRequest)),
                  ),
                  GoRoute(
                    path: 'result/:planId',
                    builder: (context, state) => PlanResultScreen(
                      planId: state.pathParameters['planId']!,
                      initial: state.extra is TripPlan ? state.extra! as TripPlan : null,
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/saved',
                pageBuilder: (context, state) => const NoTransitionPage(child: SavedScreen()),
                routes: [_tripRoute()],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/trips',
                pageBuilder: (context, state) => const NoTransitionPage(child: TripsScreen()),
                routes: [
                  _tripRoute(),
                  GoRoute(
                    path: ':bookingId',
                    builder: (context, state) =>
                        TripPassScreen(bookingId: state.pathParameters['bookingId']!),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/book/:tripId',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) => MaterialPage(
          key: state.pageKey,
          fullscreenDialog: true,
          child: BookingFlowScreen(tripId: state.pathParameters['tripId']!),
        ),
      ),
      GoRoute(
        path: '/booked/:bookingId',
        parentNavigatorKey: rootNavigatorKey,
        pageBuilder: (context, state) =>
            _fadePage(state, BookingConfirmedScreen(bookingId: state.pathParameters['bookingId']!)),
      ),
      GoRoute(
        path: '/profile',
        parentNavigatorKey: rootNavigatorKey,
        builder: (context, state) => const ProfileScreen(),
      ),
    ],
  );
});

/// The custom URL scheme registered on Android and iOS.
const appLinkScheme = 'elsewhere';

/// Links opened from outside the app arrive with a scheme and host:
/// `elsewhere://trip/kenya` (where "trip" is the host) or a web link. Returns
/// the app location for one of those, or null if [uri] is already a path.
String? appLocationFor(Uri uri) {
  if (!uri.hasScheme && !uri.hasAuthority) return null;
  final raw = uri.scheme == appLinkScheme ? '/${uri.host}/${uri.path}' : '/${uri.path}';
  var path = raw.replaceAll(RegExp('/{2,}'), '/');
  if (path.length > 1 && path.endsWith('/')) path = path.substring(0, path.length - 1);
  return Uri(path: path, query: uri.hasQuery ? uri.query : null).toString();
}

bool _isAppLink(String link) =>
    link.startsWith('/') &&
    !link.startsWith('//') &&
    !link.startsWith('/sign-in') &&
    !link.startsWith('/onboarding');

CustomTransitionPage<void> _fadePage(GoRouterState state, Widget child) => CustomTransitionPage(
  key: state.pageKey,
  child: child,
  transitionDuration: const Duration(milliseconds: 450),
  reverseTransitionDuration: const Duration(milliseconds: 300),
  transitionsBuilder: (context, animation, secondary, child) => FadeTransition(
    opacity: CurvedAnimation(parent: animation, curve: const Cubic(0.2, 0, 0, 1)),
    child: child,
  ),
);
