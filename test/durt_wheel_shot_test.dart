import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/theme/app_theme.dart';
import 'package:its19/theme/seyir_tokens.dart';
import 'package:its19/widgets/durt_wheel_sheet.dart';

/// Dürtme çarkı: sayfada yalnızca çark ve Gönder durur; bir dilime
/// dokununca o kelime seçilir ve Semantics ile okunur.
const List<DurtWheelWord> _fakeWords = <DurtWheelWord>[
  DurtWheelWord(kelime: 'İyi', icon: Icons.thumb_up_outlined),
  DurtWheelWord(
    kelime: 'Kötü',
    icon: Icons.thumb_down_outlined,
    fontWeight: FontWeight.w700,
  ),
  DurtWheelWord(kelime: 'Güzel', icon: Icons.favorite_outlined),
  DurtWheelWord(
    kelime: 'Fena',
    icon: Icons.warning_outlined,
    fontWeight: FontWeight.w700,
  ),
  DurtWheelWord(
    kelime: 'Hoş',
    icon: Icons.mood_outlined,
    fontWeight: FontWeight.w500,
  ),
  DurtWheelWord(
    kelime: 'Belki',
    icon: Icons.help_outlined,
    fontWeight: FontWeight.w500,
  ),
];

const List<IconData> _outlineIcons = <IconData>[
  Icons.thumb_up_outlined,
  Icons.thumb_down_outlined,
  Icons.sentiment_very_dissatisfied_outlined,
  Icons.star_outlined,
  Icons.favorite_outlined,
  Icons.warning_outlined,
  Icons.mood_outlined,
  Icons.face_outlined,
  Icons.block_outlined,
  Icons.cancel_outlined,
  Icons.sentiment_dissatisfied_outlined,
  Icons.bolt_outlined,
  Icons.psychology_outlined,
  Icons.close_outlined,
  Icons.help_outlined,
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (
      MethodCall call,
    ) async {
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> openSheet(
    WidgetTester tester, {
    required ThemeData theme,
    bool disableAnimations = false,
    Size size = const Size(390, 844),
    TextScaler textScaler = TextScaler.noScaling,
    double bottomInset = 0,
    Future<void> Function(String kelime)? onSend,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.viewPadding = FakeViewPadding(bottom: bottomInset);
    tester.view.padding = FakeViewPadding(bottom: bottomInset);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: theme,
        builder: (context, child) {
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: textScaler),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: Scaffold(
          body: Builder(
            builder: (context) {
              return Center(
                child: FilledButton(
                  onPressed: () {
                    final MediaQueryData media = MediaQuery.of(context);
                    showModalBottomSheet<void>(
                      context: context,
                      isScrollControlled: true,
                      enableDrag: false,
                      backgroundColor: Colors.transparent,
                      elevation: 0,
                      builder: (sheetContext) {
                        return MediaQuery(
                          data: media.copyWith(
                            disableAnimations: disableAnimations,
                          ),
                          child: DurtWheelSheet(
                            words: _fakeWords,
                            onSend: onSend ?? (_) async {},
                          ),
                        );
                      },
                    );
                  },
                  child: const Text('Aç'),
                ),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Aç'));
    await tester.pumpAndSettle();
  }

  Finder wheelSheet() => find.byKey(const Key('durt-wheel-sheet'));

  Finder gonderButton() => find.descendant(
        of: wheelSheet(),
        matching: find.widgetWithText(FilledButton, 'Gönder'),
      );

  String selectedWord(WidgetTester tester) {
    return tester
        .getSemantics(find.byKey(const Key('durt-selected-word')))
        .label;
  }

  void expectCalmChrome(WidgetTester tester, ThemeData theme) {
    final SeyirPalette palette = SeyirPalette(
      theme.colorScheme,
      theme.brightness,
    );

    final Icon slice = tester.widget<Icon>(
      find.descendant(
        of: find.byKey(const Key('durt-segment-İyi')),
        matching: find.byType(Icon),
      ),
    );
    expect(slice.icon, Icons.thumb_up_outlined);
    expect(slice.color, palette.textPrimary);
    expect(slice.color, isNot(SeyirTokens.brand));

    final Text sliceLabel = tester.widget<Text>(
      find.descendant(
        of: find.byKey(const Key('durt-segment-İyi')),
        matching: find.text('İyi'),
      ),
    );
    expect(sliceLabel.style?.color, palette.textPrimary);
    expect(sliceLabel.style?.color, isNot(SeyirTokens.brand));

    final FilledButton send = tester.widget<FilledButton>(gonderButton());
    expect(
      send.style?.backgroundColor?.resolve(const <WidgetState>{}),
      SeyirTokens.brand,
    );
    expect(tester.getSize(gonderButton()).height, greaterThanOrEqualTo(44));

    final Material sheet = tester.widget<Material>(wheelSheet());
    expect(sheet.color, palette.card);
    expect(sheet.elevation, 0);
    expect(sheet.borderRadius, SeyirTokens.radiusXlAll);

    final Iterable<DecoratedBox> boxes = tester.widgetList<DecoratedBox>(
      find.descendant(of: wheelSheet(), matching: find.byType(DecoratedBox)),
    );
    var hubRing = false;
    for (final DecoratedBox box in boxes) {
      final Decoration decoration = box.decoration;
      if (decoration is! BoxDecoration) continue;
      expect(decoration.boxShadow, anyOf(isNull, isEmpty));
      if (decoration.shape != BoxShape.circle) continue;
      expect(decoration.color, isNot(SeyirTokens.brand));
      if (decoration.border != null) {
        expect(decoration.border!.top.color, palette.border);
        expect(decoration.border!.top.width, 1);
        hubRing = true;
      }
    }
    expect(hubRing, isTrue);
  }

  void expectSegmentSelected(
    WidgetTester tester,
    String kelime, {
    required bool selected,
  }) {
    final Semantics semantics = tester.widget<Semantics>(
      find.ancestor(
        of: find.byKey(Key('durt-segment-$kelime')),
        matching: find.byWidgetPredicate(
          (widget) => widget is Semantics && widget.properties.button == true,
        ),
      ),
    );
    expect(semantics.properties.selected, selected);

    final Text label = tester.widget<Text>(
      find.descendant(
        of: find.byKey(Key('durt-segment-$kelime')),
        matching: find.text(kelime),
      ),
    );
    if (selected) {
      expect(label.style?.fontWeight, FontWeight.w800);
    } else {
      expect(label.style?.fontWeight, isNot(FontWeight.w800));
    }
  }

  void expectOnlyWheelAndSend(WidgetTester tester) {
    expect(wheelSheet(), findsOneWidget);
    expect(
      find.descendant(
        of: wheelSheet(),
        matching: find.byKey(const Key('durt-wheel')),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: wheelSheet(),
        matching: find.byKey(const Key('durt-wheel-pointer')),
      ),
      findsOneWidget,
    );
    expect(gonderButton(), findsOneWidget);
    expect(
      find.descendant(of: wheelSheet(), matching: find.byType(FilledButton)),
      findsOneWidget,
    );
    expect(
      find.descendant(of: wheelSheet(), matching: find.byType(OutlinedButton)),
      findsNothing,
    );
    expect(
      find.descendant(of: wheelSheet(), matching: find.byType(TextButton)),
      findsNothing,
    );
    expect(
      find.descendant(of: wheelSheet(), matching: find.byType(ElevatedButton)),
      findsNothing,
    );
    expect(
      find.descendant(of: wheelSheet(), matching: find.byType(IconButton)),
      findsNothing,
    );
    expect(
      find.descendant(of: wheelSheet(), matching: find.byType(Divider)),
      findsNothing,
    );
    expect(
      find.descendant(of: wheelSheet(), matching: find.byType(Chip)),
      findsNothing,
    );
    expect(find.text('Dürt'), findsNothing);
    expect(find.text('Çevir'), findsNothing);
    expect(find.text('Kapat'), findsNothing);
    expect(find.byIcon(Icons.close), findsNothing);
    expect(find.byIcon(Icons.touch_app_outlined), findsNothing);
    expect(find.byIcon(Icons.rotate_right), findsNothing);
    expect(find.byTooltip('Kapat'), findsNothing);

    final Set<String?> visibleText = tester
        .widgetList<Text>(
          find.descendant(of: wheelSheet(), matching: find.byType(Text)),
        )
        .map((text) => text.data)
        .toSet();
    expect(visibleText, <String?>{
      'Gönder',
      for (final DurtWheelWord word in _fakeWords) word.kelime,
    });

    expect(find.byKey(const Key('durt-selected-word')), findsOneWidget);
    expect(
      tester.widget(find.byKey(const Key('durt-selected-word'))),
      isA<Semantics>(),
    );

    final Rect sheet = tester.getRect(wheelSheet());
    final Rect wheel = tester.getRect(find.byKey(const Key('durt-wheel')));
    final Rect button = tester.getRect(gonderButton());
    expect(button.height, greaterThanOrEqualTo(44));
    expect(sheet.height, closeTo(wheel.height + button.height + 24, 1.5));
    expect(wheel.top - sheet.top, closeTo(8, 1));
    expect(sheet.bottom - button.bottom, closeTo(8, 1));
    expect(button.top - wheel.bottom, closeTo(8, 1));
    expect(wheel.left - sheet.left, closeTo(8, 1));
    expect(sheet.right - wheel.right, closeTo(8, 1));
    expect((button.width - wheel.width).abs(), lessThan(1.5));
    expect((sheet.width - (wheel.width + 16)).abs(), lessThan(1.5));

    final double screenWidth =
        tester.view.physicalSize.width / tester.view.devicePixelRatio;
    expect(sheet.width, lessThanOrEqualTo(screenWidth));
    expect((sheet.center.dx - screenWidth / 2).abs(), lessThan(1.5));
    if (screenWidth >= 360) {
      expect(screenWidth - sheet.width, greaterThanOrEqualTo(40));
    }
  }

  testWidgets('sayfada yalnızca çark ve Gönder vardır', (tester) async {
    await openSheet(tester, theme: WhoBoomTheme.light);
    expectOnlyWheelAndSend(tester);
    expect(selectedWord(tester), 'İyi');
    expect(tester.takeException(), isNull);
  });

  testWidgets('çark, işaretçi ve Gönder görünür; dilim seçilir', (
    tester,
  ) async {
    String? sent;
    await openSheet(
      tester,
      theme: WhoBoomTheme.light,
      onSend: (kelime) async {
        sent = kelime;
      },
    );

    expect(find.byKey(const Key('durt-wheel')), findsOneWidget);
    expect(find.byKey(const Key('durt-wheel-pointer')), findsOneWidget);
    expect(gonderButton(), findsOneWidget);
    expect(selectedWord(tester), 'İyi');
    expect(durtmeWheelWords, hasLength(15));
    expect(durtmeWheelWords.map((word) => word.icon).toList(), _outlineIcons);
    expectCalmChrome(tester, WhoBoomTheme.light);
    expectSegmentSelected(tester, 'İyi', selected: true);

    await tester.tap(find.byKey(const Key('durt-segment-Güzel')));
    await tester.pumpAndSettle();

    expect(selectedWord(tester), 'Güzel');
    expectSegmentSelected(tester, 'Güzel', selected: true);

    await tester.tap(gonderButton());
    await tester.pump();
    expect(sent, 'Güzel');
  });

  testWidgets('koyu temada çark, işaretçi ve Gönder görünür', (tester) async {
    await openSheet(tester, theme: WhoBoomTheme.dark);
    expectOnlyWheelAndSend(tester);
    expect(find.byKey(const Key('durt-wheel')), findsOneWidget);
    expect(find.byKey(const Key('durt-wheel-pointer')), findsOneWidget);
    expect(gonderButton(), findsOneWidget);
    expect(selectedWord(tester), 'İyi');
    expectCalmChrome(tester, WhoBoomTheme.dark);
  });

  testWidgets('dönüşte çerçeve nötr, durunca ince marka', (tester) async {
    await openSheet(tester, theme: WhoBoomTheme.light);
    expectCalmChrome(tester, WhoBoomTheme.light);
    expectSegmentSelected(tester, 'İyi', selected: true);

    await tester.tap(find.byKey(const Key('durt-segment-Güzel')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expectCalmChrome(tester, WhoBoomTheme.light);
    expectSegmentSelected(tester, 'İyi', selected: false);
    expectSegmentSelected(tester, 'Güzel', selected: false);

    await tester.pumpAndSettle();
    expectCalmChrome(tester, WhoBoomTheme.light);
    expectSegmentSelected(tester, 'Güzel', selected: true);
    expect(selectedWord(tester), 'Güzel');
  });

  testWidgets('azaltılmış hareket dilimi bekletmeden seçer', (tester) async {
    await openSheet(tester, theme: WhoBoomTheme.light, disableAnimations: true);
    expect(selectedWord(tester), 'İyi');

    await tester.tap(find.byKey(const Key('durt-segment-Belki')));
    await tester.pump();

    expect(selectedWord(tester), 'Belki');
    expectSegmentSelected(tester, 'Belki', selected: true);
  });

  testWidgets('Gönder çift dokunuşta bir kez çağrılır', (tester) async {
    var calls = 0;
    final Completer<void> gate = Completer<void>();
    await openSheet(
      tester,
      theme: WhoBoomTheme.light,
      onSend: (_) async {
        calls++;
        await gate.future;
      },
    );

    await tester.tap(gonderButton());
    await tester.pump();
    expect(calls, 1);

    await tester.tap(gonderButton());
    await tester.pump();
    expect(calls, 1);

    gate.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('320 genişlik ve 1.3 yazı ölçeğinde taşmaz', (tester) async {
    await openSheet(
      tester,
      theme: WhoBoomTheme.light,
      size: const Size(320, 568),
      textScaler: const TextScaler.linear(1.3),
    );

    expect(tester.takeException(), isNull);
    expectOnlyWheelAndSend(tester);

    final Size sheet = tester.getSize(wheelSheet());
    final Size button = tester.getSize(gonderButton());
    expect(sheet.width, lessThanOrEqualTo(320));
    expect(sheet.height, lessThanOrEqualTo(568));
    expect(button.width, lessThanOrEqualTo(320));
    expect(button.height, greaterThanOrEqualTo(44));
    expect(
      tester
          .widget<FilledButton>(gonderButton())
          .style
          ?.backgroundColor
          ?.resolve(const <WidgetState>{}),
      SeyirTokens.brand,
    );
  });

  testWidgets('alt güvenli alan kartın dışında kalır', (tester) async {
    const double inset = 34;
    await openSheet(
      tester,
      theme: WhoBoomTheme.dark,
      bottomInset: inset,
    );

    final Rect sheet = tester.getRect(wheelSheet());
    final double screenHeight =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    expect(screenHeight - sheet.bottom, closeTo(inset, 1));
    expect(
      sheet.bottom - tester.getRect(gonderButton()).bottom,
      closeTo(8, 1),
    );
    expect(tester.takeException(), isNull);
  });
}
