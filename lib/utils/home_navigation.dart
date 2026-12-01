import 'package:flutter/material.dart';

import '../theme/seyir_tokens.dart';

/// Giriş sonrası ana sayfa rotası. Logo bu ada pop eder, yenisini itmez.
const String kHomeRouteName = '/seyir-defteri';

/// Tek renk WhoBoom işareti. Uzun basış yok; mavi tik admin sayfasından yönetilir.
class WhoBoomMark extends StatelessWidget {
  const WhoBoomMark({super.key});

  @override
  Widget build(BuildContext context) {
    final Color ink = SeyirPalette.of(context).onSolid(SeyirTokens.brand);
    final TextStyle style = TextStyle(
      fontSize: SeyirTokens.typeTitle,
      fontWeight: FontWeight.bold,
      color: ink,
    );
    return GestureDetector(
      onTap: () => focusExistingHome(context),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: SeyirTokens.space3,
          vertical: SeyirTokens.space2,
        ),
        decoration: const BoxDecoration(
          color: SeyirTokens.brand,
          borderRadius: SeyirTokens.radiusSmAll,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Who', style: style),
            Text('Boom', style: style),
          ],
        ),
      ),
    );
  }
}

/// Görünür ana sayfanın akış kaydırması. En üstteki sayfa son eklenendir.
class HomeFeedAnchor {
  static final List<ScrollController> _stack = <ScrollController>[];

  static void attach(ScrollController controller) {
    _stack.remove(controller);
    _stack.add(controller);
  }

  static void detach(ScrollController controller) {
    _stack.remove(controller);
  }

  static void scrollToTop() {
    if (_stack.isEmpty) return;
    final ScrollController controller = _stack.last;
    if (!controller.hasClients) return;
    controller.animateTo(
      0,
      duration: SeyirTokens.motion,
      curve: Curves.easeOutCubic,
    );
  }
}

/// Zaten ana sayfadaysa üste kaydırır. Değilse yığındaki ana sayfaya döner.
void focusExistingHome(BuildContext context) {
  final ModalRoute<dynamic>? current = ModalRoute.of(context);
  if (current?.settings.name == kHomeRouteName) {
    HomeFeedAnchor.scrollToTop();
    return;
  }

  final NavigatorState navigator = Navigator.of(context);
  var found = false;
  navigator.popUntil((Route<dynamic> route) {
    final bool isHome = route.settings.name == kHomeRouteName;
    if (isHome) found = true;
    return isHome || route.isFirst;
  });
  if (found) return;
  // Ana sayfa yığında yok. pushReplacement yeni sayfa açıp
  // kaydırmayı ve Günün Davası'nı sıfırlardı.
}
