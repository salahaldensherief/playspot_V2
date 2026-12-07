import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/art_core/router/app_router.dart';
import 'package:playspot/art_core/router/router_keys.dart';
import 'package:playspot/features/auth/data/models/user_model.dart';
import 'package:playspot/features/auth/domain/repositories/auth_repository.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

void main() {
  final sl = GetIt.instance;

  setUp(() async {
    await sl.reset();
  });

  tearDown(() async {
    await sl.reset();
  });

  testWidgets(
    'A-10: null session on protected route (/checkout) redirects to sign-in',
    (tester) async {
      final authRepo = _MockAuthRepository();
      when(() => authRepo.getCurrentUser()).thenReturn(null);
      sl.registerSingleton<AuthRepository>(authRepo);

      final authStream = StreamController<AuthState>.broadcast();
      final appRouter = AppRouter(authStateStream: authStream.stream);

      final testRouter = GoRouter(
        initialLocation: RouterKeys.checkout,
        redirect: appRouter.evaluateRedirect,
        routes: [
          GoRoute(
            path: RouterKeys.signIn,
            name: RouterKeys.signIn,
            builder: (_, _) => const Scaffold(body: Text('SIGN_IN_SCREEN')),
          ),
          GoRoute(
            path: RouterKeys.checkout,
            name: RouterKeys.checkout,
            builder: (_, _) => const Scaffold(body: Text('CHECKOUT_SCREEN')),
          ),
        ],
      );

      await tester.pumpWidget(MaterialApp.router(routerConfig: testRouter));
      await tester.pumpAndSettle();

      expect(find.text('SIGN_IN_SCREEN'), findsOneWidget);
      expect(find.text('CHECKOUT_SCREEN'), findsNothing);

      appRouter.dispose();
      await authStream.close();
    },
  );

  testWidgets(
    'A-05 & A-10: signedOut event while on checkout clears session and lands on sign-in',
    (tester) async {
      final authRepo = _MockAuthRepository();
      UserModel? currentUser = const UserModel(
        id: 'user-1',
        email: 'player@example.com',
        phone: '01012345678',
      );
      when(() => authRepo.getCurrentUser()).thenAnswer((_) => currentUser);
      sl.registerSingleton<AuthRepository>(authRepo);

      final authStream = StreamController<AuthState>.broadcast();
      var sessionCleared = false;

      final appRouter = AppRouter(
        authStateStream: authStream.stream,
        onSessionEnded: () async {
          sessionCleared = true;
          currentUser = null;
        },
      );

      final testRouter = GoRouter(
        initialLocation: RouterKeys.checkout,
        redirect: appRouter.evaluateRedirect,
        routes: [
          GoRoute(
            path: RouterKeys.signIn,
            name: RouterKeys.signIn,
            builder: (_, _) => const Scaffold(body: Text('SIGN_IN_SCREEN')),
          ),
          GoRoute(
            path: RouterKeys.checkout,
            name: RouterKeys.checkout,
            builder: (_, _) => const Scaffold(body: Text('CHECKOUT_SCREEN')),
          ),
        ],
      );
      appRouter.attachTestRouter(testRouter);

      await tester.pumpWidget(MaterialApp.router(routerConfig: testRouter));
      await tester.pumpAndSettle();

      expect(find.text('CHECKOUT_SCREEN'), findsOneWidget);

      // Emit signedOut while on checkout
      authStream.add(const AuthState(AuthChangeEvent.signedOut, null));
      await tester.pumpAndSettle();

      expect(sessionCleared, isTrue);
      expect(find.text('SIGN_IN_SCREEN'), findsOneWidget);
      expect(find.text('CHECKOUT_SCREEN'), findsNothing);

      appRouter.dispose();
      await authStream.close();
    },
  );
}
