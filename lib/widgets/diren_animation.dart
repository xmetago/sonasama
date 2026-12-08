import 'package:flutter/material.dart';
import 'package:lottie/lottie.dart';

import '../data/diren_animation_map.dart';

/// Seçili direnin animasyonu. Hareket azaltma veya yükleme hatasında emoji durur.
class DirenAnimation extends StatelessWidget {
  final String text;
  final double size;
  final bool play;
  final bool repeat;

  const DirenAnimation({
    super.key,
    required this.text,
    this.size = 24,
    this.play = false,
    this.repeat = false,
  });

  @override
  Widget build(BuildContext context) {
    final motion = direnAnimationFor(text);
    final emoji = Text(
      motion.emoji,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: size * 0.72, height: 1),
    );
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (!play || reduced) {
      return SizedBox(width: size, height: size, child: Center(child: emoji));
    }
    return SizedBox(
      width: size,
      height: size,
      child: Lottie.asset(
        motion.asset,
        width: size,
        height: size,
        animate: true,
        repeat: repeat,
        frameRate: const FrameRate(30),
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) => Center(child: emoji),
      ),
    );
  }
}
