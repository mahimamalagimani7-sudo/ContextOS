import 'package:contextos/data/datasources/firebase_sync_service.dart';
import 'package:contextos/data/repositories/auth_repository_impl.dart';
import 'package:contextos/domain/entities/auth_user.dart';
import 'package:contextos/presentation/providers/di_providers.dart';
import 'package:contextos/presentation/screens/auth_screen.dart';
import 'package:contextos/presentation/viewmodels/auth_viewmodel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('AuthRepositoryImpl (Local Session & Accounts)', () {
    test('signs up, persists session, signs out, and signs back in', () async {
      final repo = AuthRepositoryImpl(firebaseSync: FirebaseSyncService());

      final created = await repo.signUp(
        fullName: 'Ada Lovelace',
        email: 'ada@contextos.dev',
        password: 'password123',
      );
      expect(created.displayName, 'Ada Lovelace');
      expect(created.email, 'ada@contextos.dev');
      expect(created.isGuest, isFalse);

      final restored = await repo.getCurrentUser();
      expect(restored?.email, 'ada@contextos.dev');

      await repo.signOut();
      expect(await repo.getCurrentUser(), isNull);

      final signedIn = await repo.signIn(
        email: 'ADA@contextos.dev',
        password: 'password123',
      );
      expect(signedIn.displayName, 'Ada Lovelace');
      expect(signedIn.uid, created.uid);
    });

    test('rejects wrong password and duplicate registrations', () async {
      final repo = AuthRepositoryImpl(firebaseSync: FirebaseSyncService());
      await repo.signUp(
        fullName: 'Alan Turing',
        email: 'alan@contextos.dev',
        password: 'secret99',
      );

      expect(
        () => repo.signUp(
          fullName: 'Alan T',
          email: 'alan@contextos.dev',
          password: 'secret99',
        ),
        throwsA(isA<AuthFailure>()),
      );

      expect(
        () => repo.signIn(
          email: 'alan@contextos.dev',
          password: 'wrong_password',
        ),
        throwsA(isA<AuthFailure>()),
      );
    });

    test('supports guest continuation', () async {
      final repo = AuthRepositoryImpl(firebaseSync: FirebaseSyncService());
      final guest = await repo.continueAsGuest();
      expect(guest.isGuest, isTrue);
      expect(guest.displayName, 'Guest User');
      expect((await repo.getCurrentUser())?.isGuest, isTrue);
    });
  });

  group('AuthScreen Widget', () {
    testWidgets('toggles between Log In and Sign Up and validates inputs',
        (tester) async {
      final repo = AuthRepositoryImpl(firebaseSync: FirebaseSyncService());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(
            home: AuthScreen(),
          ),
        ),
      );

      // Initially in Log In mode: no Full Name or Confirm Password fields
      expect(find.byKey(const Key('auth_name_field')), findsNothing);
      expect(find.byKey(const Key('auth_email_field')), findsOneWidget);
      expect(find.byKey(const Key('auth_password_field')), findsOneWidget);
      expect(
        find.byKey(const Key('auth_confirm_password_field')),
        findsNothing,
      );

      // Switch to Sign Up mode via inline link
      await tester.ensureVisible(find.byKey(const Key('auth_toggle_link')));
      await tester.tap(find.byKey(const Key('auth_toggle_link')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('auth_name_field')), findsOneWidget);
      expect(
        find.byKey(const Key('auth_confirm_password_field')),
        findsOneWidget,
      );
      expect(find.text('Create Account'), findsOneWidget);

      // Enter mismatched passwords and validate
      await tester.enterText(
        find.byKey(const Key('auth_name_field')),
        'Grace Hopper',
      );
      await tester.enterText(
        find.byKey(const Key('auth_email_field')),
        'grace@contextos.dev',
      );
      await tester.enterText(
        find.byKey(const Key('auth_password_field')),
        'pass1234',
      );
      await tester.enterText(
        find.byKey(const Key('auth_confirm_password_field')),
        'different',
      );

      await tester.ensureVisible(find.byKey(const Key('auth_submit_button')));
      await tester.tap(find.byKey(const Key('auth_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Passwords do not match'), findsOneWidget);

      // Fix confirm password and verify ViewModel authenticates user
      await tester.enterText(
        find.byKey(const Key('auth_confirm_password_field')),
        'pass1234',
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(AuthScreen)),
      );
      final ok = await container.read(authViewModelProvider.notifier).signUp(
            fullName: 'Grace Hopper',
            email: 'grace@contextos.dev',
            password: 'pass1234',
          );
      await tester.pumpAndSettle();

      expect(ok, isTrue);
      final authState = container.read(authViewModelProvider);
      expect(authState.isAuthenticated, isTrue);
      expect(authState.user?.displayName, 'Grace Hopper');
    });
  });
}
