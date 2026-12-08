import 'dart:developer';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';

enum LocationFixStatus {
  unknown,
  ok,
  permissionDenied,
  permissionDeniedForever,
  serviceDisabled,
  staleOrInaccurate,
  unavailable,
}

class LocationFixResult {
  final Position? position;
  final LocationFixStatus status;

  const LocationFixResult({this.position, required this.status});

  bool get hasPosition => position != null;
}

abstract class LocationService {
  Future<Position?> getCurrentLocation();
  Future<LocationFixResult> getCurrentLocationWithStatus() async {
    final pos = await getCurrentLocation();
    return LocationFixResult(
      position: pos,
      status: pos != null
          ? LocationFixStatus.ok
          : LocationFixStatus.unavailable,
    );
  }

  Future<String?> getAddressFromLatLng(double lat, double lng);
  Future<bool> isLocationServiceEnabled();
  Future<LocationPermission> checkPermission();
  Future<LocationPermission> requestPermission();
  Future<bool> openAppSettings() => Geolocator.openAppSettings();
  Future<bool> openLocationSettings() => Geolocator.openLocationSettings();
}

class LocationServiceImpl implements LocationService {
  static const Duration defaultMaxFixAge = Duration(minutes: 10);
  static const double defaultMaxAccuracyMeters = 2000.0;

  final Future<LocationPermission> Function()? _checkPermissionFn;
  final Future<LocationPermission> Function()? _requestPermissionFn;
  final Future<bool> Function()? _isServiceEnabledFn;
  final Future<Position> Function()? _getCurrentPositionFn;
  final Future<Position?> Function()? _getLastKnownPositionFn;
  final Future<bool> Function()? _openAppSettingsFn;
  final Future<bool> Function()? _openLocationSettingsFn;
  final DateTime Function() _nowProvider;
  final Duration maxFixAge;
  final double maxAccuracyMeters;

  LocationServiceImpl({
    Future<LocationPermission> Function()? checkPermissionFn,
    Future<LocationPermission> Function()? requestPermissionFn,
    Future<bool> Function()? isServiceEnabledFn,
    Future<Position> Function()? getCurrentPositionFn,
    Future<Position?> Function()? getLastKnownPositionFn,
    Future<bool> Function()? openAppSettingsFn,
    Future<bool> Function()? openLocationSettingsFn,
    DateTime Function()? nowProvider,
    this.maxFixAge = defaultMaxFixAge,
    this.maxAccuracyMeters = defaultMaxAccuracyMeters,
  }) : _checkPermissionFn = checkPermissionFn,
       _requestPermissionFn = requestPermissionFn,
       _isServiceEnabledFn = isServiceEnabledFn,
       _getCurrentPositionFn = getCurrentPositionFn,
       _getLastKnownPositionFn = getLastKnownPositionFn,
       _openAppSettingsFn = openAppSettingsFn,
       _openLocationSettingsFn = openLocationSettingsFn,
       _nowProvider = nowProvider ?? DateTime.now;

  /// Validates that [position] is neither stale (> [maxAge] old) nor too
  /// coarse (accuracy > [maxAccuracyMeters] m).
  static bool isFreshAndAccurate(
    Position position, {
    DateTime? now,
    Duration maxAge = defaultMaxFixAge,
    double maxAccuracyMeters = defaultMaxAccuracyMeters,
  }) {
    final current = (now ?? DateTime.now()).toUtc();
    final fixTime = position.timestamp.toUtc();
    final age = current.difference(fixTime);
    if (age > maxAge || age < -const Duration(minutes: 5)) {
      return false;
    }
    if (position.accuracy.isNaN ||
        position.accuracy.isInfinite ||
        position.accuracy < 0 ||
        position.accuracy > maxAccuracyMeters) {
      return false;
    }
    return true;
  }

  Position? _acceptIfValid(Position? position) {
    if (position == null) return null;
    if (!isFreshAndAccurate(
      position,
      now: _nowProvider(),
      maxAge: maxFixAge,
      maxAccuracyMeters: maxAccuracyMeters,
    )) {
      log(
        "LOCATION_SERVICE: Rejected stale/inaccurate fix "
        "(timestamp=${position.timestamp.toIso8601String()}, accuracy=${position.accuracy}m)",
      );
      return null;
    }
    return position;
  }

  Future<Position?> _readLastKnownPosition() => _getLastKnownPositionFn != null
      ? _getLastKnownPositionFn()
      : Geolocator.getLastKnownPosition();

  @override
  Future<LocationFixResult> getCurrentLocationWithStatus() async {
    try {
      LocationPermission permission = await checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await requestPermission();
        if (permission == LocationPermission.denied) {
          log("LOCATION_SERVICE: Permission denied by user");
          return const LocationFixResult(
            status: LocationFixStatus.permissionDenied,
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        log("LOCATION_SERVICE: Permission denied forever");
        return const LocationFixResult(
          status: LocationFixStatus.permissionDeniedForever,
        );
      }

      final serviceEnabled = await isLocationServiceEnabled();
      if (!serviceEnabled) {
        log("LOCATION_SERVICE: GPS is disabled");
        final lastKnown = _acceptIfValid(await _readLastKnownPosition());
        if (lastKnown != null) {
          return LocationFixResult(
            position: lastKnown,
            status: LocationFixStatus.ok,
          );
        }
        return const LocationFixResult(
          status: LocationFixStatus.serviceDisabled,
        );
      }

      try {
        final raw = _getCurrentPositionFn != null
            ? await _getCurrentPositionFn()
            : await Geolocator.getCurrentPosition(
                locationSettings: const LocationSettings(
                  accuracy: LocationAccuracy.high,
                  timeLimit: Duration(seconds: 5),
                ),
              );
        final valid = _acceptIfValid(raw);
        if (valid != null) {
          return LocationFixResult(
            position: valid,
            status: LocationFixStatus.ok,
          );
        }
        return const LocationFixResult(
          status: LocationFixStatus.staleOrInaccurate,
        );
      } on Object catch (e) {
        log(
          "LOCATION_SERVICE: getCurrentPosition failed ($e), trying last known position",
        );
        final lastKnown = _acceptIfValid(await _readLastKnownPosition());
        if (lastKnown != null) {
          return LocationFixResult(
            position: lastKnown,
            status: LocationFixStatus.ok,
          );
        }
        return const LocationFixResult(
          status: LocationFixStatus.staleOrInaccurate,
        );
      }
    } on Object catch (e) {
      log("LOCATION_SERVICE_ERROR: $e");
      return const LocationFixResult(status: LocationFixStatus.unavailable);
    }
  }

  @override
  Future<Position?> getCurrentLocation() async {
    final result = await getCurrentLocationWithStatus();
    return result.position;
  }

  @override
  Future<String?> getAddressFromLatLng(double lat, double lng) async {
    try {
      // Timeout to prevent long waiting on bad networks
      final Geocoding geocoding = Geocoding();
      final List<Placemark> placemarks = await geocoding
          .placemarkFromCoordinates(lat, lng)
          .timeout(const Duration(seconds: 3));
      if (placemarks.isNotEmpty) {
        final Placemark place = placemarks[0];
        // Smart formatting: Priority to neighborhood then city
        final area =
            place.subLocality ?? place.locality ?? place.administrativeArea;
        final city = place.locality ?? place.administrativeArea;
        if (area != null && city != null && area != city) {
          return "$area, $city";
        }
        return area ?? city ?? "Unknown Location";
      }
      return null;
    } on Object {
      // Don't log full error for network-related geocoding issues
      log(
        "GEOCODING_INFO: Could not resolve address (Check network/Simulator)",
      );
      return null;
    }
  }

  @override
  Future<bool> isLocationServiceEnabled() => _isServiceEnabledFn != null
      ? _isServiceEnabledFn()
      : Geolocator.isLocationServiceEnabled();

  @override
  Future<LocationPermission> checkPermission() => _checkPermissionFn != null
      ? _checkPermissionFn()
      : Geolocator.checkPermission();

  @override
  Future<LocationPermission> requestPermission() => _requestPermissionFn != null
      ? _requestPermissionFn()
      : Geolocator.requestPermission();

  @override
  Future<bool> openAppSettings() => _openAppSettingsFn != null
      ? _openAppSettingsFn()
      : Geolocator.openAppSettings();

  @override
  Future<bool> openLocationSettings() => _openLocationSettingsFn != null
      ? _openLocationSettingsFn()
      : Geolocator.openLocationSettings();
}
