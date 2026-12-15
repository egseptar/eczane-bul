import 'package:flutter/material.dart';
import '../../../models/place_model.dart';
import '../../common/widgets/appointment.dart';
import '../../common/widgets/glass_panel.dart';
import '../../common/widgets/health_icon.dart';

class PlaceCardWidget extends StatelessWidget {
  final PlaceModel place;
  final String? badgeText;
  final VoidCallback? onTap;
  const PlaceCardWidget({
    super.key,
    required this.place,
    this.badgeText,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final muted = theme.colorScheme.onSurfaceVariant;
    final accent = place.isOnDuty
        ? (dark ? const Color(0xffff9298) : const Color(0xffbc3446))
        : place.isPharmacy
        ? (dark ? const Color(0xff77ddca) : const Color(0xff006e62))
        : (dark ? const Color(0xff80caff) : const Color(0xff1265aa));
    final status = place.isOnDuty
        ? accent
        : place.isOpen == true
        ? (dark ? const Color(0xff69dfb3) : const Color(0xff007452))
        : muted;
    final appointment = Appointment.forPlace(place);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GlassPanel(
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: .11),
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: HealthIcon(
                          pharmacy: place.isPharmacy,
                          duty: place.isOnDuty,
                          color: accent,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              place.name,
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                letterSpacing: -.35,
                              ),
                            ),
                            if (place.address.isNotEmpty)
                              Text(
                                place.address,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 15, color: muted),
                              ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: muted, size: 20),
                    ],
                  ),
                  if (badgeText != null) Text(badgeText!),
                  if (place.branches.isNotEmpty)
                    Text(place.branches.take(2).join(' · ')),
                  const SizedBox(height: 12),
                  Divider(height: 1, color: muted.withValues(alpha: .13)),
                  Wrap(
                    spacing: 14,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Text(
                          place.statusLabel,
                          style: TextStyle(
                            color: status,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            letterSpacing: .45,
                          ),
                        ),
                      ),
                      if (place.distanceKm.isFinite)
                        Text(
                          place.distanceText,
                          style: TextStyle(color: muted, fontSize: 15),
                        ),
                      if (place.rating > 0)
                        Text(
                          '★ ${place.rating.toStringAsFixed(1)} (${place.reviewsCount})',
                          style: TextStyle(color: muted, fontSize: 12),
                        ),
                      if (appointment != null)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            foregroundColor: accent,
                            backgroundColor: accent.withValues(alpha: .09),
                          ),
                          onPressed: () => appointment.open(context),
                          icon: const Icon(Icons.open_in_new_rounded, size: 15),
                          label: Text(appointment.label),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
