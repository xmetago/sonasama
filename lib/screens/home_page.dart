import 'dart:convert';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart';
import 'package:pull_to_refresh/pull_to_refresh.dart';
import 'package:provider/provider.dart';
import '../theme/seyir_tokens.dart';
import '../utils/feed_engagement.dart';
import '../utils/home_navigation.dart';
import '../widgets/home_feed_card_shell.dart';
import '../widgets/home_page_chrome.dart';
import 'database_debug_page.dart';
import 'admin_page.dart';
import '../services/hive_database_service.dart';
import '../utils/map_safety.dart';
import '../models/dava.dart' as dava_model;
import '../providers/auth_provider.dart';
import '../providers/dava_provider.dart';
import '../widgets/ilgililerin_seyir_defteri_widgeti.dart';
import '../widgets/home_haykir_card.dart';
export '../widgets/home_haykir_card.dart' show HaykirCardWidget, WaveClipper, WavePainter;
import '../utils/comment_utils.dart';
import 'tutorial_case_page.dart';

import 'dava_ac_page.dart' as dava_ac; // New import for dava a�ma
import 'davetler_page.dart' show ModernDavaCard;
import 'haykir_page.dart';
import 'category_page.dart';
import '../widgets/twitter_post_composer.dart';
import '../utils/constants.dart';
import '../utils/category_icon_utils.dart';
import '../widgets/shared/app_snack.dart';
import 'package:its19/utils/app_logger.dart';

// Eski Dava modeli
class Dava {
  final String adi;
  final String davali;
  final String mevkii;
  final String kalanSure;
  final String profilResmi;
  final bool isOpened;

  Dava({
    required this.adi,
    required this.davali,
    required this.mevkii,
    required this.kalanSure,
    required this.profilResmi,
    this.isOpened = false,
  });
}

enum _PostSheetAction {
  text,
  dava,
  haykir,
  poll,
  admin,
  debug,
}

String _normalizeCategoryName(String? raw) {
  var s = (raw ?? '').trim();
  if (s.isEmpty) return '';
  s = s.replaceAll('"', '').replaceAll("'", '').trim();
  s = s.replaceAll(RegExp(r'\s+'), ' ').trim();

  // Bazı metinler "X kategorisinde" gibi gelebilir.
  final lower = s.toLowerCase();
  const suffix = 'kategorisinde';
  final idx = lower.indexOf(suffix);
  if (idx > 0) {
    s = s.substring(0, idx).trim();
  }

  // Sonda kalan noktalama/ayraçları temizle.
  s = s.replaceAll(RegExp(r'[^\p{L}\p{N}]+$', unicode: true), '').trim();
  return s;
}

String _categoryKey(String? raw) {
  final s = _normalizeCategoryName(raw);
  return s.isEmpty ? '' : s.toLowerCase();
}

/// Kategori ikonları kart başına tüm kutuyu taramasın.
/// [HiveDatabaseService.categoryCatalogStamp] değişince yeniden kurulur.
class _CategoryIconIndex {
  static int _stamp = -1;
  static final Map<int, String> byId = <int, String>{};
  static final Map<String, String> byKey = <String, String>{};
  static final List<MapEntry<String, String>> fuzzy =
      <MapEntry<String, String>>[];

  static final Map<int, String> fallbackById = <int, String>{};
  static final Map<String, String> fallbackByKey = <String, String>{};
  static final List<MapEntry<String, String>> fallbackFuzzy =
      <MapEntry<String, String>>[];
  static bool _fallbackReady = false;

  static void ensure() {
    _ensureFallback();
    final int stamp = HiveDatabaseService.categoryCatalogStamp;
    if (_stamp == stamp) return;
    _stamp = stamp;
    byId.clear();
    byKey.clear();
    fuzzy.clear();
    for (final category in HiveDatabaseService.getAllCategories()) {
      final String? icon = category.iconPath;
      if (icon == null || icon.isEmpty) continue;
      final int? id = int.tryParse(category.id);
      if (id != null) byId[id] = icon;
      final String key = _categoryKey(category.name);
      if (key.isEmpty) continue;
      byKey[key] = icon;
      fuzzy.add(MapEntry<String, String>(key, icon));
    }
  }

  static void _ensureFallback() {
    if (_fallbackReady) return;
    _fallbackReady = true;
    for (final Map<String, dynamic> raw in initialCategories) {
      final String? icon = raw['icon']?.toString();
      if (icon == null || icon.isEmpty) continue;
      final int? id = int.tryParse(raw['id']?.toString() ?? '');
      if (id != null) fallbackById[id] = icon;
      final String key = _categoryKey(raw['name']?.toString());
      if (key.isEmpty) continue;
      fallbackByKey[key] = icon;
      fallbackFuzzy.add(MapEntry<String, String>(key, icon));
    }
  }

  static String? _path({
    required int? numericId,
    required String needle,
    required Map<int, String> ids,
    required Map<String, String> keys,
    required List<MapEntry<String, String>> loose,
  }) {
    final String? exact = numericId != null ? ids[numericId] : null;
    if (exact != null) return exact;
    final String? named = keys[needle];
    if (named != null) return named;
    for (final MapEntry<String, String> entry in loose) {
      if (needle.contains(entry.key) || entry.key.contains(needle)) {
        return entry.value;
      }
    }
    return null;
  }
}

IconData _caseCategoryIconFromName(String? categoryName) {
  final String needle = _categoryKey(categoryName);
  if (needle.isEmpty) return Icons.category;

  _CategoryIconIndex.ensure();
  final int? numericId = int.tryParse(_normalizeCategoryName(categoryName));
  final String? hivePath = _CategoryIconIndex._path(
    numericId: numericId,
    needle: needle,
    ids: _CategoryIconIndex.byId,
    keys: _CategoryIconIndex.byKey,
    loose: _CategoryIconIndex.fuzzy,
  );
  if (hivePath != null && hivePath.isNotEmpty) {
    return categoryIconFromPath(hivePath);
  }
  return categoryIconFromPath(
    _CategoryIconIndex._path(
      numericId: numericId,
      needle: needle,
      ids: _CategoryIconIndex.fallbackById,
      keys: _CategoryIconIndex.fallbackByKey,
      loose: _CategoryIconIndex.fallbackFuzzy,
    ),
  );
}

class HomePage extends StatefulWidget {
  static const String routeName = kHomeRouteName;

  final String? userEmail; // Kullanıcı e-posta adresi
  final bool openHaykirOnStart; // Giriş sonrası haykır formunu aç
  final String? initialSeyirDefteriDavaId;
  final DateTime? initialSeyirDefteriOpenedAt;
  final String? initialSeyirDefteriDavaAdi;
  final String? initialSeyirDefteriDavaci;
  final String? initialSeyirDefteriDaval;
  final String? initialSeyirDefteriKategori;
  final String? initialSeyirDefteriDavaKonusu;

  const HomePage({
    super.key,
    this.userEmail,
    this.openHaykirOnStart = false,
    this.initialSeyirDefteriDavaId,
    this.initialSeyirDefteriOpenedAt,
    this.initialSeyirDefteriDavaAdi,
    this.initialSeyirDefteriDavaci,
    this.initialSeyirDefteriDaval,
    this.initialSeyirDefteriKategori,
    this.initialSeyirDefteriDavaKonusu,
  });

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  List<Dava> davaList = []; // Kaydedilen davalar listesi
  String? _activeWatchPostId;
  bool _tutorialPromptShown = false;

  // Seyir Defteri akışında dava postları için collapse durumu (postId bazlı)
  final Map<String, bool> _davaShareCollapsedByPostId = <String, bool>{};

  // Home feed için sayfalama controller'ları
  static const int _homeFeedPageSize = 20;
  final PagingController<int, Map<String, dynamic>> _homeFeedPagingController =
      PagingController<int, Map<String, dynamic>>(firstPageKey: 0);
  final RefreshController _homeFeedRefreshController =
      RefreshController(initialRefresh: false);
  final ScrollController _feedScrollController = ScrollController();
  final FeedEngagement _engagement = FeedEngagement();
  int _chromeTick = 0;

  @override
  void initState() {
    super.initState();
    HomeFeedAnchor.attach(_feedScrollController);
    // Provider initialize -> post-frame'e al, build sirasinda notifyListeners tetiklenmesin
    _homeFeedPagingController.addPageRequestListener(_fetchHomeFeedPage);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeProviders();
    });
  }

  /// Provider'ları başlat ve verileri yükle
  Future<void> _initializeProviders() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final davaProvider = Provider.of<DavaProvider>(context, listen: false);

    // AuthProvider'ı başlat
    await authProvider.initialize();

    // Kullanıcı verilerini yükle
    if (widget.userEmail != null) {
      await davaProvider.loadUserData(widget.userEmail!);
    }

    // Eski veri yükleme metodlarını çağır (geçiş için)
    _loadSavedDavalar();

    if (widget.openHaykirOnStart) {
      await _maybeOpenHaykirAfterLogin();
    } else {
      // Onboarding: Günün Davası (sanal dava) - kullanıcı ilk girişte hüküm versin
      await _maybeShowTutorialCaseAfterLogin();
    }
  }

  Future<void> _maybeOpenHaykirAfterLogin() async {
    final email = (widget.userEmail ?? '').trim();
    if (email.isEmpty) return;

    // Haykır akışında tutorial'ı bu oturumda gösterme
    _tutorialPromptShown = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => HaykirPage(
            userEmail: email,
            initialShowForm: true,
          ),
        ),
      );
    });
  }

  Future<void> _maybeShowTutorialCaseAfterLogin() async {
    if (_tutorialPromptShown) return;
    final email = (widget.userEmail ?? '').trim();
    if (email.isEmpty) return;

    // Aynı örnek içinde tekrar göstermeyi engelle
    _tutorialPromptShown = true;

    try {
      // İşlenmiş veya tamamlanmışsa yeni ana sayfa da açmaz.
      if (await TutorialCasePage.wasHandledForUser(email)) return;
      await TutorialCasePage.markHandledForUser(email);
      if (!mounted) return;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => TutorialCasePage(
              isAuthenticated: true,
              userEmail: email,
            ),
          ),
        );
      });
    } catch (_) {
      // Sessizce geç
    }
  }

  /// Home feed widget'�n� olu�turur
  Widget _buildHomeFeed(List<Map<String, dynamic>> homeFeedPosts) {
    if (homeFeedPosts.isEmpty) {
      final SeyirPalette palette = SeyirPalette.of(context);
      final TextStyle comma = palette.headline(color: palette.textSecondary);
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.feed_outlined,
              size: 64,
              color: palette.textMuted,
            ),
            const SizedBox(height: SeyirTokens.space4),
            RichText(
              textAlign: TextAlign.center,
              text: TextSpan(
                children: [
                  TextSpan(
                    text: 'Dava Aç',
                    style: palette.headline(
                      color: palette.foreground(SeyirTokens.brandDeep),
                    ),
                  ),
                  TextSpan(text: ', ', style: comma),
                  TextSpan(
                    text: 'Haykır',
                    style: palette.headline(color: palette.textPrimary),
                  ),
                  TextSpan(text: ', ', style: comma),
                  TextSpan(
                    text: 'Kitlelere Ulaş',
                    style: palette.headline(
                      color: palette.foreground(SeyirTokens.brand),
                    ),
                  ),
                  TextSpan(text: ', ', style: comma),
                  TextSpan(
                    text: 'Sesini Duyur',
                    style: palette.headline(
                      color: palette.foreground(SeyirTokens.brandDeep),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return SmartRefresher(
      controller: _homeFeedRefreshController,
      enablePullDown: true,
      onRefresh: _onHomeFeedRefresh,
      child: PagedListView<int, Map<String, dynamic>>(
        pagingController: _homeFeedPagingController,
        scrollController: _feedScrollController,
        padding: EdgeInsets.zero,
        builderDelegate: PagedChildBuilderDelegate<Map<String, dynamic>>(
          itemBuilder: (context, item, index) {
            final davaProvider =
                Provider.of<DavaProvider>(context, listen: false);
            final postId = item['id']?.toString() ?? 'post_$index';
            return KeyedSubtree(
              key: ValueKey(postId),
              child: _buildHomeFeedPost(item, davaProvider),
            );
          },
          firstPageProgressIndicatorBuilder: (context) =>
              const HomeFeedSkeletonList(),
          newPageProgressIndicatorBuilder: (context) =>
              const HomeFeedSkeletonCard(),
          noMoreItemsIndicatorBuilder: (context) => Padding(
            padding: const EdgeInsets.symmetric(vertical: SeyirTokens.space4),
            child: Center(
              child: Text(
                'Hepsi bu kadar',
                style: SeyirPalette.of(context).body(),
              ),
            ),
          ),
          firstPageErrorIndicatorBuilder: (context) => _buildPagingError(
            onRetry: _homeFeedPagingController.refresh,
          ),
          newPageErrorIndicatorBuilder: (context) => _buildPagingError(
            onRetry: _homeFeedPagingController.retryLastFailedRequest,
          ),
        ),
      ),
    );
  }

  /// Home feed için yeni sayfa çeker
  Future<void> _fetchHomeFeedPage(int pageKey) async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final davaProvider = Provider.of<DavaProvider>(context, listen: false);
      final userEmail =
          (widget.userEmail ?? authProvider.currentUser?.email ?? '').trim();

      if (userEmail.isEmpty) {
        _homeFeedPagingController.error = 'Kullanıcı bulunamadı';
        return;
      }

      final newItems = davaProvider.fetchHomeFeedPaged(
        userEmail: userEmail,
        pageKey: pageKey,
        pageSize: _homeFeedPageSize,
      );

      final isLastPage = newItems.length < _homeFeedPageSize;
      if (isLastPage) {
        _homeFeedPagingController.appendLastPage(newItems);
      } else {
        final nextPageKey = pageKey + newItems.length;
        _homeFeedPagingController.appendPage(newItems, nextPageKey);
      }
    } catch (error) {
      _homeFeedPagingController.error = error;
    }
  }

  /// Home feed'i yukarı çekerek tamamen yeniler
  Future<void> _onHomeFeedRefresh() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final davaProvider = Provider.of<DavaProvider>(context, listen: false);
      final userEmail =
          (widget.userEmail ?? authProvider.currentUser?.email ?? '').trim();

      if (userEmail.isNotEmpty) {
        await davaProvider.refreshAll();
      }

      _homeFeedPagingController.refresh();
      _homeFeedRefreshController.refreshCompleted();
    } catch (_) {
      _homeFeedRefreshController.refreshFailed();
    }
  }

  /// Paged list hata widget'ı
  Widget _buildPagingError({required VoidCallback onRetry}) {
    return HomeFeedErrorCard(onRetry: onRetry);
  }

  @override
  void dispose() {
    HomeFeedAnchor.detach(_feedScrollController);
    _feedScrollController.dispose();
    _homeFeedPagingController.dispose();
    _homeFeedRefreshController.dispose();
    super.dispose();
  }

  Future<void> _refreshFeedAndBadges() async {
    if (!mounted) return;
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final davaProvider = Provider.of<DavaProvider>(context, listen: false);
    final String userEmail =
        (widget.userEmail ?? authProvider.currentUser?.email ?? '').trim();
    if (userEmail.isNotEmpty) {
      await davaProvider.refreshHomeFeedSilent(userEmail);
    }
    if (!mounted) return;
    _syncFeedItems(davaProvider.homeFeedPosts);
    setState(() => _chromeTick++);
  }

  /// Sayfalı listeyi baştan kurmadan günceller; kaydırma yerinde kalır.
  void _syncFeedItems(List<Map<String, dynamic>> allPosts) {
    final List<Map<String, dynamic>>? current =
        _homeFeedPagingController.itemList;
    if (allPosts.isEmpty) {
      _homeFeedPagingController.value = PagingState<int, Map<String, dynamic>>(
        itemList: <Map<String, dynamic>>[],
        nextPageKey: null,
      );
      return;
    }

    final Set<String> previousIds = <String>{
      for (final Map<String, dynamic> item
          in current ?? const <Map<String, dynamic>>[])
        if ((item['id']?.toString() ?? '').isNotEmpty) item['id'].toString(),
    };
    final int loaded = current?.length ?? 0;
    final int added = allPosts
        .where(
          (Map<String, dynamic> post) =>
              !previousIds.contains(post['id']?.toString() ?? ''),
        )
        .length;
    var take = loaded == 0 ? _homeFeedPageSize : loaded + added;
    if (take < 1) take = _homeFeedPageSize;
    if (take > allPosts.length) take = allPosts.length;
    final List<Map<String, dynamic>> next = allPosts.take(take).toList();
    final bool isLast = next.length >= allPosts.length;
    _homeFeedPagingController.value = PagingState<int, Map<String, dynamic>>(
      itemList: next,
      nextPageKey: isLast ? null : next.length,
    );
  }

  void _replaceHomeFeedItem(String postId, Map<String, dynamic> next) {
    final List<Map<String, dynamic>>? items =
        _homeFeedPagingController.itemList;
    if (items == null) return;
    final int index =
        items.indexWhere((Map<String, dynamic> item) => item['id']?.toString() == postId);
    if (index < 0) return;
    final List<Map<String, dynamic>> updated =
        List<Map<String, dynamic>>.from(items);
    updated[index] = next;
    _homeFeedPagingController.itemList = updated;
  }

  Future<void> _toggleUserPostEngagement({
    required Map<String, dynamic> post,
    required DavaProvider davaProvider,
    required String action,
  }) async {
    final String postId = post['id']?.toString() ?? '';
    final Map<String, dynamic>? next = _engagement.beginToggle(post, action);
    if (next == null) return;

    final Map<String, dynamic> previous = cloneFeedPost(post);
    _replaceHomeFeedItem(postId, next);

    var persisted = false;
    try {
      persisted = await davaProvider.updateHomeFeedPost(postId, next);
    } catch (_) {
      persisted = false;
    } finally {
      _engagement.end(postId);
    }
    if (!persisted && mounted) {
      _replaceHomeFeedItem(postId, previous);
    }
  }


  /// Tek bir home feed post'unu olu�turur
  Widget _buildHomeFeedPost(
      Map<String, dynamic> post, DavaProvider davaProvider) {
    // G�venli okuma: d�� kaynaklardan gelen Map t�rleri _Map<dynamic,dynamic> olabilir
    final safePost = asStringDynamicMap(post);
    final type = safePost['type'] ?? '';
    final payload = asStringDynamicMap(safePost['payload']);
    final authorEmail = safePost['authorEmail'] ?? '';

    if (type == 'user_post') {
      // Twitter/X benzeri kullanıcı postu
      return TwitterPostCard(
        post: post,
        viewerEmail: widget.userEmail,
        onPostUpdated: () {
          if (mounted) {
            _homeFeedPagingController.refresh();
          }
        },
        onLike: () {
          _toggleUserPostEngagement(
            post: post,
            davaProvider: davaProvider,
            action: 'like',
          );
        },
        onRetweet: () {
          _toggleUserPostEngagement(
            post: post,
            davaProvider: davaProvider,
            action: 'repost',
          );
        },
        onComment: () {
          showAppSnack(context, '💬 Yorum özelliği yakında!', duration: Duration(seconds: 2));
        },
        onShare: () {
          showAppSnack(context, '📤 Paylaşım özelliği yakında!', duration: Duration(seconds: 2));
        },
      );
    } else if (type == 'dava_share') {
      // Dava verilerini FiveCardCaseInformation için hazırla
      final davaId = (payload['davaId'] ?? payload['id'])?.toString() ?? '';
      final davaData = <String, dynamic>{
        'id': davaId,
        'davaId': davaId,
        'adi': payload['davaAdi'] ?? 'Dava Adı',
        'davaAdi': payload['davaAdi'] ?? 'Dava Adı',
        'davaci': payload['davaci']?.toString() ?? 'Davacı',
        'davali': payload['davali']?.toString() ?? 'Davalı',
        'kategori': payload['davaKategori']?.toString() ??
            payload['kategori']?.toString() ??
            payload['davaKategorisi']?.toString() ??
            '',
        'davaKonusu': payload['davaKonusu'] ?? 'Dava Konusu',
        'openedAt': payload['openedAt']?.toString(),
        'createdAt': payload['createdAt']?.toString(),
        'acceptedAt': payload['acceptedAt']?.toString(),
        'profilResmi':
            payload['profilResmi'] ?? 'lib/icons/07_profil_picture_davaci.png',
        'mevkii': payload['mevkii']?.toString() ?? 'Katılımcı',
        'userEmail': payload['userEmail'] ?? authorEmail,
      };

      final postId = safePost['id']?.toString() ?? '';
      final collapsed = _davaShareCollapsedByPostId[postId] ?? true;

      DateTime? openedAt;
      final openedAtStr = davaData['openedAt']?.toString();
      if (openedAtStr != null && openedAtStr.isNotEmpty) {
        openedAt = DateTime.tryParse(openedAtStr);
      }

      // Akışta post gibi görünüm + sağa kaydırınca sil
      return Dismissible(
        key: Key('dava_share_${postId.isEmpty ? post['id'] : postId}'),
        direction: DismissDirection.startToEnd, // Sağa kaydır (sil)
        dragStartBehavior: DragStartBehavior.down,
        background: Container(
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.only(left: 20),
          decoration: BoxDecoration(
            color: SeyirTokens.reject,
            borderRadius: SeyirTokens.radiusMdAll,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.delete_outline,
                color: SeyirPalette.of(context).onSolid(SeyirTokens.reject),
                size: 32,
              ),
              SizedBox(height: 8),
              Text(
                'Sil',
                style: TextStyle(
                  color: SeyirPalette.of(context).onSolid(SeyirTokens.reject),
                  fontWeight: FontWeight.bold,
                  fontSize: SeyirTokens.typeTitle,
                ),
              ),
            ],
          ),
        ),
        confirmDismiss: (direction) async {
          // Onay dialogu göster
          return await showDialog<bool>(
                context: context,
                builder: (BuildContext context) {
                  return AlertDialog(
                    title: const Text('Seyir Defterinden Kaldır'),
                    content: Text(
                        'Bu davayı seyir defterinizden kaldırmak istediğinize emin misiniz?\n\n"${davaData['davaAdi'] ?? 'Dava'}"'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(false),
                        child: const Text('İptal'),
                      ),
                      ElevatedButton(
                        onPressed: () => Navigator.of(context).pop(true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                        ),
                        child: const Text('Kaldır'),
                      ),
                    ],
                  );
                },
              ) ??
              false;
        },
        onDismissed: (direction) async {
          // Dismissible kuralı: item UI listesinden anında kaldırılmalı.
          if (postId.isNotEmpty) {
            final current = List<Map<String, dynamic>>.from(
              _homeFeedPagingController.itemList ?? const <Map<String, dynamic>>[],
            );
            current.removeWhere((p) => (p['id']?.toString() ?? '') == postId);
            _homeFeedPagingController.itemList = current;
          }

          // Sonra kalıcı kayıttan sil (async).
          if (widget.userEmail != null) {
            try {
              final ok = await davaProvider.removeHomeFeedPost(postId.isNotEmpty ? postId : post['id']?.toString() ?? '');
              if (ok && context.mounted) {
                showAppSnack(context, '✅ "${davaData['davaAdi'] ?? 'Dava'}" seyir defterinizden kaldırıldı', backgroundColor: Colors.green, duration: const Duration(seconds: 2));
              }
            } catch (e) {
              appLog('❌ Seyir defterinden kaldırma hatası: $e');
              if (context.mounted) {
                showAppSnack(context, '❌ Hata: ${e.toString()}', backgroundColor: Colors.red, duration: const Duration(seconds: 3));
              }
              // Hata durumunda listeyi tekrar yüklemek en güvenlisi
              _homeFeedPagingController.refresh();
            }
          }
        },
        child: Container(
          margin: HomeFeedCardShell.cardMargin,
          decoration: BoxDecoration(
            color: SeyirPalette.of(context).card,
            borderRadius: SeyirTokens.radiusMdAll,
            border: Border.all(color: SeyirPalette.of(context).border),
            boxShadow: SeyirPalette.of(context).cardShadow,
          ),
          child: Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: IlgililerinSeyirDefteriWidgeti(
              davaId: davaId,
              userEmail: widget.userEmail,
              davaAdi: davaData['davaAdi']?.toString(),
              davaci: davaData['davaci']?.toString(),
              davali: davaData['davali']?.toString(),
              kategori: davaData['kategori']?.toString(),
              davaKonusu: davaData['davaKonusu']?.toString(),
              openedAt: openedAt,
              collapsed: collapsed,
              onToggleCollapse: postId.isEmpty
                  ? null
                  : () {
                      setState(() {
                        _davaShareCollapsedByPostId[postId] = !collapsed;
                      });
                    },
              feedPostId: postId.isEmpty ? null : postId,
              sourceAuthorEmail: post['authorEmail']?.toString(),
              onRemove: postId.isEmpty
                  ? null
                  : () => _removeDavaShareFromFeed(
                        context: context,
                        postId: postId,
                        post: post,
                        davaData: davaData,
                        davaProvider: davaProvider,
                      ),
              onClose: () {},
            ),
          ),
        ),
      );
    } else if (type == 'dava_share_old') {
      // Eski ModernDavaCard widget'ı (yedek olarak tutuldu)
      return Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
        child: ModernDavaCard(
          userEmail: payload['userEmail'] ?? authorEmail,
          displayName: payload['displayName'] ?? 'Bilinmeyen Kullan�c�',
          davaAdi: payload['davaAdi'] ?? 'Dava Ad�',
          davaKategori: payload['davaKategori']?.toString() ??
              payload['kategori']?.toString() ??
              '',
          davaKonusu: payload['davaKonusu'] ?? 'Dava Konusu',
          davaci: payload['davaci']?.toString(),
          davali: payload['davali']?.toString(),
          davaId: (payload['davaId'] ?? payload['id'])?.toString(),
          isOpened: payload['isOpened'] ?? false,
          yorumSayisi: payload['yorumSayisi'] ?? 0,
          retweetSayisi: payload['retweetSayisi'] ?? 0,
          begeniSayisi: payload['begeniSayisi'] ?? 0,
          begenmemeSayisi: payload['begenmemeSayisi'] ?? 0,
          userLiked: payload['userLiked'] ?? false,
          userDisliked: payload['userDisliked'] ?? false,
          yorumlar: asListOfStringDynamicMap(payload['yorumlar']),
          onSave: () async {
            // Paylaşımı bitir ve kaldır
            final davaId = payload['davaId'] ?? payload['id'];
            if (davaId != null && widget.userEmail != null) {
              // Home feed'den bu postu kaldır (isFinished işaretleyerek)
              final updatedPost = Map<String, dynamic>.from(post);
              updatedPost['payload']['isFinished'] = true;
              updatedPost['payload']['finishedAt'] =
                  DateTime.now().toIso8601String();

              await davaProvider.updateHomeFeedPost(post['id'], updatedPost);

              // Yenile
              await davaProvider.refreshAll();

              showAppSnack(context, '✅ Paylaşım bitirildi: ${payload['davaAdi'] ?? 'Dava'}', backgroundColor: Colors.blue, duration: const Duration(seconds: 2));
            }
          },
          onOpen: () {
            // Dava detaylar�n� a�
            showAppSnack(context, '? Dava detaylar� a��l�yor...', duration: Duration(seconds: 2));
          },
          onDelilEkle: () {
            // Delil ekle
            showAppSnack(context, '? Delil ekleme sayfas� a��l�yor...', duration: Duration(seconds: 2));
          },
          onYorum: (yorumMetni,
              {String? parentCommentId, bool isGizliTanik = false}) async {
            final davaId = payload['davaId'] ?? payload['id'];
            final existingComments = CommentUtils.normalizeComments(
              post['payload']['yorumlar'] ?? [],
            );

            String userName = widget.userEmail ?? 'Bilinmeyen Kullanıcı';
            if (isGizliTanik) {
              userName = HiveDatabaseService.gizliTanikDisplayName;
            } else if (widget.userEmail != null) {
              final user =
                  HiveDatabaseService.getRegistrationByEmail(widget.userEmail!);
              userName = user?.judgeName ?? widget.userEmail!.split('@')[0];
            }

            final yeniYorum = {
              'id': DateTime.now().millisecondsSinceEpoch.toString(),
              'userName': userName,
              'userEmail': widget.userEmail,
              'yorum': yorumMetni,
              'tarih': DateTime.now().toString().substring(0, 19),
              'begeniSayisi': 0,
              'isGizliTanik': isGizliTanik,
              'parentId': parentCommentId,
              'replies': <Map<String, dynamic>>[],
            };

            final updatedPost = Map<String, dynamic>.from(post);
            final updatedComments =
                CommentUtils.addComment(existingComments, yeniYorum);

            updatedPost['payload']['yorumlar'] = updatedComments;
            updatedPost['payload']['yorumSayisi'] =
                CommentUtils.countAllComments(updatedComments);

            // Veritabanına kaydet (HomeFeedPost)
            await davaProvider.updateHomeFeedPost(post['id'], updatedPost);

            // Eğer bu paylaşımın sahibi kullanıcıysa, invitation'ı da güncelle
            try {
              if (davaId != null && widget.userEmail != null) {
                // İlgili invitation'ı bul ve güncelle
                final invitations =
                    HiveDatabaseService.getInvitations(widget.userEmail!);
                final invitationIndex = invitations.indexWhere((inv) =>
                    (inv['davaId']?.toString() ?? inv['id']?.toString()) ==
                    davaId.toString());

                if (invitationIndex != -1) {
                  final invitation =
                      Map<String, dynamic>.from(invitations[invitationIndex]);
                  final invYorumlar = CommentUtils.normalizeComments(
                    invitation['yorumlar'] ?? [],
                  );
                  final updatedInvComments =
                      CommentUtils.addComment(invYorumlar, yeniYorum);
                  invitation['yorumlar'] = updatedInvComments;
                  invitation['yorumSayisi'] =
                      CommentUtils.countAllComments(updatedInvComments);

                  HiveDatabaseService.addInvitation(
                      widget.userEmail!, invitation);
                  appLog('✅ Yorum invitation\'da da güncellendi: $davaId');
                }
              }
            } catch (e) {
              appLog('⚠️ Invitation güncelleme hatası: $e');
            }

            showAppSnack(context, '💬 Yorum eklendi: "$yorumMetni"${isGizliTanik ? ' (Gizli Tanık olarak)' : ''}', backgroundColor: Colors.green[600], duration: const Duration(seconds: 2));
          },
          onRetweet: () async {
            // Retweet say�s�n� art�r - Provider kullanarak
            final updatedPost = Map<String, dynamic>.from(post);
            final currentRetweeted =
                updatedPost['payload']['userRetweeted'] ?? false;

            if (currentRetweeted) {
              // Retweet kaldır
              updatedPost['payload']['retweetSayisi'] =
                  (updatedPost['payload']['retweetSayisi'] ?? 1) - 1;
              updatedPost['payload']['userRetweeted'] = false;
            } else {
              // Retweet ekle
              updatedPost['payload']['retweetSayisi'] =
                  (updatedPost['payload']['retweetSayisi'] ?? 0) + 1;
              updatedPost['payload']['userRetweeted'] = true;
            }

            await davaProvider.updateHomeFeedPost(post['id'], updatedPost);

            showAppSnack(context, '? Payla��m yeniden payla��ld�!', duration: Duration(seconds: 2));
          },
          onBegeni: () async {
            // Be�eni say�s�n� art�r - Provider kullanarak
            final updatedPost = Map<String, dynamic>.from(post);
            final currentLiked = updatedPost['payload']['userLiked'] ?? false;
            final currentDisliked =
                updatedPost['payload']['userDisliked'] ?? false;

            if (currentLiked) {
              // Beğeniyi kaldır
              updatedPost['payload']['begeniSayisi'] =
                  (updatedPost['payload']['begeniSayisi'] ?? 1) - 1;
              updatedPost['payload']['userLiked'] = false;
            } else {
              // Beğeni ekle
              if (currentDisliked) {
                // Eğer daha önce beğenmeme seçilmişse, beğenmeme sayısını azalt
                updatedPost['payload']['begenmemeSayisi'] =
                    (updatedPost['payload']['begenmemeSayisi'] ?? 1) - 1;
                updatedPost['payload']['userDisliked'] = false;
              }
              updatedPost['payload']['begeniSayisi'] =
                  (updatedPost['payload']['begeniSayisi'] ?? 0) + 1;
              updatedPost['payload']['userLiked'] = true;
            }

            await davaProvider.updateHomeFeedPost(post['id'], updatedPost);

            // Invitation'ı da güncelle
            try {
              final davaId = payload['davaId'] ?? payload['id'];
              if (davaId != null && widget.userEmail != null) {
                final invitations =
                    HiveDatabaseService.getInvitations(widget.userEmail!);
                final invitationIndex = invitations.indexWhere((inv) =>
                    (inv['davaId']?.toString() ?? inv['id']?.toString()) ==
                    davaId.toString());

                if (invitationIndex != -1) {
                  final invitation =
                      Map<String, dynamic>.from(invitations[invitationIndex]);
                  invitation['begeniSayisi'] =
                      updatedPost['payload']['begeniSayisi'];
                  invitation['begenmemeSayisi'] =
                      updatedPost['payload']['begenmemeSayisi'];
                  invitation['userLiked'] = updatedPost['payload']['userLiked'];
                  invitation['userDisliked'] =
                      updatedPost['payload']['userDisliked'];

                  HiveDatabaseService.addInvitation(
                      widget.userEmail!, invitation);
                }
              }
            } catch (e) {
              appLog('⚠️ Invitation güncelleme hatası: $e');
            }

            showAppSnack(context, '? Be�enildi!', duration: Duration(seconds: 2));
          },
          onBegenmeme: () async {
            // Be�enmeme say�s�n� art�r - Provider kullanarak
            final updatedPost = Map<String, dynamic>.from(post);
            final currentLiked = updatedPost['payload']['userLiked'] ?? false;
            final currentDisliked =
                updatedPost['payload']['userDisliked'] ?? false;

            if (currentDisliked) {
              // Beğenmeme kaldır
              updatedPost['payload']['begenmemeSayisi'] =
                  (updatedPost['payload']['begenmemeSayisi'] ?? 1) - 1;
              updatedPost['payload']['userDisliked'] = false;
            } else {
              // Beğenmeme ekle
              if (currentLiked) {
                // Eğer daha önce beğeni seçilmişse, beğeni sayısını azalt
                updatedPost['payload']['begeniSayisi'] =
                    (updatedPost['payload']['begeniSayisi'] ?? 1) - 1;
                updatedPost['payload']['userLiked'] = false;
              }
              updatedPost['payload']['begenmemeSayisi'] =
                  (updatedPost['payload']['begenmemeSayisi'] ?? 0) + 1;
              updatedPost['payload']['userDisliked'] = true;
            }

            await davaProvider.updateHomeFeedPost(post['id'], updatedPost);

            // Invitation'ı da güncelle
            try {
              final davaId = payload['davaId'] ?? payload['id'];
              if (davaId != null && widget.userEmail != null) {
                final invitations =
                    HiveDatabaseService.getInvitations(widget.userEmail!);
                final invitationIndex = invitations.indexWhere((inv) =>
                    (inv['davaId']?.toString() ?? inv['id']?.toString()) ==
                    davaId.toString());

                if (invitationIndex != -1) {
                  final invitation =
                      Map<String, dynamic>.from(invitations[invitationIndex]);
                  invitation['begeniSayisi'] =
                      updatedPost['payload']['begeniSayisi'];
                  invitation['begenmemeSayisi'] =
                      updatedPost['payload']['begenmemeSayisi'];
                  invitation['userLiked'] = updatedPost['payload']['userLiked'];
                  invitation['userDisliked'] =
                      updatedPost['payload']['userDisliked'];

                  HiveDatabaseService.addInvitation(
                      widget.userEmail!, invitation);
                }
              }
            } catch (e) {
              appLog('⚠️ Invitation güncelleme hatası: $e');
            }

            showAppSnack(context, '? Be�enilmedi!', duration: Duration(seconds: 2));
          },
        ),
      );
    } else if (type == 'dava_watch') {
      return _buildDavaWatchCard(post, payload);
    } else if (type == 'haykir') {
      // ✅ Adım 3: Haykır tipini görüntüleme widget'ı
      return _buildHaykirCard(post, payload, davaProvider);
    }
    // Diğer post tipleri için varsayılan widget
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SeyirPalette.of(context).surfaceMuted,
        borderRadius: SeyirTokens.radiusMdAll,
        border: Border.all(color: SeyirPalette.of(context).border),
      ),
      child: Text(
        'Bilinmeyen post tipi: $type',
        style: SeyirPalette.of(context).body(
          color: SeyirPalette.of(context).textSecondary,
        ),
      ),
    );
  }

  Widget _buildDavaWatchCard(
    Map<String, dynamic> post,
    Map<String, dynamic> payload,
  ) {
    final String rawState =
        (payload['watchState'] ?? '').toString().toLowerCase();
    final bool isWatching = rawState == 'on' || payload['isWatching'] == true;
    final String fallbackLabel = isWatching
        ? 'ON'
        : (rawState.isNotEmpty
            ? rawState
                .substring(0, rawState.length >= 2 ? 2 : rawState.length)
                .toUpperCase()
            : 'OF');
    final String stateLabel =
        (payload['watchStateLabel'] ?? fallbackLabel).toString();
    final String caseName =
        (payload['davaAdi'] ?? 'Dava Adı Belirtilmemiş').toString();
    final DateTime moment = _watchMoment(
      payload['openedAt']?.toString(),
      payload['stateChangedAt']?.toString(),
    );
    // Kullanıcı email'ini al ve profil resmini Hive'dan oku
    final String? userEmail =
        payload['userEmail']?.toString() ?? widget.userEmail;
    final ImageProvider<Object> avatarProvider = _resolveAvatarImage(
      payload['profilResmi']?.toString(),
      userEmail: userEmail,
    );

    return DavaWatchFeedCard(
      name: caseName,
      timeLabel: seyirRelativeTime(moment),
      isWatching: isWatching,
      stateLabel: stateLabel,
      onClose: () => _handleWatchCloseIcon(post, payload),
      onToggle: () => _handleWatchCardToggle(post, payload),
      avatar: CircleAvatar(
        radius: 18,
        backgroundColor: SeyirPalette.of(context).surfaceMuted,
        backgroundImage: avatarProvider,
        onBackgroundImageError: (exception, stackTrace) {
          appLog('⚠️ Avatar resim yükleme hatası: $exception');
        },
      ),
    );
  }

  Future<void> _handleWatchCardToggle(
    Map<String, dynamic> post,
    Map<String, dynamic> payload,
  ) async {
    final postId = post['id']?.toString() ?? '';
    if (postId.isEmpty) return;

    final davaProvider = Provider.of<DavaProvider>(context, listen: false);
    final bool isCurrentlyWatching =
        (payload['watchState']?.toString().toLowerCase() == 'on') ||
            (payload['isWatching'] == true);

    if (isCurrentlyWatching) {
      await _setWatchState(davaProvider, post, payload, isWatching: false);
      if (_activeWatchPostId == postId) {
        _activeWatchPostId = null;
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).maybePop();
        }
      }
      return;
    }

    await _setWatchState(davaProvider, post, payload, isWatching: true);
    _activeWatchPostId = postId;

    try {
      await _openWatchModal(payload);
    } finally {
      _activeWatchPostId = null;
      await _setWatchState(davaProvider, post, payload, isWatching: false);
    }
  }

  Future<void> _handleWatchCloseIcon(
    Map<String, dynamic> post,
    Map<String, dynamic> payload,
  ) async {
    final postId = post['id']?.toString() ?? '';
    if (postId.isEmpty) return;

    if (_activeWatchPostId == postId) {
      _activeWatchPostId = null;
    }

    if (Navigator.of(context).canPop()) {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> _setWatchState(
    DavaProvider provider,
    Map<String, dynamic> post,
    Map<String, dynamic> payload, {
    required bool isWatching,
  }) async {
    final postId = post['id']?.toString();
    if (postId == null) return;

    final updatedPost = Map<String, dynamic>.from(post);
    final updatedPayload = Map<String, dynamic>.from(payload);

    final stateIso = DateTime.now().toIso8601String();
    updatedPayload['isWatching'] = isWatching;
    updatedPayload['watchState'] = isWatching ? 'on' : 'off';
    updatedPayload['watchStateLabel'] = isWatching ? 'ON' : 'OF';
    updatedPayload['stateChangedAt'] = stateIso;

    updatedPost['payload'] = updatedPayload;

    await provider.updateHomeFeedPost(postId, updatedPost);

    payload
      ..clear()
      ..addAll(updatedPayload);
  }

  Future<void> _removeDavaShareFromFeed({
    required BuildContext context,
    required String postId,
    required Map<String, dynamic> post,
    required Map<String, dynamic> davaData,
    required DavaProvider davaProvider,
  }) async {
    final confirmed = await showDialog<bool>(
          context: context,
          builder: (BuildContext dialogContext) {
            return AlertDialog(
              title: const Text('Seyir Defterinden Kaldır'),
              content: Text(
                'Bu davayı seyir defterinizden kaldırmak istediğinize emin misiniz?\n\n"${davaData['davaAdi'] ?? 'Dava'}"',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('İptal'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Kaldır'),
                ),
              ],
            );
          },
        ) ??
        false;

    if (!confirmed || !mounted) return;

    if (postId.isNotEmpty) {
      final current = List<Map<String, dynamic>>.from(
        _homeFeedPagingController.itemList ?? const <Map<String, dynamic>>[],
      );
      current.removeWhere((p) => (p['id']?.toString() ?? '') == postId);
      _homeFeedPagingController.itemList = current;
    }

    if (widget.userEmail != null) {
      try {
        final ok = await davaProvider.removeHomeFeedPost(
          postId.isNotEmpty ? postId : post['id']?.toString() ?? '',
        );
        if (ok && mounted) {
          showAppSnack(context, '✅ "${davaData['davaAdi'] ?? 'Dava'}" seyir defterinizden kaldırıldı', backgroundColor: Colors.green, duration: const Duration(seconds: 2));
        }
      } catch (e) {
        appLog('❌ Seyir defterinden kaldırma hatası: $e');
        if (mounted) {
          showAppSnack(context, '❌ Hata: ${e.toString()}', backgroundColor: Colors.red, duration: const Duration(seconds: 3));
          _homeFeedPagingController.refresh();
        }
      }
    }
  }

  Future<void> _openWatchModal(Map<String, dynamic> payload) async {
    final davaId = (payload['davaId'] ?? payload['id'])?.toString() ?? '';
    final String? userEmail =
        payload['userEmail']?.toString() ?? widget.userEmail;
    DateTime? openedAt;
    final openedAtStr = payload['openedAt']?.toString();
    if (openedAtStr != null && openedAtStr.isNotEmpty) {
      openedAt = DateTime.tryParse(openedAtStr);
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.9,
          minChildSize: 0.6,
          maxChildSize: 0.95,
          builder: (sheetContext, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: SeyirPalette.of(sheetContext).surface,
                borderRadius: SeyirTokens.sheetTop,
              ),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: SingleChildScrollView(
                controller: scrollController,
                child: IlgililerinSeyirDefteriWidgeti(
                  davaId: davaId,
                  userEmail: userEmail,
                  davaAdi: payload['davaAdi']?.toString(),
                  davaci: payload['davaci']?.toString(),
                  davali: payload['davali']?.toString(),
                  kategori: payload['kategori']?.toString() ??
                      payload['davaKategori']?.toString(),
                  davaKonusu: payload['davaKonusu']?.toString(),
                  openedAt: openedAt,
                  onClose: () => Navigator.of(modalContext).maybePop(),
                ),
              ),
            );
          },
        );
      },
    );
  }

  ImageProvider<Object> _resolveAvatarImage(String? path, {String? userEmail}) {
    // Önce Hive'dan kullanıcının profil resmi URL'sini kontrol et
    if (userEmail != null && userEmail.isNotEmpty) {
      final settings = HiveDatabaseService.getSettings(userEmail);
      final profileImageUrl = settings?.profileImageUrl;
      if (profileImageUrl != null && profileImageUrl.isNotEmpty) {
        // Base64 string kontrolü (data:image/jpeg;base64,... formatı)
        if (profileImageUrl.startsWith('data:image')) {
          try {
            final parts = profileImageUrl.split(',');
            if (parts.length >= 2) {
              final base64String = parts[1];
              final bytes = base64Decode(base64String);
              if (bytes.isNotEmpty) {
                return MemoryImage(bytes) as ImageProvider<Object>;
              }
            }
          } catch (e) {
            appLog('⚠️ Base64 decode hatası: $e');
          }
        }
        // Network URL
        if (profileImageUrl.startsWith('http://') ||
            profileImageUrl.startsWith('https://')) {
          return NetworkImage(profileImageUrl) as ImageProvider<Object>;
        }
      }
    }

    // Eğer Hive'da profil resmi yoksa, path parametresini kullan
    if (path == null || path.isEmpty) {
      return const AssetImage('lib/icons/07_profil_picture_davaci.png');
    }
    if (path.startsWith('http') || path.startsWith('https')) {
      return NetworkImage(path) as ImageProvider<Object>;
    }
    return AssetImage(path) as ImageProvider<Object>;
  }

  DateTime _watchMoment(String? primaryIso, String? fallbackIso) {
    DateTime? parsed;
    if (primaryIso != null && primaryIso.isNotEmpty) {
      parsed = DateTime.tryParse(primaryIso);
    }
    if (parsed == null && fallbackIso != null && fallbackIso.isNotEmpty) {
      parsed = DateTime.tryParse(fallbackIso);
    }
    return parsed ?? DateTime.now();
  }

  // Kaydedilen davaları yükle
  void _loadSavedDavalar() {
    // Eski davaları yükle
    setState(() {
      davaList = [
        Dava(
          adi: "Örnek Dava 1",
          davali: "Örnek Davalı 1",
          mevkii: "Davalı",
          kalanSure: "27.03.2024",
          profilResmi: "lib/icons/07_profil_picture_davaci.png",
          isOpened: true,
        ),
        Dava(
          adi: "Örnek Dava 2",
          davali: "Örnek Davalı 2",
          mevkii: "Davalı",
          kalanSure: "26.03.2024",
          profilResmi: "lib/icons/07_profil_picture_davaci.png",
          isOpened: false,
        ),
      ];
    });
  }

  /// Kullanıcının admin yetkisi olup olmadığını kontrol eder

  /// Açtığım davalar dialog'unu göster
  // ignore: unused_element
  void _showActigimDavalarDialog() {
    // Açılan davaları ve beklemede davaları al
    final List<Map<String, dynamic>> openedDavalar =
        HiveDatabaseService.getOpenedDavalar();
    final List<Map<String, dynamic>> savedDavalar =
        HiveDatabaseService.getSavedDavalar();

    // Tüm davaları birleştir
    final List<Map<String, dynamic>> allDavalar = [
      ...openedDavalar,
      ...savedDavalar
    ];

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            width: MediaQuery.of(context).size.width * 0.9,
            height: MediaQuery.of(context).size.height * 0.8,
            decoration: BoxDecoration(
              borderRadius: SeyirTokens.sheetTop,
              color: SeyirPalette.of(context).surface,
              boxShadow: SeyirPalette.of(context).cardShadow,
            ),
            child: Column(
              children: [
                // Header Section
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(24),
                      topRight: Radius.circular(24),
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.green.shade600,
                        Colors.blue.shade600,
                      ],
                    ),
                  ),
                  child: Row(
                    children: [
                      // Icon
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.gavel,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 16),
                      // Title
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Açtığım Davalar',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${allDavalar.length} dava bulundu',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.white.withOpacity(0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Close Button
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.close,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Content Section
                Expanded(
                  child: allDavalar.isEmpty
                      ? _buildEmptyState()
                      : _buildDavalarList(context, allDavalar),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return const HomeEmptyCases();
  }

  Widget _buildDavalarList(
      BuildContext context, List<Map<String, dynamic>> davalar) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: ListView.builder(
        itemCount: davalar.length,
        itemBuilder: (context, index) {
          final dava = davalar[index];
          final isOpened = dava['isOpened'] ?? false;
          final isBeklemede = dava['davaAdi'] == 'Beklemede';

          final SeyirPalette palette = SeyirPalette.of(context);
          return Container(
            margin: const EdgeInsets.only(bottom: SeyirTokens.space4),
            decoration: BoxDecoration(
              borderRadius: SeyirTokens.radiusLgAll,
              color: palette.card,
              border: Border.all(color: palette.border),
              boxShadow: palette.cardShadow,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () {
                  // Sadece beklemede davalar için düzenleme moduna geç
                  if (isBeklemede && !isOpened) {
                    Navigator.of(context).pop();
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => dava_ac.DavaAcPage(
                          userEmail: widget.userEmail,
                          editDava: dava_model.Dava.fromMap(dava),
                        ),
                      ),
                    );
                  }
                },
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header Row
                      Row(
                        children: [
                          // Status Icon
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: isOpened
                                  ? Colors.green.withOpacity(0.1)
                                  : Colors.orange.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Icon(
                              isOpened ? Icons.check_circle : Icons.schedule,
                              color: isOpened
                                  ? Colors.green.shade600
                                  : Colors.orange.shade600,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),

                          // Dava Adı
                          Expanded(
                            child: Text(
                              dava['davaAdi'] ?? 'Dava Adı Belirtilmemiş',
                              style: SeyirPalette.of(context).title(),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),

                          // Status Badge
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isOpened
                                  ? Colors.green.withOpacity(0.1)
                                  : Colors.orange.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              isOpened ? 'Açıldı' : 'Beklemede',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isOpened
                                    ? Colors.green.shade600
                                    : Colors.orange.shade600,
                              ),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Dava Details
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.grey.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(12),
                          border:
                              Border.all(color: Colors.grey.withOpacity(0.1)),
                        ),
                        child: Column(
                          children: [
                            if (dava['davaci']?.isNotEmpty == true)
                              _buildDetailRow('👨‍⚖️ Davacı', dava['davaci']),
                            if (dava['davali']?.isNotEmpty == true)
                              _buildDetailRow('👤 Davalı', dava['davali']),
                            // Kategori için farklı alan isimlerini kontrol et
                            if ((dava['davaKategori']?.toString().isNotEmpty ==
                                    true) ||
                                (dava['kategori']?.toString().isNotEmpty ==
                                    true) ||
                                (dava['davaKategorisi']
                                        ?.toString()
                                        .isNotEmpty ==
                                    true))
                              _buildDetailRow(
                                  '📋 Kategori',
                                  dava['davaKategori']?.toString() ??
                                      dava['kategori']?.toString() ??
                                      dava['davaKategorisi']?.toString() ??
                                      ''),
                          ],
                        ),
                      ),

                      if (isBeklemede && !isOpened) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.touch_app,
                                size: 16,
                                color: Colors.blue.shade600,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Düzenlemek için tıklayın',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.blue.shade600,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: SeyirPalette.of(context).caption(
                weight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: SeyirPalette.of(context).caption(
                weight: FontWeight.w500,
                color: SeyirPalette.of(context).textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showPostOptionsSheet({required bool isAdmin}) async {
    final selectedAction = await showModalBottomSheet<_PostSheetAction>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return SafeArea(
          child: Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
            decoration: BoxDecoration(
              color: SeyirPalette.of(context).surface,
              borderRadius: BorderRadius.circular(SeyirTokens.radiusXl),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 36,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                _buildPostTypeOption(
                  icon: Icons.edit_outlined,
                  title: 'Paylaşım Yaz',
                  subtitle: 'Metin ile paylaşım oluştur',
                  onTap: () => Navigator.of(context).pop(_PostSheetAction.text),
                ),
                _buildPostTypeOption(
                  icon: Icons.gavel_outlined,
                  title: 'Dava Aç',
                  subtitle: 'Önce kategori seç, sonra dava aç',
                  onTap: () => Navigator.of(context).pop(_PostSheetAction.dava),
                ),
                _buildPostTypeOption(
                  icon: Icons.campaign_outlined,
                  title: 'Haykır',
                  subtitle: 'Haykırış oluştur ve yayınla',
                  onTap: () =>
                      Navigator.of(context).pop(_PostSheetAction.haykir),
                ),
                _buildPostTypeOption(
                  icon: Icons.poll_outlined,
                  title: 'Anket Paylaş',
                  subtitle: 'Takipçilerin için anket oluştur',
                  onTap: () => Navigator.of(context).pop(_PostSheetAction.poll),
                ),
                if (isAdmin)
                  _buildPostTypeOption(
                    icon: Icons.admin_panel_settings_outlined,
                    title: 'Admin Paneli',
                    subtitle: 'Yönetim ekranını aç',
                    onTap: () =>
                        Navigator.of(context).pop(_PostSheetAction.admin),
                  ),
                if (kDebugMode && isAdmin)
                  _buildPostTypeOption(
                    icon: Icons.storage_outlined,
                    title: 'Veritabanı Debug',
                    subtitle: 'Debug ekranını aç',
                    onTap: () =>
                        Navigator.of(context).pop(_PostSheetAction.debug),
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (!mounted || selectedAction == null) return;

    if (selectedAction == _PostSheetAction.admin) {
      final adminEmail = widget.userEmail?.trim();
      if (adminEmail == null || adminEmail.isEmpty) {
        showAppSnack(context, 'Admin e-posta bilgisi bulunamadı.', backgroundColor: Colors.red);
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => AdminPage(adminEmail: adminEmail),
        ),
      );
      return;
    }

    if (kDebugMode && selectedAction == _PostSheetAction.debug) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => DatabaseDebugPage(userEmail: widget.userEmail),
        ),
      );
      return;
    }

    if (selectedAction == _PostSheetAction.dava) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => CategoryPage(userEmail: widget.userEmail),
        ),
      );
      if (!mounted) return;
      await _refreshFeedAndBadges();
      return;
    }

    if (selectedAction == _PostSheetAction.haykir) {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => HaykirPage(
            userEmail: widget.userEmail,
            initialShowForm: true,
          ),
        ),
      );
      if (!mounted) return;
      await _refreshFeedAndBadges();
      return;
    }

    ComposerQuickAction quickAction = ComposerQuickAction.text;
    if (selectedAction == _PostSheetAction.poll) {
      quickAction = ComposerQuickAction.poll;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: SeyirPalette.of(context).surface,
      barrierColor: Theme.of(context).colorScheme.scrim.withValues(alpha: 0.6),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    const SizedBox(width: SeyirTokens.space3),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(top: SeyirTokens.space3),
                        child: Text(
                          'Yeni Paylaşım',
                          style: SeyirPalette.of(context).headline(),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                TwitterPostComposer(
                  userEmail: widget.userEmail,
                  quickAction: quickAction,
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    await _refreshFeedAndBadges();
  }

  Widget _buildPostTypeOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    final SeyirPalette palette = SeyirPalette.of(context);
    final Color accent = palette.foreground(SeyirTokens.brand);
    return InkWell(
      onTap: onTap,
      borderRadius: SeyirTokens.radiusMdAll,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: SeyirTokens.space2,
          horizontal: SeyirTokens.space1,
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: palette.brandSoft,
                borderRadius: SeyirTokens.radiusSmAll,
              ),
              child: Icon(icon, color: accent),
            ),
            const SizedBox(width: SeyirTokens.space3),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: palette.title()),
                  const SizedBox(height: SeyirTokens.space1),
                  Text(subtitle, style: palette.caption()),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: palette.textMuted),
          ],
        ),
      ),
    );
  }

  String? _profileTargetEmail(AuthProvider authProvider) {
    final viewer = authProvider.userEmail?.trim();
    final viewed = widget.userEmail?.trim();
    if (viewer == null ||
        viewed == null ||
        viewer.isEmpty ||
        viewed.isEmpty ||
        viewer.toLowerCase() == viewed.toLowerCase()) {
      return null;
    }
    return viewed;
  }

  @override
  Widget build(BuildContext context) {
    return Consumer2<AuthProvider, DavaProvider>(
      builder: (context, authProvider, davaProvider, child) {
        return Scaffold(
          floatingActionButton: FloatingActionButton(
            onPressed: () =>
                _showPostOptionsSheet(
                  isAdmin: HiveDatabaseService.isAdmin(widget.userEmail),
                ),
            backgroundColor: SeyirTokens.brand,
            foregroundColor:
                SeyirPalette.of(context).onSolid(SeyirTokens.brand),
            tooltip: 'Yeni paylaşım',
            child: const Icon(Icons.add),
          ),
          body: HomePageChrome(
            userEmail: widget.userEmail,
            profileEmail: authProvider.userEmail ?? widget.userEmail,
            targetUserEmail: _profileTargetEmail(authProvider),
            onActionsReturned: () {
              _refreshFeedAndBadges();
            },
            refreshTick: _chromeTick,
            feed: _buildHomeFeed(davaProvider.homeFeedPosts),
          ),
        );
      },
    );
  }

  /// ✅ Adım 3: Haykır kartı widget'ı (görseldeki gibi)
  Widget _buildHaykirCard(
    Map<String, dynamic> post,
    Map<String, dynamic> payload,
    DavaProvider davaProvider,
  ) {
    final postId = post['id']?.toString() ??
        'haykir_${DateTime.now().millisecondsSinceEpoch}';
    return HaykirCardWidget(
      key: ValueKey('haykir_$postId'),
      post: post,
      payload: payload,
      davaProvider: davaProvider,
      userEmail: widget.userEmail,
      showCloseButton: true, // ✅ Seyir defterinde X close ikonu göster
      onPostUpdated: () {
        if (mounted) {
          _homeFeedPagingController.refresh();
        }
      },
    );
  }
}

// ✅ Haykır kartı için ayrı StatefulWidget (yorum sistemi için state gerekli)
// ✅ Public yapıldı - haykirislarim_page.dart sayfasında da kullanılacak
