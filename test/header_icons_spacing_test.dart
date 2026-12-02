import 'package:flutter/material.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/theme/app_theme.dart';
import 'package:its19/theme/seyir_tokens.dart';
import 'package:its19/utils/home_navigation.dart';
import 'package:its19/widgets/common_header_widgets.dart';

/// Üst şerit açıkken beş ikon merkezi eşit aralıklı olmalı ve dar ekranda taşmamalı.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pumpHeader(WidgetTester tester, ThemeData theme) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        builder: (BuildContext context, Widget? child) {
          final MediaQueryData media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: const Scaffold(
          body: OneFriendPhoneBellMenu(),
        ),
      ),
    );
    await tester.pump();
  }

  Finder headerRow() {
    return find.descendant(
      of: find.byType(OneFriendPhoneBellMenu),
      matching: find.byType(Row),
    );
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byIcon(MdiIcons.menuOpen));
    await tester.pumpAndSettle();
  }

  void expectEvenlySpread(WidgetTester tester) {
    final List<double> centers = <double>[
      tester.getCenter(find.byIcon(MdiIcons.accountHeart)).dx,
      tester.getCenter(find.byIcon(MdiIcons.phoneClassic)).dx,
      tester.getCenter(find.byIcon(MdiIcons.chatOutline)).dx,
      tester.getCenter(find.byIcon(MdiIcons.bell)).dx,
      tester.getCenter(find.byIcon(MdiIcons.menuOpen)).dx,
    ];
    for (int i = 1; i < centers.length; i++) {
      expect(centers[i], greaterThan(centers[i - 1]));
    }

    final List<double> gaps = <double>[
      for (int i = 1; i < centers.length; i++) centers[i] - centers[i - 1],
    ];
    for (int i = 1; i < gaps.length; i++) {
      expect((gaps[i] - gaps[0]).abs(), lessThanOrEqualTo(1));
    }
    expect(gaps[0], greaterThan(SeyirTokens.tapTarget));

    final Rect row = tester.getRect(headerRow());
    final double leading = centers.first - row.left;
    final double trailing = row.right - centers.last;
    expect((leading - trailing).abs(), lessThanOrEqualTo(1));

    const double half = SeyirTokens.tapTarget / 2;
    final double edgeGap = leading - half;
    final double betweenEdges = gaps[0] - SeyirTokens.tapTarget;
    expect((edgeGap - betweenEdges).abs(), lessThanOrEqualTo(1));
    expect(
      (row.right - (centers.last + half) - betweenEdges).abs(),
      lessThanOrEqualTo(1),
    );
  }

  void expectClosedOnTheRight(WidgetTester tester) {
    expect(find.byIcon(MdiIcons.accountHeart), findsNothing);
    expect(find.byIcon(MdiIcons.phoneClassic), findsNothing);
    expect(find.byIcon(MdiIcons.accountHeart).hitTestable(), findsNothing);
    expect(find.byIcon(MdiIcons.phoneClassic).hitTestable(), findsNothing);
    expect(find.byIcon(MdiIcons.chatOutline).hitTestable(), findsOneWidget);

    final Offset chat = tester.getCenter(find.byIcon(MdiIcons.chatOutline));
    final Offset bell = tester.getCenter(find.byIcon(MdiIcons.bell));
    final Offset menu = tester.getCenter(find.byIcon(MdiIcons.menuOpen));
    expect(chat.dx, lessThan(bell.dx));
    expect(bell.dx, lessThan(menu.dx));
    expect(
      bell.dx - chat.dx,
      closeTo(SeyirTokens.tapTarget + SeyirTokens.space2, 1),
    );
    expect(
      menu.dx - bell.dx,
      closeTo(SeyirTokens.tapTarget + SeyirTokens.space2, 1),
    );

    final Rect row = tester.getRect(headerRow());
    expect(menu.dx + SeyirTokens.tapTarget / 2, closeTo(row.right, 1));
    expect(chat.dx, greaterThan(row.left + row.width / 2));
  }

  testWidgets('320 genişlikte açık menü ikonları eşit dağılır ve taşmaz',
      (tester) async {
    await pumpHeader(tester, WhoBoomTheme.light);

    expectClosedOnTheRight(tester);

    await openMenu(tester);
    expectEvenlySpread(tester);
    expect(find.byIcon(MdiIcons.accountHeart).hitTestable(), findsOneWidget);
    expect(find.byIcon(MdiIcons.phoneClassic).hitTestable(), findsOneWidget);
    expect(find.byIcon(MdiIcons.chatOutline).hitTestable(), findsOneWidget);
    expect(tester.getSize(find.byType(OneFriendPhoneBellMenu)).width,
        lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });

  testWidgets('logo satırında sohbet ikonu yok', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: WhoBoomTheme.light,
        builder: (BuildContext context, Widget? child) {
          final MediaQueryData media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: const Scaffold(
          body: ZeroWhoboomSearchMessage(userEmail: 'yargic@example.com'),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(WhoBoomMark), findsOneWidget);
    expect(find.byIcon(MdiIcons.chatOutline), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('koyu temada da eşit dağılır ve taşmaz', (tester) async {
    await pumpHeader(tester, WhoBoomTheme.dark);

    expectClosedOnTheRight(tester);
    await openMenu(tester);
    expectEvenlySpread(tester);
    expect(tester.getSize(find.byType(OneFriendPhoneBellMenu)).width,
        lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);
  });
}
