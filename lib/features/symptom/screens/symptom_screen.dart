import 'package:flutter/material.dart';
import '../../../core/services/places_service.dart';
import '../guide.dart';

enum GuideAction { emergency, nearby }

class SymptomScreen extends StatefulWidget {
  const SymptomScreen({super.key});

  @override
  State<SymptomScreen> createState() => _SymptomScreenState();
}

class _SymptomScreenState extends State<SymptomScreen> {
  GuideEntry? selected;
  String search = '';
  final controller = TextEditingController();

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = selected;
    final theme = Theme.of(context);
    final normalize = PlacesService.normalizeText;
    final matches = guide
        .where(
          (entry) => normalize(
            '${entry.title} ${entry.branch ?? "112"}',
          ).contains(normalize(search)),
        )
        .toList();
    final danger = theme.brightness == Brightness.dark
        ? const Color(0xffffa3aa)
        : const Color(0xffad2039);
    void emergency() => Navigator.pop(context, GuideAction.emergency);
    return Scaffold(
      appBar: AppBar(
        leading: item == null
            ? const CloseButton()
            : BackButton(onPressed: () => setState(() => selected = null)),
        title: const Text('Şikâyet rehberi'),
        actions: [
          TextButton.icon(
            onPressed: emergency,
            icon: const Icon(Icons.call_outlined, size: 18),
            label: const Text('112'),
            style: TextButton.styleFrom(foregroundColor: danger),
          ),
        ],
      ),
      body: SafeArea(
        child: item != null
            ? ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  Text(item.title, style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 20),
                  if (item.urgent) ...[
                    Text(
                      'Acil yardım gerekebilir',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: danger,
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text(
                      'Bu durum şu anda yaşanıyorsa hastane veya randevu arayarak zaman kaybetmeyin. Hemen 112’yi arayın.',
                    ),
                    const SizedBox(height: 24),
                    FilledButton.icon(
                      onPressed: emergency,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xffb5223b),
                        foregroundColor: Colors.white,
                      ),
                      icon: const Icon(Icons.call_outlined),
                      label: const Text('112 arama ekranına geç'),
                    ),
                  ] else ...[
                    const Text('Acil olmayan durumlarda görüşülebilecek bölüm'),
                    Text(
                      item.branch!,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Bu bilgi geneldir. Tanı ve aciliyet değerlendirmesi için bir sağlık uzmanına başvurun. Ani veya şiddetli belirtilerde 112’yi arayın.',
                    ),
                    const Divider(height: 40),
                    const Text(
                      'Yakındaki tüm hastaneler mesafeye göre listelenir. Bölümün bulunduğunu ve hizmet saatlerini kurumdan teyit edin.',
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () =>
                          Navigator.pop(context, GuideAction.nearby),
                      child: const Text('Yakındaki tüm hastaneleri gör'),
                    ),
                  ],
                ],
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
                    child: TextField(
                      controller: controller,
                      onChanged: (value) => setState(() => search = value),
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Şikâyet veya bölüm ara',
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      key: ValueKey(search),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      children: [
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text(
                            'Bu rehber tanı koymaz. Acil durumda 112’yi arayın.',
                          ),
                        ),
                        if (matches.isEmpty)
                          const ListTile(
                            title: Text('Eşleşme bulunamadı'),
                            subtitle: Text('Farklı bir sözcük deneyin.'),
                          ),
                        for (final urgent in [true, false])
                          if (matches.any(
                            (entry) => entry.urgent == urgent,
                          )) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                              child: Text(
                                urgent
                                    ? 'Acil yardım gerektirebilir'
                                    : 'Acil olmayan başvurular',
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: urgent ? danger : null,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            for (final entry in matches.where(
                              (entry) => entry.urgent == urgent,
                            ))
                              ListTile(
                                title: Text(entry.title),
                                leading: Icon(
                                  urgent
                                      ? Icons.emergency_outlined
                                      : Icons.medical_services_outlined,
                                  color: urgent ? danger : null,
                                ),
                                trailing: const Icon(Icons.chevron_right),
                                onTap: () {
                                  FocusScope.of(context).unfocus();
                                  setState(() => selected = entry);
                                },
                              ),
                          ],
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
