import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/models/registration_model.dart';
import 'package:its19/providers/auth_provider.dart';
import 'package:its19/services/content_report_store.dart';
import 'package:its19/services/credited_purchase_store.dart';
import 'package:its19/services/haykir_points_store.dart';
import 'package:its19/services/haykir_scoring.dart';
import 'package:its19/services/hive_database_service.dart';
import 'package:its19/services/password_hasher.dart';
import 'package:its19/services/star_purchase_credit.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final hiveDir = Directory('/tmp/release-readiness-hive');
    if (hiveDir.existsSync()) hiveDir.deleteSync(recursive: true);
    hiveDir.createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => hiveDir.path,
    );
    await HiveDatabaseService.initialize();
  });

  test('bilinmeyen ürün ve boş e-posta satın almayı tamamlamaz', () {
    final emptyEmail = planStarPurchase(
      pendingCompletePurchase: true,
      stars: 50,
      email: '  ',
      purchaseKey: 'order-1',
      alreadyCreditedIds: <String>{},
    );
    expect(emptyEmail.writeStars, isFalse);
    expect(emptyEmail.complete, isFalse);

    final unknownProduct = planStarPurchase(
      pendingCompletePurchase: true,
      stars: 0,
      email: 'uye@example.com',
      purchaseKey: 'order-2',
      alreadyCreditedIds: <String>{},
    );
    expect(unknownProduct.writeStars, isFalse);
    expect(unknownProduct.complete, isFalse);

    final first = planStarPurchase(
      pendingCompletePurchase: true,
      stars: 50,
      email: 'uye@example.com',
      purchaseKey: 'order-3',
      alreadyCreditedIds: <String>{},
    );
    expect(first.writeStars, isTrue);
    expect(first.complete, isTrue);

    final repeat = planStarPurchase(
      pendingCompletePurchase: true,
      stars: 50,
      email: 'baska@example.com',
      purchaseKey: 'order-3',
      alreadyCreditedIds: <String>{'order-3'},
    );
    expect(repeat.writeStars, isFalse);
    expect(repeat.complete, isTrue);
  });

  test('işlenen satın alma kimliği Hive da kalır', () async {
    await CreditedPurchaseStore.remember('order-kalici');
    expect(await CreditedPurchaseStore.contains('order-kalici'), isTrue);
    expect(await CreditedPurchaseStore.load(), contains('order-kalici'));
  });

  test('aynı haykır iki kez puanlanmaz', () async {
    const email = 'puan@example.com';
    await HiveDatabaseService.addHaykir(<String, dynamic>{
      'id': 'haykir-puan',
      'adi': 'Eşik',
      'userEmail': email,
      'createdAt': DateTime.now().toIso8601String(),
    });
    HaykirScoring.inFlight.clear();

    await Future.wait(<Future<bool>>[
      HaykirScoring.apply(
        haykirId: 'haykir-puan',
        destek: 2,
        kinaMa: 0,
        authorEmail: email,
        debugMode: true,
      ),
      HaykirScoring.apply(
        haykirId: 'haykir-puan',
        destek: 2,
        kinaMa: 0,
        authorEmail: email,
        debugMode: true,
      ),
    ]);

    expect(HaykirPointsStore.totalFor(email), 19);
    expect(
      HiveDatabaseService.getHaykir('haykir-puan')?['scoringApplied'],
      'true',
    );
  });

  test('albüm kopyası başlık, açıklama ve ayrı kimlik taşır', () async {
    const email = 'album@example.com';
    final albumId = await HiveDatabaseService.createAlbum(
      name: 'Asıl',
      userEmail: email,
      description: 'Albüm notu',
    );
    await HiveDatabaseService.addImageToAlbum(
      albumId: albumId,
      imageUrl: 'bir.png',
      title: 'İlk kare',
      description: 'Birinci açıklama',
    );
    await HiveDatabaseService.addImageToAlbum(
      albumId: albumId,
      imageUrl: 'iki.png',
      title: 'İkinci kare',
      description: 'İkinci açıklama',
    );

    final copyId = await HiveDatabaseService.copyAlbum(
      albumId: albumId,
      userEmail: email,
    );
    final copied = HiveDatabaseService.getAlbumImages(copyId);
    expect(copied, hasLength(2));
    final titles = copied.map((image) => image.title).toSet();
    final descriptions = copied.map((image) => image.description).toSet();
    expect(titles, containsAll(<String>['İlk kare', 'İkinci kare']));
    expect(
      descriptions,
      containsAll(<String>['Birinci açıklama', 'İkinci açıklama']),
    );
    expect(copied[0].id, isNot(copied[1].id));
    expect(copied.every((image) => image.id.startsWith('img_')), isTrue);
  });

  test('düz metin şifre girişte tuzlu özete döner', () async {
    const email = 'hash@example.com';
    const plain = 'EskiSifre1!';
    await HiveDatabaseService.addRegistration(
      RegistrationModel(
        id: 'hash-user',
        judgeName: 'Hash Yargıç',
        email: email,
        password: plain,
        country: 'Türkiye',
        oath: true,
        createdAt: DateTime(2024, 1, 1),
        lastLoginAt: DateTime(2024, 1, 1),
        isEmailVerified: true,
        isActive: true,
      ),
    );

    final auth = AuthProvider();
    expect(await auth.login(email, 'yanlis'), isFalse);
    expect(await auth.login(email, plain), isTrue);

    final stored = HiveDatabaseService.getRegistrationByEmail(email);
    expect(stored, isNotNull);
    expect(PasswordHasher.isHashed(stored!.password), isTrue);
    expect(stored.password.contains(plain), isFalse);
    expect(PasswordHasher.verify(stored.password, plain), isTrue);
    expect(await auth.login(email, plain), isTrue);
  });

  test('haykır destek eşiği üretimde 6.859, debugda 1', () {
    expect(kHaykirMinDestekProduction, 6.859);
    expect(haykirMinDestek(debugMode: false), kHaykirMinDestekProduction);
    expect(haykirMinDestek(debugMode: true), kHaykirMinDestekDebug);
  });

  test('içerik şikayeti Hive kaydına yazılır', () async {
    await ContentReportStore.add(
      contentType: 'haykir',
      contentId: 'haykir-sikayet',
      reason: 'Spam',
      reporterEmail: 'bildiren@example.com',
      authorEmail: 'yazar@example.com',
      summary: 'Deneme haykır',
    );
    final reports = await ContentReportStore.all();
    expect(
      reports.any(
        (report) =>
            report['contentId'] == 'haykir-sikayet' &&
            report['reason'] == 'Spam',
      ),
      isTrue,
    );
  });
}
