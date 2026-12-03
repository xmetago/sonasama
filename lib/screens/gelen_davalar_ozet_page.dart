import 'package:flutter/material.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:provider/provider.dart';

import '../models/hukum_sentiment.dart';
import '../providers/dava_provider.dart';
import '../services/dava_consensus_service.dart';
import '../services/hive_database_service.dart';
import '../theme/seyir_tokens.dart';
import '../widgets/evidence_viewer_widget.dart';
import '../widgets/rol_hukum_kartlari_section.dart';

/// Gelen dava sayısı rozetinin açtığı özet.
/// Her gelen dava için Yargıla'daki dava künyesi düzeninde bir kart.
class GelenDavalarOzetPage extends StatefulWidget {
  const GelenDavalarOzetPage({
    super.key,
    this.userEmail,
    this.pendingRejectIds = const <String>{},
    this.pendingRejectListenable,
  });

  final String? userEmail;

  /// Geri alma penceresinde gizlenen davalar. Ana listeyle aynı küme.
  final Set<String> pendingRejectIds;

  /// Küme değişince özet yeniden süzülür.
  final Listenable? pendingRejectListenable;

  @override
  State<GelenDavalarOzetPage> createState() => _GelenDavalarOzetPageState();
}

class _GelenDavalarOzetPageState extends State<GelenDavalarOzetPage> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reload();
    });
  }

  Future<void> _reload() async {
    final email = widget.userEmail?.trim() ?? '';
    try {
      if (!mounted) return;
      if (email.isNotEmpty) {
        await context.read<DavaProvider>().reloadIncomingDavalar(email);
      }
    } finally {
      if (mounted && _loading) setState(() => _loading = false);
    }
  }

  List<Map<String, dynamic>> _visible(DavaProvider provider) {
    final hidden = widget.pendingRejectIds;
    return provider.incomingDavalar.where((dava) {
      final id = (dava['id'] ?? dava['davaId'] ?? '').toString();
      return id.isNotEmpty && !hidden.contains(id);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    return Scaffold(
      backgroundColor: palette.surface,
      appBar: AppBar(
        backgroundColor: palette.surface,
        foregroundColor: palette.textPrimary,
        elevation: 0,
        title: Text(
          'Gelen dava özeti',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: palette.headline(),
        ),
      ),
      body: Consumer<DavaProvider>(
        builder: (context, provider, _) {
          final listenable = widget.pendingRejectListenable;
          if (listenable == null) return _body(palette, provider);
          return AnimatedBuilder(
            animation: listenable,
            builder: (context, _) => _body(palette, provider),
          );
        },
      ),
    );
  }

  Widget _body(SeyirPalette palette, DavaProvider provider) {
    if (_loading) {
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
    final items = _visible(provider);
    final Widget list;
    if (items.isEmpty) {
      list = ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Padding(
            padding: const EdgeInsets.all(SeyirTokens.space6),
            child: Text(
              'Gelen dava yok',
              textAlign: TextAlign.center,
              style: palette.title(color: palette.textSecondary),
            ),
          ),
        ],
      );
    } else {
      list = ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: SeyirTokens.space6),
        itemCount: items.length,
        itemBuilder: (context, index) {
          final dava = items[index];
          final id = (dava['id'] ?? dava['davaId'] ?? '').toString();
          return GelenDavaOzetCard(
            key: ValueKey('gelen-ozet-$id'),
            dava: dava,
            userEmail: widget.userEmail,
          );
        },
      );
    }
    return RefreshIndicator(
      color: SeyirTokens.brand,
      onRefresh: _reload,
      child: list,
    );
  }
}

/// Bir gelen davanın künyesi, delil okuyucusu ve hüküm sonrası rol blokları.
class GelenDavaOzetCard extends StatefulWidget {
  const GelenDavaOzetCard({super.key, required this.dava, this.userEmail});

  final Map<String, dynamic> dava;
  final String? userEmail;

  @override
  State<GelenDavaOzetCard> createState() => _GelenDavaOzetCardState();
}

class _GelenDavaOzetCardState extends State<GelenDavaOzetCard> {
  bool _kunyeExpanded = true;

  String get _id =>
      (widget.dava['id'] ?? widget.dava['davaId'] ?? '').toString();

  String _text(String key, String fallback) {
    final value = (widget.dava[key] ?? '').toString().trim();
    return value.isEmpty ? fallback : value;
  }

  DateTime? _openedAt() {
    for (final key in const ['openedAt', 'createdAt']) {
      final raw = widget.dava[key];
      if (raw == null) continue;
      final parsed = DateTime.tryParse(raw.toString());
      if (parsed != null) return parsed;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    final gorev = _text('mevkii', 'Henüz seçilmedi');
    final adi = _text('adi', _text('davaAdi', 'Dava adı belirtilmedi'));
    final davaci = _text('davaci', 'Davacı bilgisi yok');
    final davali = _text('davali', 'Davalı bilgisi yok');
    final opened = _openedAt();

    return Container(
      key: Key('gelen-ozet-card-$_id'),
      margin: const EdgeInsets.symmetric(
        vertical: SeyirTokens.space3,
        horizontal: SeyirTokens.space2,
      ),
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: SeyirTokens.radiusLgAll,
        border: Border.all(color: palette.border),
        boxShadow: palette.cardShadow,
      ),
      child: Padding(
        padding: const EdgeInsets.all(SeyirTokens.space3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _kunye(
              palette: palette,
              gorev: gorev,
              adi: adi,
              davaci: davaci,
              davali: davali,
              opened: opened,
            ),
            const SizedBox(height: SeyirTokens.space3),
            EvidenceViewerWidget(
              davaId: _id,
              userEmail: widget.userEmail,
              userRole: gorev == 'Henüz seçilmedi' ? null : gorev,
              countsFirst: true,
            ),
            const SizedBox(height: SeyirTokens.space3),
            _OzetRolSection(
              davaId: _id,
              openedAt: opened,
              userEmail: widget.userEmail,
              kullaniciGorev: gorev == 'Henüz seçilmedi' ? '' : gorev,
            ),
          ],
        ),
      ),
    );
  }

  Widget _kunye({
    required SeyirPalette palette,
    required String gorev,
    required String adi,
    required String davaci,
    required String davali,
    required DateTime? opened,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: SeyirTokens.radiusMdAll,
        border: Border.all(color: palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => setState(() => _kunyeExpanded = !_kunyeExpanded),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: SeyirTokens.tapTarget,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: SeyirTokens.space3,
                    vertical: SeyirTokens.space2,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          ' || Dava Künyesi ||',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: palette.title(),
                        ),
                      ),
                      AnimatedRotation(
                        turns: _kunyeExpanded ? 0.5 : 0,
                        duration: SeyirTokens.motion,
                        curve: Curves.easeOutCubic,
                        child: Icon(
                          Icons.expand_more,
                          color: palette.textSecondary,
                          size: 26,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedCrossFade(
            firstCurve: Curves.easeOutCubic,
            secondCurve: Curves.easeInCubic,
            sizeCurve: Curves.easeInOutCubic,
            duration: SeyirTokens.motion,
            crossFadeState: _kunyeExpanded
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.fromLTRB(
                SeyirTokens.space3,
                0,
                SeyirTokens.space3,
                SeyirTokens.space3,
              ),
              child: Column(
                children: [
                  _infoRow(
                    palette,
                    'Göreviniz',
                    gorev,
                    MdiIcons.briefcaseOutline,
                  ),
                  _separator(palette),
                  _infoRow(palette, 'Dava Adı', adi, MdiIcons.gavel),
                  _separator(palette),
                  _infoRow(palette, 'Davacı', davaci, MdiIcons.account),
                  _separator(palette),
                  _infoRow(palette, 'Davalı', davali, MdiIcons.accountOutline),
                  if (opened != null) ...[
                    _separator(palette),
                    _infoRow(
                      palette,
                      'Açılış',
                      _formatOpened(opened),
                      MdiIcons.clockOutline,
                    ),
                  ],
                ],
              ),
            ),
            secondChild: const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _separator(SeyirPalette palette) {
    return Divider(height: SeyirTokens.space4, color: palette.border);
  }

  Widget _infoRow(
    SeyirPalette palette,
    String label,
    String value,
    IconData icon,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: palette.foreground(SeyirTokens.brandDeep)),
        const SizedBox(width: SeyirTokens.space3),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: palette.caption(weight: FontWeight.w600)),
              const SizedBox(height: SeyirTokens.space1),
              Text(value, style: palette.body(weight: FontWeight.w700)),
            ],
          ),
        ),
      ],
    );
  }

  String _formatOpened(DateTime opened) {
    final local = opened.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(local.day)}.${two(local.month)}.${local.year} ${two(local.hour)}:${two(local.minute)}';
  }
}

class _OzetRolSection extends StatefulWidget {
  const _OzetRolSection({
    required this.davaId,
    required this.openedAt,
    required this.userEmail,
    required this.kullaniciGorev,
  });

  final String davaId;
  final DateTime? openedAt;
  final String? userEmail;
  final String kullaniciGorev;

  @override
  State<_OzetRolSection> createState() => _OzetRolSectionState();
}

class _OzetRolSectionState extends State<_OzetRolSection> {
  final Map<String, String> _rolHukumleri = <String, String>{};
  final Map<String, HukumSentiment> _rolSentimentleri =
      <String, HukumSentiment>{};
  final Map<String, String> _rolCezalari = <String, String>{};
  final Map<String, String> _rolMasraflari = <String, String>{};
  DavaConsensusEvaluation? _consensus;
  bool _loadingConsensus = true;
  bool _open = false;
  bool _choseExpansion = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (widget.davaId.isEmpty) {
      if (mounted) setState(() => _loadingConsensus = false);
      return;
    }
    try {
      final existing = await HiveDatabaseService.getHukumlerByDavaIdGrouped(
        widget.davaId,
      );
      final cezalar = await HiveDatabaseService.getCezaMapForDavaId(
        widget.davaId,
      );
      final masraflar = await HiveDatabaseService.getMasrafGiftLineMapForDavaId(
        widget.davaId,
      );
      final evaluation = await DavaConsensusService.evaluateConsensus(
        davaId: widget.davaId,
        openedAt: widget.openedAt,
      );
      if (!mounted) return;
      setState(() {
        _rolHukumleri.clear();
        _rolSentimentleri.clear();
        _rolCezalari.clear();
        _rolMasraflari.clear();
        for (final entry in existing.entries) {
          final role = normalizeRolKarari(
            (entry.value['userRole']?.toString().trim().isNotEmpty ?? false)
                ? entry.value['userRole'].toString()
                : entry.key,
          );
          final text = entry.value['hukumText']?.toString() ?? '';
          if (text.trim().isNotEmpty) {
            _rolHukumleri[role] = text;
          }
          final sentiment = hukumSentimentFromStorage(
            entry.value['hukumSentiment']?.toString(),
          );
          if (sentiment != null) {
            _rolSentimentleri[role] = sentiment;
          }
          final email =
              (entry.value['userEmail']?.toString() ?? '').trim().toLowerCase();
          if (email.isEmpty) continue;
          final ceza = cezalar[email];
          final masraf = masraflar[email];
          if (ceza != null && ceza.trim().isNotEmpty) {
            _rolCezalari[role] = ceza.trim();
          }
          if (masraf != null && masraf.trim().isNotEmpty) {
            _rolMasraflari[role] = masraf.trim();
          }
        }
        _consensus = evaluation;
        _loadingConsensus = false;
        _applyInitialExpansion();
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingConsensus = false;
        _applyInitialExpansion();
      });
    }
  }

  void _applyInitialExpansion() {
    if (_choseExpansion) return;
    final hasData = _rolHukumleri.isNotEmpty ||
        _rolSentimentleri.isNotEmpty ||
        _rolCezalari.isNotEmpty ||
        _rolMasraflari.isNotEmpty;
    _open = hasData;
    _choseExpansion = true;
  }

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    final section = RolHukumKartlariSection(
      davaId: widget.davaId,
      openedAt: widget.openedAt,
      userEmail: widget.userEmail,
      kullaniciGorev: widget.kullaniciGorev,
      rolHukumleri: _rolHukumleri,
      rolSentimentleri: _rolSentimentleri,
      rolCezalari: _rolCezalari,
      rolMasraflari: _rolMasraflari,
      consensusEvaluation: _consensus,
      consensusLoading: _loadingConsensus,
      onConsensusRefresh: widget.davaId.isEmpty ? null : _load,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: palette.card,
          shape: RoundedRectangleBorder(
            borderRadius: SeyirTokens.radiusMdAll,
            side: BorderSide(color: palette.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: Key('gelen-ozet-hukum-${widget.davaId}'),
            onTap: () => setState(() {
              _open = !_open;
              _choseExpansion = true;
            }),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: SeyirTokens.tapTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: SeyirTokens.space3,
                  vertical: SeyirTokens.space2,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Hükümler',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: palette.title(),
                      ),
                    ),
                    AnimatedRotation(
                      turns: _open ? 0.5 : 0,
                      duration: SeyirTokens.motion,
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.expand_more,
                        color: palette.textSecondary,
                        size: 26,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Offstage(
          offstage: !_open,
          child: Padding(
            padding: const EdgeInsets.only(top: SeyirTokens.space2),
            child: section,
          ),
        ),
      ],
    );
  }
}
