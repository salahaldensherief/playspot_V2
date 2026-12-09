import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/art_core/app_strings.dart';
import 'package:playspot/art_core/theme/play_spot_theme.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/features/favorites/data/models/lounge_follow_preferences_model.dart';
import 'package:playspot/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:playspot/features/favorites/presentation/favorites_cubit.dart';
import 'package:playspot/features/favorites/presentation/lounge_notification_settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../support/local_translations_loader.dart';

class _MockFavoritesRepository extends Mock implements FavoritesRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const loungeId = 'lounge-1';

  late _MockFavoritesRepository repository;
  FavoritesCubit? cubit;

  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await EasyLocalization.ensureInitialized();
    registerFallbackValue(LoungeNotificationKind.offer);
  });

  setUp(() {
    repository = _MockFavoritesRepository();
    when(
      () => repository.getFavoriteIds(),
    ).thenAnswer((_) async => const Right([loungeId]));
    when(() => repository.getFollowPreferences(loungeId)).thenAnswer(
      (_) async => Right(LoungeFollowPreferences.defaultsFor(loungeId)),
    );
  });

  tearDown(() async => cubit?.close());

  Future<void> mount(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // Built here, not in setUp: the cubit loads favourites on construction, so
    // each test must install its stubs before it exists.
    final bloc = cubit = FavoritesCubit(repository);

    await tester.pumpWidget(
      EasyLocalization(
        supportedLocales: const [Locale('en'), Locale('ar')],
        path: 'assets/lang',
        startLocale: const Locale('en'),
        fallbackLocale: const Locale('en'),
        saveLocale: false,
        assetLoader: const LocalTranslationsLoader(),
        child: Builder(
          builder: (context) => ScreenUtilInit(
            designSize: const Size(390, 844),
            builder: (_, _) => MaterialApp(
              locale: context.locale,
              supportedLocales: context.supportedLocales,
              localizationsDelegates: context.localizationDelegates,
              theme: ThemeData.light().copyWith(
                extensions: const [PlaySpotColors.light],
              ),
              home: BlocProvider<FavoritesCubit>.value(
                value: bloc,
                child: const LoungeNotificationSettingsScreen(
                  loungeId: loungeId,
                  loungeName: 'Riyadh Lounge',
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows the master switch and all five types', (tester) async {
    await mount(tester);

    expect(find.text(AppStrings.notifyThisLounge.tr()), findsOneWidget);
    for (final label in [
      AppStrings.wishlistTypeLoungeOpen.tr(),
      AppStrings.wishlistTypeGoodSlot.tr(),
      AppStrings.wishlistTypeOffer.tr(),
      AppStrings.wishlistTypeTournament.tr(),
      AppStrings.wishlistTypeRoomTypeFree.tr(),
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    // Five types plus the master.
    expect(find.byType(Switch), findsNWidgets(6));
    // A fresh follow is all-on, so every switch starts on.
    for (final toggle in tester.widgetList<Switch>(find.byType(Switch))) {
      expect(toggle.value, isTrue);
    }
  });

  testWidgets('the frequency note is shown so the user knows the limits', (
    tester,
  ) async {
    await mount(tester);

    expect(find.text(AppStrings.wishlistFrequencyNote.tr()), findsOneWidget);
  });

  testWidgets('turning the master off keeps the types visible and unchanged', (
    tester,
  ) async {
    when(() => repository.setFollowMasterSwitch(loungeId, false)).thenAnswer(
      (_) async => Right(
        LoungeFollowPreferences.defaultsFor(
          loungeId,
        ).copyWith(notifyEnabled: false, isDefault: false),
      ),
    );
    await mount(tester);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();

    verify(() => repository.setFollowMasterSwitch(loungeId, false)).called(1);
    // Muting must not unfollow, so the types stay on screen.
    expect(find.text(AppStrings.wishlistTypeGoodSlot.tr()), findsOneWidget);
    expect(find.byType(Switch), findsNWidgets(6));
    // The master reads off, the five types still report what the user chose,
    // but none of them can be tapped while the lounge is muted.
    final toggles = tester.widgetList<Switch>(find.byType(Switch)).toList();
    expect(toggles.first.value, isFalse);
    for (final type in toggles.skip(1)) {
      expect(type.value, isTrue);
      expect(type.onChanged, isNull);
    }
  });

  testWidgets('tapping a type writes only that type', (tester) async {
    when(
      () => repository.setFollowType(
        loungeId,
        LoungeNotificationKind.tournament,
        false,
      ),
    ).thenAnswer(
      (_) async => Right(
        LoungeFollowPreferences.defaultsFor(
          loungeId,
        ).copyWith(tournament: false, isDefault: false),
      ),
    );
    await mount(tester);

    final tournament = find.ancestor(
      of: find.text(AppStrings.wishlistTypeTournament.tr()),
      matching: find.byType(Row),
    );
    await tester.tap(
      find.descendant(of: tournament.first, matching: find.byType(Switch)),
    );
    await tester.pumpAndSettle();

    verify(
      () => repository.setFollowType(
        loungeId,
        LoungeNotificationKind.tournament,
        false,
      ),
    ).called(1);
    verifyNever(() => repository.setFollowMasterSwitch(loungeId, any()));
    verifyNever(() => repository.removeFavorite(any()));
  });

  testWidgets(
    'an unfollowed lounge asks to follow instead of showing switches',
    (tester) async {
      when(
        () => repository.getFavoriteIds(),
      ).thenAnswer((_) async => const Right([]));
      await mount(tester);

      expect(find.byType(Switch), findsNothing);
      expect(
        find.text(AppStrings.wishlistFollowToNotifyTitle.tr()),
        findsOneWidget,
      );
      expect(find.text(AppStrings.wishlistFollowAction.tr()), findsOneWidget);
    },
  );

  testWidgets('a failed load offers a retry instead of an empty switch list', (
    tester,
  ) async {
    when(
      () => repository.getFollowPreferences(loungeId),
    ).thenAnswer((_) async => const Left(ServerFailure('offline')));
    await mount(tester);

    expect(find.byType(Switch), findsNothing);
    expect(find.text(AppStrings.favoritesLoadError.tr()), findsOneWidget);

    // The error is also surfaced as a toast; let its dismiss timer expire so the
    // test does not end with a pending timer.
    await tester.pump(const Duration(seconds: 6));
  });
}
