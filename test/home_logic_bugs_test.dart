import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/services/hive_database_service.dart';
import 'package:its19/utils/feed_engagement.dart';
import 'package:its19/utils/verified_badge_access.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    final Directory hiveDir = Directory('/tmp/home-logic-bugs-hive');
    if (hiveDir.existsSync()) hiveDir.deleteSync(recursive: true);
    hiveDir.createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => hiveDir.path,
    );
    await HiveDatabaseService.initialize();
  });

  setUp(() async {
    await HiveDatabaseService.clearAllData();
    HiveDatabaseService.quotaNow = DateTime.now;
  });

  tearDown(() {
    HiveDatabaseService.quotaNow = DateTime.now;
  });

  test('zil yalnızca okunmamış uyarıları sayar ve açılınca okundu olur', () async {
    const String email = 'yargic@example.com';
    await HiveDatabaseService.replaceBildirimler(email, <Map<String, dynamic>>[
      <String, dynamic>{'id': 'eski', 'uyariMesaji': 'Eski kayıt'},
      <String, dynamic>{
        'id': 'okundu',
        'isRead': true,
        'uyariMesaji': 'Okunmuş',
      },
      <String, dynamic>{
        'id': 'yeni',
        'isRead': false,
        'uyariMesaji': 'Yeni uyarı',
      },
    ]);

    expect(HiveDatabaseService.countUnreadBildirimler(email), 1);

    await HiveDatabaseService.markBildirimlerRead(email);

    expect(HiveDatabaseService.countUnreadBildirimler(email), 0);
    final List<Map<String, dynamic>> stored =
        HiveDatabaseService.getBildirimler(email);
    expect(stored.every((Map<String, dynamic> item) => item['isRead'] == true), isTrue);
  });

  test('iptal edilen dava günlük kotayı düşürmez', () async {
    const String email = 'kota@example.com';
    HiveDatabaseService.quotaNow = () => DateTime(2026, 12, 2, 10);

    expect(HiveDatabaseService.getRemainingDavaAcHours(email), 19);

    final bool cancelled = await HiveDatabaseService.consumeDavaQuotaIfCreated(
      email: email,
      created: false,
    );
    expect(cancelled, isFalse);
    expect(HiveDatabaseService.getRemainingDavaAcHours(email), 19);
    expect(HiveDatabaseService.canUserOpenDava(email), isTrue);

    final bool created = await HiveDatabaseService.consumeDavaQuotaIfCreated(
      email: email,
      created: true,
    );
    expect(created, isTrue);
    expect(HiveDatabaseService.getRemainingDavaAcHours(email), 18);
  });

  test('saat geri alınırsa günlük kota sıfırlanmaz', () async {
    const String email = 'saat@example.com';
    HiveDatabaseService.quotaNow = () => DateTime(2026, 12, 2, 15);
    await HiveDatabaseService.consumeDavaQuotaIfCreated(
      email: email,
      created: true,
    );
    expect(HiveDatabaseService.getRemainingDavaAcHours(email), 18);

    HiveDatabaseService.quotaNow = () => DateTime(2026, 12, 1, 8);
    expect(HiveDatabaseService.getRemainingDavaAcHours(email), 18);
    expect(HiveDatabaseService.canUserOpenDava(email), isTrue);

    await HiveDatabaseService.consumeDavaQuotaIfCreated(
      email: email,
      created: true,
    );
    expect(HiveDatabaseService.getRemainingDavaAcHours(email), 17);
  });

  test('çift dokunuş beğeniyi bir kez artırır', () {
    final FeedEngagement engagement = FeedEngagement();
    final Map<String, dynamic> post = <String, dynamic>{
      'id': 'post-1',
      'payload': <String, dynamic>{
        'likes': 4,
        'userLiked': false,
        'retweets': 1,
        'userRetweeted': false,
      },
    };

    final Map<String, dynamic>? first = engagement.beginToggle(post, 'like');
    final Map<String, dynamic>? second = engagement.beginToggle(post, 'like');

    expect(first, isNotNull);
    expect(first!['payload']['likes'], 5);
    expect(first['payload']['userLiked'], isTrue);
    expect(second, isNull);
    expect(feedCount((post['payload'] as Map)['likes']), 4);

    engagement.end('post-1');
    final Map<String, dynamic>? third = engagement.beginToggle(first, 'like');
    expect(third!['payload']['likes'], 4);
    expect(third['payload']['userLiked'], isFalse);
  });

  test('yayında ve admin olmayanda mavi tik uzun basması kapalıdır', () {
    expect(
      canLongPressVerifiedManager(debugMode: false, isAdmin: false),
      isFalse,
    );
    expect(
      canLongPressVerifiedManager(debugMode: false, isAdmin: true),
      isFalse,
    );
    expect(
      canLongPressVerifiedManager(debugMode: true, isAdmin: false),
      isFalse,
    );
    expect(
      canLongPressVerifiedManager(debugMode: true, isAdmin: true),
      isTrue,
    );
  });
}
