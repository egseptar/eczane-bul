import 'package:eczane_bul/core/services/preference_service.dart';
import 'package:eczane_bul/core/theme/app_colors.dart';
import 'package:eczane_bul/features/symptom/screens/symptom_screen.dart';
import 'package:eczane_bul/features/common/widgets/health_icon.dart';
import 'package:eczane_bul/core/services/data_service.dart';
import 'package:eczane_bul/features/home/screens/home_screen.dart';
import 'package:eczane_bul/models/place_model.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:eczane_bul/app/app.dart';
import 'package:eczane_bul/core/theme/app_theme.dart';
import 'package:eczane_bul/features/home/widgets/district_dialog.dart';
import 'package:eczane_bul/features/home/widgets/emergency_bottom_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const boundary = ValueKey('screen');

Future<void> capture(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('CAPTURE_SCREENS')) return;
  final layer = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(boundary),
  );
  final written = await tester.runAsync(() async {
    final image = await layer.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File('build/screens/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    return file.length();
  });
  expect(written, greaterThan(1000));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Türkiye saatine göre açılış sekmesi', () {
    for (final (time, expected) in [
      ('00:00', true), ('08:59', true), ('09:00', false),
      ('18:59', false), ('19:00', true), ('21:00', true),
    ]) {
      final entry = DateTime.parse('2026-01-05T$time:00+03:00');
      expect(showDutyOnEntry(entry), expected, reason: time);
    }
  });

  setUpAll(() async {
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    final loader = FontLoader('Inter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await loader.load();
    final body = FontLoader('Cepte Sans')
      ..addFont(rootBundle.load('assets/fonts/CepteSans-Medium.ttf'))
      ..addFont(rootBundle.load('assets/fonts/CepteSans-SemiBold.ttf'))
      ..addFont(rootBundle.load('assets/fonts/CepteSans-Bold.ttf'));
    await body.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Sistem teması değiştirilebilir ve tercih saklanır', (tester) async {
    SharedPreferences.setMockInitialValues({'is_first_launch_v1': false});
    await tester.binding.setSurfaceSize(const Size(360, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    final prefs = PreferenceService.instance;
    addTearDown(() => prefs.theme.value = ThemeMode.system);
    await tester.pumpWidget(const RepaintBoundary(key: boundary, child: App()));
    await tester.pumpAndSettle();
    Brightness current() => Theme.of(tester.element(find.text('Menü'))).brightness;
    expect(current(), Brightness.dark);
    expect(find.text('Google Haritalar’da ara'), findsOneWidget);
    expect(find.text('Konum izinlerini kontrol et'), findsNothing);
    await capture(tester, 'home-dark');
    await tester.tap(find.text('Menü'));
    await tester.pumpAndSettle();
    await capture(tester, 'settings-dark');
    Future<void> choose(String name) async {
      await tester.tap(find.byType(DropdownButtonFormField<ThemeMode>));
      await tester.pumpAndSettle();
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }
    await choose('Açık');
    expect(current(), Brightness.light);
    expect(AppColors.isDark, isFalse);
    expect((await SharedPreferences.getInstance()).getString('theme_mode'), 'light');
    prefs.theme.value = ThemeMode.system;
    await prefs.restoreTheme();
    await tester.pumpAndSettle();
    expect(current(), Brightness.light);
    await choose('Koyu');
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(current(), Brightness.dark);
    await choose('Sistem');
    expect(current(), Brightness.light);
  });

  testWidgets('İlk açılış tanıtımı gösterir', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const RepaintBoundary(key: boundary, child: App()));
    await tester.pumpAndSettle();
    expect(find.text('Saniyeler Hayat Kurtarır'), findsOneWidget);
    await capture(tester, 'onboarding');
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    for (final brightness in [Brightness.dark, Brightness.light]) {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      await tester.pumpAndSettle();
      expect(
        Theme.of(
          tester.element(find.text('Saniyeler Hayat Kurtarır')),
        ).brightness,
        brightness,
      );
    }
  });

  testWidgets('İl ve ilçe girilmeden arama yapılmaz', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: const Scaffold(body: DistrictDialog()),
      ),
    );
    final button = find.widgetWithText(FilledButton, 'Ara');
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(find.byType(TextField).first, 'Ankara');
    await tester.enterText(find.byType(TextField).last, 'Çankaya');
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
  });

  testWidgets('Ana ekran nöbet ve yakınlık sorgularını ayırır', (tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final item = PlaceModel.fromJson({
      'name': 'Test Eczanesi',
      'lat': 39.9,
      'lng': 32.8,
      'opening_hours': {'open_now': true},
    }, PlaceType.pharmacy);
    await tester.pumpWidget(
      RepaintBoundary(
        key: boundary,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: HomeScreen(
            entryTime: DateTime.utc(2026, 1, 5, 18),
            load: ({area, required dutyOnly}) async => DataResult(
              userLat: 39.9,
              userLng: 32.8,
              hospitals: [
                PlaceModel.fromJson({
                  'name': 'Memorial Test Hastanesi',
                }, PlaceType.hospital),
              ],
              pharmacies: [item.copyWith(isOnDuty: dutyOnly, distanceKm: 0.45)],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('NÖBETÇİ'), findsOneWidget);
    final clock = find.byWidgetPredicate(
      (w) => w is HealthIcon && w.duty && w.size == 26,
    );
    expect(clock, findsOneWidget);
    await capture(tester, 'home');
    await tester.tap(find.text('Yakındaki'));
    await tester.pumpAndSettle();
    expect(find.text('NÖBETÇİ'), findsNothing);
    expect(find.text('AÇIK'), findsOneWidget);
    await tester.tap(find.byTooltip('Yenile'));
    await tester.pumpAndSettle();
    expect(find.text('AÇIK'), findsOneWidget);
    expect(clock, findsNothing);
    await tester.tap(find.text('Şikayet'));
    await tester.pumpAndSettle();
    await capture(tester, 'guide');
    await tester.enterText(find.byType(TextField), 'dis agrisi');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ağız ve diş ağrısı'));
    await tester.pumpAndSettle();
    expect(find.text('Ağız ve Diş Sağlığı'), findsOneWidget);
    await tester.tap(find.text('Yakındaki tüm hastaneleri gör'));
    await tester.pumpAndSettle();
    expect(find.text('Hastaneler'), findsOneWidget);
    await tester.tap(find.text('Hastane'));
    await tester.pumpAndSettle();
    expect(find.text('Randevu al'), findsOneWidget);
    await capture(tester, 'hospitals');
  });

  testWidgets('Acil belirtilerde randevu önerilmez', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.lightTheme, home: const SymptomScreen()),
    );
    await tester.enterText(find.byType(TextField), 'gogus agrisi');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Göğüs ağrısı veya ciddi nefes darlığı'));
    await tester.pumpAndSettle();
    expect(find.text('112 arama ekranına geç'), findsOneWidget);
    expect(find.text('Yakındaki tüm hastaneleri gör'), findsNothing);
  });

  for (final width in [360, 430]) {
    testWidgets('112 konum yokken adres uydurmaz • $width', (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = width == 360
          ? Brightness.light
          : Brightness.dark;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.binding.setSurfaceSize(Size(width.toDouble(), 760));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        RepaintBoundary(
          key: boundary,
          child: MaterialApp(
            theme: width == 360 ? AppTheme.lightTheme : AppTheme.darkTheme,
            home: Scaffold(
              body: EmergencyBottomSheet(
                resolveAddress: () async => throw StateError('no permission'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Konum alınamadı'), findsOneWidget);
      expect(find.textContaining('Kadıköy'), findsNothing);
      expect(find.textContaining('Aramayı Başlat'), findsOneWidget);
      await capture(tester, 'emergency-$width');
    });
  }
}
