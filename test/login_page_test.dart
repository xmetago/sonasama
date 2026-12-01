import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/main.dart';
import 'package:its19/models/registration_model.dart';
import 'package:its19/providers/auth_provider.dart';
import 'package:its19/providers/dava_provider.dart';
import 'package:its19/services/hive_database_service.dart';
import 'package:its19/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _mixedEmail = 'Ali@X.com';
const _password = 'DogruSifre1!';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final hiveDir = Directory('/tmp/login-page-hive');
    if (hiveDir.existsSync()) {
      hiveDir.deleteSync(recursive: true);
    }
    hiveDir.createSync(recursive: true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (MethodCall call) async => hiveDir.path,
    );
    await HiveDatabaseService.initialize();
    if (HiveDatabaseService.getRegistrationByEmail(_mixedEmail) == null) {
      await HiveDatabaseService.addRegistration(
        RegistrationModel(
          id: 'login-ali',
          judgeName: 'AliYargic',
          email: _mixedEmail,
          password: _password,
          country: 'Türkiye',
          oath: true,
          isEmailVerified: true,
          isActive: true,
          createdAt: DateTime(2024, 1, 1),
          lastLoginAt: DateTime(2024, 6, 1),
        ),
      );
    }
  });

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('normalizeEmail trims and lowercases', () {
    expect(HiveDatabaseService.normalizeEmail(' Ali@X.com '), 'ali@x.com');
    expect(HiveDatabaseService.normalizeEmail(''), '');
  });

  test('hive lookup matches an existing mixed-case record', () {
    final found = HiveDatabaseService.getRegistrationByEmail(' ali@x.com ');
    expect(found?.id, 'login-ali');
    expect(found?.email, _mixedEmail);
    expect(HiveDatabaseService.getRegistrationByEmail('ALI@x.com')?.id, 'login-ali');
  });

  test('login reports a specific turkish reason', () async {
    final missing = AuthProvider();
    expect(await missing.login('yok@example.com', 'x'), isFalse);
    expect(missing.error, 'Bu e-posta ile kayıtlı bir hesap bulunamadı.');
    expect(missing.error, isNot('Giriş yapılırken hata oluştu'));

    final wrong = AuthProvider();
    expect(await wrong.login(' Ali@X.com ', 'yanlis'), isFalse);
    expect(wrong.error, 'Şifre hatalı.');

    final ok = AuthProvider();
    expect(await ok.login(' Ali@X.com ', _password), isTrue);
    expect(ok.currentUser?.email, _mixedEmail);
  });

  testWidgets('remember-me fills the email field', (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{
      'remember_me': true,
      'remembered_email': ' Ali@X.com ',
      'remembered_password': 'gizli-olmamali',
    });
    await _pumpLogin(tester, Brightness.light);
    await tester.pump(const Duration(milliseconds: 200));

    expect(
      tester.widget<TextField>(find.byKey(const Key('login-email'))).controller?.text,
      'ali@x.com',
    );
    expect(
      tester.widget<TextField>(find.byKey(const Key('login-password'))).controller?.text,
      isEmpty,
    );
  });

  testWidgets('email error waits for unfocus', (tester) async {
    await _pumpLogin(tester, Brightness.light);
    await tester.enterText(find.byKey(const Key('login-email')), 'ali');
    await tester.pump();
    expect(find.text('Geçerli bir e-posta adresi giriniz.'), findsNothing);

    await tester.tap(find.byKey(const Key('login-password')));
    await tester.pump();
    expect(find.text('Geçerli bir e-posta adresi giriniz.'), findsOneWidget);
  });

  testWidgets('wrong password dialog shows the specific reason', (tester) async {
    await _pumpLogin(tester, Brightness.light, size: const Size(400, 900));
    await tester.enterText(find.byKey(const Key('login-email')), ' Ali@X.com ');
    await tester.enterText(find.byKey(const Key('login-password')), 'yanlis');
    await tester.tap(find.byKey(const Key('login-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Şifre hatalı.'), findsOneWidget);
    expect(find.text('Giriş yapılamadı'), findsOneWidget);
    expect(find.text('Giriş yapılırken hata oluştu'), findsNothing);
    expect(find.textContaining('Oops'), findsNothing);
  });

  testWidgets('login page does not overflow at 320 light', (tester) async {
    await _expectNoOverflow(tester, Brightness.light);
  });

  testWidgets('login page does not overflow at 320 dark', (tester) async {
    await _expectNoOverflow(tester, Brightness.dark);
  });
}

Future<void> _expectNoOverflow(WidgetTester tester, Brightness brightness) async {
  await _pumpLogin(
    tester,
    brightness,
    size: const Size(320, 640),
    textScale: 1.3,
  );
  expect(tester.takeException(), isNull);
  expect(find.textContaining('Günün Davası'), findsOneWidget);
  expect(find.textContaining('Haykıra Katıl'), findsOneWidget);
  expect(find.text('WhoBoom'), findsNothing);
  expect(find.text('KAYDET'), findsNothing);

  await tester.tap(find.widgetWithText(TextButton, 'Kaydol'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  expect(tester.takeException(), isNull);
  expect(find.text('Kaydol'), findsWidgets);
  expect(find.textContaining('yemin ederim'), findsOneWidget);
}

Future<void> _pumpLogin(
  WidgetTester tester,
  Brightness brightness, {
  Size size = const Size(400, 800),
  double textScale = 1,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final theme =
      brightness == Brightness.dark ? WhoBoomTheme.dark : WhoBoomTheme.light;
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => DavaProvider()),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: const WhoBoomLoginPage(),
      ),
    ),
  );
  await tester.pump();
}
