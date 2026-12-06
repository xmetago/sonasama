import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/providers/dava_provider.dart';
import 'package:its19/screens/gelen_davalar_ozet_page.dart';
import 'package:its19/screens/gelen_davalar_page.dart';
import 'package:its19/services/dava_auto_assign_service.dart';
import 'package:its19/services/hive_database_service.dart';
import 'package:its19/services/incoming_role_assignment.dart';
import 'package:its19/theme/app_theme.dart';
import 'package:provider/provider.dart';

const _accepter = 'kabul.eden@example.com';
const _other = 'diger.yargic@example.com';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    Directory('/tmp/gelen-davalar-bugs-hive').createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => '/tmp/gelen-davalar-bugs-hive',
    );
    await HiveDatabaseService.initialize();
  });

  setUp(() {
    HiveDatabaseService.clearIncomingDavalar(_accepter);
    HiveDatabaseService.clearIncomingDavalar(_other);
  });

  test('kabul yalnızca kabul edenin gelen kutusundan düşer', () async {
    const id = 'accept-scope-1';
    final row = _incoming(id: id, adi: 'Ortak dava');
    HiveDatabaseService.addIncomingDava(
      _accepter,
      Map<String, dynamic>.from(row),
    );
    HiveDatabaseService.addIncomingDava(_other, Map<String, dynamic>.from(row));

    final provider = DavaProvider();
    final ok = await provider.acceptDava(<String, dynamic>{
      'id': id,
      'davaId': id,
      'adi': 'Ortak dava',
      'userEmail': _accepter,
      'userRole': 'Yargıç',
      'mevkii': 'Yargıç',
    });

    expect(ok, isTrue);
    expect(
      HiveDatabaseService.getIncomingDavalar(_accepter)
          .any((dava) => dava['id'] == id),
      isFalse,
    );
    expect(
      HiveDatabaseService.getIncomingDavalar(_other)
          .any((dava) => dava['id'] == id),
      isTrue,
    );
  });

  test('alınmış mevki başka kabulde aynı sıkıştırılmış rolle yakalanır', () {
    final taken = DavaAutoAssignService.roleTakenByOtherAccepted(
      participants: [
        {'userEmail': _other, 'status': 'accepted', 'mevkii': 'Yargıç'},
        {'userEmail': _accepter, 'status': 'pending', 'mevkii': ''},
      ],
      role: 'yargic',
      actorEmail: _accepter,
    );
    expect(taken, isTrue);
    expect(
      DavaAutoAssignService.roleTakenByOtherAccepted(
        participants: [
          {'userEmail': _accepter, 'status': 'accepted', 'mevkii': 'Yargıç'},
        ],
        role: 'Yargıç',
        actorEmail: _accepter,
      ),
      isFalse,
    );
  });

  test(
    'gelen davalar openedAt yoksa createdAt ile yeniden eskiye sıralanır',
    () {
      final anchor = DateTime.utc(2026, 6, 1, 12);
      HiveDatabaseService.addIncomingDava(
        _accepter,
        _incoming(id: 'created-only', adi: 'Yalnız kayıt', createdAt: anchor),
      );
      HiveDatabaseService.addIncomingDava(
        _accepter,
        _incoming(
          id: 'opened-old',
          adi: 'Eski açılış',
          openedAt: anchor.subtract(const Duration(days: 2)),
          createdAt: anchor.add(const Duration(days: 5)),
        ),
      );
      HiveDatabaseService.addIncomingDava(
        _accepter,
        _incoming(
          id: 'opened-new',
          adi: 'Yeni açılış',
          openedAt: anchor.add(const Duration(hours: 3)),
        ),
      );
      HiveDatabaseService.addIncomingDava(
        _accepter,
        _incoming(id: 'undated', adi: 'Tarihsiz'),
      );

      final ids = HiveDatabaseService.getIncomingDavalar(_accepter)
          .map((dava) => dava['id'])
          .toList();
      expect(ids, ['opened-new', 'created-only', 'opened-old', 'undated']);
    },
  );

  test(
    'davacı ve davalı kilitlenir, grup ayrı durur, yargıç mevkii boş kalır',
    () {
      final davaci = IncomingRoleAssignment.fields(
        recipientEmail: _accepter,
        openerEmail: _accepter,
        defendantEmail: _other,
        groupName: 'Arkadaşlar',
      );
      final davali = IncomingRoleAssignment.fields(
        recipientEmail: _other,
        openerEmail: _accepter,
        defendantEmail: _other,
        groupName: 'Arkadaşlar',
      );
      final judge = IncomingRoleAssignment.fields(
        recipientEmail: 'yargic@example.com',
        openerEmail: _accepter,
        defendantEmail: _other,
        groupName: 'Arkadaşlar',
      );

      expect(davaci['roleLocked'], isTrue);
      expect(davaci['mevkii'], IncomingRoleAssignment.davaciRole);
      expect(davaci['grup'], 'Arkadaşlar');
      expect(davali['mevkii'], IncomingRoleAssignment.davaliRole);
      expect(davali['roleLocked'], isTrue);
      expect(judge['roleLocked'], isFalse);
      expect(judge.containsKey('mevkii'), isFalse);
      expect(judge['grup'], 'Arkadaşlar');
    },
  );

  testWidgets('alınmış mevki listede Alındı olarak durur', (tester) async {
    const id = 'taken-role-1';
    await HiveDatabaseService.markDavaParticipantStatus(
      davaId: id,
      userEmail: _other,
      status: 'accepted',
      extra: {'mevkii': 'Yargıç', 'userRole': 'Yargıç'},
    );
    HiveDatabaseService.addIncomingDava(
      _accepter,
      _incoming(id: id, adi: 'Mevki dolu', openedAt: DateTime.now()),
    );

    await _pump(
      tester,
      FiveCardCaseInformation(
        dava: _dava(id: id, adi: 'Mevki dolu'),
        userEmail: _accepter,
      ),
    );

    await tester.ensureVisible(find.byKey(const Key('gelen-kabul')));
    await tester.tap(find.byKey(const Key('gelen-kabul')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Yargıç'), findsOneWidget);
    expect(find.text('Alındı'), findsOneWidget);
    expect(find.textContaining('gizleniyor'), findsNothing);
    expect(find.text('1.Jüri'), findsOneWidget);
    expect(find.text('Mevkinizi seçin'), findsOneWidget);
    expect(find.text('MEVKİNİZİ SEÇİNİZ'), findsNothing);
    await _release(tester);
  });

  testWidgets('sayfa açılışı dolu önbelleği Hive ile yeniler', (tester) async {
    HiveDatabaseService.addIncomingDava(
      _accepter,
      _incoming(id: 'stale-1', adi: 'Eski kayıt', openedAt: DateTime.now()),
    );
    final provider = DavaProvider();
    await provider.reloadIncomingDavalar(_accepter);
    provider.startWatchingIncoming(_accepter);
    provider.stopWatchingIncoming();
    expect(provider.currentUserEmail, _accepter);
    expect(provider.incomingDavalar.single['adi'], 'Eski kayıt');

    HiveDatabaseService.clearIncomingDavalar(_accepter);
    HiveDatabaseService.addIncomingDava(
      _accepter,
      _incoming(id: 'fresh-1', adi: 'Taze kayıt', openedAt: DateTime.now()),
    );

    await _pump(
      tester,
      const GelenDavalarPage(userEmail: _accepter),
      provider: provider,
      size: const Size(480, 1400),
    );
    await _waitFor(tester, 'Taze kayıt');

    expect(find.text('Taze kayıt'), findsOneWidget);
    expect(find.text('Eski kayıt'), findsNothing);
    await _release(tester);
  });

  testWidgets('süre çipi openedAt kullanır, ikisi de yoksa gizlenir', (
    tester,
  ) async {
    await _pump(
      tester,
      FiveCardCaseInformation(
        dava: _dava(
          id: 'opened-only',
          adi: 'Açılış tarihi',
          openedAt: DateTime.now().subtract(const Duration(hours: 2)),
        ),
        userEmail: _accepter,
      ),
    );
    expect(find.byKey(const Key('gelen-faz-opened-only')), findsOneWidget);
    expect(find.text('Mevki seçimi'), findsOneWidget);

    await _pump(
      tester,
      FiveCardCaseInformation(
        dava: _dava(id: 'no-date', adi: 'Tarihsiz dava'),
        userEmail: _accepter,
      ),
    );
    expect(find.byKey(const Key('gelen-faz-no-date')), findsNothing);
    expect(find.text('Mevki seçimi'), findsNothing);
    expect(find.text('Tarih belirtilmedi'), findsOneWidget);
    await _release(tester);
  });

  testWidgets(
    'özet sayfası her gelen dava için bir kart çizer ve 320de taşmaz',
    (tester) async {
      final opened = DateTime.now().subtract(const Duration(hours: 4));
      HiveDatabaseService.addIncomingDava(
        _accepter,
        _incoming(id: 'ozet-1', adi: 'Birinci künye', openedAt: opened),
      );
      HiveDatabaseService.addIncomingDava(
        _accepter,
        _incoming(
          id: 'ozet-2',
          adi: 'İkinci künye',
          openedAt: opened.subtract(const Duration(hours: 1)),
        ),
      );

      await _pump(
        tester,
        const GelenDavalarOzetPage(userEmail: _accepter),
        size: const Size(320, 2400),
        textScale: 1.3,
      );
      await _waitFor(tester, 'Birinci künye');
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
      expect(
        find.byType(GelenDavaOzetCard, skipOffstage: false),
        findsNWidgets(2),
      );
      expect(
        find.byKey(const Key('gelen-ozet-card-ozet-1'), skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.byKey(const Key('gelen-ozet-card-ozet-2'), skipOffstage: false),
        findsOneWidget,
      );
      expect(
        find.text(' || Dava Künyesi ||', skipOffstage: false),
        findsNWidgets(2),
      );
      expect(
        find
            .text('Temyiz Hakimi Kararı', skipOffstage: false)
            .evaluate()
            .length,
        greaterThan(0),
      );
      expect(
        find
            .text('Delil Türlerini İncele', skipOffstage: false)
            .evaluate()
            .length,
        greaterThan(0),
      );
      expect(
        find.text('8-HÜKÜM || ', skipOffstage: false).evaluate().length,
        0,
      );
      await _release(tester);
    },
  );
}

Future<void> _release(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(seconds: 2));
}

Map<String, dynamic> _incoming({
  required String id,
  required String adi,
  DateTime? openedAt,
  DateTime? createdAt,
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
    if (createdAt != null) 'createdAt': createdAt.toIso8601String(),
    'lifecycleStatus': 'AwaitingRole',
  };
}

Dava _dava({
  required String id,
  required String adi,
  DateTime? openedAt,
  DateTime? createdAt,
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
    openedAt: openedAt,
    createdAt: createdAt,
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  DavaProvider? provider,
  Size size = const Size(480, 1600),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    ChangeNotifierProvider<DavaProvider>.value(
      value: provider ?? DavaProvider(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: WhoBoomTheme.light,
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: true,
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: home,
      ),
    ),
  );
  await tester.pump();
}

Future<void> _waitFor(WidgetTester tester, String text) async {
  for (var i = 0; i < 20 && find.text(text).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}
