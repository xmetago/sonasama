import 'package:flutter/material.dart';

import '../theme/seyir_tokens.dart';

/// Giriş sonrası ana sayfa rotası. Logo bu ada pop eder, yenisini itmez.
const String kHomeRouteName = '/seyir-defteri';

/// İki parçalı WhoBoom işareti. 8-Hüküm başlığındaki eski ayrık yeşil
/// tasarım; yazı ve iç boşluk güncel logo ölçüsünde kalır.
class WhoBoomMark extends StatelessWidget {
  const WhoBoomMark({super.key});

  static const Color _whoGreen = Color(0xFF059669);

  @override
  Widget build(BuildContext context) {
    const TextStyle style = TextStyle(
      fontSize: SeyirTokens.typeTitle,
      fontWeight: FontWeight.bold,
      color: SeyirTokens.neutral0,
    );
    const EdgeInsets pad = EdgeInsets.symmetric(
      horizontal: SeyirTokens.space3,
      vertical: SeyirTokens.space2,
    );
    return GestureDetector(
      onTap: () => focusExistingHome(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: pad,
            decoration: const BoxDecoration(
              color: _whoGreen,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(SeyirTokens.radiusSm),
                bottomLeft: Radius.circular(SeyirTokens.radiusSm),
              ),
            ),
            child: const Text('Who', style: style),
          ),
          Container(
            padding: pad,
            decoration: const BoxDecoration(
              color: Colors.green,
              borderRadius: BorderRadius.only(
                topRight: Radius.circular(SeyirTokens.radiusSm),
                bottomRight: Radius.circular(SeyirTokens.radiusSm),
              ),
            ),
            child: const Text('Boom', style: style),
          ),
        ],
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
