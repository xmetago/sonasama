import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/providers/dava_provider.dart';
import 'package:its19/screens/gelen_davalar_ozet_page.dart';
import 'package:its19/screens/gelen_davalar_page.dart';
import 'package:its19/services/hive_database_service.dart';
import 'package:its19/theme/app_theme.dart';
import 'package:its19/theme/seyir_tokens.dart';
import 'package:provider/provider.dart';

const _email = 'ux.gelen@example.com';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    Directory('/tmp/gelen-davalar-ux-hive').createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => '/tmp/gelen-davalar-ux-hive',
    );
    await HiveDatabaseService.initialize();
  });

  setUp(() {
    HiveDatabaseService.clearIncomingDavalar(_email);
  });

  testWidgets('düğmeler Kabul et ve Reddet, eksik ad Belirtilmedi', (
    tester,
  ) async {
    await _pumpCard(
      tester,
      _dava(id: 'ux-labels', adi: 'Etiket davası', davaci: '  ', davali: ''),
    );

    expect(_buttonText(tester, const Key('gelen-kabul')), 'Kabul et');
    expect(_buttonText(tester, const Key('gelen-reddet')), 'Reddet');
    expect(find.text('KABUL ET'), findsNothing);
    expect(find.text('RED ET'), findsNothing);
    expect(find.text('Davacı Adı'), findsNothing);
    expect(find.text('Davalı Adı'), findsNothing);
    expect(find.text('Belirtilmedi'), findsNWidgets(2));
    await _release(tester);
  });

  testWidgets('grup adı varsa ince satır, yoksa gizli', (tester) async {
    await _pumpCard(
      tester,
      _dava(id: 'ux-grup', adi: 'Gruplu', grup: 'Arkadaşlar'),
    );
    expect(find.text('Arkadaşlar'), findsOneWidget);
    expect(find.byKey(const Key('gelen-grup-ux-grup')), findsOneWidget);
    final grupChip = tester.widget<Container>(
      find.byKey(const Key('gelen-grup-ux-grup')),
    );
    expect(grupChip.decoration, isA<BoxDecoration>());
    expect(
      tester.getTopLeft(find.byKey(const Key('gelen-grup-ux-grup'))).dy,
      lessThan(tester.getTopLeft(find.text('Gruplu')).dy),
    );

    await _pumpCard(
      tester,
      _dava(id: 'ux-grupsuz', adi: 'Grupsuz', grup: '   '),
    );
    expect(find.byKey(const Key('gelen-grup-ux-grupsuz')), findsNothing);
    await _release(tester);
  });

  testWidgets('mevki listesi açıkken düğme Vazgeç olur ve listeyi kapatır', (
    tester,
  ) async {
    await _pumpCard(
      tester,
      _dava(id: 'ux-vazgec', adi: 'Vazgeç davası', openedAt: DateTime.now()),
    );

    await tester.ensureVisible(find.byKey(const Key('gelen-kabul')));
    await tester.tap(find.byKey(const Key('gelen-kabul')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await _waitFor(tester, 'Vazgeç');

    expect(_buttonText(tester, const Key('gelen-kabul')), 'Vazgeç');
    expect(find.text('Mevkinizi seçin'), findsOneWidget);
    expect(find.text('MEVKİNİZİ SEÇİNİZ'), findsNothing);

    await tester.tap(find.byKey(const Key('gelen-kabul')));
    await tester.pump();
    await tester.pump(SeyirTokens.motion);

    expect(find.text('Mevkinizi seçin'), findsNothing);
    expect(_buttonText(tester, const Key('gelen-kabul')), 'Kabul et');
    await _release(tester);
  });

  testWidgets('sağa kaydırma onay sormadan mevki listesini açar', (
    tester,
  ) async {
    await _pumpCard(
      tester,
      _dava(id: 'ux-swipe', adi: 'Kaydırma', openedAt: DateTime.now()),
      size: const Size(480, 2000),
    );

    await tester.drag(
      find.byType(FiveCardCaseInformation),
      const Offset(320, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await _waitFor(tester, 'Mevkinizi seçin');

    expect(
      find.text('Bu davayı kabul etmek istediğine emin misin?'),
      findsNothing,
    );
    expect(find.text('Emin misin?'), findsNothing);
    expect(find.text('Mevkinizi seçin'), findsOneWidget);
    expect(find.text('MEVKİNİZİ SEÇİNİZ'), findsNothing);
    await _release(tester);
  });

  testWidgets('süresi dolan kart mevki seçme süresi doldu der', (tester) async {
    await _pumpCard(
      tester,
      _dava(
        id: 'ux-sure',
        adi: 'Eski davet',
        openedAt: DateTime.now().subtract(const Duration(hours: 130)),
      ),
    );

    expect(find.text('Mevki seçme süresi doldu'), findsOneWidget);
    expect(find.byKey(const Key('gelen-suresi-doldu')), findsOneWidget);
    expect(find.text('Süresi doldu'), findsNothing);
    expect(find.byKey(const Key('gelen-kabul')), findsNothing);
    await _release(tester);
  });

  testWidgets('yükleme metni Davalar yükleniyor', (tester) async {
    await _pump(
      tester,
      const GelenDavalarPage(userEmail: _email, forceLoading: true),
      size: const Size(480, 900),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Davalar yükleniyor'), findsOneWidget);
    await _release(tester);
  });

  testWidgets('red bildirimi süreyi söyler, özet bekleyen reddi gizler', (
    tester,
  ) async {
    final opened = DateTime.now();
    HiveDatabaseService.addIncomingDava(
      _email,
      _incoming(id: 'ux-keep', adi: 'Görünen dava', openedAt: opened),
    );
    HiveDatabaseService.addIncomingDava(
      _email,
      _incoming(
        id: 'ux-hide',
        adi: 'Gizlenecek dava',
        openedAt: opened.subtract(const Duration(minutes: 5)),
      ),
    );

    await _pump(
      tester,
      const GelenDavalarPage(userEmail: _email),
      size: const Size(480, 2200),
    );
    await _waitFor(tester, 'Gizlenecek dava');

    await tester.ensureVisible(
      find.descendant(
        of: find.byKey(const ValueKey('ux-hide')),
        matching: find.byKey(const Key('gelen-reddet')),
      ),
    );
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('ux-hide')),
        matching: find.byKey(const Key('gelen-reddet')),
      ),
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('gelen-reddet-onay')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      find.text('Dava reddedildi. 5 saniye içinde geri alabilirsin.'),
      findsOneWidget,
    );
    expect(find.text('Geri al'), findsOneWidget);
    expect(find.text('Gizlenecek dava'), findsNothing);

    await tester.tap(find.byTooltip('Gelen dava özeti'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await _waitFor(tester, 'Görünen dava');

    final summary = find.byType(GelenDavalarOzetPage);
    expect(
      find.descendant(of: summary, matching: find.text('Görünen dava')),
      findsWidgets,
    );
    expect(
      find.descendant(of: summary, matching: find.text('Gizlenecek dava')),
      findsNothing,
    );
    expect(find.text('Gelen dava özeti'), findsOneWidget);
    await _release(tester);
  });

  testWidgets('boş özet Gelen dava yok der', (tester) async {
    await _pump(
      tester,
      const GelenDavalarOzetPage(userEmail: _email),
      size: const Size(480, 800),
    );
    await _waitFor(tester, 'Gelen dava yok');
    expect(find.text('Gelen dava yok'), findsOneWidget);
    expect(find.byType(GelenDavaOzetCard), findsNothing);
    await _release(tester);
  });

  testWidgets('özet delili önce sayı olarak gösterir', (tester) async {
    HiveDatabaseService.addIncomingDava(
      _email,
      _incoming(id: 'ux-delil', adi: 'Delil özeti', openedAt: DateTime.now()),
    );
    await _pump(
      tester,
      const GelenDavalarOzetPage(userEmail: _email),
      size: const Size(480, 1600),
    );
    await _waitFor(tester, '0 delil');
    expect(find.byKey(const Key('gelen-ozet-delil-adet')), findsOneWidget);
    expect(find.text('Delil Türlerini İncele'), findsNothing);

    await tester.tap(find.byKey(const Key('gelen-ozet-delil-sayisi')));
    await tester.pump();
    expect(find.text('Delil Türlerini İncele'), findsOneWidget);
    await _release(tester);
  });
}

Finder _buttonLabel(Key key) {
  return find.descendant(of: find.byKey(key), matching: find.byType(Text));
}

String _buttonText(WidgetTester tester, Key key) {
  return tester.widget<Text>(_buttonLabel(key)).data ?? '';
}

Future<void> _release(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 2));
}

Map<String, dynamic> _incoming({
  required String id,
  required String adi,
  DateTime? openedAt,
  String grup = '',
}) {
  return <String, dynamic>{
    'id': id,
    'davaId': id,
    'adi': adi,
    'davaAdi': adi,
    'davali': 'Selim Aras',
    'davaci': 'Ayşe Demir',
    'kalanSure': '100 saat',
    'profilResmi': 'lib/icons/03_davala_ana_icon.png',
    'davaKonusu': 'Konu',
    if (openedAt != null) 'openedAt': openedAt.toIso8601String(),
    'lifecycleStatus': 'AwaitingRole',
    if (grup.trim().isNotEmpty) 'grup': grup,
  };
}

Dava _dava({
  required String id,
  required String adi,
  String davaci = 'Ayşe Demir',
  String davali = 'Selim Aras',
  String grup = '',
  DateTime? openedAt,
}) {
  return Dava(
    id: id,
    adi: adi,
    davali: davali,
    mevkii: '',
    kalanSure: '100 saat',
    profilResmi: 'lib/icons/03_davala_ana_icon.png',
    davaKonusu: 'Konu',
    davaci: davaci,
    grup: grup,
    openedAt: openedAt,
  );
}

Future<void> _pumpCard(
  WidgetTester tester,
  Dava dava, {
  Size size = const Size(480, 1400),
}) {
  return _pump(
    tester,
    FiveCardCaseInformation(dava: dava, userEmail: _email),
    size: size,
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  Size size = const Size(480, 1600),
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
        theme: WhoBoomTheme.light,
        home: home,
      ),
    ),
  );
  await tester.pump();
}

Future<void> _waitFor(WidgetTester tester, String text) async {
  for (var i = 0; i < 30 && find.text(text).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
