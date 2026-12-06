import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/dava_provider.dart';
import '../screens/yargila_page.dart';
import '../services/dava_appeal_judge_assign_service.dart';
import '../services/dava_auto_assign_service.dart';
import '../services/dava_timer_service.dart';
import '../services/hive_database_service.dart';
import '../theme/seyir_tokens.dart';
import 'countdown_timer_widget.dart';

import 'package:its19/utils/app_logger.dart';

class Dava {
  final String id;
  final String adi;
  final String davali;
  final String mevkii;
  final String kalanSure;
  final String profilResmi;
  final String davaKonusu;
  final String davaci; // Davacı bilgisi eklendi
  final DateTime? createdAt; // Kayıt tarihi
  final DateTime? openedAt; // Dava açılış tarihi
  final DateTime? acceptedAt; // Dava kabul edilme tarihi
  /// AwaitingRole | RoleAssigned | FinalJudgement | …
  final String lifecycleStatus;

  /// Davalı e-posta (üyelik / misafir rozeti için)
  final String? davaliEmail;

  /// Temyiz hakimi görevi mi (tarafın takipçisine atanan)
  final bool isAppealJudgeAssignment;

  /// Davacı veya davalı: mevki kilitli, yargıç listesi açılmaz.
  final bool roleLocked;

  /// Dava açılırken kaydedilen grup adı. Boşsa kartta satır yok.
  final String grup;

  Dava({
    required this.id,
    required this.adi,
    required this.davali,
    required this.mevkii,
    required this.kalanSure,
    required this.profilResmi,
    required this.davaKonusu,
    this.davaci = '', // Varsayılan boş değer
    this.createdAt,
    this.openedAt,
    this.acceptedAt,
    this.lifecycleStatus = DavaLifecycleStatuses.awaitingRole,
    this.davaliEmail,
    this.isAppealJudgeAssignment = false,
    this.roleLocked = false,
    this.grup = '',
  });
}

/// Tema renkleriyle kısa bildirim. Sabit kırmızı/turuncu kullanılmaz.
SnackBar seyirNoticeSnackBar({
  required ColorScheme scheme,
  required String message,
  Duration duration = const Duration(seconds: 4),
  String? actionLabel,
  VoidCallback? onAction,
}) {
  return SnackBar(
    backgroundColor: scheme.inverseSurface,
    behavior: SnackBarBehavior.floating,
    duration: duration,
    // Aksiyon varken Flutter snackbar'ı kalıcı yapar; süre dolunca kapansın.
    persist: false,
    content: Text(
      message,
      style: TextStyle(
        color: scheme.onInverseSurface,
        fontSize: SeyirTokens.typeBody,
      ),
    ),
    action: actionLabel == null
        ? null
        : SnackBarAction(
            label: actionLabel,
            textColor: SeyirTokens.brand,
            onPressed: onAction ?? () {},
          ),
  );
}

/// Reddin kalıcı etkileri: yalnızca bu kullanıcının gelen kutusu,
/// çekilme notu ve Katıldığım Davalar kaydı.
///
/// Hive'ın yazma kilidi, tamamlanan Future'ın kurulduğu bölgeye bağlanır.
/// Widget testinin sahte saati test bitince öldüğü için kayıt kök bölgede yürür;
/// çağıran bölgeye yalnızca bitiş köprüsü kurulur.
Future<void> commitGelenDavaRejection({
  required Dava dava,
  required String? userEmail,
  DavaProvider? provider,
}) {
  final work = Zone.root.run(
    () => _commitGelenDavaRejectionInRoot(
      dava: dava,
      userEmail: userEmail,
      provider: provider,
    ),
  );
  if (identical(Zone.current, Zone.root)) return work;
  final bridge = Completer<void>();
  work.then(
    (_) {
      if (!bridge.isCompleted) bridge.complete();
    },
    onError: (Object error, StackTrace stackTrace) {
      if (!bridge.isCompleted) bridge.completeError(error, stackTrace);
    },
  );
  return bridge.future;
}

Future<void> _commitGelenDavaRejectionInRoot({
  required Dava dava,
  required String? userEmail,
  DavaProvider? provider,
}) async {
  final email = (userEmail ?? '').trim();
  if (email.isEmpty) return;

  final appeal = dava.isAppealJudgeAssignment ||
      DavaAppealJudgeAssignService.isAppealJudgeRole(dava.mevkii);
  try {
    if (appeal) {
      await HiveDatabaseService.markDavaParticipantStatus(
        davaId: dava.id,
        userEmail: email,
        status: 'manual_rejected',
        reason: 'appeal_judge_declined',
        extra: {
          'mevkii': dava.mevkii.isNotEmpty
              ? dava.mevkii
              : DavaAppealJudgeAssignService.appealJudgeRole,
          'isAppealJudgeAssignment': true,
        },
      );
      await HiveDatabaseService.updateOpenedDava(dava.id, {
        'appealJudgeAssignmentPending': false,
        'appealJudgeDeclined': true,
        'appealJudgeDeclinedAt': DateTime.now().toIso8601String(),
      });
    } else {
      await HiveDatabaseService.markDavaParticipantStatus(
        davaId: dava.id,
        userEmail: email,
        status: 'manual_rejected',
        reason: 'user_rejected',
        extra: {if (dava.mevkii.isNotEmpty) 'mevkii': dava.mevkii},
      );

      final reg = HiveDatabaseService.getRegistrationByEmail(email);
      final mevkiiLabel = dava.mevkii.isNotEmpty ? dava.mevkii : 'Katılımcı';
      final kisiAdi = reg?.judgeName ?? email.split('@').first;
      final davaciAd = dava.davaci.isNotEmpty ? dava.davaci : 'Davacı';
      final davaliAd = dava.davali.isNotEmpty ? dava.davali : 'Davalı';
      final davaAdi = dava.adi.isNotEmpty ? dava.adi : 'Dava';
      final narrative =
          '"$mevkiiLabel" "$kisiAdi", vicdanıyla girdiği düelloyu kaybettiği için '
          '"$davaciAd"\'in "$davaliAd"\'ya açtığı "$davaAdi" davasından çekilmek zorunda kalmıştır.';

      await HiveDatabaseService.appendWithdrawalNarrative(dava.id, narrative);
      await HiveDatabaseService.appendDavaHistoryEvent(dava.id, {
        'type': 'withdraw_reject',
        'userEmail': email,
        'mevkii': mevkiiLabel,
        'narrative': narrative,
      });
      await HiveDatabaseService.updateOpenedDava(dava.id, {
        'davaOverallStatus': 'Reddedildi/Çekildi',
      });
      await HiveDatabaseService.saveHukum(
        davaId: dava.id,
        userRole: mevkiiLabel,
        hukumText: narrative,
        userEmail: email,
        hukumSentiment: 'positive',
        isFinalized: true,
      );

      final davaData = {
        'id': dava.id,
        'adi': dava.adi,
        'davaAdi': dava.adi,
        'davaKonusu': dava.davaKonusu,
        'davaci': dava.davaci,
        'davali': dava.davali,
        'displayName': dava.davaci,
        'userEmail': email,
        'mevkii': 'Katılımcı',
        'kalanSure':
            DateTime.now().add(const Duration(days: 3)).toIso8601String(),
        'profilResmi': dava.profilResmi,
        'openedAt': DateTime.now().toIso8601String(),
        'acceptedAt': DateTime.now().toIso8601String(),
        'kategori': 'Genel',
        'davaKategori': 'Genel',
        'source': 'gelen_davalar_page',
        'isAccepted': true,
        'isRejected': false,
        'status': 'Reddedildi/Çekildi',
      };
      await HiveDatabaseService.addKatildigimDava(email, davaData);
    }

    await HiveDatabaseService.removeIncomingDavaForUser(email, dava.id);
    if (provider != null) {
      try {
        await provider.reloadKatildigimDavalar(email);
        await provider.reloadIncomingDavalar(email);
      } catch (e) {
        appLog('Red sonrası liste yenilenemedi: $e');
      }
    }
  } catch (e) {
    appLog('Gelen dava reddi kaydedilemedi: $e');
  }
}

/// Gelen dava kartının kısa süre metni.
///
/// Paylaşılan sayaç `SÜRE DOLDU!` ve saat:dakika:saniye biçimini kullanmaya
/// devam eder. Bu kart kendi metnini buradan üretir.
String gelenDavaCompactSure(Duration remaining) {
  if (remaining <= Duration.zero) return 'Süre doldu';
  final days = remaining.inDays;
  final hours = remaining.inHours % 24;
  final minutes = remaining.inMinutes % 60;
  if (days > 0) {
    if (hours == 0) return '${days}g';
    return '${days}g ${hours}s';
  }
  if (hours > 0) {
    if (minutes == 0) return '${hours}s';
    return '${hours}s ${minutes}dk';
  }
  if (minutes > 0) return '${minutes}dk';
  final seconds = remaining.inSeconds;
  if (seconds <= 0) return 'Süre doldu';
  return '${seconds}sn';
}

/// Rol ailesine göre küçük Material ikonu.
IconData gelenRoleFamilyIcon(String role) {
  final compact = DavaAutoAssignService.compactRole(role);
  if (compact.contains('temyiz')) return Icons.account_balance;
  if (compact.contains('yargic') || compact.contains('hakim')) {
    return Icons.gavel;
  }
  if (compact.contains('juri')) return Icons.groups;
  if (compact.contains('sahit') || compact.contains('tanik')) {
    return Icons.record_voice_over;
  }
  if (compact.contains('davaci')) return Icons.person;
  if (compact.contains('davali')) return Icons.person_outline;
  return Icons.badge_outlined;
}

class FiveCardCaseInformation extends StatefulWidget {
  final Dava dava;
  final String? userEmail;
  final VoidCallback? onDavaRejected; // Kabul sonrası listeyi tazelemek için
  /// Red onayı: sayfa kartı gizler ve geri alma süresini başlatır.
  final VoidCallback? onRejectQueued;

  const FiveCardCaseInformation({
    super.key,
    required this.dava,
    this.userEmail,
    this.onDavaRejected,
    this.onRejectQueued,
  });

  @override
  State<FiveCardCaseInformation> createState() =>
      _FiveCardCaseInformationState();
}

class _FiveCardCaseInformationState extends State<FiveCardCaseInformation>
    with TickerProviderStateMixin {
  String? selectedRole;
  bool isAccepted = false;
  bool isRejected = false;
  bool showRoleSelection = false;
  bool isRoleConfirmed = false;
  bool _confirmingRole = false;
  bool _showStamp = false;
  bool _pulseWanted = false;
  DateTime? _acceptedAt;
  final GlobalKey _confirmButtonKey = GlobalKey();
  bool _hasExistingRole = false;
  String? _existingRole;
  Set<String> _takenRoleCompacts = <String>{};

  late final AnimationController _pulseController;
  late final AnimationController _stampController;

  static const String _yargilaGit = 'Yargıla’ya git';

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _stampController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _stampController.dispose();
    super.dispose();
  }

  DateTime? _openedInstant() => widget.dava.openedAt ?? widget.dava.createdAt;

  /// 120 saatlik gönüllü pencere veya 168 saatlik ana süreç bitince
  /// kart taze davet gibi durmaz.
  bool _isInviteExpired() {
    if (_isAppealJudgeAssignmentCard()) return false;
    final opened = _openedInstant();
    if (opened == null) return false;
    final elapsed = DateTime.now().difference(opened);
    if (elapsed.isNegative) return false;
    return elapsed >= DavaTimerService.voluntaryRoleWindow ||
        elapsed >= DavaTimerService.mainTrialWindow;
  }

  Duration? _phaseRemaining() {
    if (_isInviteExpired()) return null;
    final opened = _openedInstant();
    if (opened == null) return null;
    final segment = DavaTimerService.buildIncomingListCountdown(
      openedAt: opened,
    );
    if (segment == null) return null;
    final left = segment.segmentEnd.difference(DateTime.now());
    if (left.isNegative) return Duration.zero;
    return left;
  }

  bool _isUnderADay(Duration? left) {
    if (left == null || left <= Duration.zero) return false;
    return left < const Duration(hours: 24);
  }

  Color _cardFill(SeyirPalette palette) {
    if (!palette.isDark) return SeyirTokens.neutral0;
    return Color.alphaBlend(
      palette.scheme.onSurface.withValues(alpha: 0.10),
      palette.scheme.surface,
    );
  }

  Color _cardBorder(SeyirPalette palette) {
    if (palette.isDark) {
      return palette.scheme.onSurface.withValues(alpha: 0.28);
    }
    return SeyirTokens.neutral400.withValues(alpha: 0.70);
  }

  List<BoxShadow> _cardShadow(SeyirPalette palette, {required bool lifted}) {
    final alpha =
        palette.isDark ? (lifted ? 0.55 : 0.40) : (lifted ? 0.16 : 0.10);
    return [
      BoxShadow(
        color: palette.scheme.shadow.withValues(alpha: alpha),
        blurRadius: lifted ? 22 : 14,
        offset: Offset(0, lifted ? 8 : 4),
      ),
    ];
  }

  Color _headerFill(SeyirPalette palette, Color cardFill) {
    if (!palette.isDark) return SeyirTokens.neutral50;
    return Color.alphaBlend(
      palette.scheme.onSurface.withValues(alpha: 0.08),
      cardFill,
    );
  }

  Widget _pulseWrap({required bool enabled, required Widget child}) {
    if (!enabled) return child;
    return AnimatedBuilder(
      animation: _pulseController,
      builder: (context, child) {
        final t = _pulseController.value;
        return Opacity(
          opacity: 0.72 + (0.28 * t),
          child: Transform.scale(
            alignment: Alignment.center,
            scale: 1 + (0.015 * t),
            child: child,
          ),
        );
      },
      child: child,
    );
  }

  void _schedulePulse(bool wanted) {
    if (_pulseWanted == wanted) return;
    _pulseWanted = wanted;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_pulseWanted) {
        if (!_pulseController.isAnimating) {
          _pulseController.repeat(reverse: true);
        }
      } else {
        _pulseController.stop();
        _pulseController.value = 0;
      }
    });
  }

  bool _isAppealJudgeAssignmentCard() =>
      widget.dava.isAppealJudgeAssignment ||
      DavaAppealJudgeAssignService.isAppealJudgeRole(widget.dava.mevkii);

  Future<bool> _askConfirm(
    String message,
    String confirmLabel,
    Key confirmKey, {
    Color? confirmColor,
  }) async {
    final palette = SeyirPalette.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final buttonStyle = TextButton.styleFrom(
          minimumSize: const Size(SeyirTokens.tapTarget, SeyirTokens.tapTarget),
          textStyle: const TextStyle(
            fontSize: SeyirTokens.typeTitle,
            fontWeight: FontWeight.w700,
          ),
        );
        return AlertDialog(
          backgroundColor: palette.card,
          title: Text('Emin misin?', style: palette.title()),
          content: Text(message, style: palette.body()),
          actions: [
            TextButton(
              style: buttonStyle,
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(
                'Vazgeç',
                style: palette.title(color: palette.textSecondary),
              ),
            ),
            TextButton(
              key: confirmKey,
              style: buttonStyle,
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                confirmLabel,
                style: palette.title(
                  color: confirmColor ?? SeyirTokens.brandDeep,
                ),
              ),
            ),
          ],
        );
      },
    );
    return result == true;
  }

  Future<void> _startAcceptFlow({bool haptic = true}) async {
    if (_isInviteExpired() || _confirmingRole) return;
    if (haptic) HapticFeedback.lightImpact();
    if (isAccepted && showRoleSelection) return;
    final messenger = ScaffoldMessenger.of(context);
    final scheme = Theme.of(context).colorScheme;
    setState(() {
      isAccepted = true;
      isRejected = false;
    });
    await _refreshTakenRoles();
    final hasRole = await _checkExistingRole();
    if (!mounted) return;
    if (hasRole && _hasExistingRole) {
      setState(() {
        isAccepted = false;
        showRoleSelection = false;
      });
      messenger.showSnackBar(
        seyirNoticeSnackBar(
          scheme: scheme,
          message:
              'Bu davada zaten "$_existingRole" görevini seçtiniz. Aynı davada farklı bir görev seçemezsiniz.',
          duration: const Duration(seconds: 4),
        ),
      );
      return;
    }
    setState(() {
      showRoleSelection = true;
      final locked = widget.dava.mevkii.trim();
      if (widget.dava.roleLocked &&
          locked.isNotEmpty &&
          !_isRoleTaken(locked)) {
        selectedRole = locked;
      } else if (_isAppealJudgeAssignmentCard()) {
        const appeal = DavaAppealJudgeAssignService.appealJudgeRole;
        selectedRole = _isRoleTaken(appeal) ? null : appeal;
      }
    });
    _revealConfirmButton();
  }

  /// Liste açılınca onay düğmesi kadrajda kalsın.
  void _revealConfirmButton() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensureConfirmVisible();
    });
  }

  void _ensureConfirmVisible() {
    if (!mounted || !showRoleSelection || _confirmingRole) return;
    final target = _confirmButtonKey.currentContext;
    if (target == null) return;
    final reduceMotion = MediaQuery.disableAnimationsOf(target);
    Scrollable.ensureVisible(
      target,
      alignment: 1,
      duration: reduceMotion ? Duration.zero : SeyirTokens.motion,
      curve: Curves.easeOut,
    );
    if (reduceMotion) return;
    Future<void>.delayed(SeyirTokens.motion, () {
      if (!mounted || !showRoleSelection || _confirmingRole) return;
      final settled = _confirmButtonKey.currentContext;
      if (settled == null || !settled.mounted) return;
      Scrollable.ensureVisible(settled, alignment: 1);
    });
  }

  Widget _buildRoleSection(
    SeyirPalette palette, {
    required bool open,
    required bool disableAnimations,
  }) {
    final panel = open
        ? _buildRolePanel(palette)
        : const SizedBox(
            key: ValueKey<String>('mevki-kapali'),
            width: double.infinity,
          );
    if (disableAnimations) return panel;
    return AnimatedSize(
      duration: SeyirTokens.motion,
      curve: Curves.easeOut,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: SeyirTokens.motion,
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeOut,
        child: panel,
      ),
    );
  }

  Future<void> _onRejectPressed() async {
    if (_confirmingRole || _isInviteExpired()) return;
    final ok = await _askConfirm(
      'Bu davayı reddetmek istediğine emin misin?',
      'Reddet',
      const Key('gelen-reddet-onay'),
      confirmColor: SeyirTokens.reject,
    );
    if (!ok || !mounted) return;
    HapticFeedback.lightImpact();
    widget.onRejectQueued?.call();
  }

  Future<bool> _confirmSwipe(DismissDirection direction) async {
    if (_confirmingRole) return false;
    if (direction == DismissDirection.startToEnd) {
      // Kaydırma yalnızca mevki listesini açar; onay görev seçiminde.
      if (!mounted || _isInviteExpired()) return false;
      await _startAcceptFlow();
      return false;
    }
    if (direction == DismissDirection.endToStart) {
      final ok = await _askConfirm(
        'Bu davayı reddetmek istediğine emin misin?',
        'Reddet',
        const Key('gelen-reddet-onay'),
        confirmColor: SeyirTokens.reject,
      );
      if (!ok || !mounted || widget.onRejectQueued == null) return false;
      HapticFeedback.lightImpact();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final openedInstant = _openedInstant();
    final segment = openedInstant == null
        ? null
        : DavaTimerService.buildIncomingListCountdown(openedAt: openedInstant);
    final expired = _isInviteExpired();
    final urgent = !expired && _isUnderADay(_phaseRemaining());
    _schedulePulse(urgent && !disableAnimations);

    final deciding = _confirmingRole || _showStamp;
    final cardFill = _cardFill(palette);
    final lifted = showRoleSelection && isAccepted && !expired;
    return Semantics(
      customSemanticsActions: expired || deciding
          ? null
          : <CustomSemanticsAction, VoidCallback>{
              const CustomSemanticsAction(label: 'Mevki seçimini aç'): () {
                _startAcceptFlow();
              },
              const CustomSemanticsAction(label: 'Sola kaydır, reddet'): () {
                _onRejectPressed();
              },
            },
      child: Dismissible(
        key: ValueKey('gelen-dismiss-${widget.dava.id}'),
        direction: expired || deciding
            ? DismissDirection.none
            : DismissDirection.horizontal,
        confirmDismiss: _confirmSwipe,
        onDismissed: (_) => widget.onRejectQueued?.call(),
        background: _swipeBackground(accept: true),
        secondaryBackground: _swipeBackground(accept: false),
        child: Stack(
          children: [
            AnimatedContainer(
              key: Key('gelen-kart-${widget.dava.id}'),
              duration: disableAnimations ? Duration.zero : SeyirTokens.motion,
              curve: Curves.easeOut,
              clipBehavior: Clip.antiAlias,
              margin: const EdgeInsets.symmetric(
                vertical: SeyirTokens.space3,
                horizontal: SeyirTokens.space2,
              ),
              decoration: BoxDecoration(
                color: cardFill,
                borderRadius: SeyirTokens.radiusLgAll,
                border: Border.all(color: _cardBorder(palette), width: 1.5),
                boxShadow: _cardShadow(palette, lifted: lifted),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeaderBand(
                    palette,
                    cardFill: cardFill,
                    expired: expired,
                    missingDate: openedInstant == null,
                    segment: expired ? null : segment,
                    urgent: urgent,
                    disableAnimations: disableAnimations,
                  ),
                  Padding(
                    key: Key('gelen-card-icerik-${widget.dava.id}'),
                    padding: const EdgeInsets.all(SeyirTokens.space4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildCaseInfo(),
                        const SizedBox(height: SeyirTokens.space6),
                        if (!expired && !deciding) _buildActionButtons(),
                        _buildRoleSection(
                          palette,
                          open: !expired && showRoleSelection && isAccepted,
                          disableAnimations: disableAnimations,
                        ),
                        if (isRoleConfirmed &&
                            (selectedRole?.trim().isNotEmpty ?? false)) ...[
                          const SizedBox(height: SeyirTokens.space4),
                          _buildSelectedRoleDisplay(),
                          if (_acceptedAt != null) ...[
                            const SizedBox(height: SeyirTokens.space4),
                            CountdownTimerWidget(
                              startTime: _acceptedAt!,
                              totalDuration: _isAppealJudgeAssignmentCard()
                                  ? DavaTimerService.appealJudgeDecisionWindow
                                  : DavaTimerService.acceptedHukumWindow,
                              showHourglass: true,
                              timeUpLabel: 'Süre doldu',
                              onTimeUp: () {
                                if (!mounted) return;
                                final scheme = Theme.of(context).colorScheme;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  seyirNoticeSnackBar(
                                    scheme: scheme,
                                    message: 'Dava süresi doldu',
                                    duration: const Duration(seconds: 3),
                                  ),
                                );
                              },
                            ),
                          ],
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_showStamp)
              Positioned.fill(
                child: IgnorePointer(
                  child: Center(child: _buildStamp(palette)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStamp(SeyirPalette palette) {
    final scale = Tween<double>(begin: 1.28, end: 1).animate(
      CurvedAnimation(parent: _stampController, curve: Curves.easeOutBack),
    );
    return ScaleTransition(
      scale: scale,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: SeyirTokens.space4,
          vertical: SeyirTokens.space3,
        ),
        decoration: BoxDecoration(
          color: palette.card,
          borderRadius: BorderRadius.circular(SeyirTokens.radiusMd),
          border: Border.all(color: SeyirTokens.brand, width: 3),
          boxShadow: palette.cardShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.verified,
              color: palette.foreground(SeyirTokens.brand),
              size: 28,
            ),
            const SizedBox(width: SeyirTokens.space2),
            Text(
              'ONAYLANDI',
              style: palette.headline(
                color: palette.foreground(SeyirTokens.brand),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _swipeBackground({required bool accept}) {
    final palette = SeyirPalette.of(context);
    final color = accept ? SeyirTokens.accept : SeyirTokens.reject;
    final action = accept ? 'Kabul et' : 'Reddet';
    return Semantics(
      label: accept ? 'Mevki seçimini aç' : 'Sola kaydır, reddet',
      child: Container(
        margin: const EdgeInsets.symmetric(
          vertical: SeyirTokens.space3,
          horizontal: SeyirTokens.space2,
        ),
        padding: const EdgeInsets.symmetric(horizontal: SeyirTokens.space4),
        alignment: accept ? Alignment.centerLeft : Alignment.centerRight,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(SeyirTokens.radiusLg),
        ),
        child: Text(
          action,
          style: TextStyle(
            color: palette.onSolid(color),
            fontSize: SeyirTokens.typeTitle,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildSolidDivider() {
    final palette = SeyirPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: SeyirTokens.space2),
      child: Container(
        height: 1,
        width: double.infinity,
        color: palette.border,
      ),
    );
  }

  bool _davaliIsGuest() {
    final key = (widget.dava.davaliEmail ?? widget.dava.davali).trim();
    if (key.isEmpty) return false;
    if (!key.contains('@')) {
      return HiveDatabaseService.getRegistrationByEmail(key) == null &&
          HiveDatabaseService.getRegistrationByJudgeName(key) == null;
    }
    return HiveDatabaseService.getRegistrationByEmail(key) == null;
  }

  Widget _buildHeaderBand(
    SeyirPalette palette, {
    required Color cardFill,
    required bool expired,
    required bool missingDate,
    required DavaIncomingCountdownSegment? segment,
    required bool urgent,
    required bool disableAnimations,
  }) {
    final grup = widget.dava.grup.trim();
    final name = widget.dava.adi.trim().isNotEmpty
        ? widget.dava.adi.trim()
        : 'Belirtilmedi';
    return Container(
      key: Key('gelen-baslik-${widget.dava.id}'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: SeyirTokens.space4,
        vertical: SeyirTokens.space3,
      ),
      decoration: BoxDecoration(
        color: _headerFill(palette, cardFill),
        border: Border(bottom: BorderSide(color: _cardBorder(palette))),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (grup.isNotEmpty) ...[
            _buildGrupChip(palette, grup),
            const SizedBox(height: SeyirTokens.space2),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: palette.title(weight: FontWeight.w800),
                ),
              ),
              if (segment != null) ...[
                const SizedBox(width: SeyirTokens.space2),
                Flexible(child: _buildPhaseChip(segment)),
                const SizedBox(width: SeyirTokens.space2),
                _pulseWrap(
                  enabled: urgent && !disableAnimations,
                  child: _GelenSureChip(
                    key: Key('gelen-sure-${widget.dava.id}'),
                    segment: segment,
                    onTimeUp: _onPhaseTimeUp,
                  ),
                ),
              ],
            ],
          ),
          if (expired) ...[
            const SizedBox(height: SeyirTokens.space2),
            Text(
              'Mevki seçme süresi doldu',
              key: const Key('gelen-suresi-doldu'),
              style: palette.title(color: palette.textSecondary),
            ),
          ] else if (missingDate) ...[
            const SizedBox(height: SeyirTokens.space2),
            Text(
              'Tarih belirtilmedi',
              style: palette.body(
                weight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
          ] else if (segment == null) ...[
            const SizedBox(height: SeyirTokens.space2),
            Text(
              'Ana süreç ve temyiz penceresi tamamlandı.',
              style: palette.body(
                weight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _onPhaseTimeUp() {
    if (!mounted) return;
    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      seyirNoticeSnackBar(
        scheme: scheme,
        message: 'Bu fazın süresi doldu',
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Widget _buildGrupChip(SeyirPalette palette, String grup) {
    return Row(
      children: [
        Flexible(
          child: Container(
            key: Key('gelen-grup-${widget.dava.id}'),
            padding: const EdgeInsets.symmetric(
              horizontal: SeyirTokens.space2,
              vertical: SeyirTokens.space1,
            ),
            decoration: BoxDecoration(
              color: palette.tint(SeyirTokens.brand),
              borderRadius: SeyirTokens.radiusSmAll,
              border: Border.all(color: palette.tintBorder(SeyirTokens.brand)),
            ),
            child: Text(
              grup,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: palette.caption(
                weight: FontWeight.w700,
                color: palette.foreground(SeyirTokens.brand),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPhaseChip(DavaIncomingCountdownSegment segment) {
    final palette = SeyirPalette.of(context);
    final token = seyirIncomingPhaseToken(context, segment.storageStatus);
    final ink = seyirIncomingPhaseColor(context, segment.storageStatus);
    return Container(
      key: Key('gelen-faz-${widget.dava.id}'),
      padding: const EdgeInsets.symmetric(
        horizontal: SeyirTokens.space2,
        vertical: SeyirTokens.space1,
      ),
      decoration: BoxDecoration(
        color: palette.tint(token),
        borderRadius: SeyirTokens.radiusSmAll,
        border: Border.all(color: palette.tintBorder(token)),
      ),
      child: Text(
        segment.phaseLabel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: palette.caption(weight: FontWeight.w700, color: ink),
      ),
    );
  }

  Widget _buildCaseInfo() {
    final palette = SeyirPalette.of(context);
    final guest = _davaliIsGuest();
    final davaci = widget.dava.davaci.trim().isNotEmpty
        ? widget.dava.davaci.trim()
        : 'Belirtilmedi';
    final davali = widget.dava.davali.trim().isNotEmpty
        ? widget.dava.davali.trim()
        : 'Belirtilmedi';
    final inset = palette.isDark
        ? Color.alphaBlend(
            palette.scheme.onSurface.withValues(alpha: 0.05),
            _cardFill(palette),
          )
        : SeyirTokens.neutral50;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: SeyirTokens.space3,
        vertical: SeyirTokens.space3,
      ),
      decoration: BoxDecoration(
        color: inset,
        borderRadius: SeyirTokens.radiusMdAll,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCompactLine('Davacı', davaci, Icons.person),
          _buildSolidDivider(),
          _buildCompactLine(
            'Davalı',
            davali,
            Icons.person_outline,
            trailing: guest
                ? Tooltip(
                    message: 'Bu davalı WhoBoom üyesi değil (misafir)',
                    child: Icon(
                      Icons.person_off_outlined,
                      color: palette.textMuted,
                      size: 20,
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }

  Widget _buildCompactLine(
    String label,
    String value,
    IconData icon, {
    Widget? trailing,
  }) {
    final palette = SeyirPalette.of(context);
    return Row(
      children: [
        Icon(icon, size: 16, color: SeyirTokens.brand),
        const SizedBox(width: SeyirTokens.space2),
        Text(label, style: palette.caption(weight: FontWeight.w600)),
        const SizedBox(width: SeyirTokens.space2),
        Expanded(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: palette.body(weight: FontWeight.w700),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: SeyirTokens.space2),
          trailing,
        ],
      ],
    );
  }

  Widget _buildActionButtons() {
    final choosing = showRoleSelection && isAccepted;
    return Row(
      children: [
        Expanded(
          child: _buildActionButton(
            key: const Key('gelen-reddet'),
            label: 'Reddet',
            isReject: true,
            onPressed: _onRejectPressed,
          ),
        ),
        const SizedBox(width: SeyirTokens.space4),
        Expanded(
          child: _buildActionButton(
            key: const Key('gelen-kabul'),
            label: choosing ? 'Vazgeç' : 'Kabul et',
            isReject: false,
            calm: choosing,
            onPressed: _onDecisionAccept,
          ),
        ),
      ],
    );
  }

  /// Onay sürerken rolü silmez; liste açıkken yalnızca seçimi kapatır.
  void _onDecisionAccept() {
    if (_confirmingRole) return;
    if (isAccepted || showRoleSelection) {
      setState(() {
        isAccepted = false;
        showRoleSelection = false;
        isRoleConfirmed = false;
        selectedRole = null;
      });
      return;
    }
    _startAcceptFlow();
  }

  Widget _buildActionButton({
    required Key key,
    required String label,
    required bool isReject,
    required VoidCallback onPressed,
    bool calm = false,
  }) {
    final isSelected = isReject ? isRejected : (isAccepted && !calm);
    final Color tone = isReject ? SeyirTokens.reject : SeyirTokens.accept;
    return _GelenDecisionButton(
      key: key,
      label: label,
      tone: tone,
      selected: isSelected,
      calm: calm,
      onPressed: onPressed,
    );
  }

  Future<bool> _checkExistingRole() async {
    if (widget.userEmail == null || widget.userEmail!.isEmpty) {
      return false;
    }

    try {
      final participants = await HiveDatabaseService.getDavaParticipants(
        widget.dava.id,
      );
      final existingParticipant = participants.firstWhere(
        (p) =>
            (p['userEmail']?.toString() ?? '').toLowerCase() ==
            widget.userEmail!.toLowerCase(),
        orElse: () => <String, dynamic>{},
      );

      if (!mounted) return false;
      if (existingParticipant.isNotEmpty) {
        final status = existingParticipant['status']?.toString() ?? '';
        final existingRole = existingParticipant['mevkii']?.toString() ?? '';

        if (status == 'accepted' && existingRole.isNotEmpty) {
          setState(() {
            _hasExistingRole = true;
            _existingRole = existingRole;
          });
          return true;
        }
      }

      setState(() {
        _hasExistingRole = false;
        _existingRole = null;
      });
      return false;
    } catch (e) {
      appLog('Katılımcı kontrolü sırasında hata: $e');
      return false;
    }
  }

  bool _isRoleTaken(String role) {
    final compact = DavaAutoAssignService.compactRole(role);
    return compact.isNotEmpty && _takenRoleCompacts.contains(compact);
  }

  Future<void> _refreshTakenRoles() async {
    try {
      final participants = await HiveDatabaseService.getDavaParticipants(
        widget.dava.id,
      );
      if (!mounted) return;
      final mine = (widget.userEmail ?? '').trim().toLowerCase();
      final taken = <String>{};
      for (final participant in participants) {
        if ((participant['status']?.toString() ?? '') != 'accepted') continue;
        final email =
            (participant['userEmail']?.toString() ?? '').trim().toLowerCase();
        if (mine.isNotEmpty && email == mine) continue;
        final role =
            (participant['mevkii'] ?? participant['userRole'] ?? '').toString();
        final compact = DavaAutoAssignService.compactRole(role);
        if (compact.isNotEmpty) taken.add(compact);
      }
      setState(() => _takenRoleCompacts = taken);
    } catch (e) {
      appLog('Alınmış mevki kontrolü sırasında hata: $e');
    }
  }

  Widget _buildRolePanel(SeyirPalette palette) {
    final appeal = _isAppealJudgeAssignmentCard();
    return Column(
      key: const ValueKey<String>('mevki-acik'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: SeyirTokens.space6),
        _buildSolidDivider(),
        Text(
          appeal ? 'Temyiz hakimliği görevi' : 'Mevkinizi seçin',
          textAlign: TextAlign.center,
          style: palette.headline(
            color: palette.foreground(SeyirTokens.brand),
          ),
        ),
        const SizedBox(height: SeyirTokens.space2),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: SeyirTokens.space3),
          child: Text(
            appeal
                ? 'Görevi seçip "Mevkiyi onayla" ile kabul edin; ardından 8-Hüküm sayfasında karar verin. '
                    'Kabul etmezseniz görev başkasına verilmez, dava mevcut haliyle sonuçlanır.'
                : 'Seçimin, onayladığında kaydedilir.',
            textAlign: TextAlign.center,
            style: palette
                .body(weight: FontWeight.w400, color: palette.textSecondary)
                .copyWith(height: 1.4),
          ),
        ),
        const SizedBox(height: SeyirTokens.space2),
        _buildRoleSelection(),
      ],
    );
  }

  Widget _buildRoleSelection() {
    final List<Map<String, String>> roles;
    final locked = widget.dava.mevkii.trim();
    if (widget.dava.roleLocked && locked.isNotEmpty) {
      roles = [
        {'label': locked, 'value': locked},
      ];
    } else if (_isAppealJudgeAssignmentCard()) {
      roles = [
        {
          'label': DavaAppealJudgeAssignService.appealJudgeRole,
          'value': DavaAppealJudgeAssignService.appealJudgeRole,
        },
      ];
    } else {
      roles = DavaAutoAssignService.standardCaseRoles
          .map((r) => {'label': r, 'value': r})
          .toList();
    }

    final palette = SeyirPalette.of(context);
    final noneLeft = roles.every((role) => _isRoleTaken(role['label'] ?? ''));
    final reserved = widget.dava.roleLocked &&
        locked.isNotEmpty &&
        selectedRole == locked &&
        !_isRoleTaken(locked);

    return Column(
      children: [
        if (noneLeft)
          Padding(
            padding: const EdgeInsets.only(bottom: SeyirTokens.space2),
            child: Text(
              'Boş mevki kalmadı',
              textAlign: TextAlign.center,
              style: palette.body(color: palette.textSecondary),
            ),
          ),
        if (reserved)
          Padding(
            padding: const EdgeInsets.only(bottom: SeyirTokens.space2),
            child: Text(
              'Bu mevki size ayrıldı',
              key: const Key('gelen-mevki-ayrildi'),
              textAlign: TextAlign.center,
              style: palette.caption(color: palette.textSecondary),
            ),
          ),
        ...roles.map(_buildRoleRow),
        _buildConfirmTaskButton(),
      ],
    );
  }

  void _notifyRoleTaken() {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.showSnackBar(
      seyirNoticeSnackBar(
        scheme: Theme.of(context).colorScheme,
        message: 'Bu mevki başka bir katılımcı tarafından alındı.',
        duration: const Duration(seconds: 4),
      ),
    );
  }

  Widget _buildRoleRow(Map<String, String> role) {
    final palette = SeyirPalette.of(context);
    final label = role['label'] ?? '';
    final taken = _isRoleTaken(label);
    final isSelected = !taken && selectedRole == label;
    final dimmed = taken || _hasExistingRole;
    final interactive = !dimmed && !_confirmingRole;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final idle = Color.alphaBlend(
      palette.scheme.onSurface.withValues(alpha: palette.isDark ? 0.05 : 0.04),
      _cardFill(palette),
    );
    final Color borderColor = dimmed
        ? palette.border
        : (isSelected ? SeyirTokens.brand : palette.border);
    final Color fill = dimmed ? idle : (isSelected ? SeyirTokens.brand : idle);
    final Color ink = dimmed
        ? palette.textMuted
        : (isSelected
            ? palette.onSolid(SeyirTokens.brand)
            : palette.textPrimary);
    final radius = BorderRadius.circular(SeyirTokens.radiusMd);

    return Semantics(
      key: Key('gelen-role-$label'),
      button: true,
      enabled: interactive,
      selected: isSelected,
      label: taken ? '$label, Alındı' : label,
      child: Padding(
        padding: const EdgeInsets.only(bottom: SeyirTokens.space2),
        child: ExcludeSemantics(
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: radius,
              onTap: !interactive
                  ? (taken ? _notifyRoleTaken : null)
                  : () => setState(() => selectedRole = label),
              child: AnimatedContainer(
                duration:
                    disableAnimations ? Duration.zero : SeyirTokens.motion,
                curve: Curves.easeOut,
                constraints: const BoxConstraints(
                  minHeight: SeyirTokens.tapTarget,
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: SeyirTokens.space3,
                  vertical: SeyirTokens.space2,
                ),
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: radius,
                  border: Border.all(color: borderColor),
                ),
                child: Row(
                  children: [
                    Icon(
                      gelenRoleFamilyIcon(label),
                      size: 18,
                      color: ink,
                    ),
                    const SizedBox(width: SeyirTokens.space3),
                    Expanded(
                      child: Text(
                        label,
                        style: palette.title(
                          weight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                    ),
                    if (taken)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: SeyirTokens.space2,
                          vertical: SeyirTokens.space1,
                        ),
                        decoration: BoxDecoration(
                          color: palette.scheme.onSurface.withValues(
                            alpha: 0.08,
                          ),
                          borderRadius: SeyirTokens.radiusSmAll,
                          border: Border.all(color: palette.border),
                        ),
                        child: Text(
                          'Alındı',
                          style: palette.caption(
                            weight: FontWeight.w700,
                            color: palette.textMuted,
                          ),
                        ),
                      )
                    else if (isSelected)
                      Icon(Icons.check, size: 18, color: ink),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConfirmTaskButton() {
    final palette = SeyirPalette.of(context);
    final role = selectedRole?.trim() ?? '';
    final enabled = role.isNotEmpty &&
        !_hasExistingRole &&
        !_confirmingRole &&
        !_isRoleTaken(role);
    return Padding(
      padding: const EdgeInsets.only(top: SeyirTokens.space2),
      child: Semantics(
        key: const Key('gorevi-onayla'),
        button: true,
        enabled: enabled,
        label: 'Mevkiyi onayla',
        child: ExcludeSemantics(
          child: SizedBox(
            key: _confirmButtonKey,
            width: double.infinity,
            height: SeyirTokens.tapTarget,
            child: ElevatedButton(
              onPressed: enabled ? _confirmSelectedRole : null,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(SeyirTokens.tapTarget),
                backgroundColor: SeyirTokens.brand,
                disabledBackgroundColor: palette.surfaceMuted,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(SeyirTokens.radiusMd),
                ),
              ),
              child: Text(
                'Mevkiyi onayla',
                style: TextStyle(
                  fontSize: SeyirTokens.typeTitle,
                  fontWeight: FontWeight.bold,
                  color: enabled
                      ? palette.onSolid(SeyirTokens.brand)
                      : palette.textMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _confirmSelectedRole() async {
    final role = selectedRole?.trim() ?? '';
    if (role.isEmpty || _confirmingRole) return;
    final email = widget.userEmail;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final scheme = Theme.of(context).colorScheme;
    final provider = Provider.of<DavaProvider>(context, listen: false);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    // Damga ve kayıt bitene kadar Kabul/Reddet kapanır; rol bu yerel değerde kalır.
    setState(() {
      _confirmingRole = true;
      selectedRole = role;
    });

    if (email != null && email.isNotEmpty) {
      try {
        final participants = await HiveDatabaseService.getDavaParticipants(
          widget.dava.id,
        );
        if (!mounted) return;
        if (DavaAutoAssignService.roleTakenByOtherAccepted(
          participants: participants,
          role: role,
          actorEmail: email,
        )) {
          messenger.showSnackBar(
            seyirNoticeSnackBar(
              scheme: scheme,
              message: 'Bu mevki başka bir katılımcı tarafından alındı.',
              duration: const Duration(seconds: 4),
            ),
          );
          await _refreshTakenRoles();
          if (mounted) {
            setState(() {
              _confirmingRole = false;
              if (selectedRole == role) selectedRole = null;
            });
          }
          return;
        }
        final existingParticipant = participants.firstWhere(
          (p) =>
              (p['userEmail']?.toString() ?? '').toLowerCase() ==
              email.toLowerCase(),
          orElse: () => <String, dynamic>{},
        );
        if (existingParticipant.isNotEmpty) {
          final status = existingParticipant['status']?.toString() ?? '';
          final existingRole = existingParticipant['mevkii']?.toString() ?? '';
          if (status == 'accepted' && existingRole.isNotEmpty) {
            messenger.showSnackBar(
              seyirNoticeSnackBar(
                scheme: scheme,
                message:
                    'Bu davada zaten "$existingRole" görevini seçtiniz. Aynı davada farklı bir görev seçemezsiniz.',
                duration: const Duration(seconds: 4),
              ),
            );
            if (mounted) setState(() => _confirmingRole = false);
            return;
          }
        }
      } catch (e) {
        appLog('Katılımcı kontrolü sırasında hata: $e');
      }
    }

    if (!mounted) return;
    if (role.isEmpty) {
      setState(() => _confirmingRole = false);
      return;
    }
    final acceptedTime = DateTime.now();
    HapticFeedback.mediumImpact();
    setState(() {
      selectedRole = role;
      isRoleConfirmed = true;
      showRoleSelection = false;
      _acceptedAt = acceptedTime;
      _showStamp = !disableAnimations;
    });
    if (!disableAnimations) {
      try {
        await _stampController.forward(from: 0);
      } catch (_) {}
    }

    if (!mounted) return;
    if (role.isEmpty) {
      setState(() {
        _confirmingRole = false;
        _showStamp = false;
        isRoleConfirmed = false;
        showRoleSelection = true;
      });
      return;
    }

    final davaData = {
      'id': widget.dava.id,
      'davaId': widget.dava.id,
      'adi': widget.dava.adi,
      'davali': widget.dava.davali,
      'mevkii': role,
      'kalanSure': widget.dava.kalanSure,
      'profilResmi': widget.dava.profilResmi,
      'davaKonusu': widget.dava.davaKonusu,
      'davaci': widget.dava.davaci,
      'userEmail': email,
      'userRole': role,
      'status': 'accepted',
      'acceptedAt': acceptedTime.toIso8601String(),
      'createdAt': widget.dava.createdAt?.toIso8601String() ??
          widget.dava.openedAt?.toIso8601String() ??
          acceptedTime.toIso8601String(),
      if (widget.dava.openedAt != null)
        'openedAt': widget.dava.openedAt!.toIso8601String(),
      'remainingHours': 76,
      if (_isAppealJudgeAssignmentCard()) 'isAppealJudgeAssignment': true,
    };

    final success = await provider.acceptDava(davaData);
    if (!success) {
      _confirmingRole = false;
      messenger.showSnackBar(
        seyirNoticeSnackBar(
          scheme: scheme,
          message: 'Dava kabul edilirken hata oluştu. Lütfen tekrar deneyin.',
          duration: const Duration(seconds: 3),
        ),
      );
      if (mounted) {
        setState(() {
          _showStamp = false;
          isRoleConfirmed = false;
          showRoleSelection = true;
        });
      }
      return;
    }

    messenger.showSnackBar(
      seyirNoticeSnackBar(
        scheme: scheme,
        message: 'Dava kabul edildi',
        actionLabel: _yargilaGit,
        onAction: () {
          navigator.push(
            MaterialPageRoute<void>(
              builder: (context) => YargilaPage(userEmail: email),
            ),
          );
        },
      ),
    );
    widget.onDavaRejected?.call();

    try {
      await _persistAcceptedRole(
        provider: provider,
        email: email,
        role: role,
        acceptedTime: acceptedTime,
        davaData: davaData,
      );
    } catch (e) {
      appLog('Kabul sonrası kayıt tamamlanamadı: $e');
    }
  }

  Future<void> _persistAcceptedRole({
    required DavaProvider provider,
    required String? email,
    required String? role,
    required DateTime acceptedTime,
    required Map<String, dynamic> davaData,
  }) async {
    if (_isAppealJudgeAssignmentCard()) {
      await HiveDatabaseService.updateOpenedDava(widget.dava.id, {
        'appealJudgeAssignmentPending': false,
        'appealJudgeAcceptedAt': acceptedTime.toIso8601String(),
      });
      if (email != null && email.isNotEmpty) {
        await HiveDatabaseService.markDavaParticipantStatus(
          davaId: widget.dava.id,
          userEmail: email,
          status: 'accepted',
          reason: 'appeal_judge_accepted',
          extra: {
            'mevkii': role,
            'userRole': role,
            'acceptedAt': acceptedTime.toIso8601String(),
            'isAppealJudgeAssignment': true,
          },
        );
      }
    }

    if (email != null && email.isNotEmpty) {
      final opened = HiveDatabaseService.getOpenedDavaById(widget.dava.id);
      final katildigimKayit = Map<String, dynamic>.from(davaData);
      katildigimKayit['davaAdi'] = widget.dava.adi;
      katildigimKayit['isAccepted'] = true;
      katildigimKayit['isRejected'] = false;
      katildigimKayit['source'] = 'gelen_davalar_accept';
      if (opened != null) {
        final kat = opened['kategori'] ?? opened['davaKategorisi'];
        if (kat != null && kat.toString().trim().isNotEmpty) {
          katildigimKayit['kategori'] = kat;
          katildigimKayit['davaKategori'] = kat;
        }
        final oa = opened['openedAt']?.toString();
        if (oa != null && oa.isNotEmpty) {
          katildigimKayit['openedAt'] = oa;
        }
        if (opened['isOpened'] != null) {
          katildigimKayit['isOpened'] = opened['isOpened'];
        }
      } else {
        katildigimKayit['openedAt'] = katildigimKayit['acceptedAt']?.toString();
        katildigimKayit['isOpened'] = true;
      }
      await HiveDatabaseService.removeKatildigimDava(email, widget.dava.id);
      await HiveDatabaseService.addKatildigimDava(email, katildigimKayit);
      await provider.reloadKatildigimDavalar(email);
      await provider.reloadIncomingDavalar(email);
    }
  }

  Widget _buildSelectedRoleDisplay() {
    final palette = SeyirPalette.of(context);
    return Container(
      width: double.infinity,
      key: const Key('secilen-mevki'),
      padding: const EdgeInsets.all(SeyirTokens.space4),
      decoration: BoxDecoration(
        color: palette.brandSoft,
        borderRadius: BorderRadius.circular(SeyirTokens.radiusMd),
        border: Border.all(
          color: palette.tintBorder(SeyirTokens.brand),
          width: 2,
        ),
      ),
      child: Text(
        selectedRole ?? '',
        textAlign: TextAlign.center,
        style: palette.display(color: palette.textPrimary),
      ),
    );
  }
}

/// Kabul / red: boşta ince renkli kenar ve açık dolgu, seçilince dolu.
class _GelenDecisionButton extends StatefulWidget {
  const _GelenDecisionButton({
    super.key,
    required this.label,
    required this.tone,
    required this.selected,
    required this.onPressed,
    this.calm = false,
  });

  final String label;
  final Color tone;
  final bool selected;
  final VoidCallback onPressed;

  /// Liste açıkken Vazgeç: yeşil dolgu yerine sakin çerçeve.
  final bool calm;

  @override
  State<_GelenDecisionButton> createState() => _GelenDecisionButtonState();
}

class _GelenDecisionButtonState extends State<_GelenDecisionButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _emphasis;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _emphasis = AnimationController(vsync: this, duration: SeyirTokens.motion);
    _scale = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 1, end: 1.045), weight: 45),
      TweenSequenceItem(tween: Tween(begin: 1.045, end: 1), weight: 55),
    ]).animate(CurvedAnimation(parent: _emphasis, curve: Curves.easeOut));
  }

  @override
  void didUpdateWidget(covariant _GelenDecisionButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !widget.selected) return;
        if (MediaQuery.disableAnimationsOf(context)) {
          _emphasis.value = 0;
          return;
        }
        _emphasis.forward(from: 0);
      });
    }
  }

  @override
  void dispose() {
    _emphasis.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final motion = disableAnimations ? Duration.zero : SeyirTokens.motion;
    final tone = widget.tone;
    final selected = widget.selected;
    final Color fill;
    final Color ink;
    final Color borderColor;
    if (widget.calm) {
      fill = Colors.transparent;
      ink = palette.textSecondary;
      borderColor = palette.border;
    } else {
      fill = selected ? tone : palette.tint(tone);
      ink = selected ? palette.onSolid(tone) : palette.foreground(tone);
      borderColor = tone;
    }

    return Semantics(
      button: true,
      label: widget.label,
      child: ScaleTransition(
        scale: disableAnimations ? kAlwaysCompleteAnimation : _scale,
        child: AnimatedContainer(
          duration: motion,
          curve: Curves.easeOut,
          height: 50,
          constraints: const BoxConstraints(minHeight: SeyirTokens.tapTarget),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: SeyirTokens.radiusMdAll,
            border: Border.all(color: borderColor),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: SeyirTokens.radiusMdAll,
              onTap: widget.onPressed,
              child: Center(
                child: Text(
                  widget.label,
                  style: TextStyle(
                    fontSize: SeyirTokens.typeTitle,
                    fontWeight: FontWeight.bold,
                    color: ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Kart üstündeki kısa süre çipi. Paylaşılan sayaç metnini kullanmaz.
class _GelenSureChip extends StatefulWidget {
  const _GelenSureChip({
    super.key,
    required this.segment,
    this.onTimeUp,
  });

  final DavaIncomingCountdownSegment segment;
  final VoidCallback? onTimeUp;

  @override
  State<_GelenSureChip> createState() => _GelenSureChipState();
}

class _GelenSureChipState extends State<_GelenSureChip> {
  Timer? _ticker;
  Duration _remaining = Duration.zero;
  bool _notified = false;

  @override
  void initState() {
    super.initState();
    _remaining = _compute();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final next = _compute();
      setState(() => _remaining = next);
      _notifyIfNeeded(next);
    });
  }

  Duration _compute() {
    final left = widget.segment.segmentEnd.difference(DateTime.now());
    if (left.isNegative) return Duration.zero;
    return left;
  }

  void _notifyIfNeeded(Duration remaining) {
    if (remaining > Duration.zero || _notified) return;
    _notified = true;
    widget.onTimeUp?.call();
  }

  @override
  void didUpdateWidget(covariant _GelenSureChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.segment.segmentEnd != widget.segment.segmentEnd ||
        oldWidget.segment.segmentStart != widget.segment.segmentStart) {
      _remaining = _compute();
      _notified = false;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    final timeUp = _remaining <= Duration.zero;
    final urgent = !timeUp && _remaining < const Duration(hours: 24);
    final Color ink;
    if (timeUp || urgent) {
      ink = palette.isDark
          ? palette.foreground(SeyirTokens.warning)
          : SeyirTokens.warning;
    } else {
      ink = seyirIncomingPhaseColor(context, widget.segment.storageStatus);
    }
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: SeyirTokens.space2,
        vertical: SeyirTokens.space1,
      ),
      decoration: BoxDecoration(
        color: ink.withValues(alpha: palette.isDark ? 0.18 : 0.12),
        borderRadius: SeyirTokens.radiusSmAll,
        border: Border.all(color: ink.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.schedule, size: 14, color: ink),
          const SizedBox(width: SeyirTokens.space1),
          Text(
            gelenDavaCompactSure(_remaining),
            maxLines: 1,
            style: palette.caption(weight: FontWeight.w700, color: ink),
          ),
        ],
      ),
    );
  }
}

/// Dashed Line Painter for creating dashed borders
class DashedLinePainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashWidth;
  final double dashSpace;

  DashedLinePainter({
    required this.color,
    this.strokeWidth = 1.0,
    this.dashWidth = 5.0,
    this.dashSpace = 3.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    double startX = 0;
    while (startX < size.width) {
      canvas.drawLine(Offset(startX, 0), Offset(startX + dashWidth, 0), paint);
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant DashedLinePainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.dashWidth != dashWidth ||
        oldDelegate.dashSpace != dashSpace;
  }
}
