import 'package:flutter/material.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/theme/app_theme.dart';
import 'package:its19/theme/seyir_tokens.dart';
import 'package:its19/widgets/common_header_widgets.dart';

/// Üst şerit açıkken dört ikon merkezi eşit aralıklı olmalı ve dar ekranda taşmamalı.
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
    final Offset friend = tester.getCenter(find.byIcon(MdiIcons.accountHeart));
    final Offset phone = tester.getCenter(find.byIcon(MdiIcons.phoneClassic));
    final Offset bell = tester.getCenter(find.byIcon(MdiIcons.bell));
    final Offset menu = tester.getCenter(find.byIcon(MdiIcons.menuOpen));

    expect(friend.dx, lessThan(phone.dx));
    expect(phone.dx, lessThan(bell.dx));
    expect(bell.dx, lessThan(menu.dx));

    final double gapFriendPhone = phone.dx - friend.dx;
    final double gapPhoneBell = bell.dx - phone.dx;
    final double gapBellMenu = menu.dx - bell.dx;
    expect((gapFriendPhone - gapPhoneBell).abs(), lessThanOrEqualTo(1));
    expect((gapPhoneBell - gapBellMenu).abs(), lessThanOrEqualTo(1));
    expect(gapFriendPhone, greaterThan(SeyirTokens.tapTarget));

    final Rect row = tester.getRect(headerRow());
    final double leading = friend.dx - row.left;
    final double trailing = row.right - menu.dx;
    expect((leading - trailing).abs(), lessThanOrEqualTo(1));

    const double half = SeyirTokens.tapTarget / 2;
    final double edgeGap = leading - half;
    final double betweenEdges = gapFriendPhone - SeyirTokens.tapTarget;
    expect((edgeGap - betweenEdges).abs(), lessThanOrEqualTo(1));
    expect(
      (row.right - (menu.dx + half) - betweenEdges).abs(),
      lessThanOrEqualTo(1),
    );
  }

  void expectClosedOnTheRight(WidgetTester tester) {
    expect(find.byIcon(MdiIcons.accountHeart), findsNothing);
    expect(find.byIcon(MdiIcons.phoneClassic), findsNothing);
    expect(find.byIcon(MdiIcons.accountHeart).hitTestable(), findsNothing);
    expect(find.byIcon(MdiIcons.phoneClassic).hitTestable(), findsNothing);

    final Offset bell = tester.getCenter(find.byIcon(MdiIcons.bell));
    final Offset menu = tester.getCenter(find.byIcon(MdiIcons.menuOpen));
    expect(
      menu.dx - bell.dx,
      closeTo(SeyirTokens.tapTarget + SeyirTokens.space2, 1),
    );

    final Rect row = tester.getRect(headerRow());
    expect(menu.dx + SeyirTokens.tapTarget / 2, closeTo(row.right, 1));
    expect(bell.dx, greaterThan(row.left + row.width / 2));
  }

  testWidgets('320 genişlikte açık menü ikonları eşit dağılır ve taşmaz',
      (tester) async {
    await pumpHeader(tester, WhoBoomTheme.light);

    expectClosedOnTheRight(tester);

    await openMenu(tester);
    expectEvenlySpread(tester);
    expect(find.byIcon(MdiIcons.accountHeart).hitTestable(), findsOneWidget);
    expect(find.byIcon(MdiIcons.phoneClassic).hitTestable(), findsOneWidget);
    expect(tester.getSize(find.byType(OneFriendPhoneBellMenu)).width,
        lessThanOrEqualTo(320));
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
