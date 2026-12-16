import 'dart:async';
import 'package:eczane_bul/core/services/data_service.dart';
import 'package:eczane_bul/core/services/location_service.dart';
import 'package:eczane_bul/core/services/places_service.dart';
import 'package:eczane_bul/models/place_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Saat listesi yokken açık, kapalı ve bilinmeyen durumlar korunur', () {
    for (final entry in const <bool?, String?>{
      true: 'Açık',
      false: 'Kapalı',
      null: null,
    }.entries) {
      final details = PlaceDetails(
        name: 'Test', address: '', phone: '', isOpenNow: entry.key,
      );
      final place = details.toPlaceModel(
        id: 'test', type: PlaceType.pharmacy, latitude: 39, longitude: 32,
      );
      expect(place.isOpen, entry.key);
      expect(place.workingHours, entry.value);
    }
  });

  test('Açık eczane nöbetçi veya 24 saat açık sayılmaz', () {
    final place = PlaceModel.fromJson({
      'opening_hours': {'open_now': true},
    }, PlaceType.pharmacy);
    expect(place.isOnDuty, isFalse);
    expect(place.statusLabel, 'AÇIK');
    expect(place.workingHours, 'Açık');
  });

  test('Eksik saat, branş, acil ve konum bilgisi üretilmez', () {
    final hospital = PlaceModel.fromJson({
      'types': ['hospital'],
    }, PlaceType.hospital);
    expect(hospital.statusLabel, 'BİLGİ YOK');
    expect(hospital.branches, isEmpty);
    expect(hospital.emergencyTags, isEmpty);
    expect(hospital.hasCoordinates, isFalse);
    expect(const DataResult().hasCenter, isFalse);
  });

  test('İlçe doğrulaması aynı adlı farklı ili kabul etmez', () {
    const address = AddressResult(
      shortAddress: '',
      fullAddress: '',
      city: 'İstanbul',
      district: 'Kadıköy',
    );
    expect(
      DataService.matchesDistrict((
        city: 'Istanbul',
        district: 'Kadikoy',
      ), address),
      isTrue,
    );
    expect(
      DataService.matchesDistrict((
        city: 'Ankara',
        district: 'Kadıköy',
      ), address),
      isFalse,
    );
  });

  test(
    'Zaman aşımı diğer sonucu silmez ve hatalı koordinat gösterilmez',
    () async {
      final valid = PlaceModel.fromJson({
        'lat': 39.9,
        'lng': 32.8,
      }, PlaceType.pharmacy);
      final sources = await Future.wait([
        DataService.loadSource(
          () => Completer<List<PlaceModel>>().future,
          timeout: const Duration(milliseconds: 5),
        ),
        DataService.loadSource(
          () async => [valid, valid.copyWith(latitude: 100)],
        ),
        DataService.loadSource(() async => throw StateError('offline')),
      ]);
      expect(sources[0], isEmpty);
      expect(sources[1], [valid]);
      expect(sources[2], isEmpty);
    },
  );
}
