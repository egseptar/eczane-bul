import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../models/place_model.dart';
import '../../../core/services/places_service.dart';

class Appointment {
  final Uri uri;
  final String label;
  const Appointment._(this.uri, this.label);

  static Appointment? forPlace(PlaceModel place) {
    if (!place.isHospital) return null;
    // Sadece uygulamanın kurum listesindeki adresleri aç.
    final url = PlacesService.resolveAppointmentUrl(place.name, place.type);
    final uri = Uri.tryParse(url ?? '');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return null;
    final direct =
        uri.path.contains('randevu') ||
        uri.host == 'online.medipol.com.tr' ||
        uri.path.startsWith('/acibademonline/');
    return Appointment._(
      uri,
      uri.host == 'mhrs.gov.tr'
          ? 'MHRS'
          : direct
          ? 'Randevu al'
          : 'Kurum sitesi',
    );
  }

  Future<void> open(BuildContext context) async {
    try {
      if (await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
        webOnlyWindowName: '_blank',
      )) {
        return;
      }
    } catch (_) {
      // Platform tarayıcıyı açamıyorsa kullanıcıya hedefi bildir.
    }
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('${uri.host} açılamadı.')));
    }
  }
}
