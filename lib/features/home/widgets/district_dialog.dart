import 'package:flutter/material.dart';
import '../../../core/services/data_service.dart';

class DistrictDialog extends StatefulWidget {
  const DistrictDialog({super.key});

  @override
  State<DistrictDialog> createState() => _DistrictDialogState();
}

class _DistrictDialogState extends State<DistrictDialog> {
  String city = '', district = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Arama bölgesi'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          decoration: const InputDecoration(labelText: 'İl'),
          textInputAction: TextInputAction.next,
          onChanged: (value) => setState(() => city = value.trim()),
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: const InputDecoration(labelText: 'İlçe'),
          onChanged: (value) => setState(() => district = value.trim()),
        ),
        const SizedBox(height: 12),
        const Text(
          'Mesafeler ilçe merkezinden hesaplanır. Bu seçim 112 ekranında kullanılmaz.',
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Vazgeç'),
      ),
      FilledButton(
        onPressed: city.isEmpty || district.isEmpty
            ? null
            : () => Navigator.pop<District>(context, (
                city: city,
                district: district,
              )),
        child: const Text('Ara'),
      ),
    ],
  );
}
