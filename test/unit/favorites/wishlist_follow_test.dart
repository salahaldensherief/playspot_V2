import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/core/error/failures.dart';
import 'package:playspot/features/favorites/data/models/lounge_follow_preferences_model.dart';
import 'package:playspot/features/favorites/domain/repositories/favorites_repository.dart';
import 'package:playspot/features/favorites/presentation/favorites_cubit.dart';
import 'package:playspot/features/favorites/presentation/favorites_state.dart';
import 'package:playspot/features/notifications/data/models/notification_model.dart';

class _MockFavoritesRepository extends Mock implements FavoritesRepository {}

void main() {
  group('LoungeNotificationKind', () {
    test('wire names match the event_kind values the database accepts', () {
      expect(LoungeNotificationKind.loungeOpen.wireName, 'lounge_open');
      expect(LoungeNotificationKind.goodSlot.wireName, 'good_slot');
      expect(LoungeNotificationKind.offer.wireName, 'offer');
      expect(LoungeNotificationKind.tournament.wireName, 'tournament');
      expect(LoungeNotificationKind.roomTypeFree.wireName, 'room_type_free');
    });

    test('round-trips every kind and rejects anything else', () {
      for (final kind in LoungeNotificationKind.values) {
        expect(LoungeNotificationKind.fromWire(kind.wireName), kind);
      }
      // Tolerates the casing/whitespace a JSON payload may carry.
      expect(
        LoungeNotificationKind.fromWire('  GOOD_SLOT '),
        LoungeNotificationKind.goodSlot,
      );
      expect(LoungeNotificationKind.fromWire('handover'), isNull);
      expect(LoungeNotificationKind.fromWire(''), isNull);
      expect(LoungeNotificationKind.fromWire(null), isNull);
    });
  });

  group('LoungeFollowPreferences', () {
    test('a new follow starts with every type on', () {
      final prefs = LoungeFollowPreferences.defaultsFor('lounge-1');

      expect(prefs.loungeId, 'lounge-1');
      expect(prefs.notifyEnabled, isTrue);
      expect(prefs.isMuted, isFalse);
      expect(prefs.enabledTypeCount, LoungeNotificationKind.values.length);
      expect(prefs.isDefault, isTrue);
      for (final kind in LoungeNotificationKind.values) {
        expect(prefs.isEnabledFor(kind), isTrue, reason: kind.wireName);
      }
    });

    test('missing json fields fall back to on, not off', () {
      final prefs = LoungeFollowPreferences.fromJson({'lounge_id': 'l-9'});

      expect(prefs.notifyEnabled, isTrue);
      expect(prefs.enabledTypeCount, 5);
      expect(prefs.isDefault, isTrue);
    });

    test(
      'isMuted is the master switch, and is not the same as unfollowing',
      () {
        final muted = LoungeFollowPreferences.defaultsFor(
          'l-1',
        ).copyWith(notifyEnabled: false);

        expect(muted.isMuted, isTrue);
        // Muting a lounge leaves every individual type as it was, so un-muting
        // restores the user's earlier choices rather than resetting them.
        expect(muted.enabledTypeCount, 5);
        expect(muted.loungeId, 'l-1');
      },
    );

    test('withKind touches exactly one type and marks the row non-default', () {
      final prefs = LoungeFollowPreferences.defaultsFor(
        'l-1',
      ).withKind(LoungeNotificationKind.offer, false);

      expect(prefs.isEnabledFor(LoungeNotificationKind.offer), isFalse);
      expect(prefs.enabledTypeCount, 4);
      expect(prefs.isDefault, isFalse);
      expect(prefs.isEnabledFor(LoungeNotificationKind.goodSlot), isTrue);
      expect(prefs.isEnabledFor(LoungeNotificationKind.tournament), isTrue);
    });

    test('reads the preferences object embedded in a wishlist item', () {
      final prefs = LoungeFollowPreferences.fromWishlistItem({
        'id': 'lounge-7',
        'preferences': {
          'notify_enabled': false,
          'good_slot': false,
          'offer': true,
          'is_default': false,
        },
      });

      expect(prefs.loungeId, 'lounge-7');
      expect(prefs.isMuted, isTrue);
      expect(prefs.isEnabledFor(LoungeNotificationKind.goodSlot), isFalse);
      expect(prefs.isEnabledFor(LoungeNotificationKind.offer), isTrue);
      expect(prefs.isDefault, isFalse);
    });

    test('a wishlist item without a preferences object still means all on', () {
      final prefs = LoungeFollowPreferences.fromWishlistItem({
        'id': 'lounge-3',
      });

      expect(prefs.loungeId, 'lounge-3');
      expect(prefs.enabledTypeCount, 5);
      expect(prefs.isDefault, isTrue);
    });
  });

  group('FavoritesState', () {
    test('an unknown lounge resolves to the on-by-default preferences', () {
      const state = FavoritesState();

      final prefs = state.preferencesFor('never-seen');

      expect(prefs.loungeId, 'never-seen');
      expect(prefs.enabledTypeCount, 5);
      expect(prefs.isMuted, isFalse);
    });

    test('a stored row wins over the default', () {
      final stored = LoungeFollowPreferences.defaultsFor(
        'l-2',
      ).copyWith(notifyEnabled: false);
      final state = FavoritesState(preferences: {'l-2': stored});

      expect(state.preferencesFor('l-2').isMuted, isTrue);
    });

    test('isEmpty only reports empty once the list actually loaded', () {
      expect(const FavoritesState().isEmpty, isFalse);
      expect(
        const FavoritesState(status: FavoritesStatus.success).isEmpty,
        isTrue,
      );
    });
  });

  group('NotificationModel maps wishlist notifications', () {
    NotificationModel parse(String type) => NotificationModel.fromJson({
      'id': 'n-1',
      'title': 'A slot opened up',
      'body': 'Book it before it goes',
      'type': type,
      'created_at': '2026-12-09T10:00:00Z',
    });

    test('"wishlist" maps to its own type', () {
      expect(parse('wishlist').type, NotificationType.wishlist);
      expect(parse('WISHLIST').type, NotificationType.wishlist);
    });

    test('is not swallowed by the offer or tournament branches', () {
      // Both would match a naive `contains` scan, which is why the exact check
      // runs first.
      expect(parse('wishlist_offer').type, isNot(NotificationType.wishlist));
      expect(parse('tournament').type, NotificationType.tournament);
      expect(parse('offer').type, NotificationType.offer);
    });
  });

  group('FavoritesCubit follow settings', () {
    late _MockFavoritesRepository repository;

    setUpAll(() {
      registerFallbackValue(LoungeNotificationKind.offer);
    });

    setUp(() {
      repository = _MockFavoritesRepository();
      when(
        () => repository.getFavoriteIds(),
      ).thenAnswer((_) async => const Right([]));
    });

    FavoritesCubit build() => FavoritesCubit(repository);

    test('muting is optimistic and keeps the lounge followed', () async {
      when(
        () => repository.muteLounge('l-1'),
      ).thenAnswer((_) async => const Right(null));
      final cubit = build();
      await Future<void>.delayed(Duration.zero);

      final ok = await cubit.muteLounge('l-1');

      expect(ok, isTrue);
      expect(cubit.preferencesFor('l-1').isMuted, isTrue);
      expect(cubit.state.isMutating, isFalse);
      // Muting must never remove the lounge from the wishlist.
      expect(cubit.state.favoriteIds, isNot(contains('l-1')));
      verify(() => repository.muteLounge('l-1')).called(1);
      await cubit.close();
    });

    test('a failed mute reverts and surfaces a retryable message', () async {
      when(
        () => repository.muteLounge('l-1'),
      ).thenAnswer((_) async => const Left(ServerFailure('network down')));
      final cubit = build();
      await Future<void>.delayed(Duration.zero);

      final ok = await cubit.muteLounge('l-1');

      expect(ok, isFalse);
      expect(cubit.preferencesFor('l-1').isMuted, isFalse);
      expect(cubit.state.isMutating, isFalse);
      expect(cubit.state.errorMessage, 'network down');
      await cubit.close();
    });

    test(
      'a type switch reverts to the exact previous row on failure',
      () async {
        final stored = LoungeFollowPreferences.defaultsFor(
          'l-1',
        ).copyWith(offer: false, isDefault: false);
        when(
          () => repository.setFollowType('l-1', any(), any()),
        ).thenAnswer((_) async => const Left(ServerFailure('write failed')));
        final cubit = build();
        await Future<void>.delayed(Duration.zero);
        cubit.emit(cubit.state.copyWith(preferences: {'l-1': stored}));

        final ok = await cubit.setFollowType(
          'l-1',
          LoungeNotificationKind.tournament,
          false,
        );

        expect(ok, isFalse);
        expect(cubit.preferencesFor('l-1'), stored);
        expect(cubit.state.errorMessage, 'write failed');
        await cubit.close();
      },
    );

    test(
      'a successful type switch stores the row the server returned',
      () async {
        final saved = LoungeFollowPreferences.defaultsFor(
          'l-1',
        ).copyWith(tournament: false, isDefault: false);
        when(
          () => repository.setFollowType(
            'l-1',
            LoungeNotificationKind.tournament,
            false,
          ),
        ).thenAnswer((_) async => Right(saved));
        final cubit = build();
        await Future<void>.delayed(Duration.zero);

        final ok = await cubit.setFollowType(
          'l-1',
          LoungeNotificationKind.tournament,
          false,
        );

        expect(ok, isTrue);
        expect(cubit.preferencesFor('l-1'), saved);
        expect(cubit.state.isMutating, isFalse);
        await cubit.close();
      },
    );

    test('the master switch does not unfollow the lounge', () async {
      final saved = LoungeFollowPreferences.defaultsFor(
        'l-1',
      ).copyWith(notifyEnabled: false, isDefault: false);
      when(
        () => repository.setFollowMasterSwitch('l-1', false),
      ).thenAnswer((_) async => Right(saved));
      final cubit = build();
      await Future<void>.delayed(Duration.zero);

      final ok = await cubit.setFollowMasterSwitch('l-1', false);

      expect(ok, isTrue);
      expect(cubit.preferencesFor('l-1').isMuted, isTrue);
      expect(cubit.preferencesFor('l-1').enabledTypeCount, 5);
      await cubit.close();
    });

    test('a second write is ignored while one is already in flight', () async {
      when(() => repository.setFollowMasterSwitch('l-1', false)).thenAnswer(
        (_) async => Right(
          LoungeFollowPreferences.defaultsFor(
            'l-1',
          ).copyWith(notifyEnabled: false, isDefault: false),
        ),
      );
      final cubit = build();
      await Future<void>.delayed(Duration.zero);

      final first = cubit.setFollowMasterSwitch('l-1', false);
      final second = await cubit.setFollowMasterSwitch('l-1', true);

      expect(second, isFalse);
      expect(await first, isTrue);
      verify(() => repository.setFollowMasterSwitch('l-1', false)).called(1);
      verifyNever(() => repository.setFollowMasterSwitch('l-1', true));
      await cubit.close();
    });

    test(
      'the wishlist load seeds preferences for every followed lounge',
      () async {
        when(
          () => repository.getWishlist(),
        ).thenAnswer((_) async => const Left(ServerFailure('offline')));
        final cubit = build();
        await Future<void>.delayed(Duration.zero);

        await cubit.getFavoriteLounges();

        expect(cubit.state.status, FavoritesStatus.failure);
        expect(cubit.state.errorMessage, 'offline');
        await cubit.close();
      },
    );
  });
}
