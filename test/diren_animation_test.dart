import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/data/diren_animation_map.dart';
import 'package:its19/widgets/diren_animation.dart';
import 'package:its19/widgets/diren_chip.dart';
import 'package:lottie/lottie.dart';

void main() {
  tearDown(() {
    direnPlayback.value = null;
  });
  test('diren metni konuya ve varsayılana eşlenir', () {
    expect(normalizeDirenMatchText('Işığı Yak'), 'ışığı yak');
    expect(normalizeDirenMatchText('İşığı'), 'işığı');
    expect(normalizeDirenMatchText('IŞIĞI YAK'), 'ışığı yak');
    expect(normalizeDirenMatchText('İzleri Yak'), 'izleri yak');

    expect(direnAnimationFor('Ateşi Yak').emoji, '🔥');
    expect(direnAnimationFor('Alev').emoji, '🔥');
    expect(direnAnimationFor('IŞIĞI YAK').emoji, '🔥');
    expect(direnAnimationFor('İzleri Yak').emoji, '🔥');
    expect(direnAnimationAsset('Ateşi Yak'), 'assets/diren/1f525.json');

    expect(direnAnimationFor('Suyu Serp').emoji, '💧');
    expect(direnAnimationFor('Buz').emoji, '💧');
    expect(direnAnimationFor('Yumruk').emoji, '✊');
    expect(direnAnimationFor('Kapıyı Vur').emoji, '✊');
    expect(direnAnimationFor('Kır').emoji, '✊');
    expect(direnAnimationFor('Kalp').emoji, '❤️');
    expect(direnAnimationFor('Öp').emoji, '❤️');
    expect(direnAnimationFor('Sevgi').emoji, '❤️');
    expect(direnAnimationFor('Gül').emoji, '😂');
    expect(direnAnimationFor('Neşe').emoji, '😂');
    expect(direnAnimationFor('Halay Çekme').emoji, '🥁');
    expect(direnAnimationFor('Ritim').emoji, '🥁');
    expect(direnAnimationFor('Zil').emoji, '🥁');
    expect(direnAnimationFor('Dans').emoji, '🥁');
    expect(direnAnimationFor('Simit, çay').emoji, '☕');
    expect(direnAnimationFor('Yemek').emoji, '☕');
    expect(direnAnimationFor('Göz').emoji, '👀');
    expect(direnAnimationFor('Bakış').emoji, '👀');
    expect(direnAnimationFor('Ses').emoji, '🗣️');
    expect(direnAnimationFor('Fısılda').emoji, '🗣️');
    expect(direnAnimationFor('Söyle').emoji, '🗣️');
    expect(direnAnimationFor('Yıldırım').emoji, '⚡');
    expect(direnAnimationFor('Gök').emoji, '⚡');
    expect(direnAnimationFor('Enerji').emoji, '⚡');
    expect(direnAnimationFor('Şimşek').emoji, '⚡');
    expect(direnAnimationFor('Güç').emoji, '💪');
    expect(direnAnimationFor('Ağırlık').emoji, '💪');
    expect(direnAnimationFor('Çarp').emoji, '💥');
    expect(direnAnimationFor('Devir').emoji, '💥');
    expect(direnAnimationFor('Fırlat').emoji, '💥');
    expect(direnAnimationFor('Patlat').emoji, '💥');
    expect(direnAnimationFor('Patlama').emoji, '💥');
    expect(direnAnimationFor('Taş').emoji, '🪨');
    expect(direnAnimationFor('Demir').emoji, '🪨');
    expect(direnAnimationFor('Zincir').emoji, '🪨');
    expect(direnAnimationFor('Hayal').emoji, '✨');
    expect(direnAnimationFor('Yıldız').emoji, '✨');
    expect(direnAnimationFor('Ruh').emoji, '✨');
    expect(direnAnimationFor('Kedi').emoji, '🐱');
    expect(direnAnimationFor('Köpek').emoji, '🐱');

    expect(direnAnimationFor('Ağla').emoji, '☮️');
    expect(direnAnimationFor('Barfiks Çek').emoji, '☮️');
    expect(direnAnimationFor('Sokak direnci').emoji, '☮️');
    expect(direnAnimationAsset('Ağla'), 'assets/diren/262e_fe0f.json');
    expect(direnAnimationFor('ayak').emoji, '☮️');
  });

  testWidgets('hareket azaltma açıkken emoji durur', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: DirenAnimation(
              text: 'Ateşi Yak',
              size: 64,
              play: true,
              repeat: true,
            ),
          ),
        ),
      ),
    );

    expect(find.text('🔥'), findsOneWidget);
  });

  testWidgets('oynatılmayan diren emojisini gösterir', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DirenAnimation(text: 'Ağla', size: 24, play: false),
        ),
      ),
    );

    expect(find.text('☮️'), findsOneWidget);
  });

  testWidgets('seçilen diren bir kez oynar ve son karede kalır',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DirenAnimation(
            text: 'Ateşi Yak',
            size: 64,
            play: true,
            repeat: true,
          ),
        ),
      ),
    );

    final composition = await _waitForComposition(tester);
    final built = tester.widget<LottieBuilder>(find.byType(LottieBuilder));
    expect(built.repeat, isFalse);
    expect(built.frameRate, const FrameRate(30));
    expect(built.renderCache, RenderCache.raster);
    expect(tester.widget<Lottie>(find.byType(Lottie)).repeat, isFalse);

    await tester.pump(composition.duration + const Duration(milliseconds: 300));
    await tester.pump();

    expect(tester.binding.transientCallbackCount, 0);
    expect(find.byType(Lottie), findsOneWidget);
    expect(find.text('🔥'), findsNothing);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: DirenAnimation(
            text: 'Ateşi Yak',
            size: 64,
            play: true,
            repeat: true,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(tester.binding.transientCallbackCount, 0);
    expect(find.byType(Lottie), findsOneWidget);
    expect(find.text('🔥'), findsNothing);
  });

  testWidgets('farklı diren yeni bir tur oynatır ve yine durur',
      (tester) async {
    final host = GlobalKey<_DirenHostState>();
    await tester.pumpWidget(_DirenHost(key: host, text: 'Ateşi Yak'));

    final first = await _waitForComposition(tester);
    expect(first.asset, 'assets/diren/1f525.json');
    await tester.pump(first.duration + const Duration(milliseconds: 300));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);

    host.currentState!.setText('Suyu Serp');
    await tester.pump();

    final second = await _waitForComposition(tester);
    expect(second.asset, 'assets/diren/1f4a7.json');
    expect(tester.widget<Lottie>(find.byType(Lottie)).repeat, isFalse);
    expect(tester.binding.transientCallbackCount, greaterThan(0));

    await tester.pump(second.duration + const Duration(milliseconds: 300));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    expect(find.byType(Lottie), findsOneWidget);
    expect(find.text('💧'), findsNothing);
  });

  testWidgets('rozet dokunuşu yaklaşık 1.5 sn sürer ve tek tek oynar',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              DirenChip(text: 'Ateşi Yak'),
              DirenChip(text: 'Suyu Serp'),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(LottieBuilder), findsNothing);
    expect(find.text('🔥'), findsOneWidget);
    expect(find.text('💧'), findsOneWidget);

    await tester.tap(find.text('Ateşi Yak'));
    await tester.pump();
    expect(find.byType(LottieBuilder), findsOneWidget);

    await tester.tap(find.text('Suyu Serp'));
    await tester.pump();
    expect(find.byType(LottieBuilder), findsOneWidget);
    expect(tester.widget<LottieBuilder>(find.byType(LottieBuilder)).repeat,
        isFalse);
    expect(find.text('🔥'), findsOneWidget);
    expect(find.text('💧'), findsNothing);

    await tester.pump(const Duration(milliseconds: 1490));
    expect(find.byType(LottieBuilder), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump();
    expect(find.byType(LottieBuilder), findsNothing);
    expect(find.text('💧'), findsOneWidget);
    expect(find.text('🔥'), findsOneWidget);
  });

  testWidgets('rozet kalkınca zamanlayıcı ve dinleyici kalmaz', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: DirenChip(text: 'Ateşi Yak')),
      ),
    );
    await tester.tap(find.text('Ateşi Yak'));
    await tester.pump();
    expect(find.byType(LottieBuilder), findsOneWidget);

    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: SizedBox.shrink())));
    await tester.pump(const Duration(seconds: 2));

    expect(tester.takeException(), isNull);
    expect(direnPlayback.value, isNull);
    expect(find.byType(LottieBuilder), findsNothing);
  });
}

class _DirenHost extends StatefulWidget {
  const _DirenHost({super.key, required this.text});

  final String text;

  @override
  State<_DirenHost> createState() => _DirenHostState();
}

class _DirenHostState extends State<_DirenHost> {
  late String _text = widget.text;

  void setText(String value) => setState(() => _text = value);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: DirenAnimation(
          text: _text,
          size: 64,
          play: true,
          repeat: false,
        ),
      ),
    );
  }
}

Future<({String asset, Duration duration})> _waitForComposition(
    WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    final lotties = tester.widgetList<Lottie>(find.byType(Lottie));
    if (lotties.length == 1 && lotties.single.composition != null) {
      final composition = lotties.single.composition!;
      final built = tester.widget<LottieBuilder>(find.byType(LottieBuilder));
      final provider = built.lottie;
      final asset = provider is AssetLottie ? provider.assetName : '';
      return (asset: asset, duration: composition.duration);
    }
  }
  fail('Diren animasyonu yüklenmedi');
}
