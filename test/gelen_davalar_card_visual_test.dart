import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/providers/dava_provider.dart';
import 'package:its19/services/hive_database_service.dart';
import 'package:its19/theme/app_theme.dart';
import 'package:its19/theme/seyir_tokens.dart';
import 'package:its19/widgets/countdown_timer_widget.dart';
import 'package:its19/widgets/gelen_dava_card.dart';
import 'package:provider/provider.dart';

const _email = 'gorsel.gelen@example.com';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    Directory('/tmp/gelen-davalar-gorsel-hive').createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => '/tmp/gelen-davalar-gorsel-hive',
    );
    await HiveDatabaseService.initialize();
  });

  setUp(() {
    HiveDatabaseService.clearIncomingDavalar(_email);
  });

  test('kısa süre 23s 12dk ve süre dolunca Süre doldu', () {
    expect(
      gelenDavaCompactSure(const Duration(hours: 23, minutes: 12)),
      '23s 12dk',
    );
    expect(
      gelenDavaCompactSure(const Duration(days: 4, hours: 20)),
      '4g 20s',
    );
    expect(gelenDavaCompactSure(Duration.zero), 'Süre doldu');
    expect(gelenDavaCompactSure(const Duration(seconds: -4)), 'Süre doldu');
  });

  testWidgets('paylaşılan sayaç SÜRE DOLDU kalır, bu kart Süre doldu der', (
    tester,
  ) async {
    await _pumpCountdown(
      tester,
      CountdownTimerWidget(
        startTime: DateTime.now().subtract(const Duration(hours: 3)),
        totalDuration: const Duration(hours: 1),
      ),
    );
    expect(find.text('SÜRE DOLDU!'), findsOneWidget);
    expect(find.text('Süre doldu'), findsNothing);

    await _pumpCountdown(
      tester,
      CountdownTimerWidget(
        startTime: DateTime.now().subtract(const Duration(hours: 3)),
        totalDuration: const Duration(hours: 1),
        timeUpLabel: 'Süre doldu',
      ),
    );
    expect(find.text('Süre doldu'), findsOneWidget);
    expect(find.text('SÜRE DOLDU!'), findsNothing);

    await _pumpCountdown(
      tester,
      SimpleCountdownWidget(
        startTime: DateTime.now().subtract(const Duration(hours: 3)),
        totalDuration: const Duration(hours: 1),
      ),
    );
    expect(find.text('SÜRE DOLDU!'), findsOneWidget);

    await _pumpCard(
      tester,
      _dava(id: 'sure-yerel', adi: 'Yerel süre', openedAt: DateTime.now()),
    );
    expect(find.text('SÜRE DOLDU!'), findsNothing);
    expect(find.text('Süre doldu'), findsNothing);
    expect(
      find.descendant(
        of: find.byKey(const Key('gelen-sure-sure-yerel')),
        matching: find.textContaining(RegExp(r'^\d+g')),
      ),
      findsOneWidget,
    );
    await _release(tester);
  });

  testWidgets('süre çipi faz rozetinin yanında, başlık ve etiket yok', (
    tester,
  ) async {
    const id = 'sure-cip';
    await _pumpCard(
      tester,
      _dava(
        id: id,
        adi: 'Bahçe sınırı',
        openedAt: DateTime.now().subtract(const Duration(hours: 3)),
        grup: 'Komşular',
      ),
      disableAnimations: true,
    );

    expect(find.text('Kalan Süre'), findsNothing);
    expect(find.text('Süre :'), findsNothing);
    expect(find.textContaining('Karar için'), findsNothing);
    expect(find.text('Dava Adı'), findsNothing);
    expect(find.byIcon(Icons.hourglass_bottom), findsNothing);
    expect(find.byIcon(Icons.hourglass_empty), findsNothing);
    expect(find.byIcon(Icons.schedule), findsOneWidget);

    final phase = tester.getCenter(find.byKey(const Key('gelen-faz-$id')));
    final sure = tester.getCenter(find.byKey(const Key('gelen-sure-$id')));
    final name = tester.getTopLeft(find.text('Bahçe sınırı'));
    expect((phase.dy - sure.dy).abs(), lessThan(12));
    expect(sure.dx, greaterThan(phase.dx));
    expect(name.dx, lessThan(phase.dx));

    final chipText = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('gelen-sure-$id')),
        matching: find.byType(Text),
      ),
    );
    expect(chipText.data, matches(RegExp(r'^\d+g( \d+s)?$')));
    expect(chipText.style?.color, isNot(SeyirTokens.warning));

    expect(
      tester.getTopLeft(find.byKey(const Key('gelen-grup-$id'))).dy,
      lessThan(name.dy),
    );
    expect(find.text('Davacı'), findsOneWidget);
    expect(find.text('Davalı'), findsOneWidget);
    expect(
      (tester.getCenter(find.text('Davacı')).dy -
              tester.getCenter(find.text('Ayşe Demir')).dy)
          .abs(),
      lessThan(8),
    );
    expect(
      tester.getTopLeft(find.text('Davacı')).dy,
      lessThan(tester.getTopLeft(find.text('Davalı')).dy),
    );
    expect(
      name.dy,
      lessThan(tester.getTopLeft(find.text('Davacı')).dy),
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint && widget.painter is DashedLinePainter,
      ),
      findsNothing,
    );
    await _release(tester);
  });

  testWidgets('24 saatten az kalınca çip uyarı rengini kullanır', (
    tester,
  ) async {
    const id = 'sure-uyari';
    await _pumpCard(
      tester,
      _dava(
        id: id,
        adi: 'Yakın karar',
        openedAt: DateTime.now().subtract(const Duration(hours: 100)),
      ),
      disableAnimations: true,
    );

    final sure = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('gelen-sure-sure-uyari')),
        matching: find.byType(Text),
      ),
    );
    expect(sure.data, matches(RegExp(r'^\d+s( \d+dk)?$')));
    expect(sure.style?.color, SeyirTokens.warning);
    expect(find.textContaining('Karar için'), findsNothing);
    await _release(tester);
  });

  testWidgets(
      'açık temada kart beyaz, iç boşluk 16, gölge liste açılınca artar', (
    tester,
  ) async {
    const id = 'kart-ayrik';
    await _pumpCard(
      tester,
      _dava(id: id, adi: 'Ayrık kart', openedAt: DateTime.now()),
      disableAnimations: true,
    );

    final idle = _cardDecoration(tester, id);
    expect(idle.color, SeyirTokens.neutral0);
    expect(idle.color, isNot(WhoBoomTheme.light.scaffoldBackgroundColor));
    expect((idle.border! as Border).top.width, 1.5);
    expect(idle.boxShadow!.first.blurRadius, 14);

    final margin = tester
        .widget<AnimatedContainer>(find.byKey(const Key('gelen-kart-$id')))
        .margin! as EdgeInsets;
    final gap = margin.top + margin.bottom;
    expect(gap, inInclusiveRange(16, 24));

    final padding = tester.widget<Padding>(
      find.byKey(const Key('gelen-card-icerik-$id')),
    );
    expect(padding.padding, const EdgeInsets.all(SeyirTokens.space4));

    await tester.ensureVisible(find.byKey(const Key('gelen-kabul')));
    await tester.tap(find.byKey(const Key('gelen-kabul')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    for (var i = 0;
        i < 20 && find.text('Mevkinizi seçin').evaluate().isEmpty;
        i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }

    final lifted = _cardDecoration(tester, id);
    expect(lifted.boxShadow!.first.blurRadius,
        greaterThan(idle.boxShadow!.first.blurRadius));
    await _release(tester);
  });

  testWidgets('koyu temada kart sayfadan bir ton ayrılır', (tester) async {
    const id = 'kart-koyu';
    final theme = WhoBoomTheme.dark;
    await _pumpCard(
      tester,
      _dava(id: id, adi: 'Koyu kart', openedAt: DateTime.now()),
      theme: theme,
      disableAnimations: true,
    );

    final fill = _cardDecoration(tester, id).color;
    expect(fill, isNot(theme.scaffoldBackgroundColor));
    expect(fill, isNot(SeyirTokens.neutral0));
    await _release(tester);
  });

  testWidgets('mevki başlığı cümle düzeninde, temyiz başlığı da', (
    tester,
  ) async {
    await _pumpCard(
      tester,
      _dava(id: 'baslik', adi: 'Başlık', openedAt: DateTime.now()),
      disableAnimations: true,
      size: const Size(480, 2400),
    );
    await _openRoles(tester);

    final header = tester.widget<Text>(find.text('Mevkinizi seçin'));
    expect(header.style?.letterSpacing ?? 0, 0);
    expect(find.text('MEVKİNİZİ SEÇİNİZ'), findsNothing);
    expect(find.text('TEMYİZ HAKİMLİĞİ GÖREVİ'), findsNothing);

    final tile = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byKey(const Key('gelen-role-Yargıç')),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final decoration = tile.decoration! as BoxDecoration;
    expect(
        decoration.borderRadius, BorderRadius.circular(SeyirTokens.radiusMd));
    expect(tile.constraints?.minHeight, SeyirTokens.tapTarget);
    expect(
      find.descendant(
        of: find.byKey(const Key('gelen-role-Yargıç')),
        matching: find.byIcon(Icons.gavel),
      ),
      findsOneWidget,
    );
    expect(decoration.color, isNot(SeyirTokens.brand));

    await tester.ensureVisible(find.text('1.Jüri'));
    expect(
      find.descendant(
        of: find.byKey(const Key('gelen-role-1.Jüri')),
        matching: find.byIcon(Icons.groups),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('gelen-role-Davacı avukatı')),
        matching: find.byIcon(Icons.person),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('gelen-role-Temyiz hakimi')),
        matching: find.byIcon(Icons.account_balance),
      ),
      findsOneWidget,
    );

    await tester.tap(find.text('Yargıç'));
    await tester.pump();
    final selected = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byKey(const Key('gelen-role-Yargıç')),
        matching: find.byType(AnimatedContainer),
      ),
    );
    expect((selected.decoration! as BoxDecoration).color, SeyirTokens.brand);
    expect(
      tester.getSize(find.byKey(const Key('gelen-role-Yargıç'))).height,
      greaterThanOrEqualTo(SeyirTokens.tapTarget),
    );
    await _release(tester);

    await _pumpCard(
      tester,
      _dava(
        id: 'temyiz-baslik',
        adi: 'Temyiz kartı',
        openedAt: DateTime.now(),
        appeal: true,
      ),
      disableAnimations: true,
    );
    await _openRoles(tester);
    final appeal = tester.widget<Text>(find.text('Temyiz hakimliği görevi'));
    expect(appeal.style?.letterSpacing ?? 0, 0);
    expect(find.text('TEMYİZ HAKİMLİĞİ GÖREVİ'), findsNothing);
    expect(find.text('Mevkinizi seçin'), findsNothing);
    await _release(tester);
  });
}

BoxDecoration _cardDecoration(WidgetTester tester, String id) {
  final box =
      tester.widget<AnimatedContainer>(find.byKey(Key('gelen-kart-$id')));
  return box.decoration! as BoxDecoration;
}

Future<void> _openRoles(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('gelen-kabul')));
  await tester.tap(find.byKey(const Key('gelen-kabul')));
  await tester.pump();
  for (var i = 0; i < 20 && find.text('Vazgeç').evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _release(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 2));
}

Dava _dava({
  required String id,
  required String adi,
  DateTime? openedAt,
  String grup = '',
  bool appeal = false,
}) {
  return Dava(
    id: id,
    adi: adi,
    davali: 'Selim Aras',
    mevkii: '',
    kalanSure: '100 saat',
    profilResmi: 'lib/icons/03_davala_ana_icon.png',
    davaKonusu: 'Konu',
    davaci: 'Ayşe Demir',
    grup: grup,
    openedAt: openedAt,
    isAppealJudgeAssignment: appeal,
  );
}

Future<void> _pumpCountdown(WidgetTester tester, Widget child) {
  return tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: WhoBoomTheme.light,
      home: Scaffold(body: child),
    ),
  );
}

Future<void> _pumpCard(
  WidgetTester tester,
  Dava dava, {
  Size size = const Size(480, 2200),
  bool disableAnimations = false,
  ThemeData? theme,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ChangeNotifierProvider<DavaProvider>(
      create: (_) => DavaProvider(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme ?? WhoBoomTheme.light,
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(disableAnimations: disableAnimations),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: Scaffold(
          body: FiveCardCaseInformation(dava: dava, userEmail: _email),
        ),
      ),
    ),
  );
  await tester.pump();
}
