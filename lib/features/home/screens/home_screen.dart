import '../../../core/services/preference_service.dart';
import '../../symptom/screens/symptom_screen.dart';
import '../widgets/district_dialog.dart';
import '../../../core/constants/api_constants.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter/cupertino.dart' show CupertinoSlidingSegmentedControl;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shimmer/shimmer.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../common/widgets/glass_panel.dart';
import '../../common/widgets/health_icon.dart';
import '../../../core/services/data_service.dart';
import '../../../core/services/places_service.dart';
import '../../../models/place_model.dart';
import '../widgets/emergency_bottom_sheet.dart';
import '../widgets/map_widget.dart';
import '../widgets/place_card_widget.dart';
import '../widgets/search_bar_widget.dart';
import '../../detail/screens/detail_screen.dart';
import '../../map/screens/full_screen_map_screen.dart';
import '../../common/widgets/ad_banner_widget.dart';
import 'package:url_launcher/url_launcher.dart';

// ─────────────────────────────────────────
//  Alt Navigasyon Sekme Türleri
// ─────────────────────────────────────────
enum NavTab { pharmacy, hospital, symptom, settings }

/// Türkiye saatine göre yalnızca ilk sekmeyi seçer.
bool showDutyOnEntry(DateTime instant) {
  final hour = instant.toUtc().add(const Duration(hours: 3)).hour;
  return hour < 9 || hour >= 19;
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, this.load, this.entryTime});
  final DateTime? entryTime;
  final Future<DataResult> Function({District? area, required bool dutyOnly})?
      load;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // ─── State ───────────────────────────────
  NavTab _activeTab = NavTab.pharmacy;
  String _searchQuery = '';
  bool _isLoading = true;
  late bool _dutyOnly;
  District? _area;
  int _request = 0;
  DateTime? _updated;
  double? _userLat;
  double? _userLng;
  List<PlaceModel> _allPharmacies = [];
  List<PlaceModel> _allHospitals = [];

  final TextEditingController _searchController = TextEditingController();

  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  // ─── Lifecycle ──────────────────────────

  @override
  void initState() {
    super.initState();
    _dutyOnly = showDutyOnEntry(widget.entryTime ?? DateTime.now());
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    WidgetsBinding.instance.addObserver(this);
    _loadData();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final updated = _updated;
    if (state == AppLifecycleState.resumed &&
        !_isLoading &&
        updated != null &&
        ((_userLat == null && _area == null) ||
            DateTime.now().difference(updated).inMinutes >= 10)) {
      _loadData();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _searchController.dispose();
    _animController.dispose();
    super.dispose();
  }

  // ─── Veri Yükleme ───────────────────────

  bool get _missingApi => widget.load == null && !ApiConstants.configured;

  Future<void> _loadData() async {
    if (_missingApi) {
      setState(() => _isLoading = false);
      _animController.value = 1;
      return;
    }
    if (!mounted) return;
    setState(() => _isLoading = true);

    final request = ++_request;
    final loader = widget.load;
    final result = loader == null
        ? await DataService.instance.loadAllData(
            area: _area,
            dutyOnly: _dutyOnly,
          )
        : await loader(area: _area, dutyOnly: _dutyOnly);
    if (!mounted || request != _request) return;

    setState(() {
      _allPharmacies = result.pharmacies;
      _allHospitals = result.hospitals;
      _updated = DateTime.now();
      _userLat = result.userLat;
      _userLng = result.userLng;
      _isLoading = false;
    });
    _animController.forward(from: 0);
  }

  Future<void> _selectArea() async {
    final selected = await showDialog<District>(
      context: context,
      builder: (_) => const DistrictDialog(),
    );
    if (!mounted || selected == null) return;
    _area = selected;
    _loadData();
  }

  // ─── Filtrelenmiş Liste ─────────────────

  List<PlaceModel> get _filteredPlaces {
    List<PlaceModel> base;
    switch (_activeTab) {
      case NavTab.pharmacy:
        base = _allPharmacies;
        break;
      case NavTab.hospital:
        base = _allHospitals;
        break;
      default:
        base = [..._allPharmacies, ..._allHospitals]
          ..sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
        break;
    }
    if (_searchQuery.isEmpty) return base;
    final q = PlacesService.normalizeText(_searchQuery);
    return base.where((p) {
      final normName = PlacesService.normalizeText(p.name);
      final normAddr = PlacesService.normalizeText(p.address);
      final normBranches = p.branches.map(PlacesService.normalizeText);
      return normName.contains(q) ||
          normAddr.contains(q) ||
          normBranches.any((b) => b.contains(q));
    }).toList();
  }

  // ─── Navigasyon Aksiyonları ─────────────

  void _onNavTap(NavTab tab) {
    if (tab == NavTab.symptom) {
      _openGuide();
      return;
    }
    if (tab == NavTab.settings) {
      _showSettingsSheet();
      return;
    }
    setState(() {
      _activeTab = tab;
      _searchQuery = '';
      _searchController.clear();
      _animController.reset();
      _animController.forward();
    });
  }

  // ─── 112 Acil ────────────────────────────

  Future<void> _showEmergencySheet() async {
    await EmergencyBottomSheet.show(context);
  }

  // ─── Şikâyet rehberi ─────────────────────

  Future<void> _openGuide() async {
    final action = await Navigator.push<GuideAction>(
      context,
      MaterialPageRoute(builder: (_) => const SymptomScreen()),
    );
    if (!mounted) return;
    if (action == GuideAction.emergency) {
      await _showEmergencySheet();
    } else if (action == GuideAction.nearby) {
      _onNavTap(NavTab.hospital);
    }
  }

  // ─────────────────────────────────────────
  //  Menü & Ayarlar Modal Bottom Sheet
  // ─────────────────────────────────────────

  void _showSettingsSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _SettingsBottomSheet(),
    );
  }

  // ─────────────────────────────────────────
  //  Build
  // ─────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
        systemNavigationBarColor:
            isDark ? const Color(0xFF1E2638) : Colors.white,
        systemNavigationBarIconBrightness:
            isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.background,
        extendBody: true,
        bottomNavigationBar: _buildBottomAppBar(),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? const [
                      Color(0xff172f3b),
                      Color(0xff101721),
                      Color(0xff1d2031),
                    ]
                  : const [
                      Color(0xffdef2f4),
                      Color(0xfff2f5fa),
                      Color(0xffe4e9f6),
                    ],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // ── Header ──
                _buildHeader(),
                // ── Harita + Kart Listesi ──
                Expanded(
                  child: _isLoading ? _buildShimmer() : _buildMapWithList(),
                ),
                // Banner Reklamı (Alt Barın Hemen Üstünde)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: AdBannerWidget(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─────────────────────────────────────────
  //  Alt Navigasyon Barı
  // ─────────────────────────────────────────

  Widget _buildBottomAppBar() {
    final theme = Theme.of(context);
    final accent = theme.brightness == Brightness.dark
        ? const Color(0xff91ceff)
        : const Color(0xff145f9e);
    Widget nav(NavTab tab, String name, IconData? icon) {
      final selected = _activeTab == tab;
      final color = selected ? accent : theme.colorScheme.onSurfaceVariant;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _onNavTap(tab),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 190),
              padding: const EdgeInsets.symmetric(vertical: 7),
              decoration: BoxDecoration(
                color: selected
                    ? accent.withValues(alpha: .13)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(24),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon == null)
                    HealthIcon(pharmacy: tab == NavTab.pharmacy, color: color)
                  else
                    Icon(icon, size: 24, color: color),
                  const SizedBox(height: 3),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      name,
                      style: TextStyle(
                        color: color,
                        fontSize: 13,
                        fontWeight:
                            selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: GlassPanel(
        blur: true,
        radius: 34,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Row(
            children: [
              nav(NavTab.pharmacy, 'Eczane', null),
              nav(NavTab.hospital, 'Hastane', null),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Material(
                  color: const Color(0xffc52b43),
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _showEmergencySheet,
                    child: const SizedBox.square(
                      dimension: 52,
                      child: Center(
                        child: Text(
                          '112',
                          semanticsLabel: '112 Acil',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              nav(NavTab.symptom, 'Şikayet', Icons.monitor_heart_outlined),
              nav(NavTab.settings, 'Menü', Icons.more_horiz_rounded),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  onTap: _selectArea,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          AppConstants.appName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontFamily: 'Inter',
                            fontSize: 24,
                            letterSpacing: -1,
                          ),
                        ),
                        Row(
                          children: [
                            const Icon(Icons.location_on_outlined, size: 15),
                            const SizedBox(width: 3),
                            Flexible(
                              child: Text(
                                _area != null
                                    ? '${_area!.district}, ${_area!.city}'
                                    : _isLoading
                                        ? 'Konum aranıyor'
                                        : _userLat == null
                                            ? 'İl / ilçe seç'
                                            : 'Cihaz konumu',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            ),
                            const Icon(Icons.expand_more_rounded, size: 17),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (!_missingApi) ...[
                GlassPanel(
                  child: IconButton(
                    tooltip: 'Konumumu kullan',
                    onPressed: () {
                      _area = null;
                      _loadData();
                    },
                    icon: const Icon(Icons.my_location_rounded, size: 21),
                  ),
                ),
                const SizedBox(width: 8),
                GlassPanel(
                  child: IconButton(
                    tooltip: 'Yenile',
                    onPressed: _isLoading ? null : _loadData,
                    icon: const Icon(Icons.refresh_rounded, size: 22),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (!_missingApi)
            SearchBarWidget(
              controller: _searchController,
              onChanged: (q) => setState(() => _searchQuery = q),
            ),
        ],
      ),
    );
  }

  Widget _buildMapWithList() {
    final places = _filteredPlaces;
    return FadeTransition(
      opacity: _fadeAnim,
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  if (!_missingApi && _area != null)
                    Text(
                      '${_area!.district}, ${_area!.city} • ${_userLat == null ? "Merkez doğrulanamadı" : "Mesafeler ilçe merkezinden"}',
                    ),
                  if (_activeTab == NavTab.pharmacy)
                    SizedBox(
                      width: double.infinity,
                      child: CupertinoSlidingSegmentedControl<bool>(
                        groupValue: _dutyOnly,
                        children: const {
                          true: _FilterLabel(duty: true),
                          false: _FilterLabel(duty: false),
                        },
                        onValueChanged: (value) {
                          if (value == null || value == _dutyOnly) return;
                          _dutyOnly = value;
                          _loadData();
                        },
                      ),
                    ),
                  if (!_missingApi &&
                      !kIsWeb &&
                      _userLat == null &&
                      _area == null)
                    TextButton(
                      onPressed: Geolocator.openAppSettings,
                      child: const Text('Konum izinlerini kontrol et'),
                    ),
                ],
              ),
            ),
          ),
          if (!kIsWeb &&
              _userLat != null &&
              _userLng != null &&
              const bool.fromEnvironment('MAPS_ENABLED'))
            SliverToBoxAdapter(
              child: SizedBox(
                height: 280,
                child: MapWidget(
                  userLat: _userLat!,
                  userLng: _userLng!,
                  manual: _area != null,
                  places: places,
                  onMarkerTap: (place) => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => DetailScreen(place: place),
                    ),
                  ),
                  onExpand: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FullScreenMapScreen(
                        places: places,
                        userLat: _userLat!,
                        manual: _area != null,
                        userLng: _userLng!,
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Liste başlığı
          if (!_missingApi)
            SliverToBoxAdapter(child: _buildListHeader(places.length)),

          // Boş durum veya liste
          places.isEmpty
              ? SliverToBoxAdapter(child: _buildEmptyState())
              : SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    0,
                    16,
                    MediaQuery.of(context).padding.bottom + 90,
                  ),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (_, i) => PlaceCardWidget(
                        place: places[i],
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => DetailScreen(place: places[i]),
                          ),
                        ),
                      ),
                      childCount: places.length,
                    ),
                  ),
                ),
        ],
      ),
    );
  }

  Widget _buildListHeader(int count) {
    final isPharmacy = _activeTab == NavTab.pharmacy;
    final titleText = isPharmacy
        ? (_dutyOnly ? 'Nöbetçi Eczaneler' : 'Eczaneler')
        : 'Hastaneler';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  titleText,
                  style: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -.7,
                  ),
                ),
              ),
              Text('$count sonuç', style: AppTextStyles.caption),
            ],
          ),
          if (_updated != null)
            Text(
              'Son sorgu · ${TimeOfDay.fromDateTime(_updated!).format(context)}',
              style: AppTextStyles.caption,
            ),
          const SizedBox(height: 6),
          if (isPharmacy && _dutyOnly)
            const Text('Gitmeden önce nöbet saatlerini telefonla teyit edin.'),
          if (!isPharmacy)
            const Text(
              'Branş ve acil servis bilgilerini hastaneden teyit edin.',
            ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────
  //  Shimmer
  // ─────────────────────────────────────────

  Widget _buildShimmer() {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      child: Column(
        children: [
          // Harita shimmer
          Shimmer.fromColors(
            baseColor: AppColors.shimmerBase,
            highlightColor: AppColors.shimmerHighlight,
            child: Container(
              height: 280,
              width: double.infinity,
              color: Theme.of(context).colorScheme.surface,
            ),
          ),
          const SizedBox(height: 16),
          // Başlık shimmer
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Shimmer.fromColors(
              baseColor: AppColors.shimmerBase,
              highlightColor: AppColors.shimmerHighlight,
              child: Row(
                children: [
                  Container(
                    width: 180,
                    height: 20,
                    color: Theme.of(context).colorScheme.surface,
                  ),
                  const Spacer(),
                  Container(
                    width: 60,
                    height: 20,
                    color: Theme.of(context).colorScheme.surface,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          // Kart shimerler
          ...List.generate(5, (_) => _buildShimmerCard()),
        ],
      ),
    );
  }

  Widget _buildShimmerCard() {
    return Shimmer.fromColors(
      baseColor: AppColors.shimmerBase,
      highlightColor: AppColors.shimmerHighlight,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    height: 14,
                    color: Theme.of(context).colorScheme.surface,
                  ),
                  const SizedBox(height: 8),
                  Container(
                    width: 120,
                    height: 12,
                    color: Theme.of(context).colorScheme.surface,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────
  //  Boş Durum
  // ─────────────────────────────────────────

  Future<void> _openMapsSearch() async {
    final type = _activeTab == NavTab.hospital
        ? 'hastane'
        : _dutyOnly
            ? 'nöbetçi eczane'
            : 'eczane';
    final area = _area;
    final query = area == null ? type : '$type ${area.district} ${area.city}';
    final url = Uri.https(
        'www.google.com', '/maps/search/', {'api': '1', 'query': query});
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Tarayıcı veya harita uygulaması kurulu olmayabilir.
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Google Haritalar açılamadı.')),
      );
    }
  }

  Widget _buildEmptyState() {
    final isHospitalTab = _activeTab == NavTab.hospital;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 60, horizontal: 32),
      child: Column(
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(
              color:
                  Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              isHospitalTab
                  ? Icons.local_hospital_outlined
                  : Icons.search_off_rounded,
              color: Theme.of(context).colorScheme.primary,
              size: 36,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _missingApi
                ? 'Canlı arama bu sürümde ayarlı değil'
                : isHospitalTab
                    ? 'Hastane sonucu yok'
                    : 'Sonuç bulunamadı',
            style: AppTextStyles.headlineSmall.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 8),
          Text(
            _missingApi
                ? (_dutyOnly && !isHospitalTab
                    ? 'Google Haritalar nöbet bilgisini doğrulamaz. Gitmeden önce eczaneyi arayın.'
                    : 'Bu sürümde veri sunucusu tanımlanmamış. Google Haritalar üzerinden arayabilirsiniz.')
                : _userLat == null &&
                        !(_area != null && _dutyOnly && !isHospitalTab)
                    ? (_area == null
                        ? 'Konum alınamadı. GPS ve izinleri kontrol edin veya il ve ilçe seçin.'
                        : 'Bölge doğrulanamadı. İl ve ilçe adlarını kontrol edin.')
                    : _searchQuery.isNotEmpty
                        ? 'Arama metnini değiştirmeyi deneyin.'
                        : 'Güncel kayıt alınamadı. Bağlantınızı kontrol edip yeniden deneyin.',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.textSecondary,
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: _missingApi ? _openMapsSearch : _loadData,
            icon: Icon(_missingApi ? Icons.open_in_new : Icons.refresh_rounded,
                size: 18),
            label:
                Text(_missingApi ? 'Google Haritalar’da ara' : 'Yeniden Ara'),
            style: OutlinedButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────
//  App Store Uyumlu Menü & Ayarlar Modal
// ─────────────────────────────────────────

class _SettingsBottomSheet extends StatefulWidget {
  const _SettingsBottomSheet();

  @override
  State<_SettingsBottomSheet> createState() => _SettingsBottomSheetState();
}

class _SettingsBottomSheetState extends State<_SettingsBottomSheet> {
  Future<void> _launchLegalUrl(String url) async {
    final uri = Uri.parse(url);
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('Hukuki URL açılırken hata: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        12,
        20,
        MediaQuery.of(context).padding.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Tutma çubuğu
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Başlık
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary.withValues(
                          alpha: isDark ? 0.2 : 0.1,
                        ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.settings_outlined,
                    color: Theme.of(context).colorScheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Menü & Ayarlar',
                      style: AppTextStyles.headlineSmall.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Uygulama tercihleri ve yasal bilgilendirme',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                )),
                const SizedBox(width: 6),
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.background,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Icon(
                      Icons.close_rounded,
                      size: 18,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            const Divider(height: 1),
            const SizedBox(height: 16),

            ValueListenableBuilder<ThemeMode>(
              valueListenable: PreferenceService.instance.theme,
              builder: (context, mode, _) => DropdownButtonFormField<ThemeMode>(
                value: mode,
                decoration: const InputDecoration(labelText: 'Görünüm'),
                items: const [
                  DropdownMenuItem(
                      value: ThemeMode.system, child: Text('Sistem')),
                  DropdownMenuItem(value: ThemeMode.light, child: Text('Açık')),
                  DropdownMenuItem(value: ThemeMode.dark, child: Text('Koyu')),
                ],
                onChanged: (value) async {
                  if (value == null) return;
                  try {
                    await PreferenceService.instance.selectTheme(value);
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Tema tercihi kaydedilemedi.')),
                      );
                    }
                  }
                },
              ),
            ),
            const SizedBox(height: 16),
            // ── Hukuki Metinler & Yasal Bağlantılar (Apple Guideline) ──
            Container(
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.background,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: (isDark ? Colors.white : Colors.black).withValues(
                    alpha: isDark ? 0.1 : 0.05,
                  ),
                ),
              ),
              child: Column(
                children: [
                  // 1. Gizlilik Politikası
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 2,
                    ),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary.withValues(
                              alpha: isDark ? 0.2 : 0.1,
                            ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.privacy_tip_outlined,
                        color: Theme.of(context).colorScheme.primary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      'Gizlilik Politikası',
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      'Kişisel veri ve konum politikasını inceleyin',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    trailing: Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(16),
                      ),
                    ),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _launchLegalUrl(
                        'https://sites.google.com/view/sagliksync-app/home',
                      );
                    },
                  ),
                  Divider(
                    height: 1,
                    indent: 56,
                    endIndent: 16,
                    color: (isDark ? Colors.white : Colors.black).withValues(
                      alpha: isDark ? 0.1 : 0.05,
                    ),
                  ),
                  // 2. Kullanım Koşulları
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 2,
                    ),
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary.withValues(
                              alpha: isDark ? 0.2 : 0.1,
                            ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.description_outlined,
                        color: Theme.of(context).colorScheme.primary,
                        size: 20,
                      ),
                    ),
                    title: Text(
                      'Kullanım Koşulları',
                      style: AppTextStyles.titleMedium.copyWith(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      'Uygulama kullanım şartları ve kurallar',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                    trailing: Icon(
                      Icons.open_in_new_rounded,
                      size: 18,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    shape: const RoundedRectangleBorder(
                      borderRadius: BorderRadius.vertical(
                        bottom: Radius.circular(16),
                      ),
                    ),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      _launchLegalUrl('https://senin-siten.com/terms');
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ── App Store Guideline 1.4.1 Tıbbi Sorumluluk Reddi ──
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.background,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: (isDark ? Colors.white : Colors.black).withValues(
                    alpha: isDark ? 0.1 : 0.05,
                  ),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.verified_user_outlined,
                    color: AppColors.green,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tıbbi Sorumluluk Reddi (Guideline 1.4.1)',
                          style: AppTextStyles.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Bu uygulama kamuya açık nöbetçi eczane ve acil servis verilerini haritada gösterir. Tıbbi teşhis koymaz veya tedavi sunmaz. Tıbbi kararlarınız için daima doktorunuza danışın.',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // ── App Store Guideline 5.1 Gizlilik ve KVKK ──
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.background,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: (isDark ? Colors.white : Colors.black).withValues(
                    alpha: isDark ? 0.1 : 0.05,
                  ),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.privacy_tip_outlined,
                    color: Theme.of(context).colorScheme.primary,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Gizlilik & Konum Güvenliği (Guideline 5.1)',
                          style: AppTextStyles.titleMedium.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Adres için cihazın konum hizmetleri kullanılır. Sunucumuz yakın yerler için koordinatları Google Places ile, nöbet sorguları için il ve ilçeyi NosyAPI veya CollectAPI ile paylaşır.',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // ── Geliştirici & Versiyon (Guideline 1.5) ──
            Center(
              child: Text(
                AppConstants.appName,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.textTertiary,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterLabel extends StatelessWidget {
  final bool duty;
  const _FilterLabel({required this.duty});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            HealthIcon(
              pharmacy: true,
              duty: duty,
              color: Theme.of(context).colorScheme.onSurface,
              size: 19,
            ),
            const SizedBox(width: 6),
            Flexible(
                child: Text(duty ? 'Nöbetçi' : 'Yakındaki',
                    style: TextStyle(
                        fontFamily: 'Cepte Sans',
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.onSurface))),
          ],
        ),
      );
}
