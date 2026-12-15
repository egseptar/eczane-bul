import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../models/place_model.dart';
import '../constants/api_constants.dart';

/// Türkiye geneli nöbetçi eczane verisi sunan REST API'larla iletişim kurar.
class DutyPharmacyService {
  DutyPharmacyService._();
  static final DutyPharmacyService _instance = DutyPharmacyService._();
  static DutyPharmacyService get instance => _instance;

  final http.Client _client = http.Client();

  // ─────────────────────────────────────────
  //  Ortak Giriş Noktası
  // ─────────────────────────────────────────

  /// [city] ve [district] parametreleriyle il/ilçeye göre nöbetçi eczaneleri
  /// çeker. Birden fazla kaynak denenir; ilk başarılı yanıt döner.
  Future<List<PlaceModel>> getDutyPharmacies({
    required String city,
    String district = '',
  }) async {
    if (!ApiConstants.configured || city.trim().isEmpty || district.trim().isEmpty) return [];
    final result = await _fetchFromNosyApi(city: city, district: district);
    if (result.isNotEmpty) return result;
    return _fetchFromCollectApi(city: city, district: district);
  }

  // ─────────────────────────────────────────
  //  NosyAPI Entegrasyonu
  //  Belge: https://nosyapi.com/docs/pharmacy
  // ─────────────────────────────────────────

  Future<List<PlaceModel>> _fetchFromNosyApi({
    required String city,
    String district = '',
  }) async {
    try {
      final uri = Uri.parse(ApiConstants.endpoint('nosy')).replace(
        queryParameters: {
          'city': city,
          if (district.isNotEmpty) 'district': district,
        },
      );

      final response = await _client
          .get(uri)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final results =
            (data['result'] ?? data['data'] ?? []) as List<dynamic>;
        return results
            .whereType<Map<String, dynamic>>()
            .map(_mapNosyToPlaceModel)
            .where((place) => place.hasCoordinates)
            .toList();
      }
    } catch (_) {
      // Sessizce geç, bir sonraki kaynağı dene
    }
    return [];
  }

  PlaceModel _mapNosyToPlaceModel(Map<String, dynamic> json) {
    final lat = _parseDouble(json['latitude'] ?? json['lat']);
    final lng = _parseDouble(json['longitude'] ?? json['long'] ?? json['lng']);
    final phoneStr = (json['phone'] ?? json['telefon'] ?? json['phone_number'] ?? json['tel'])?.toString().trim() ?? '';

    return PlaceModel(
      id: 'nosy_${json['id'] ?? json['eczaneId'] ?? _hashString('${json['name'] ?? json['pharmacyName']}-$lat-$lng')}',
      name: json['pharmacyName']?.toString() ?? json['name']?.toString() ?? json['eczaneAdi']?.toString() ?? 'Eczane',
      type: PlaceType.pharmacy,
      rating: _parseDouble(json['rating']) ?? 0.0,
      reviewsCount: (json['ratingCount'] as int?) ?? 0,
      distanceKm: 0.0,
      address: [
        json['address'] ?? json['adres'],
        json['district'] ?? json['ilce'],
        json['city'] ?? json['il'],
      ].whereType<String>().where((s) => s.isNotEmpty).join(', '),
      phone: phoneStr,
      isOpen: null,
      isOnDuty: true,
      branches: const [],
      tags: const ['Nöbetçi'],
      reviews: const [],
      latitude: lat ?? double.nan,
      longitude: lng ?? double.nan,
      workingHours: 'Nöbet saatlerini telefonla teyit edin',
      dutyEndTime: json['dutyEnd']?.toString() ?? json['nobetBitis']?.toString(),
    );
  }

  // ─────────────────────────────────────────
  //  CollectAPI Entegrasyonu
  //  Belge: https://collectapi.com/api/health
  // ─────────────────────────────────────────

  Future<List<PlaceModel>> _fetchFromCollectApi({
    required String city,
    String district = '',
  }) async {
    try {
      final queryParams = <String, String>{
        'il': city,
        'ilce': district,
      };

      final uri = Uri.parse(ApiConstants.endpoint('collect')).replace(
        queryParameters: queryParams,
      );

      final response = await _client.get(uri).timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        final results = (data['result'] ?? []) as List<dynamic>;

        return results
            .whereType<Map<String, dynamic>>()
            .map(_mapCollectToPlaceModel)
            .where((place) => place.hasCoordinates)
            .toList();
      }
    } catch (_) {
      // Sessizce geç
    }
    return [];
  }

  PlaceModel _mapCollectToPlaceModel(Map<String, dynamic> json) {
    double? lat = _parseDouble(json['latitude'] ?? json['lat']);
    double? lng = _parseDouble(json['longitude'] ?? json['lng'] ?? json['long']);

    // CollectAPI "loc" alanını ("lat,lng" formatında) ayrıştır
    if ((lat == null || lng == null) && json['loc'] != null) {
      final locStr = json['loc'].toString().trim();
      final parts = locStr.split(',');
      if (parts.length == 2) {
        lat = double.tryParse(parts[0].trim());
        lng = double.tryParse(parts[1].trim());
      }
    }

    final phoneStr = (json['phone'] ?? json['telefon'] ?? json['phone_number'] ?? json['tel'])?.toString().trim() ?? '';

    return PlaceModel(
      id: 'collect_${_hashString('${json['name'] ?? json['pharmacyName']}-$lat-$lng')}',
      name: json['name']?.toString() ?? 'Nöbetçi Eczane',
      type: PlaceType.pharmacy,
      rating: 0.0,
      reviewsCount: 0,
      distanceKm: 0.0,
      address: json['address']?.toString() ?? json['adres']?.toString() ?? '',
      phone: phoneStr,
      isOpen: null,
      isOnDuty: true,
      branches: const [],
      tags: const ['Nöbetçi'],
      reviews: const [],
      latitude: lat ?? double.nan,
      longitude: lng ?? double.nan,
      workingHours: 'Nöbet saatlerini telefonla teyit edin',
    );
  }

  // ─────────────────────────────────────────
  //  Yardımcı Fonksiyonlar
  // ─────────────────────────────────────────

  double? _parseDouble(dynamic value) {
    if (value == null) return null;
    if (value is double) return value;
    if (value is int) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  int _hashString(String s) {
    var hash = 0;
    for (var i = 0; i < s.length; i++) {
      hash = (hash * 31 + s.codeUnitAt(i)) & 0x7FFFFFFF;
    }
    return hash;
  }

  void dispose() => _client.close();
}
