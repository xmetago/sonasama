import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:lottie/lottie.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:its19/data/direm_data.dart';
import 'package:its19/models/registration_model.dart';
import 'package:its19/providers/dava_provider.dart';
import 'package:its19/screens/haykir_page.dart';
import 'package:its19/screens/saved_haykirlar_page.dart';
import 'package:its19/services/hive_database_service.dart';
import 'package:its19/services/itibar_endeksi_service.dart';
import 'package:its19/services/statistics_analytics_service.dart';
import 'package:its19/theme/app_theme.dart';
import 'package:provider/provider.dart';

const _email = 'haykir.bug@example.com';
const _other = 'diger.haykir@example.com';

/// Düğmeden Hive yazan test, kendinden sonraki setUp temizliğini kilitler.
bool _skipBoxClear = false;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    await _loadTestFont();
    final hiveDir = Directory('/tmp/haykir-bugs-hive');
    if (hiveDir.existsSync()) hiveDir.deleteSync(recursive: true);
    hiveDir.createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => hiveDir.path,
    );
    await HiveDatabaseService.initialize();
    await ItibarEndeksiService.initialize();
    await _register(_email, 'Ayse Test', 'author-a');
    await _register(_other, 'Berk Test', 'author-b');
  });

  setUp(() async {
    for (final post in HiveDatabaseService.getHomeFeedPosts(userEmail: _email)) {
      HiveDatabaseService.removeHomeFeedPost(
        post['id']?.toString() ?? '',
        userEmail: _email,
      );
    }
    // Düğme işleyicisi Hive yazısını sahte zaman diliminde başlatınca kutu
    // kilidi bir sonraki clear()'i bekletir. O testten sonra temizliği atla.
    if (_skipBoxClear) {
      _skipBoxClear = false;
      return;
    }
    await HiveDatabaseService.getHaykirBox().clear();
    if (Hive.isBoxOpen('itibar_endeksi_box_v1')) {
      await Hive.box<dynamic>('itibar_endeksi_box_v1').clear();
    }
  });

  test('direm listelerinde tekrar ve boş kayıt yok', () {
    final seen = <String>{};
    expect(DiremData.categories, isNotEmpty);
    for (final category in DiremData.categories) {
      final local = <String>{};
      expect(category.diremler, isNotEmpty);
      for (final direm in category.diremler) {
        expect(direm.trim(), isNotEmpty, reason: category.name);
        expect(local.add(direm), isTrue, reason: '${category.name}: $direm');
        expect(seen.add(direm), isTrue, reason: 'kategoriler arası: $direm');
      }
    }

    final begenilen = DiremData.getDiremlerByCategory('Beğenilen');
    final uyelerden = DiremData.getDiremlerByCategory('Üyelerden');
    expect(begenilen.first, 'Simit, çay');
    expect(uyelerden.first, 'Ateşe Üfle');
    expect(begenilen.where((item) => item == 'Göğsünü Patlatma'), ['Göğsünü Patlatma']);
    expect(uyelerden.contains('Göğsünü Patlatma'), isFalse);
    expect(DiremData.getAllDiremler().contains('Gül'), isTrue);
  });

  test('yorum, beğeni, diren ve puan kayıtları haykır listesini boşaltmaz', () async {
    final older = DateTime(2026, 12, 1, 10).toIso8601String();
    final newer = DateTime(2026, 12, 2, 10).toIso8601String();
    await HiveDatabaseService.addHaykir(_haykir(
      id: 'h1',
      adi: 'Asil haykir',
      email: _email,
      createdAt: newer,
    ));
    await HiveDatabaseService.addHaykir(_haykir(
      id: 'h2',
      adi: 'Baska kullanici',
      email: _other,
      createdAt: older,
    ));
    await HiveDatabaseService.addHaykir(_haykir(
      id: 'kapali',
      adi: 'Kapali kayit',
      email: _email,
      createdAt: newer,
      isActive: 'false',
    ));

    await HiveDatabaseService.updateHaykirInteractionStats(
      haykirId: 'h1',
      userEmail: _email,
      action: 'like',
      isSaved: true,
    );
    final comment = await HiveDatabaseService.addHaykirComment(
      haykirId: 'h1',
      userEmail: _email,
      commentText: 'Ilk yorum',
    );
    expect(comment['success'], isTrue);

    await HiveDatabaseService.addOzelDirem('Eski ozel');
    await HiveDatabaseService.addUyelerdenDirem('Uye direni');
    await HiveDatabaseService.seedDiremCategories();

    final box = HiveDatabaseService.getHaykirBox();
    await box.put('user_points_$_email', <String, dynamic>{
      'totalPoints': '3',
      'history': <Map<String, dynamic>>[],
    });
    await box.put('hayalet_map', <String, dynamic>{
      'haykirId': 'h1',
      'likeCount': 9,
    });
    await box.put('bozuk_liste', <Map<String, dynamic>>[
      <String, dynamic>{'adi': 'hayalet'},
    ]);

    final active = HiveDatabaseService.getAllActiveHaykirislar();
    final activeIds = active.map((item) => item['id']).toList();
    expect(activeIds, ['h1', 'h2']);
    expect(activeIds.toSet().length, activeIds.length);

    expect(
      HiveDatabaseService.getUserHaykirislar(_email).map((item) => item['id']).toList(),
      ['h1'],
    );
    expect(
      HiveDatabaseService.getSavedHaykirlar(_email).map((item) => item['id']).toList(),
      ['h1'],
    );
    expect(HiveDatabaseService.getHaykirComments('h1'), isNotEmpty);

    final stats = await const HaykirStatisticsAnalyticsService().load();
    expect(stats.summary.totalHaykirislar, 2);
    expect(stats.alphabetical.map((item) => item.id).toSet(), {'h1', 'h2'});
  });

  test('hazır diren yazar olamaz ve I/İ anahtarı Türkçe normalize edilir', () async {
    expect(ItibarEndeksiService.normalizeDirenText('İzleri Yak'), 'izleri yak');
    expect(ItibarEndeksiService.normalizeDirenText('Işığı Yak'), 'ışığı yak');
    expect(ItibarEndeksiService.normalizeDirenText('IŞIĞI YAK'), 'ışığı yak');
    expect(ItibarEndeksiService.isPresetDiren('Gül'), isTrue);
    expect(ItibarEndeksiService.isPresetDiren('GÜL'), isTrue);
    expect(ItibarEndeksiService.isPresetDiren('Sokak direnci'), isFalse);

    await ItibarEndeksiService.registerDirenAuthor(
      text: 'Gül',
      authorUserId: 'author-a',
    );
    await ItibarEndeksiService.creditDirenReuse(
      text: 'Gül',
      usedByUserId: 'author-b',
    );
    await ItibarEndeksiService.registerDirenAuthor(
      text: 'Özel Diren',
      authorUserId: 'author-a',
    );
    await ItibarEndeksiService.registerDirenAuthor(
      text: 'özel diren',
      authorUserId: 'author-b',
    );
    await ItibarEndeksiService.creditDirenReuse(
      text: 'Özel Diren',
      usedByUserId: 'author-b',
    );
    await ItibarEndeksiService.creditDirenReuse(
      text: 'özel diren',
      usedByUserId: 'author-b',
    );

    final box = Hive.box<dynamic>('itibar_endeksi_box_v1');
    final authorKeys = box.keys
        .map((key) => key.toString())
        .where((key) => key.startsWith('diren_author:'))
        .toList();
    expect(authorKeys, ['diren_author:özel diren']);
    expect(box.get('diren_author:gül'), isNull);

    final events = box.get('events:author-a');
    expect(events, isA<List>());
    expect((events as List).length, 1);
    expect((events.first as Map)['points'], 1);
  });

  test('beğeni sayacı sıfırın altına inmez', () async {
    final box = HiveDatabaseService.getHaykirBox();
    await box.put('haykir_stats_like-floor', <String, dynamic>{
      'haykirId': 'like-floor',
      'likeCount': 0,
      'userLikes': <String>[_email],
    });
    await HiveDatabaseService.updateHaykirInteractionStats(
      haykirId: 'like-floor',
      userEmail: _email,
      action: 'like',
    );
    final stats = HiveDatabaseService.getHaykirInteractionStats(
      'like-floor',
      userEmail: _email,
    );
    expect(stats['likeCount'], 0);
    expect(stats['isLiked'], isFalse);
  });

  testWidgets('yeni taslak üstte eski kartın yayın durumunu almaz', (tester) async {
    await tester.runAsync(() => HiveDatabaseService.addHaykir(_haykir(
      id: 'eski-yayin',
      adi: 'Eski yayin',
      email: _email,
      createdAt: DateTime(2026, 12, 1, 8).toIso8601String(),
      published: 'true',
    )));

    await _pump(tester, const HaykirReloadHost(userEmail: _email));
    expect(find.text('Taslak'), findsNothing);
    expect(find.widgetWithText(ElevatedButton, 'Yayınlandı'), findsOneWidget);

    await tester.runAsync(() => HiveDatabaseService.addHaykir(_haykir(
      id: 'yeni-taslak',
      adi: 'Yeni taslak',
      email: _email,
      createdAt: DateTime(2026, 12, 6, 12).toIso8601String(),
      published: 'false',
    )));
    tester.state<HaykirReloadHostState>(find.byType(HaykirReloadHost)).reload();
    await tester.pump();

    expect(find.text('Taslak'), findsOneWidget);
    expect(find.text('Yeni taslak'), findsWidgets);
    final draftButton = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Haykır'),
    );
    expect(draftButton.onPressed, isNotNull);
    final publishedButton = tester.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Yayınlandı'),
    );
    expect(publishedButton.onPressed, isNull);
  });

  testWidgets('çift yayın tek seyir defteri postu bırakır', (tester) async {
    await tester.runAsync(() => HiveDatabaseService.addHaykir(_haykir(
      id: 'yayin-1',
      adi: 'Yayinlanacak',
      email: _email,
      createdAt: DateTime(2026, 12, 4).toIso8601String(),
      published: 'false',
    )));
    final stored = HiveDatabaseService.getHaykir('yayin-1')!;

    late BuildContext pageContext;
    await _pump(
      tester,
      Builder(
        builder: (context) {
          pageContext = context;
          return const SizedBox.shrink();
        },
      ),
    );

    final results = await tester.runAsync(() => Future.wait([
      publishHaykirToHomeFeed(
        context: pageContext,
        userEmail: _email,
        haykirData: stored,
      ),
      publishHaykirToHomeFeed(
        context: pageContext,
        userEmail: _email,
        haykirData: stored,
      ),
    ]));
    expect(results, [isTrue, isTrue]);

    HiveDatabaseService.addHomeFeedPost(<String, dynamic>{
      'id': 'haykir_retweet_yayin-1_1',
      'type': 'haykir',
      'createdAt': DateTime(2026, 12, 4, 1).toIso8601String(),
      'authorEmail': _email,
      'payload': <String, dynamic>{'haykirId': 'yayin-1', 'isRetweet': true},
    }, userEmail: _email);
    HiveDatabaseService.addHomeFeedPost(<String, dynamic>{
      'id': 'haykir_retweet_yayin-1_2',
      'type': 'haykir',
      'createdAt': DateTime(2026, 12, 4, 2).toIso8601String(),
      'authorEmail': _email,
      'payload': <String, dynamic>{'haykirId': 'yayin-1', 'isRetweet': true},
    }, userEmail: _email);
    HiveDatabaseService.addHomeFeedPost(<String, dynamic>{
      'id': 'haykir_yayin-1',
      'type': 'haykir',
      'createdAt': DateTime(2026, 12, 4, 3).toIso8601String(),
      'authorEmail': _email,
      'payload': <String, dynamic>{'haykirId': 'yayin-1', 'slogan': 'guncel'},
    }, userEmail: _email);

    final posts = HiveDatabaseService.getHomeFeedPosts(userEmail: _email);
    final ids = posts.map((post) => post['id']).toList();
    expect(ids.where((id) => id == 'haykir_yayin-1'), ['haykir_yayin-1']);
    expect(ids.where((id) => id.toString().startsWith('haykir_retweet_')), hasLength(2));
    final updated = posts.firstWhere((post) => post['id'] == 'haykir_yayin-1');
    expect((updated['payload'] as Map)['slogan'], 'guncel');
  });

  testWidgets('kaydedilenler sayfası yükleme sonunda kaydı gösterir', (tester) async {
    await tester.runAsync(() => HiveDatabaseService.addHaykir(_haykir(
      id: 'kayitli',
      adi: 'Kayitli haykir',
      email: _email,
      createdAt: DateTime(2026, 12, 5).toIso8601String(),
      published: 'true',
    )));
    await tester.runAsync(() => HiveDatabaseService.updateHaykirInteractionStats(
      haykirId: 'kayitli',
      userEmail: _email,
      isSaved: true,
    ));

    await _pump(
      tester,
      const SavedHaykirlarPage(userEmail: _email),
      size: const Size(430, 1400),
    );
    await tester.pump();

    expect(find.text('Kaydedilen haykırlar yükleniyor...'), findsNothing);
    expect(find.text('Kayitli haykir'), findsOneWidget);
  });

  testWidgets('Ekle ve Kartı hazırla aynı direni tek listeye yazar', (tester) async {
    _skipBoxClear = true;
    await _pump(
      tester,
      const HaykirPage(userEmail: _email, initialShowForm: true),
      size: const Size(430, 2200),
    );

    final diremField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.hintText == 'Başka Bir Direniş Yaz ',
    );
    await tester.ensureVisible(diremField);
    await tester.enterText(diremField, 'Sokak direnci');
    await tester.pump();
    await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Ekle'));
    await tester.tap(find.widgetWithText(ElevatedButton, 'Ekle'));
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump();
    await _waitUntil(tester, () {
      final listed = HiveDatabaseService.getUyelerdenDiremler().contains('Sokak direnci');
      final authored = Hive.isBoxOpen('itibar_endeksi_box_v1') &&
          Hive.box<dynamic>('itibar_endeksi_box_v1').get('diren_author:sokak direnci') != null;
      return listed && authored;
    });

    expect(HiveDatabaseService.getUyelerdenDiremler(), ['Sokak direnci']);
    expect(HiveDatabaseService.getOzelDiremler(), isEmpty);
    expect(find.text('Sokak direnci'), findsWidgets);

    await tester.enterText(diremField, 'Gül');
    await tester.pump();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Ekle'));
    await tester.pump();
    await _waitUntil(tester, () => false, turns: 4);
    expect(HiveDatabaseService.getUyelerdenDiremler(), ['Sokak direnci']);
    expect(
      Hive.box<dynamic>('itibar_endeksi_box_v1').get('diren_author:gül'),
      isNull,
    );

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Gece lambasi');
    await tester.enterText(fields.at(1), 'Sessiz kalmak yetmez');
    await tester.enterText(diremField, 'Kart direnci');
    final detail = find.byWidgetPredicate(
      (widget) =>
          widget is TextField &&
          widget.decoration?.labelText == 'Haykır Detayı (Zorunlu)',
    );
    await tester.ensureVisible(detail);
    await tester.enterText(detail, 'Bu detay en az on dokuz karakterdir.');
    await tester.pump();

    final prepare = find.widgetWithText(ElevatedButton, 'Kartı hazırla');
    await tester.ensureVisible(prepare);
    await tester.tap(prepare);
    await tester.pump();
    await _waitUntil(tester, () {
      return HiveDatabaseService.getUserHaykirislar(_email)
          .any((haykir) => haykir['adi'] == 'Gece lambasi');
    });

    expect(HiveDatabaseService.getUyelerdenDiremler(), contains('Kart direnci'));
    expect(HiveDatabaseService.getOzelDiremler(), isEmpty);
    final mine = HiveDatabaseService.getUserHaykirislar(_email)
        .where((haykir) => haykir['adi'] == 'Gece lambasi')
        .toList();
    expect(mine, hasLength(1));
    expect(mine.single['direme'], 'Kart direnci');
    final authors = Hive.box<dynamic>('itibar_endeksi_box_v1')
        .keys
        .map((key) => key.toString())
        .where((key) => key.startsWith('diren_author:'))
        .toList();
    expect(authors, contains('diren_author:kart direnci'));
    expect(authors, contains('diren_author:sokak direnci'));
  });

  testWidgets('seçilen diren animasyonu döngüye girmez', (tester) async {
    tester.view.physicalSize = const Size(430, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => DavaProvider()),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: WhoBoomTheme.light,
          home: const HaykirPage(
            userEmail: _email,
            initialShowForm: true,
            initialDirem: 'Ateşi Yak',
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Seçilen diren:'), findsOneWidget);
    final animations = tester
        .widgetList<LottieBuilder>(find.byType(LottieBuilder))
        .toList();
    expect(animations, hasLength(1));
    expect(animations.single.repeat, isFalse);
    expect(animations.single.frameRate, const FrameRate(30));
    expect(animations.single.renderCache, RenderCache.raster);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}

Future<void> _register(String email, String name, String id) async {
  if (HiveDatabaseService.getRegistrationByEmail(email) != null) return;
  await HiveDatabaseService.addRegistration(
    RegistrationModel(
      id: id,
      judgeName: name,
      email: email,
      password: 'test',
      country: 'Türkiye',
      oath: true,
      createdAt: DateTime(2024, 1, 1),
      lastLoginAt: DateTime(2024, 6, 1),
    ),
  );
}

Map<String, dynamic> _haykir({
  required String id,
  required String adi,
  required String email,
  required String createdAt,
  String published = 'true',
  String isActive = 'true',
}) {
  return <String, dynamic>{
    'id': id,
    'adi': adi,
    'slogan': 'Slogan',
    'direme': 'Gül',
    'detaylar': 'Detay metni yeterince uzun olsun.',
    'userEmail': email,
    'createdAt': createdAt,
    'isActive': isActive,
    'isPublishedOnCard': published,
    'isVisibleInHaykirPage': 'true',
  };
}

Future<void> _loadTestFont() async {
  final file = File('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf');
  if (!file.existsSync()) return;
  final loader = FontLoader('cocon');
  loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  await loader.load();
}

/// Düğme işleyicisindeki Hive beklemeleri sahte zaman ile gerçek G/Ç arasında ilerler.
Future<void> _waitUntil(
  WidgetTester tester,
  bool Function() ready, {
  int turns = 25,
}) async {
  for (var i = 0; i < turns; i++) {
    if (ready()) return;
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
  }
  await tester.pump();
}

Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  Size size = const Size(430, 1900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => DavaProvider()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: WhoBoomTheme.light,
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: home,
      ),
    ),
  );
  await tester.pump();
}

class HaykirReloadHost extends StatefulWidget {
  const HaykirReloadHost({super.key, required this.userEmail});

  final String userEmail;

  @override
  State<HaykirReloadHost> createState() => HaykirReloadHostState();
}

class HaykirReloadHostState extends State<HaykirReloadHost> {
  void reload() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return HaykirPage(userEmail: widget.userEmail);
  }
}
