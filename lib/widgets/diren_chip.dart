import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/seyir_tokens.dart';
import 'diren_animation.dart';

/// Akışta aynı anda tek rozet oynar. Başka bir rozet başlayınca bu durur.
final ValueNotifier<Object?> direnPlayback = ValueNotifier<Object?>(null);

/// Ortak diren rozeti. Marka tonu kullanır; kırmızı yalnızca red içindir.
///
/// Dokununca yaklaşık 1.5 saniye oynar, sonra emojiye döner. Zamanlayıcı
/// ve oynatma dinleyicisi [State.dispose] içinde bırakılır.
class DirenChip extends StatefulWidget {
  final String text;
  final bool compact;

  const DirenChip({
    super.key,
    required this.text,
    this.compact = false,
  });

  @override
  State<DirenChip> createState() => _DirenChipState();
}

class _DirenChipState extends State<DirenChip> {
  bool _playing = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    direnPlayback.addListener(_onPlaybackChanged);
  }

  @override
  void dispose() {
    _timer?.cancel();
    direnPlayback.removeListener(_onPlaybackChanged);
    if (direnPlayback.value == this) {
      direnPlayback.value = null;
    }
    super.dispose();
  }

  void _onPlaybackChanged() {
    if (direnPlayback.value == this || !_playing) return;
    _timer?.cancel();
    if (!mounted) {
      _playing = false;
      return;
    }
    setState(() => _playing = false);
  }

  void _playOnce() {
    if (MediaQuery.disableAnimationsOf(context)) return;
    direnPlayback.value = this;
    setState(() => _playing = true);
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      if (direnPlayback.value == this) {
        direnPlayback.value = null;
      }
      setState(() => _playing = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    final ink = palette.foreground(SeyirTokens.brandDeep);
    final style = widget.compact
        ? palette.caption(weight: FontWeight.w600, color: ink)
        : palette.body(weight: FontWeight.w600, color: ink);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _playOnce,
        borderRadius: SeyirTokens.radiusXlAll,
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: widget.compact ? SeyirTokens.space2 : SeyirTokens.space3,
            vertical: widget.compact ? SeyirTokens.space1 : SeyirTokens.space2,
          ),
          decoration: BoxDecoration(
            color: palette.tint(SeyirTokens.brandDeep),
            borderRadius: SeyirTokens.radiusXlAll,
            border: Border.all(color: palette.tintBorder(SeyirTokens.brandDeep)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              DirenAnimation(
                text: widget.text,
                size: 24,
                play: _playing,
                repeat: false,
              ),
              const SizedBox(width: SeyirTokens.space2),
              Flexible(
                child: Text(
                  widget.text,
                  maxLines: widget.compact ? 1 : 2,
                  overflow: TextOverflow.ellipsis,
                  style: style,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
