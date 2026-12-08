import 'package:geolocator/geolocator.dart';
import 'package:playspot/core/cache/preference_manager.dart';
import 'package:playspot/core/models/geo_coordinates.dart';
import 'package:playspot/core/services/location_service.dart';

class HomeLocationTracker {
  final PreferenceManager pref;
  GeoCoordinates? lastRequested;
  GeoCoordinates? _pendingCoordinates;
  Future<void> _writes = Future.value();
  int _saveToken = 0;
  HomeLocationTracker(this.pref);

  bool isValid(Position position) =>
      GeoCoordinates.fromPair(position.latitude, position.longitude) != null &&
      LocationServiceImpl.isFreshAndAccurate(position);

  GeoCoordinates? get coordinates {
    if (_pendingCoordinates != null) return _pendingCoordinates;
    try {
      final saved = pref.savedCoordinates();
      if (saved != null) return saved;
    } on Object catch (_) {}
    return GeoCoordinates.fromPair(pref.latitude(), pref.longitude());
  }

  bool hasMoved(Position position, {double thresholdKm = 0.5}) {
    final next = GeoCoordinates.fromPair(position.latitude, position.longitude);
    final last = lastRequested;
    if (next == null) return false;
    if (last == null) return true;
    return last.distanceInKilometersTo(next) > thresholdKm;
  }

  Future<bool> save(Position position) async {
    if (!isValid(position)) return false;
    final next = GeoCoordinates.fromPair(position.latitude, position.longitude);
    if (next == null) return false;
    final token = ++_saveToken;
    _pendingCoordinates = next;
    final write = _writes.then((_) async {
      await pref.saveCoordinates(next.latitude, next.longitude);
    });
    _writes = write.catchError((Object error) {});
    try {
      await write;
    } on Object catch (_) {
      return false;
    }
    if (token != _saveToken) return false;
    _pendingCoordinates = null;
    return true;
  }

  static Stream<Position> platformPositions() => Geolocator.getPositionStream(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.medium,
      distanceFilter: 500,
    ),
  );
}
