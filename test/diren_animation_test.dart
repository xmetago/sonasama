import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:its19/data/diren_animation_map.dart';
import 'package:its19/widgets/diren_animation.dart';

void main() {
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
}
