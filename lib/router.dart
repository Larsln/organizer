import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'providers/auth_provider.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/household/household_list_screen.dart';
import 'screens/household/create_household_screen.dart';
import 'screens/household/household_settings_screen.dart';
import 'screens/household/invitations_screen.dart';
import 'screens/settings/app_settings_screen.dart';
import 'screens/home_screen.dart';
import 'screens/cabinet/cabinet_list_screen.dart';
import 'screens/cabinet/cabinet_detail_screen.dart';
import 'screens/cabinet/cabinet_form_screen.dart';
import 'screens/box/box_list_screen.dart';
import 'screens/box/box_detail_screen.dart';
import 'screens/box/box_form_screen.dart';
import 'screens/item/item_list_screen.dart';
import 'screens/item/item_detail_screen.dart';
import 'screens/item/item_form_screen.dart';
import 'screens/scan/scan_screen.dart';
import 'screens/search/search_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createRouter(AuthProvider authProvider) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    refreshListenable: authProvider,
    initialLocation: '/login',
    redirect: (context, state) {
      final isAuthenticated = authProvider.isAuthenticated;
      final isAuthRoute = state.matchedLocation == '/login' ||
          state.matchedLocation == '/register';

      if (!isAuthenticated && !isAuthRoute) {
        return '/login';
      }
      if (isAuthenticated && isAuthRoute) {
        // Home opens the household used last; it sends the person on to the
        // household list only if there is nothing to open.
        return '/home';
      }
      return null;
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/households',
        builder: (context, state) => const HouseholdListScreen(),
      ),
      GoRoute(
        path: '/households/create',
        builder: (context, state) => const CreateHouseholdScreen(),
      ),
      GoRoute(
        path: '/households/:id/settings',
        builder: (context, state) => const HouseholdSettingsScreen(),
      ),
      GoRoute(
        path: '/invitations',
        builder: (context, state) => const InvitationsScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/cabinets',
        builder: (context, state) => const CabinetListScreen(),
      ),
      GoRoute(
        path: '/cabinets/create',
        builder: (context, state) => const CabinetFormScreen(),
      ),
      GoRoute(
        path: '/cabinets/:id',
        builder: (context, state) => CabinetDetailScreen(
          cabinetId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/cabinets/:id/edit',
        builder: (context, state) => CabinetFormScreen(
          cabinetId: state.pathParameters['id'],
        ),
      ),
      GoRoute(
        path: '/boxes',
        builder: (context, state) => const BoxListScreen(),
      ),
      GoRoute(
        path: '/boxes/create',
        builder: (context, state) => BoxFormScreen(
          cabinetId: state.uri.queryParameters['cabinetId'],
          parentBoxId: state.uri.queryParameters['parentBoxId'],
        ),
      ),
      GoRoute(
        path: '/boxes/:id',
        builder: (context, state) => BoxDetailScreen(
          boxId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/boxes/:id/edit',
        builder: (context, state) => BoxFormScreen(
          boxId: state.pathParameters['id'],
        ),
      ),
      GoRoute(
        path: '/items',
        builder: (context, state) => const ItemListScreen(),
      ),
      GoRoute(
        path: '/items/create',
        builder: (context, state) => ItemFormScreen(
          cabinetId: state.uri.queryParameters['cabinetId'],
          boxId: state.uri.queryParameters['boxId'],
        ),
      ),
      GoRoute(
        path: '/items/:id',
        builder: (context, state) => ItemDetailScreen(
          itemId: state.pathParameters['id']!,
        ),
      ),
      GoRoute(
        path: '/items/:id/edit',
        builder: (context, state) => ItemFormScreen(
          itemId: state.pathParameters['id'],
        ),
      ),
      GoRoute(
        path: '/scan',
        builder: (context, state) => const ScanScreen(),
      ),
      GoRoute(
        path: '/search',
        builder: (context, state) => const SearchScreen(),
      ),
      GoRoute(
        path: '/removals',
        builder: (context, state) => const OutScreen(),
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const AppSettingsScreen(),
      ),
    ],
  );
}
