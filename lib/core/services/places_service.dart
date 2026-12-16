import 'dart:convert';
import 'package:http/http.dart' as http;
import '../constants/api_constants.dart';
import '../../models/place_model.dart';
import '../../models/review_model.dart';

/// Google Places API ile iletişim kurar.
/// Nearby Search ve Place Details uç noktalarını kullanır.
class PlacesService {
  PlacesService._();

  static final PlacesService _instance = PlacesService._();
  static PlacesService get instance => _instance;

  final http.Client _client = http.Client();

  // ─────────────────────────────────────────
  //  Nearby Search — Yakındaki Yerler
  // ─────────────────────────────────────────

  /// Verilen koordinat etrafındaki eczaneleri getirir.
  Future<List<PlaceModel>> getNearbyPharmacies({
    required double latitude,
    required double longitude,
    int radius = ApiConstants.defaultSearchRadius,
  }) async {
    return _nearbySearch(
      latitude: latitude,
      longitude: longitude,
      radius: radius,
      type: 'pharmacy',
      placeType: PlaceType.pharmacy,
      keyword: 'eczane',
    );
  }

  /// Verilen koordinat etrafındaki tüm hastaneleri geniş yarıçap ile getirir.
  Future<List<PlaceModel>> getNearbyHospitals({
    required double latitude,
    required double longitude,
    int radius = ApiConstants.maxSearchRadius,
  }) async {
    return _nearbySearch(
      latitude: latitude,
      longitude: longitude,
      radius: radius,
      type: 'hospital',
      placeType: PlaceType.hospital,
    );
  }

  /// Tüm yakın sağlık tesislerini (eczane + hastane) birleştirir.
  Future<List<PlaceModel>> getNearbyHealthPlaces({
    required double latitude,
    required double longitude,
    int radius = ApiConstants.maxSearchRadius,
  }) async {
    final results = await Future.wait([
      getNearbyPharmacies(latitude: latitude, longitude: longitude, radius: radius),
      getNearbyHospitals(latitude: latitude, longitude: longitude, radius: radius),
    ]);

    final all = [...results[0], ...results[1]];
    // Mesafeye göre sırala
    all.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
    return all;
  }

  // ─────────────────────────────────────────
  //  Arama metni normalizasyonu
  // ─────────────────────────────────────────

  /// Türkçe karakter ve isim normalizasyonu
  static String normalizeText(String text) {
    return text
        .toLowerCase()
        .replaceAll('ı', 'i')
        .replaceAll('i̇', 'i')
        .replaceAll('ş', 's')
        .replaceAll('ğ', 'g')
        .replaceAll('ç', 'c')
        .replaceAll('ö', 'o')
        .replaceAll('ü', 'u')
        .replaceAll(' ', '')
        .replaceAll('-', '')
        .replaceAll('.', '');
  }

  //  Place Details — Yer Detayları
  // ─────────────────────────────────────────

  /// Belirli bir yer ID'si için detay bilgilerini getirir (telefon, saat, vb.)
  Future<PlaceDetails?> getPlaceDetails(String placeId) async {
    final uri = Uri.parse(ApiConstants.endpoint('details')).replace(
      queryParameters: {
        'place_id': placeId,
        'fields':
            'name,formatted_address,formatted_phone_number,opening_hours,rating,user_ratings_total,geometry,photos,types,website',
        'language': 'tr',
      },
    );

    try {
      final response = await _client.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        final data = json.decode(response.body) as Map<String, dynamic>;
        if (data['status'] == 'OK') {
          return PlaceDetails.fromJson(data['result'] as Map<String, dynamic>);
        }
      }
    } catch (e) {
      // Hata durumunda null döndür, çağıran taraf yönetir
    }
    return null;
  }

  // ─────────────────────────────────────────
  //  Private — Nearby Search
  // ─────────────────────────────────────────

  Future<List<PlaceModel>> _nearbySearch({
    required double latitude,
    required double longitude,
    required int radius,
    required String type,
    required PlaceType placeType,
    String? keyword,
  }) async {
    final allParsedPlaces = <PlaceModel>[];
    String? nextPageToken;
    int pageCount = 0;
    const maxPages = 3; // Maksimum 60 sonuç (3 sayfa * 20 sonuç)

    do {
      pageCount++;
      final params = <String, String>{
        'location': '$latitude,$longitude',
        'radius': '$radius',
        'type': type,
        'language': 'tr',
      };

      if (nextPageToken != null && nextPageToken.isNotEmpty) {
        params['pagetoken'] = nextPageToken;
      } else if (keyword != null && keyword.isNotEmpty) {
        params['keyword'] = keyword;
      }

      final uri = Uri.parse(ApiConstants.endpoint('nearby'))
          .replace(queryParameters: params);


      try {
        final response = await _client.get(uri).timeout(const Duration(seconds: 12));


        if (response.statusCode == 200) {
          final data = json.decode(response.body) as Map<String, dynamic>;
          final status = data['status'] as String? ?? 'UNKNOWN';

          if (status == 'OK' || status == 'ZERO_RESULTS') {
            final results = data['results'] as List<dynamic>? ?? [];

            for (var i = 0; i < results.length; i++) {
              try {
                final rawItem = results[i] as Map<String, dynamic>;
                final place = PlaceModel.fromJson(rawItem, placeType);
                if (!place.hasCoordinates) continue;
                if (!allParsedPlaces.any((p) => p.id == place.id)) {
                  allParsedPlaces.add(place);
                }
              } catch (_) {
                continue; // Tek bir bozuk kayıt listeyi engellemesin.
              }
            }

            // Sayfalandırma token kontrolü
            nextPageToken = data['next_page_token'] as String?;

            if (nextPageToken != null && nextPageToken.isNotEmpty && pageCount < maxPages) {
              await Future.delayed(const Duration(seconds: 2));
            } else {
              nextPageToken = null;
            }
          } else {
            nextPageToken = null;
          }
        } else {
          nextPageToken = null;
        }
      } catch (_) {
        nextPageToken = null;
      }
    } while (nextPageToken != null && nextPageToken.isNotEmpty && pageCount < maxPages);

    return allParsedPlaces;
  }

  // ─────────────────────────────────────────
  //  JSON → PlaceModel Dönüşümü
  // ─────────────────────────────────────────

  /// Hastane adına göre otomatik E-Randevu URL'si atar (MHRS ve Özel Markalar).
  static String? resolveAppointmentUrl(String name, PlaceType type) {
    if (type != PlaceType.hospital) return null;

    final normalizedName = name
        .toLowerCase()
        .replaceAll('ı', 'i')
        .replaceAll('i̇', 'i')
        .replaceAll('ş', 's')
        .replaceAll('ğ', 'g')
        .replaceAll('ç', 'c')
        .replaceAll('ö', 'o')
        .replaceAll('ü', 'u')
        .replaceAll(' ', '')
        .replaceAll('-', '')
        .replaceAll('.', '');

    String assignedUrl;

    // 1. BİRİNCİ ÖNCELİK - Mevcut Doğrudan Randevu Linkleri (DEĞİŞTİRİLMEZ)
    if (normalizedName.contains('acibadem')) {
      assignedUrl =
          'https://www.acibadem.com.tr/acibademonline/#/login?returnUrl=%2Fdashboard';
    } else if (normalizedName.contains('medicalpark') ||
        normalizedName.contains('vmmedical')) {
      assignedUrl =
          'https://www.medicalpark.com.tr/randevu-al/bilgi-dogrulama';
    } else if (normalizedName.contains('memorial')) {
      assignedUrl = 'https://www.memorial.com.tr/randevu-al';
    } else if (normalizedName.contains('medicana')) {
      assignedUrl = 'https://www.medicana.com.tr/online-randevu';
    } else if (normalizedName.contains('medipol')) {
      assignedUrl = 'https://online.medipol.com.tr/';
    } else if (RegExp(r'\bliv(?:\b|hospital)', caseSensitive:false).hasMatch(name)) {
      assignedUrl =
          'https://www.livhospital.com/randevu-al/bilgi-dogrulama';
    } else if (normalizedName.contains('florence') ||
        normalizedName.contains('florencenightingale') ||
        normalizedName.contains('nightingale')) {
      assignedUrl = 'https://www.florence.com.tr/online-randevu';
    } else if (normalizedName.contains('baskent')) {
      assignedUrl =
          'https://ankara.baskenthastaneleri.com/tr/online-islemler/randevu';
    } else if (RegExp(r'\bhisar(?:\b|hospital|intercontinental)',caseSensitive:false).hasMatch(name)) {
      assignedUrl =
          'https://hisarhospital.com/randevu-al/#/appointment';
    } else if (normalizedName.contains('anadolusaglik') ||
        (normalizedName.contains('anadolu') &&
            normalizedName.contains('saglik'))) {
      assignedUrl = 'https://www.anadolusaglik.org/doktorlar';
    } else if (normalizedName.contains('dunyagoz') ||
        (normalizedName.contains('dunya') &&
            normalizedName.contains('goz'))) {
      assignedUrl =
          'https://www.dunyagoz.com/tr/islemler/randevu?anaRandevu';
    }
    // 2. İKİNCİ ÖNCELİK - Yeni Eklenen Hastaneler ve Klinikler (Anasayfa Yönlendirmesi)
    else if (normalizedName.contains('lokmanhekim')) {
      assignedUrl = 'https://www.lokmanhekim.com.tr/';
    } else if (normalizedName.contains('bayindir')) {
      assignedUrl = 'https://www.bayindirhastanesi.com.tr/';
    } else if (normalizedName.contains('medstar')) {
      assignedUrl = 'https://www.medstar.com.tr/';
    } else if (normalizedName.contains('koru')) {
      assignedUrl = 'https://www.koruhastanesi.com/';
    } else if (normalizedName.contains('kolan')) {
      assignedUrl = 'https://www.kolanhastanesi.com.tr/';
    } else if (normalizedName.contains('erdem')) {
      assignedUrl = 'https://www.erdemhastahanesi.com.tr/';
    } else if (normalizedName.contains('doruk')) {
      assignedUrl = 'https://www.dorukhastanesi.com/';
    } else if (normalizedName.contains('tinaztepe')) {
      assignedUrl = 'https://tinaztepe.com/';
    } else if (normalizedName.contains('ekol')) {
      assignedUrl = 'https://www.ekolhastanesi.com/';
    } else if (normalizedName.contains('losante')) {
      assignedUrl = 'https://www.losante.com.tr/';
    } else if (normalizedName.contains('sanikonukoglu') ||
        normalizedName.contains('sanko')) {
      assignedUrl = 'https://www.sankotip.com/';
    } else if (normalizedName.contains('gurlife')) {
      assignedUrl = 'https://www.gurlife.com.tr/';
    } else if (normalizedName.contains('kocaelihastanesi')) {
      assignedUrl = 'https://www.kocaelihastanesi.com.tr/';
    } else if (normalizedName.contains('buyuksehir')) {
      assignedUrl = 'https://www.buyuksehirhastanesi.com/';
    } else if (normalizedName.contains('buyukanadolu')) {
      assignedUrl = 'https://www.buyukanadolu.com.tr/';
    } else if (normalizedName.contains('imperial')) {
      assignedUrl = 'https://www.imperialhastanesi.com/';
    } else if (normalizedName.contains('adatip')) {
      assignedUrl = 'https://www.adatiphastanesi.com/';
    } else if (normalizedName.contains('jimer')) {
      assignedUrl = 'https://www.jimer.com.tr/';
    } else if (normalizedName.contains('medar')) {
      assignedUrl = 'https://www.medarhastanesi.com.tr/';
    } else if (normalizedName.contains('venividi')) {
      assignedUrl = 'https://www.venividigoz.com/';
    } else if (normalizedName.contains('batigoz')) {
      assignedUrl = 'https://www.batigoz.com/';
    } else if (normalizedName.contains('kudretgoz')) {
      assignedUrl = 'https://www.kudretgoz.com.tr/';
    } else if (normalizedName.contains('gozvakfi')) {
      assignedUrl = 'https://www.gozvakfi.com/';
    } else if (normalizedName.contains('kaskaloglu')) {
      assignedUrl = 'https://www.kaskaloglu.com/';
    } else if (normalizedName.contains('retinagoz')) {
      assignedUrl = 'https://www.retinagoz.com/';
    } else if (normalizedName.contains('vizyongoz')) {
      assignedUrl = 'https://www.vizyongoz.com/';
    } else if (normalizedName.contains('antakyagoz')) {
      assignedUrl = 'https://www.antakyagoz.com.tr/';
    } else if (normalizedName.contains('hospitadent')) {
      assignedUrl = 'https://www.hospitadent.com/';
    } else if (normalizedName.contains('dentgroup')) {
      assignedUrl = 'https://www.dentgroup.com.tr/';
    } else if (normalizedName.contains('yeditepedis') ||
        normalizedName.contains('yeditepeuniversitesidis')) {
      assignedUrl = 'https://yeditepedishastanesi.com/';
    } else if (normalizedName.contains('okandis') ||
        normalizedName.contains('okanuniversitesidis')) {
      assignedUrl = 'https://okandishastanesi.com/';
    } else if (normalizedName.contains('dentakademi')) {
      assignedUrl = 'https://www.dentakademi.com.tr/';
    } else if (normalizedName.contains('dentaydin')) {
      assignedUrl = 'https://dentaydin.com/';
    } else if (normalizedName.contains('esnan')) {
      assignedUrl = 'https://www.esnan.com/';
    } else if (normalizedName.contains('oldcitydent')) {
      assignedUrl = 'https://www.oldcitydent.com/';
    } else if (normalizedName.contains('dentspan')) {
      assignedUrl = 'https://www.dentspan.com.tr/';
    }
    // 3. ÜÇÜNCÜ ÖNCELİK - Fallback (MHRS)
    else {
      assignedUrl = 'https://mhrs.gov.tr/';
    }

    return assignedUrl;
  }

  void dispose() {
    _client.close();
  }
}

// ─────────────────────────────────────────
//  PlaceDetails — Detaylı Yer Bilgisi
// ─────────────────────────────────────────

class PlaceDetails {
  final String name;
  final String address;
  final String phone;
  final String? website;
  final double? rating;
  final int? userRatingsTotal;
  final bool? isOpenNow;
  final List<String>? weekdayText;

  const PlaceDetails({
    required this.name,
    required this.address,
    required this.phone,
    this.website,
    this.rating,
    this.userRatingsTotal,
    this.isOpenNow,
    this.weekdayText,
  });

  factory PlaceDetails.fromJson(Map<String, dynamic> json) {
    final openingHours = json['opening_hours'] as Map<String, dynamic>?;
    final weekdays = openingHours?['weekday_text'] as List<dynamic>?;

    return PlaceDetails(
      name: json['name'] as String? ?? '',
      address: json['formatted_address'] as String? ?? '',
      phone: json['formatted_phone_number'] as String? ?? '',
      website: json['website'] as String?,
      rating: (json['rating'] as num?)?.toDouble(),
      userRatingsTotal: json['user_ratings_total'] as int?,
      isOpenNow: openingHours?['open_now'] as bool?,
      weekdayText: weekdays?.map((e) => e.toString()).toList(),
    );
  }

  /// PlaceDetails'ten tam PlaceModel oluşturur.
  PlaceModel toPlaceModel({
    required String id,
    required PlaceType type,
    required double latitude,
    required double longitude,
    double distanceKm = 0.0,
    List<ReviewModel> reviews = const [],
  }) {
    return PlaceModel(
      id: id,
      name: name,
      type: type,
      rating: rating ?? 0.0,
      reviewsCount: userRatingsTotal ?? 0,
      distanceKm: distanceKm,
      address: address,
      phone: phone,
      isOpen: isOpenNow,
      reviews: reviews,
      latitude: latitude,
      longitude: longitude,
      workingHours: weekdayText?.isNotEmpty == true
          ? weekdayText!.join('\n')
          : switch (isOpenNow) {
              true => 'Açık',
              false => 'Kapalı',
              null => null,
            },
    );
  }
}
