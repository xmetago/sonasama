import 'package:flutter/material.dart';
import 'package:its19/utils/feather_icons.dart';
import '../services/hive_database_service.dart';
import '../theme/seyir_tokens.dart';
import '../utils/app_local_date_format.dart';
import '../screens/category_page.dart';
import '../screens/haykir_page.dart';

/// Dava için günlük kota; haykır serbest (çalışan proje ile uyumlu)
/// Bu widget tüm sayfalarda kullanılabilir
class TimedActionButtons extends StatefulWidget {
  final String? userEmail;
  final double iconSize;
  final double buttonSize;
  final VoidCallback? onDavaAcPressed;
  final VoidCallback? onHaykirPressed;
  final VoidCallback? onShowSavedDavalar; // Kaydedilen davalar dialog'u için callback
  final Function(String)? onDateUpdate;
  final VoidCallback? onReturned;
  final int refreshTick;

  const TimedActionButtons({
    super.key,
    required this.userEmail,
    this.iconSize = 28,
    this.buttonSize = SeyirTokens.tapTarget,
    this.onDavaAcPressed,
    this.onHaykirPressed,
    this.onShowSavedDavalar, // Kaydedilen davalar dialog'u için callback
    this.onDateUpdate,
    this.onReturned,
    this.refreshTick = 0,
  });

  @override
  State<TimedActionButtons> createState() => _TimedActionButtonsState();
}

class _TimedActionButtonsState extends State<TimedActionButtons> {
  bool _canOpenDava = true;
  int _remainingDavaQuota = 0;

  @override
  void initState() {
    super.initState();
    _readTimers();
  }

  @override
  void didUpdateWidget(TimedActionButtons oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userEmail != widget.userEmail ||
        oldWidget.refreshTick != widget.refreshTick) {
      _readTimers();
    }
  }

  void _readTimers() {
    if (widget.userEmail == null) return;
    _canOpenDava = HiveDatabaseService.canUserOpenDava(widget.userEmail!);
    if (!_canOpenDava) {
      _remainingDavaQuota =
          HiveDatabaseService.getRemainingDavaAcHours(widget.userEmail!);
    }
  }

  /// Zamanlayıcıları kontrol et
  void _checkTimers() {
    if (!mounted) return;
    setState(_readTimers);
  }

  /// Modern uyarı gösterme fonksiyonu
  void _showModernAlert({
    required String title,
    required String message,
    required IconData icon,
    required Color color,
  }) {
    final SeyirPalette palette = SeyirPalette.of(context);
    final Color ink = palette.onSolid(color);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          shape: const RoundedRectangleBorder(
            borderRadius: SeyirTokens.radiusXlAll,
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            padding: const EdgeInsets.all(SeyirTokens.space4),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: SeyirTokens.radiusXlAll,
              boxShadow: palette.cardShadow,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(SeyirTokens.space4),
                  decoration: BoxDecoration(
                    color: palette.tint(color),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 40,
                    color: palette.foreground(color),
                  ),
                ),
                const SizedBox(height: SeyirTokens.space4),
                Text(
                  title,
                  style: palette.headline(color: palette.foreground(color)),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: SeyirTokens.space2),
                Text(
                  message,
                  style: palette.body(color: palette.textSecondary),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: SeyirTokens.space6),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: color,
                      foregroundColor: ink,
                      padding: const EdgeInsets.symmetric(
                        vertical: SeyirTokens.space3,
                      ),
                      shape: const RoundedRectangleBorder(
                        borderRadius: SeyirTokens.radiusMdAll,
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      'Tamam',
                      style: palette.title(color: ink),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Dava aç butonuna tıklandığında.
  /// Kota burada düşmez; dava gerçekten açılınca düşer.
  Future<void> _onDavaAcPressed() async {
    if (widget.onDavaAcPressed != null) {
      widget.onDavaAcPressed!();
      return;
    }

    if (!_canOpenDava) {
      // Dava aç ikonu inaktif olduğunda Kaydedilen Davalar dialog'unu aç
      if (widget.onShowSavedDavalar != null) {
        widget.onShowSavedDavalar!();
      } else {
        _showModernAlert(
          title: 'Günlük dava kotası',
          message: 'Bugün için dava açma hakkınızı doldurdunuz (maksimum 19).\n\nYeni dava açmak için yarını bekleyin.\nKaydedilen davalarınızı görüntülemek için save ikonuna tıklayın.',
          icon: FeatherIcons.clock,
          color: SeyirTokens.warning,
        );
      }
      return;
    }

    // Günün tarihini al ve callback ile gönder (locale + cihaz yerel saati)
    final formattedDate =
        AppLocalDateFormat.formatShortDate(context, DateTime.now());
    widget.onDateUpdate?.call(formattedDate);

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CategoryPage(userEmail: widget.userEmail),
      ),
    );
    if (!mounted) return;
    _checkTimers();
    widget.onReturned?.call();
  }

  /// Haykır butonuna tıklandığında
  Future<void> _onHaykirPressed() async {
    if (widget.onHaykirPressed != null) {
      widget.onHaykirPressed!();
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => HaykirPage(
          userEmail: widget.userEmail,
          initialShowForm: true, // Formu otomatik aç
        ),
      ),
    );
    if (!mounted) return;
    widget.onReturned?.call();
  }

  @override
  Widget build(BuildContext context) {
    final SeyirPalette palette = SeyirPalette.of(context);
    final double size = widget.buttonSize < SeyirTokens.tapTarget
        ? SeyirTokens.tapTarget
        : widget.buttonSize;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        GestureDetector(
          onTap: () {
            _onDavaAcPressed();
          },
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: _canOpenDava ? palette.brandSoft : palette.surfaceMuted,
              shape: BoxShape.circle,
              border: Border.all(
                color: _canOpenDava ? SeyirTokens.brand : palette.border,
                width: 2,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Image.asset(
                  'lib/icons/03_davala_ana_icon.png',
                  width: widget.iconSize,
                  height: widget.iconSize,
                  color: _canOpenDava ? null : palette.textMuted,
                ),
                if (!_canOpenDava)
                  Positioned(
                    top: 2,
                    right: 2,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: SeyirTokens.warning,
                        borderRadius: SeyirTokens.radiusSmAll,
                      ),
                      child: Text(
                        '$_remainingDavaQuota',
                        style: TextStyle(
                          color: palette.onSolid(SeyirTokens.warning),
                          fontSize: SeyirTokens.typeCaption,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: SeyirTokens.space4),
        GestureDetector(
          onTap: () {
            _onHaykirPressed();
          },
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: palette.brandSoft,
              shape: BoxShape.circle,
              border: Border.all(
                color: SeyirTokens.brand,
                width: 2,
              ),
            ),
            child: Image.asset(
              'lib/icons/03_haykir_ana_icon.png',
              width: widget.iconSize,
              height: widget.iconSize,
            ),
          ),
        ),
      ],
    );
  }
}
