import 'dart:io';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/providers/dava_provider.dart';
import 'package:its19/screens/gelen_davalar_page.dart';
import 'package:its19/services/hive_database_service.dart';
import 'package:its19/services/incoming_role_assignment.dart';
import 'package:its19/theme/app_theme.dart';
import 'package:its19/theme/seyir_tokens.dart';
import 'package:provider/provider.dart';

const _email = 'mevki.secen@example.com';
const _other = 'mevki.diger@example.com';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    Directory('/tmp/gelen-davalar-mevki-hive').createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => '/tmp/gelen-davalar-mevki-hive',
    );
    await HiveDatabaseService.initialize();
  });

  setUp(() {
    HiveDatabaseService.clearIncomingDavalar(_email);
    HiveDatabaseService.clearIncomingDavalar(_other);
  });

  test('boş mevki ile kabul kaydı yazılmaz', () async {
    const id = 'empty-role-guard';
    HiveDatabaseService.addIncomingDava(
      _email,
      _incoming(id: id, adi: 'Boş rol', openedAt: DateTime.now()),
    );
    HiveDatabaseService.addIncomingDava(
      _other,
      _incoming(id: id, adi: 'Boş rol', openedAt: DateTime.now()),
    );

    final provider = DavaProvider();
    final rejected = await provider.acceptDava(<String, dynamic>{
      'id': id,
      'davaId': id,
      'adi': 'Boş rol',
      'userEmail': _email,
      'userRole': '   ',
      'mevkii': '',
    });

    expect(rejected, isFalse);
    expect(_hasIncoming(_email, id), isTrue);
    expect(_hasIncoming(_other, id), isTrue);

    final accepted = await provider.acceptDava(<String, dynamic>{
      'id': id,
      'davaId': id,
      'adi': 'Boş rol',
      'userEmail': _email,
      'mevkii': 'Yargıç',
    });
    expect(accepted, isTrue);
    expect(_hasIncoming(_email, id), isFalse);
    expect(_hasIncoming(_other, id), isTrue);
  });

  testWidgets('mevki listesi metin, kontrast ve sakin Vazgeç', (tester) async {
    await _pumpCard(
      tester,
      _dava(id: 'mevki-metin', adi: 'Metin davası', openedAt: DateTime.now()),
    );
    await _openRoles(tester);

    expect(find.text('Mevkiyi onayla'), findsOneWidget);
    expect(find.text('Görevi onayla'), findsNothing);
    expect(find.text('Seçimin, onayladığında kaydedilir.'), findsOneWidget);
    expect(_buttonText(tester, const Key('gelen-kabul')), 'Vazgeç');

    final palette = SeyirPalette(
      WhoBoomTheme.light.colorScheme,
      Brightness.light,
    );
    final header = tester.widget<Text>(find.text('Mevkinizi seçin'));
    expect(header.style?.color, palette.foreground(SeyirTokens.brand));
    expect(header.style?.color, isNot(SeyirTokens.brand));
    expect(header.style?.letterSpacing ?? 0, 0);
    expect(find.text('MEVKİNİZİ SEÇİNİZ'), findsNothing);

    final vazgec = tester.widget<AnimatedContainer>(
      find.descendant(
        of: find.byKey(const Key('gelen-kabul')),
        matching: find.byType(AnimatedContainer),
      ),
    );
    final decoration = vazgec.decoration! as BoxDecoration;
    expect(decoration.color, isNot(SeyirTokens.accept));
    expect(decoration.color, isNot(palette.tint(SeyirTokens.accept)));
    expect((decoration.border! as Border).top.color, palette.border);

    final confirm = tester.widget<ElevatedButton>(_confirmButton);
    expect(confirm.onPressed, isNull);
    await _release(tester);
  });

  testWidgets('alınmış mevki soluk, Alındı ve seçilemez', (tester) async {
    const id = 'mevki-alindi';
    await HiveDatabaseService.markDavaParticipantStatus(
      davaId: id,
      userEmail: _other,
      status: 'accepted',
      extra: {'mevkii': 'Yargıç', 'userRole': 'Yargıç'},
    );
    await _pumpCard(
      tester,
      _dava(id: id, adi: 'Dolu mevki', openedAt: DateTime.now()),
      scaffold: true,
    );
    await _openRoles(tester);

    expect(find.text('Yargıç'), findsOneWidget);
    expect(find.text('Alındı'), findsOneWidget);
    expect(find.text('1.Jüri'), findsOneWidget);
    expect(find.textContaining('gizleniyor'), findsNothing);

    final handle = tester.ensureSemantics();
    final taken = tester.getSemantics(
      find.byKey(const Key('gelen-role-Yargıç')),
    );
    expect(taken.flagsCollection.isEnabled, Tristate.isFalse);
    expect(taken.flagsCollection.isSelected, Tristate.isFalse);
    final confirmBefore = tester.getSemantics(
      find.byKey(const Key('gorevi-onayla')),
    );
    expect(confirmBefore.flagsCollection.isEnabled, Tristate.isFalse);

    await tester.ensureVisible(find.byKey(const Key('gelen-role-Yargıç')));
    await tester.tap(find.byKey(const Key('gelen-role-Yargıç')));
    await tester.pump();
    expect(
      find.text('Bu mevki başka bir katılımcı tarafından alındı.'),
      findsOneWidget,
    );
    expect(tester.widget<ElevatedButton>(_confirmButton).onPressed, isNull);

    await tester.tap(find.text('1.Jüri'));
    await tester.pump();
    final jury = tester.getSemantics(
      find.byKey(const Key('gelen-role-1.Jüri')),
    );
    expect(jury.flagsCollection.isSelected, Tristate.isTrue);
    expect(jury.flagsCollection.isEnabled, Tristate.isTrue);
    final confirm = tester.getSemantics(find.byKey(const Key('gorevi-onayla')));
    expect(confirm.flagsCollection.isEnabled, Tristate.isTrue);
    expect(
      find.byWidgetPredicate((widget) {
        if (widget is! Semantics) return false;
        final actions = widget.properties.customSemanticsActions;
        if (actions == null) return false;
        return actions.keys.any(
          (action) => action.label == 'Mevki seçimini aç',
        );
      }),
      findsOneWidget,
    );
    handle.dispose();
    await _release(tester);
  });

  testWidgets('kilitli davacı mevki önceden seçili ve ayrılmış görünür', (
    tester,
  ) async {
    await _pumpCard(
      tester,
      _dava(
        id: 'mevki-kilit',
        adi: 'Kilitli taraf',
        openedAt: DateTime.now(),
        mevkii: IncomingRoleAssignment.davaciRole,
        roleLocked: true,
      ),
    );
    await _openRoles(tester);

    expect(find.text('Bu mevki size ayrıldı'), findsOneWidget);
    expect(
      find.byKey(const Key('gelen-role-${IncomingRoleAssignment.davaciRole}')),
      findsOneWidget,
    );
    expect(tester.widget<ElevatedButton>(_confirmButton).onPressed, isNotNull);
    final node = tester.ensureSemantics();
    final role = tester.getSemantics(
      find.byKey(
        const Key('gelen-role-${IncomingRoleAssignment.davaciRole}'),
      ),
    );
    expect(role.flagsCollection.isSelected, Tristate.isTrue);
    expect(role.flagsCollection.isEnabled, Tristate.isTrue);
    node.dispose();
    await _release(tester);
  });

  testWidgets('onayda tek mevki yazısı kalır, damgadan sonra kart düşer', (
    tester,
  ) async {
    const id = 'mevki-damga';
    const title = 'Damga davası';
    HiveDatabaseService.addIncomingDava(
      _email,
      _incoming(id: id, adi: title, openedAt: DateTime.now()),
    );
    HiveDatabaseService.addIncomingDava(
      _other,
      _incoming(id: id, adi: title, openedAt: DateTime.now()),
    );

    await _pump(
      tester,
      const GelenDavalarPage(userEmail: _email),
      size: const Size(480, 2400),
    );
    await _waitFor(tester, title);
    await _openRoles(tester);
    expect(find.text('Mevkiyi onayla'), findsOneWidget);

    await tester.ensureVisible(find.text('Yargıç'));
    await tester.tap(find.text('Yargıç'));
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('gorevi-onayla')));
    await tester.tap(find.byKey(const Key('gorevi-onayla')));

    var sawStamp = false;
    for (var i = 0; i < 25 && !sawStamp; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      if (find.text('ONAYLANDI').evaluate().isEmpty) continue;
      sawStamp = true;
      expect(find.byKey(const Key('gelen-kabul')), findsNothing);
      expect(find.byKey(const Key('gelen-reddet')), findsNothing);
      expect(find.text(title), findsOneWidget);
      expect(find.text('Seçilen Mevki:'), findsNothing);
      expect(find.text('SEÇİLEN MEVKİ'), findsNothing);
      final chosen = find.byKey(const Key('secilen-mevki'));
      expect(
        find.descendant(of: chosen, matching: find.byType(Text)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: chosen, matching: find.text('Yargıç')),
        findsOneWidget,
      );
      expect(find.text('Mevki Onaylandı'), findsNothing);
      expect(find.text('Yargıç'), findsWidgets);
    }
    expect(sawStamp, isTrue);

    await tester.pump(const Duration(milliseconds: 500));
    for (var i = 0; i < 20 && find.text(title).evaluate().isNotEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.text(title), findsNothing);
    expect(find.text('ONAYLANDI'), findsNothing);
    expect(find.byKey(const Key('gelen-kabul')), findsNothing);

    final people = await HiveDatabaseService.getDavaParticipants(id);
    final mine = people.where(
      (participant) =>
          (participant['userEmail']?.toString() ?? '').toLowerCase() == _email,
    );
    expect(mine, isNotEmpty);
    expect(mine.single['mevkii'], 'Yargıç');
    expect(mine.single['status'], 'accepted');
    expect(_hasIncoming(_email, id), isFalse);
    expect(_hasIncoming(_other, id), isTrue);
    await _release(tester);
  });
}

Finder get _confirmButton {
  return find.descendant(
    of: find.byKey(const Key('gorevi-onayla')),
    matching: find.byType(ElevatedButton),
  );
}

Finder _buttonLabel(Key key) {
  return find.descendant(of: find.byKey(key), matching: find.byType(Text));
}

String _buttonText(WidgetTester tester, Key key) {
  return tester.widget<Text>(_buttonLabel(key)).data ?? '';
}

bool _hasIncoming(String email, String id) {
  return HiveDatabaseService.getIncomingDavalar(email).any((dava) {
    final itemId = (dava['id'] ?? '').toString();
    final davaId = (dava['davaId'] ?? '').toString();
    return itemId == id || davaId == id;
  });
}

Future<void> _openRoles(WidgetTester tester) async {
  await tester.ensureVisible(find.byKey(const Key('gelen-kabul')));
  await tester.tap(find.byKey(const Key('gelen-kabul')));
  await tester.pump();
  await tester.pump(SeyirTokens.motion);
  for (var i = 0; i < 20 && find.text('Vazgeç').evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Future<void> _release(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 2));
}

Map<String, dynamic> _incoming({
  required String id,
  required String adi,
  DateTime? openedAt,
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
  };
}

Dava _dava({
  required String id,
  required String adi,
  DateTime? openedAt,
  String mevkii = '',
  bool roleLocked = false,
}) {
  return Dava(
    id: id,
    adi: adi,
    davali: 'Selim Aras',
    mevkii: mevkii,
    kalanSure: '100 saat',
    profilResmi: 'lib/icons/03_davala_ana_icon.png',
    davaKonusu: 'Konu',
    davaci: 'Ayşe Demir',
    openedAt: openedAt,
    roleLocked: roleLocked,
  );
}

Future<void> _pumpCard(
  WidgetTester tester,
  Dava dava, {
  Size size = const Size(480, 2200),
  bool disableAnimations = false,
  bool scaffold = false,
}) {
  return _pump(
    tester,
    FiveCardCaseInformation(dava: dava, userEmail: _email),
    size: size,
    disableAnimations: disableAnimations,
    scaffold: scaffold,
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  Size size = const Size(480, 2200),
  bool disableAnimations = false,
  bool scaffold = false,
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
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(disableAnimations: disableAnimations),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: scaffold ? Scaffold(body: home) : home,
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
