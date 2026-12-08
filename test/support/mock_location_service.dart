import 'package:mocktail/mocktail.dart';
import 'package:playspot/core/services/location_service.dart';

class MockLocationService extends Mock implements LocationService {
  @override
  Future<LocationFixResult> getCurrentLocationWithStatus() async {
    final pos = await getCurrentLocation();
    return LocationFixResult(
      position: pos,
      status: pos != null
          ? LocationFixStatus.ok
          : LocationFixStatus.unavailable,
    );
  }
}
