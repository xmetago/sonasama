import 'package:flutter/material.dart';

import 'dart:async';

import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:provider/provider.dart';

import '../widgets/common_header_widgets.dart';
import '../widgets/delil_surface.dart';
import '../widgets/seyir_defteri_menu_items.dart';
import '../widgets/shared/app_expandable_icon_menu.dart';
import '../widgets/gelen_dava_card.dart';
import '../services/dava_timer_service.dart';
import '../providers/dava_provider.dart';
import '../theme/seyir_tokens.dart';
import '../utils/dialog_utils.dart';
import 'gelen_davalar_ozet_page.dart';

export '../widgets/gelen_dava_card.dart'
    show Dava, FiveCardCaseInformation, DashedLinePainter;

class GelenDavalarPage extends StatefulWidget {
  final String? userEmail; // Kullanıcı e-posta adresi

  /// Test: gelen davalar yüklenemesin.
  final bool forceLoadError;

  /// Test: yükleme göstergesinde kalsın.
  final bool forceLoading;

  const GelenDavalarPage({
    super.key,
    this.userEmail,
    this.forceLoadError = false,
    this.forceLoading = false,
  });

  @override
  State<GelenDavalarPage> createState() => _GelenDavalarPageState();
}

class _PendingGelenReject {
  _PendingGelenReject(this.dava);

  final Dava dava;
  bool settled = false;
  bool undone = false;
}

class _GelenDavalarPageState extends State<GelenDavalarPage> {
  static const Duration _rejectUndoWindow = Duration(seconds: 5);

  DavaProvider? _davaProvider;
  bool _isLoading = true;
  String? _loadError;
  bool _bootstrapped = false;
  final Set<String> _pendingRejectIds = <String>{};
  final Map<String, _PendingGelenReject> _pendingRejects =
      <String, _PendingGelenReject>{};
  final ValueNotifier<int> _pendingRejectTick = ValueNotifier<int>(0);
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _bootstrapped) return;
      _bootstrapped = true;
      _load();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _davaProvider ??= Provider.of<DavaProvider>(context, listen: false);
  }

  @override
  void didUpdateWidget(GelenDavalarPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userEmail != widget.userEmail ||
        oldWidget.forceLoadError != widget.forceLoadError ||
        oldWidget.forceLoading != widget.forceLoading) {
      _load();
    }
  }

  @override
  void dispose() {
    for (final pending in _pendingRejects.values) {
      if (pending.settled || pending.undone) continue;
      pending.settled = true;
      unawaited(
        commitGelenDavaRejection(
          dava: pending.dava,
          userEmail: widget.userEmail,
          provider: _davaProvider,
        ),
      );
    }
    _davaProvider?.stopWatchingIncoming();
    _pendingRejectTick.dispose();
    super.dispose();
  }

  void _notifyPendingRejects() {
    _pendingRejectTick.value++;
  }

  Future<void> _load({bool refresh = false}) async {
    if (widget.forceLoading) return;
    _davaProvider ??= Provider.of<DavaProvider>(context, listen: false);
    if (!refresh) {
      setState(() {
        _isLoading = true;
        _loadError = null;
      });
    }
    try {
      if (widget.forceLoadError) {
        throw Exception('Gelen davalar yüklenemedi');
      }
      final email = widget.userEmail;
      if (email != null && email.isNotEmpty) {
        await _davaProvider!.reloadIncomingDavalar(email);
        if (!mounted) return;
        _davaProvider!.startWatchingIncoming(email);
        if (!refresh &&
            _davaProvider!.error != null &&
            _davaProvider!.incomingDavalar.isEmpty) {
          throw Exception(_davaProvider!.error);
        }
      }
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = null;
      });
    } catch (_) {
      if (!mounted) return;
      final hasItems = _davaProvider?.incomingDavalar.isNotEmpty ?? false;
      setState(() {
        _isLoading = false;
        _loadError = 'Gelen davalar yüklenemedi';
      });
      if (refresh && hasItems) {
        final scheme = Theme.of(context).colorScheme;
        _messengerKey.currentState?.showSnackBar(
          seyirNoticeSnackBar(
            scheme: scheme,
            message: 'Gelen davalar yüklenemedi',
            actionLabel: 'Tekrar dene',
            onAction: () => _load(refresh: true),
          ),
        );
      }
    }
  }

  Dava _davaFromMap(Map<dynamic, dynamic> raw) {
    final safeMap = <String, dynamic>{};
    raw.forEach((key, value) {
      safeMap[key.toString()] = value;
    });

    DateTime? createdAt;
    DateTime? openedAt;
    DateTime? acceptedAt;
    final createdRaw = safeMap['createdAt'];
    final openedRaw = safeMap['openedAt'];
    if (createdRaw != null && createdRaw.toString().trim().isNotEmpty) {
      createdAt = DateTime.tryParse(createdRaw.toString());
    }
    if (openedRaw != null && openedRaw.toString().trim().isNotEmpty) {
      openedAt = DateTime.tryParse(openedRaw.toString());
    }
    if (safeMap['acceptedAt'] != null) {
      acceptedAt = DateTime.tryParse(safeMap['acceptedAt'].toString());
    }

    final davaliRaw = (safeMap['davali'] ?? '').toString();
    final davaliEmailRaw = (safeMap['davaliEmail'] ?? '').toString().trim();
    return Dava(
      id: (safeMap['id'] ?? safeMap['davaId'] ?? '').toString(),
      adi: (safeMap['adi'] ?? safeMap['davaAdi'] ?? '').toString(),
      davali: davaliRaw,
      mevkii: (safeMap['mevkii'] ?? '').toString(),
      kalanSure: (safeMap['kalanSure'] ?? '.../.../.....').toString(),
      profilResmi:
          (safeMap['profilResmi'] ?? 'lib/icons/03_davala_ana_icon.png')
              .toString(),
      davaKonusu: (safeMap['davaKonusu'] ?? '').toString(),
      davaci: (safeMap['davaci'] ?? '').toString(),
      createdAt: createdAt,
      openedAt: openedAt,
      acceptedAt: acceptedAt,
      lifecycleStatus:
          (safeMap['lifecycleStatus'] ?? DavaLifecycleStatuses.awaitingRole)
              .toString(),
      davaliEmail: davaliEmailRaw.isNotEmpty
          ? davaliEmailRaw
          : (davaliRaw.contains('@') ? davaliRaw : null),
      isAppealJudgeAssignment: safeMap['isAppealJudgeAssignment'] == true,
      roleLocked: safeMap['roleLocked'] == true,
      grup: (safeMap['grup'] ?? safeMap['groupName'] ?? '').toString(),
    );
  }

  List<Dava> _visibleDavalar(DavaProvider provider) {
    return provider.incomingDavalar
        .map(_davaFromMap)
        .where(
          (dava) => dava.id.isNotEmpty && !_pendingRejectIds.contains(dava.id),
        )
        .toList();
  }

  void _queueReject(Dava dava) {
    if (_pendingRejects.containsKey(dava.id) &&
        !(_pendingRejects[dava.id]?.undone ?? false)) {
      return;
    }
    final pending = _PendingGelenReject(dava);
    setState(() {
      _pendingRejectIds.add(dava.id);
      _pendingRejects[dava.id] = pending;
    });
    _notifyPendingRejects();

    final scheme = Theme.of(context).colorScheme;
    final messenger = _messengerKey.currentState;
    final undoSeconds = _rejectUndoWindow.inSeconds;
    if (messenger == null) {
      Future<void>.delayed(_rejectUndoWindow, () {
        if (pending.settled || pending.undone) return;
        pending.settled = true;
        unawaited(_finishReject(pending));
      });
      return;
    }
    final controller = messenger.showSnackBar(
      seyirNoticeSnackBar(
        scheme: scheme,
        message:
            'Dava reddedildi. $undoSeconds saniye içinde geri alabilirsin.',
        duration: _rejectUndoWindow,
        actionLabel: 'Geri al',
        onAction: () {
          pending.undone = true;
          pending.settled = true;
          if (!mounted) return;
          setState(() {
            _pendingRejectIds.remove(dava.id);
            _pendingRejects.remove(dava.id);
          });
          _notifyPendingRejects();
        },
      ),
    );
    controller.closed.then((reason) {
      if (pending.settled) return;
      if (pending.undone || reason == SnackBarClosedReason.action) {
        pending.settled = true;
        return;
      }
      pending.settled = true;
      unawaited(_finishReject(pending));
    });
  }

  Future<void> _finishReject(_PendingGelenReject pending) async {
    await commitGelenDavaRejection(
      dava: pending.dava,
      userEmail: widget.userEmail,
      provider: _davaProvider,
    );
    if (!mounted) return;
    setState(() {
      _pendingRejectIds.remove(pending.dava.id);
      _pendingRejects.remove(pending.dava.id);
    });
    _notifyPendingRejects();
  }

  Widget _scrollable({required Widget child}) {
    return RefreshIndicator(
      color: SeyirTokens.brand,
      onRefresh: () => _load(refresh: true),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ScaffoldMessenger(
      key: _messengerKey,
      child: Scaffold(
        body: SafeArea(
          child: AppExpandableIconMenu.seyirDefteri(
            items: buildSeyirDefteriMenuItems(
              context,
              userEmail: widget.userEmail,
            ),
            headerBuilder: (
              BuildContext context,
              Widget menuButton,
              VoidCallback toggle,
              bool isOpen,
            ) {
              return Column(
                children: [
                  ZeroWhoboomSearchMessage(userEmail: widget.userEmail),
                  Padding(
                    padding: kSeyirFriendRowPadding,
                    child: OneFriendPhoneBellMenu(
                      userEmail: widget.userEmail,
                    ),
                  ),
                  Padding(
                    padding: kSeyirProfilePadding,
                    child:
                        SecondProfileJudgenameIconknifeEnergyPicturePokeSueChant(
                      userEmail: widget.userEmail,
                      onShowSavedDavalar: () {
                        final email = widget.userEmail;
                        if (email == null || email.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Kullanıcı e-posta adresi bulunamadı!',
                              ),
                            ),
                          );
                          return;
                        }
                        showSavedDavalarDialog(context, email);
                      },
                    ),
                  ),
                  GelenDavalarHeadlineRow(
                    menuButton: menuButton,
                    pendingRejectIds: _pendingRejectIds,
                    pendingRejectListenable: _pendingRejectTick,
                    userEmail: widget.userEmail,
                  ),
                ],
              );
            },
            body: Consumer<DavaProvider>(
              builder: (context, provider, _) {
                if (widget.forceLoading || (_isLoading && _loadError == null)) {
                  final palette = SeyirPalette.of(context);
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(SeyirTokens.space6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const CircularProgressIndicator(),
                          const SizedBox(height: SeyirTokens.space4),
                          Text(
                            'Davalar yükleniyor',
                            textAlign: TextAlign.center,
                            style: palette.title(color: palette.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                final visible = _visibleDavalar(provider);
                if (_loadError != null && visible.isEmpty) {
                  return _scrollable(
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        DelilLoadError(
                          message: _loadError!,
                          onRetry: () => _load(),
                        ),
                      ],
                    ),
                  );
                }
                if (visible.isEmpty) {
                  return _scrollable(
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [_GelenEmptyState()],
                    ),
                  );
                }
                return _scrollable(
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: visible.length,
                    itemBuilder: (context, index) {
                      final dava = visible[index];
                      return FiveCardCaseInformation(
                        key: ValueKey(dava.id),
                        dava: dava,
                        userEmail: widget.userEmail,
                        onRejectQueued: () => _queueReject(dava),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// Menü, sayfa başlığı ve gelen dava sayısı rozetini tek satırda hizalar.
class GelenDavalarHeadlineRow extends StatelessWidget {
  final Widget menuButton;
  final Set<String> pendingRejectIds;
  final Listenable? pendingRejectListenable;
  final String? userEmail;

  const GelenDavalarHeadlineRow({
    super.key,
    required this.menuButton,
    this.pendingRejectIds = const <String>{},
    this.pendingRejectListenable,
    this.userEmail,
  });

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    return Padding(
      padding: kSeyirHeadlinePadding,
      child: Row(
        children: [
          menuButton,
          Expanded(
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Gelen Davalar',
                    style: palette.headline(weight: FontWeight.w600),
                  ),
                  const SizedBox(width: SeyirTokens.space2),
                  _IncomingDavaCountBadge(
                    pendingRejectIds: pendingRejectIds,
                    pendingRejectListenable: pendingRejectListenable,
                    userEmail: userEmail,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 48),
        ],
      ),
    );
  }
}

class _GelenEmptyState extends StatelessWidget {
  const _GelenEmptyState();

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    return Padding(
      padding: const EdgeInsets.all(SeyirTokens.space6),
      child: Column(
        children: [
          Icon(Icons.folder_open, size: 64, color: palette.textMuted),
          const SizedBox(height: SeyirTokens.space4),
          Text(
            'Gelen dava yok',
            style: palette.title(
              weight: FontWeight.w500,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: SeyirTokens.space2),
          Text(
            'Size atanan davalar burada görünür',
            textAlign: TextAlign.center,
            style: palette.body(
              weight: FontWeight.w400,
              color: palette.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

/// Özet sayfasına giden, sayı rozeti taşıyan ikon.
class _IncomingDavaCountBadge extends StatelessWidget {
  const _IncomingDavaCountBadge({
    required this.pendingRejectIds,
    required this.userEmail,
    this.pendingRejectListenable,
  });

  final Set<String> pendingRejectIds;
  final Listenable? pendingRejectListenable;
  final String? userEmail;

  int _visibleCount(DavaProvider davaProvider) {
    final incomingIds = davaProvider.incomingDavalar
        .map((dava) => (dava['id'] ?? dava['davaId'] ?? '').toString())
        .where((id) => id.isNotEmpty)
        .toSet();
    final hidden = pendingRejectIds.where(incomingIds.contains).length;
    final count = davaProvider.incomingDavaCount - hidden;
    return count < 0 ? 0 : count;
  }

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    return Tooltip(
      message: 'Gelen dava özeti',
      child: Consumer<DavaProvider>(
        builder: (context, davaProvider, _) {
          final count = _visibleCount(davaProvider);
          final label =
              count > 0 ? 'Gelen dava özeti, $count' : 'Gelen dava özeti';
          return Semantics(
            button: true,
            label: label,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(SeyirTokens.radiusXl),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (context) => GelenDavalarOzetPage(
                        userEmail: userEmail,
                        pendingRejectIds: pendingRejectIds,
                        pendingRejectListenable: pendingRejectListenable,
                      ),
                    ),
                  );
                },
                child: SizedBox(
                  width: SeyirTokens.tapTarget,
                  height: SeyirTokens.tapTarget,
                  child: Center(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(
                          MdiIcons.briefcaseArrowLeftRightOutline,
                          size: 26,
                          color: palette.textSecondary,
                        ),
                        if (count > 0)
                          Positioned(
                            right: -6,
                            top: -6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: SeyirTokens.space2,
                                vertical: SeyirTokens.space1,
                              ),
                              decoration: BoxDecoration(
                                color: SeyirTokens.brand,
                                borderRadius: SeyirTokens.radiusSmAll,
                                boxShadow: [
                                  BoxShadow(
                                    color: palette.shadow,
                                    blurRadius: 3,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              constraints: const BoxConstraints(
                                minWidth: 18,
                                minHeight: 16,
                              ),
                              child: Text(
                                count > 99 ? '99+' : count.toString(),
                                style: TextStyle(
                                  color: palette.onSolid(SeyirTokens.brand),
                                  fontSize: SeyirTokens.typeCaption,
                                  fontWeight: FontWeight.bold,
                                  height: 1.1,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
