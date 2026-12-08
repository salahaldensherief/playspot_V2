import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:playspot/core/cache/caching_key.dart';
import 'package:playspot/core/datasources/local/app_cache_local_data_source.dart';
import 'package:playspot/features/home/data/models/category_model.dart';
import 'package:playspot/features/home/data/models/lounge_model.dart';
import 'package:playspot/features/lounge_details/data/models/extra_model.dart';
import 'package:playspot/features/my_bookings/data/models/booking_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _MockSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SharedPreferences prefs;
  late _MockSecureStorage secureStorage;
  late Map<String, String> secureMap;
  late DateTime currentTime;
  late AppCacheLocalDataSource localDataSource;
  late bool mediaCleared;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    secureStorage = _MockSecureStorage();
    secureMap = {};
    mediaCleared = false;
    currentTime = DateTime(2026, 12, 7, 12, 0, 0);

    when(
      () => secureStorage.write(
        key: any(named: 'key'),
        value: any(named: 'value'),
      ),
    ).thenAnswer((inv) async {
      final key = inv.namedArguments[#key] as String;
      final value = inv.namedArguments[#value] as String?;
      if (value == null) {
        secureMap.remove(key);
      } else {
        secureMap[key] = value;
      }
    });
    when(() => secureStorage.read(key: any(named: 'key'))).thenAnswer((
      inv,
    ) async {
      final key = inv.namedArguments[#key] as String;
      return secureMap[key];
    });
    when(() => secureStorage.delete(key: any(named: 'key'))).thenAnswer((
      inv,
    ) async {
      final key = inv.namedArguments[#key] as String;
      secureMap.remove(key);
    });

    localDataSource = AppCacheLocalDataSourceImpl(
      prefs: prefs,
      secureStorage: secureStorage,
      now: () => currentTime,
      clearMediaCaches: () async {
        mediaCleared = true;
      },
    );
  });

  group('AppCacheLocalDataSource Cache-First, TTL & Secure Personal Cache Tests', () {
    const testLounge = LoungeModel(
      id: 'lounge_123',
      name: 'Test Lounge',
      imageUrl: 'http://test.com/image.png',
      rating: 4.8,
      distance: 2.5,
      pricePerHour: 150.0,
      isOpen: true,
      openingTime: '10:00',
      closingTime: '02:00',
    );

    const testExtra = ExtraModel(
      id: 'extra_1',
      name: 'Coffee',
      price: 30.0,
      category: 'Drinks',
    );

    const testCategory = CategoryModel(
      id: 'cat_1',
      nameAr: 'بلايستيشن',
      nameEn: 'PlayStation',
      iconKey: 'videogame_asset',
    );

    final testBooking = BookingModel.fromJson({
      'id': 'bk_1',
      'lounge_id': 'lounge_123',
      'lounge_name': 'Test Lounge',
      'lounge_location': 'Cairo',
      'room_id': 'room_1',
      'room_name': 'VIP 1',
      'screen_size': '65 inch',
      'controllers_count': 2,
      'date': '2026-12-07',
      'start_time': '18:00',
      'end_time': '19:00',
      'total_price': 150,
      'status': 'upcoming',
      'payment_status': 'unpaid',
    });

    test('caches and retrieves Lounge Profile correctly', () async {
      expect(localDataSource.getCachedLoungeProfile('lounge_123'), null);

      await localDataSource.cacheLoungeProfile('lounge_123', testLounge);

      final cached = localDataSource.getCachedLoungeProfile('lounge_123');
      expect(cached, isNotNull);
      expect(cached?.id, 'lounge_123');
      expect(cached?.name, 'Test Lounge');
      expect(cached?.rating, 4.8);
    });

    test('Q-09: expired catalog cache is NOT served and is purged', () async {
      await localDataSource.cacheLoungeMenu('lounge_123', [testExtra]);
      expect(localDataSource.getCachedLoungeMenu('lounge_123'), isNotNull);

      // Advance past loungeMenuTtl (5 minutes)
      currentTime = currentTime.add(const Duration(minutes: 6));
      expect(localDataSource.getCachedLoungeMenu('lounge_123'), isNull);
    });

    test(
      'Q-09: personal bookings are stored in secure storage (never plaintext SharedPreferences) and expire after TTL',
      () async {
        await localDataSource.cacheMyBookings([testBooking]);

        // Plaintext SharedPreferences must NOT contain personal booking cache
        expect(prefs.getString(CachingKey.myBookingsCache), isNull);
        expect(secureMap[CachingKey.myBookingsCache], isNotNull);
        expect(localDataSource.getCachedMyBookings()?.length, 1);

        // Expired personal booking cache is not served
        currentTime = currentTime.add(const Duration(minutes: 6));
        expect(localDataSource.getCachedMyBookings(), isNull);
      },
    );

    test(
      'Q-09: hydratePersonalCache restores non-expired encrypted bookings on cold start',
      () async {
        await localDataSource.cacheMyBookings([testBooking]);

        // Simulate cold start with a fresh instance reading the same secure storage
        final coldStartCache = AppCacheLocalDataSourceImpl(
          prefs: prefs,
          secureStorage: secureStorage,
          now: () => currentTime,
        );
        expect(coldStartCache.getCachedMyBookings(), isNull);
        await coldStartCache.hydratePersonalCache();
        expect(coldStartCache.getCachedMyBookings()?.length, 1);
        expect(coldStartCache.getCachedMyBookings()?.first.id, 'bk_1');
      },
    );

    test('invalidates Lounge Profile on mutation', () async {
      await localDataSource.cacheLoungeProfile('lounge_123', testLounge);
      expect(localDataSource.getCachedLoungeProfile('lounge_123'), isNotNull);

      await localDataSource.invalidateLoungeProfile('lounge_123');
      expect(localDataSource.getCachedLoungeProfile('lounge_123'), null);
    });

    test('caches and retrieves Categories correctly', () async {
      await localDataSource.cacheCategories([testCategory]);

      final cachedCats = localDataSource.getCachedCategories();
      expect(cachedCats, isNotNull);
      expect(cachedCats?.length, 1);
      expect(cachedCats?.first.nameEn, 'PlayStation');
    });

    test(
      'Q-09: clearAllCache removes catalog, secure personal bookings, and media caches on logout',
      () async {
        await localDataSource.cacheLoungeProfile('lounge_123', testLounge);
        await localDataSource.cacheLoungeMenu('lounge_123', [testExtra]);
        await localDataSource.cacheCategories([testCategory]);
        await localDataSource.cacheMyBookings([testBooking]);

        await localDataSource.clearAllCache();

        expect(localDataSource.getCachedLoungeProfile('lounge_123'), null);
        expect(localDataSource.getCachedLoungeMenu('lounge_123'), null);
        expect(localDataSource.getCachedCategories(), null);
        expect(localDataSource.getCachedMyBookings(), null);
        expect(secureMap[CachingKey.myBookingsCache], isNull);
        expect(mediaCleared, isTrue);
      },
    );
  });
}
