import '../../models/place_model.dart';
import '../constants/api_constants.dart';
import 'location_service.dart';
import 'places_service.dart';
import 'duty_pharmacy_service.dart';

typedef District = ({String city, String district});

class DataService {
  DataService._();
  static final instance = DataService._();

  // Her kaynağın zaman aşımı bağımsızdır.
  static Future<List<PlaceModel>> loadSource(
    Future<List<PlaceModel>> Function() fetch, {
    Duration timeout = const Duration(seconds: 20),
  }) async {
    try {
      final places = await fetch().timeout(timeout);
      return places.where((p) => p.hasCoordinates).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<DataResult> loadAllData({
    District? area,
    bool dutyOnly = false,
  }) async {
    // İlçe sorgusu, adres çözümleme desteklenmeyen cihazlarda da çalışır.
    final manualDuty = area != null && dutyOnly
        ? loadSource(
            () => DutyPharmacyService.instance.getDutyPharmacies(
              city: area.city,
              district: area.district,
            ),
            timeout: const Duration(seconds: 22),
          )
        : null;
    Future<DataResult> withoutCenter() async {
      if (manualDuty == null) return const DataResult();
      final places = await manualDuty;
      return DataResult(
        pharmacies: places
            .map((p) => p.copyWith(distanceKm: double.nan))
            .toList(),
      );
    }

    final location = LocationService.instance;
    final double lat, lng;
    try {
      if (area == null) {
        final position = await location.getCurrentPosition();
        lat = position.latitude;
        lng = position.longitude;
      } else {
        final center = await location.districtCenter(area.city, area.district);
        lat = center.latitude;
        lng = center.longitude;
        final resolved = await location.getAddressFromCoordinates(lat, lng);
        if (!matchesDistrict(area, resolved)) return withoutCenter();
      }
    } catch (_) {
      return withoutCenter();
    }

    final nearby = PlacesService.instance;
    Future<List<PlaceModel>> pharmacies() async {
      if (!dutyOnly) {
        if (!ApiConstants.configured) return [];
        return nearby.getNearbyPharmacies(latitude: lat, longitude: lng);
      }
      if (!ApiConstants.configured) return [];
      if (manualDuty != null) return manualDuty;
      final address = await location.getAddressFromCoordinates(lat, lng);
      final city = address.city
          .replaceAll('Province', '')
          .replaceAll(' İli', '')
          .trim();
      final district = address.district.trim();
      if (city.isEmpty || district.isEmpty) return [];
      return DutyPharmacyService.instance.getDutyPharmacies(
        city: city,
        district: district,
      );
    }

    final results = await Future.wait([
      loadSource(pharmacies, timeout: const Duration(seconds: 30)),
      loadSource(() => _fetchHospitals(lat: lat, lng: lng)),
    ]);
    return DataResult(
      pharmacies: _calculateDistances(results[0], lat, lng),
      hospitals: _calculateDistances(results[1], lat, lng),
      userLat: lat,
      userLng: lng,
    );
  }

  static bool matchesDistrict(District area, AddressResult resolved) {
    const normalize = PlacesService.normalizeText;
    return !resolved.isUnknown &&
        normalize(
              resolved.city.replaceAll('Province', '').replaceAll(' İli', ''),
            ) ==
            normalize(area.city) &&
        normalize(resolved.district) == normalize(area.district);
  }

  Future<List<PlaceModel>> _fetchHospitals({
    required double lat,
    required double lng,
  }) async {
    if (!ApiConstants.configured) return [];
    return PlacesService.instance.getNearbyHospitals(
      latitude: lat,
      longitude: lng,
      radius: ApiConstants.maxSearchRadius,
    );
  }

  // ─────────────────────────────────────────
  //  Mesafe Hesaplama & Sıralama
  // ─────────────────────────────────────────

  List<PlaceModel> _calculateDistances(
    List<PlaceModel> places,
    double userLat,
    double userLng,
  ) {
    final updated = places.map((p) {
      final meters = LocationService.instance.distanceBetween(
        startLat: userLat,
        startLng: userLng,
        endLat: p.latitude,
        endLng: p.longitude,
      );
      return p.copyWith(distanceKm: meters / 1000);
    }).toList();

    updated.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return updated;
  }
}

class DataResult {
  final List<PlaceModel> pharmacies;
  final List<PlaceModel> hospitals;
  final double? userLat;
  final double? userLng;

  const DataResult({
    this.pharmacies = const [],
    this.hospitals = const [],
    this.userLat,
    this.userLng,
  });

  bool get hasCenter => userLat != null && userLng != null;
}
