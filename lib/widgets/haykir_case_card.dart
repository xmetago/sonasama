import 'package:flutter/material.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:provider/provider.dart';

import '../providers/dava_provider.dart';
import '../screens/saved_widgets_page.dart';
import '../services/hive_database_service.dart';
import '../theme/seyir_tokens.dart';
import 'content_report_menu.dart';
import 'expandable_comment_text.dart';
import 'shared/app_snack.dart';
import 'package:its19/utils/app_logger.dart';

Map<String, dynamic> _haykirHomeFeedPost({
  required String haykirId,
  required String userEmail,
  required Map<String, dynamic> haykirData,
}) {
  final nowIso = DateTime.now().toIso8601String();
  return {
    'id': 'haykir_$haykirId',
    'type': 'haykir',
    'createdAt': nowIso,
    'authorEmail': userEmail,
    'payload': {
      'haykirId': haykirId,
      'adi': haykirData['adi']?.toString() ?? '',
      'slogan': haykirData['slogan']?.toString() ?? '',
      'direme': haykirData['direme']?.toString() ?? '',
      'detaylar': haykirData['detaylar']?.toString() ?? '',
      'createdAt': haykirData['createdAt']?.toString() ?? nowIso,
      'commentCount': 0,
      'retweetCount': 0,
      'likeCount': 0,
      'kinaCount': 0,
      'isSaved': false,
      'isLiked': false,
    },
  };
}

/// Kart üzerindeki HAYKIR butonu: haykırışı seyir defterine yayınlar.
Future<bool> publishHaykirToHomeFeed({
  required BuildContext context,
  required String userEmail,
  required Map<String, dynamic> haykirData,
}) async {
  final haykirId = haykirData['id']?.toString() ?? '';
  if (haykirId.isEmpty || userEmail.isEmpty) return false;

  final davaProvider = Provider.of<DavaProvider>(context, listen: false);
  final haykirPostData = _haykirHomeFeedPost(
    haykirId: haykirId,
    userEmail: userEmail,
    haykirData: haykirData,
  );

  try {
    var published = await davaProvider.addHomeFeedPost(haykirPostData);
    if (!published) {
      HiveDatabaseService.addHomeFeedPost(haykirPostData, userEmail: userEmail);
      published = true;
    }

    if (published) {
      await HiveDatabaseService.updateHaykir(
        haykirId,
        {'isPublishedOnCard': 'true'},
      );
    }

    return published;
  } catch (e, stackTrace) {
    appLog('❌ Haykırış seyir defterine eklenirken hata: $e');
    appLog('Stack trace: $stackTrace');
    return false;
  }
}

// Model class for Haykir
class Haykir {
  final String adi;
  final String slogan;
  final String direme;
  final String kalanSure;
  final String profilResmi;

  Haykir({
    required this.adi,
    required this.slogan,
    required this.direme,
    required this.kalanSure,
    required this.profilResmi,
  });
}

class FiveCardCaseInformation extends StatefulWidget {
  final Haykir haykir;
  final Map<String, dynamic>? haykirData;
  final bool isExpanded;
  final VoidCallback? onTap;
  final VoidCallback? onClose;
  final String? userEmail; // ✅ Kullanıcı email'i

  const FiveCardCaseInformation({
    super.key,
    required this.haykir,
    this.haykirData,
    required this.isExpanded,
    this.onTap,
    this.onClose,
    this.userEmail,
  });

  @override
  State<FiveCardCaseInformation> createState() => _FiveCardCaseInformationState();
}

class _FiveCardCaseInformationState extends State<FiveCardCaseInformation> with TickerProviderStateMixin {
  // Sosyal medya etkileşim sayacları
  int commentCount = 0;
  int retweetCount = 0;
  int likeCount = 0;
  int kinaCount = 0;
  bool isSaved = false;
  bool isLiked = false;
  bool isKina = false; // ✅ Kına durumu
  bool isRetweeted = false; // ✅ Retweet durumu
  bool showComments = false; // ✅ Yorumları göster/gizle
  final TextEditingController _commentController = TextEditingController(); // ✅ Yorum yazma controller
  List<Map<String, dynamic>> _comments = []; // ✅ Yorumlar listesi
  bool showSocialIcons = false; // ✅ Sosyal ikonlar başlangıçta gizli
  bool isHaykirPressed = false; // ✅ HAYKIR butonuna basıldı mı?
  bool _publishing = false;
  bool showSuccessAnimation = false; // ✅ Başarı animasyonu göster
  AnimationController? _animationController;
  Animation<double>? _scaleAnimation;
  Animation<double>? _fadeAnimation;
  
  // ✅ Kına shake animasyonu için
  AnimationController? _shakeController;
  Animation<double>? _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );
    _scaleAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController!, curve: Curves.elasticOut),
    );
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController!, curve: Curves.easeIn),
    );
    
    // ✅ Kına shake animasyonu (tokat efekti için)
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    // ✅ Daha gerçekçi shake efekti için TweenSequence kullan
    _shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween<double>(begin: 0.0, end: 0.15), weight: 1),
      TweenSequenceItem(tween: Tween<double>(begin: 0.15, end: -0.12), weight: 1),
      TweenSequenceItem(tween: Tween<double>(begin: -0.12, end: 0.08), weight: 1),
      TweenSequenceItem(tween: Tween<double>(begin: 0.08, end: -0.05), weight: 1),
      TweenSequenceItem(tween: Tween<double>(begin: -0.05, end: 0.0), weight: 1),
    ]).animate(
      CurvedAnimation(
        parent: _shakeController!,
        curve: Curves.easeInOut,
      ),
    );
    
    // ✅ Adım 4: Etkileşim istatistiklerini veritabanından yükle
    _initPublishedState();
    _loadInteractionStats();
  }

  @override
  void didUpdateWidget(covariant FiveCardCaseInformation oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldId = oldWidget.haykirData?['id']?.toString();
    final newId = widget.haykirData?['id']?.toString();
    if (oldId == newId) return;
    _initPublishedState();
    _applyInteractionStats();
    showComments = false;
    _commentController.clear();
  }

  bool get _isHaykirOwner {
    if (widget.userEmail == null || widget.userEmail!.isEmpty) return false;
    final author = widget.haykirData?['userEmail']?.toString() ?? '';
    return author == widget.userEmail;
  }

  void _initPublishedState() {
    final publishedFlag = widget.haykirData?['isPublishedOnCard'];
    final isPublished = publishedFlag is bool
        ? publishedFlag
        : publishedFlag?.toString().toLowerCase() == 'true';
    // Eski kayıtlar: flag yoksa zaten yayınlanmış kabul et
    final isLegacyPublished =
        publishedFlag == null || publishedFlag.toString().isEmpty;
    if (isPublished || isLegacyPublished) {
      isHaykirPressed = true;
      showSocialIcons = true;
      showSuccessAnimation = true;
      _animationController?.value = 1.0;
    } else {
      isHaykirPressed = false;
      showSocialIcons = false;
      showSuccessAnimation = false;
      _animationController?.value = 0.0;
    }
  }

  void _applyInteractionStats() {
    if (widget.haykirData == null || widget.haykirData!['id'] == null) {
      commentCount = 0;
      retweetCount = 0;
      likeCount = 0;
      kinaCount = 0;
      isLiked = false;
      isSaved = false;
      isKina = false;
      isRetweeted = false;
      _comments = [];
      return;
    }

    final haykirId = widget.haykirData!['id'].toString();
    final stats = HiveDatabaseService.getHaykirInteractionStats(
      haykirId,
      userEmail: widget.userEmail,
    );
    commentCount = stats['commentCount'] as int? ?? 0;
    retweetCount = stats['retweetCount'] as int? ?? 0;
    likeCount = stats['likeCount'] as int? ?? 0;
    kinaCount = stats['kinaCount'] as int? ?? 0;
    isLiked = stats['isLiked'] as bool? ?? false;
    isSaved = stats['isSaved'] as bool? ?? false;
    isKina = stats['isKina'] as bool? ?? false;
    isRetweeted = stats['isRetweeted'] as bool? ?? false;
    _comments = HiveDatabaseService.getHaykirComments(haykirId);
  }
  
  // ✅ Etkileşim istatistiklerini veritabanından yükle
  void _loadInteractionStats() {
    _applyInteractionStats();
    if (!mounted) return;
    setState(() {});
  }
  
  // ✅ Retweet'in devre dışı olup olmadığını kontrol et
  bool _isRetweetDisabled() {
    if (widget.haykirData == null || widget.haykirData!['id'] == null) return false;
    if (widget.userEmail == null || widget.userEmail!.isEmpty) return false;
    
    final haykirId = widget.haykirData!['id'].toString();
    final haykirData = HiveDatabaseService.getHaykir(haykirId);
    if (haykirData == null) return false;
    
    final retweetDisabledUsers = List<String>.from(haykirData['retweetDisabledUsers'] ?? []);
    return retweetDisabledUsers.contains(widget.userEmail!);
  }
  
  // ✅ Retweet'in kalıcı olup olmadığını kontrol et (Grup-19 ile yapılmışsa geri alınamaz)
  bool _isRetweetPermanent() {
    if (widget.haykirData == null || widget.haykirData!['id'] == null) return false;
    if (widget.userEmail == null || widget.userEmail!.isEmpty) return false;
    
    final haykirId = widget.haykirData!['id'].toString();
    final haykirData = HiveDatabaseService.getHaykir(haykirId);
    if (haykirData == null) return false;
    
    final grup19Retweets = List<String>.from(haykirData['grup19Retweets'] ?? []);
    return grup19Retweets.contains(widget.userEmail!);
  }
  
  @override
  void dispose() {
    _animationController?.dispose();
    _shakeController?.dispose();
    _commentController.dispose(); // ✅ Yorum controller'ı dispose et
    super.dispose();
  }

  /// Haykır başlangıç tarihini formatla (DD/MM/YYYY)
  String _formatHaykirBaslangicTarihi() {
    if (widget.haykirData == null) return 'Haykır açıldığı tarih';
    
    try {
      final createdAt = widget.haykirData!['createdAt']?.toString();
      if (createdAt == null || createdAt.isEmpty) return 'Haykır açıldığı tarih';
      
      final date = DateTime.tryParse(createdAt);
      if (date == null) return 'Haykır açıldığı tarih';
      
      // DD/MM/YYYY formatına çevir
      final day = date.day.toString().padLeft(2, '0');
      final month = date.month.toString().padLeft(2, '0');
      final year = date.year.toString();
      
      return '$day/$month/$year';
    } catch (e) {
      return 'Haykır açıldığı tarih';
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Silmek istediğine emin misin?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('İptal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      widget.onClose?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    return Card(
      elevation: 4,
      color: palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(SeyirTokens.radiusLg),
        side: BorderSide(color: palette.border),
      ),
      child: InkWell(
        onTap: widget.onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ✅ Close butonu ve HAYKIR butonu
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Close butonu — yalnızca henüz yayınlanmamış haykırlarda
                  if (widget.onClose != null && !isHaykirPressed)
                    IconButton(
                      tooltip: 'Sil',
                      style: IconButton.styleFrom(
                        minimumSize: const Size(SeyirTokens.tapTarget, SeyirTokens.tapTarget),
                        fixedSize: const Size(SeyirTokens.tapTarget, SeyirTokens.tapTarget),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: EdgeInsets.zero,
                      ),
                      icon: const Icon(Icons.close, color: Colors.red),
                      onPressed: _confirmDelete,
                    )
                  else
                    const SizedBox.shrink(),
                  if (!isHaykirPressed) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: SeyirTokens.space2,
                        vertical: SeyirTokens.space1,
                      ),
                      decoration: BoxDecoration(
                        color: palette.tint(Colors.orange.shade700),
                        borderRadius: BorderRadius.circular(SeyirTokens.radiusXl),
                        border: Border.all(
                          color: palette.tintBorder(Colors.orange.shade700),
                        ),
                      ),
                      child: Text(
                        'Taslak',
                        style: palette.caption(
                          weight: FontWeight.w800,
                          color: palette.foreground(Colors.orange.shade700),
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  // HAYKIR butonu — yalnızca sahibi yayınlayabilir
                  if (_isHaykirOwner || isHaykirPressed)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    child: ElevatedButton.icon(
                      onPressed: isHaykirPressed || !_isHaykirOwner
                          ? null
                          : () async {
                              if (_publishing) return;
                              if (widget.haykirData == null ||
                                  widget.userEmail == null ||
                                  widget.userEmail!.isEmpty) {
                                return;
                              }

                              final messenger = ScaffoldMessenger.of(context);
                              setState(() {
                                _publishing = true;
                              });

                              try {
                                final published = await publishHaykirToHomeFeed(
                                  context: context,
                                  userEmail: widget.userEmail!,
                                  haykirData: widget.haykirData!,
                                );

                                if (!mounted) return;

                                if (!published) {
                                  showAppSnackOn(messenger, '❌ Haykırış yayınlanamadı. Lütfen tekrar deneyin.', backgroundColor: Colors.red);
                                  return;
                                }

                                setState(() {
                                  showSocialIcons = true;
                                  isHaykirPressed = true;
                                  showSuccessAnimation = true;
                                });
                                _animationController?.forward();

                                Future.delayed(const Duration(milliseconds: 500), () {
                                  if (!mounted) return;
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content: Row(
                                        children: [
                                          const Icon(Icons.celebration, color: SeyirTokens.neutral0),
                                          const SizedBox(width: 8),
                                          const Text('🎉 Haykırışınız yayınlandı!'),
                                        ],
                                      ),
                                      duration: const Duration(seconds: 2),
                                      backgroundColor: Colors.green,
                                      behavior: SnackBarBehavior.floating,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                    ),
                                  );
                                });
                              } finally {
                                if (mounted) {
                                  setState(() {
                                    _publishing = false;
                                  });
                                } else {
                                  _publishing = false;
                                }
                              }
                            },
                      icon: Icon(
                        isHaykirPressed ? Icons.check_circle : Icons.campaign,
                        size: 19,
                      ),
                      label: Text(
                        isHaykirPressed ? 'Yayınlandı' : 'Haykır',
                        style: const TextStyle(
                          fontSize: SeyirTokens.typeBody,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isHaykirPressed ? SeyirTokens.accept : SeyirTokens.brandDeep,
                        foregroundColor: SeyirTokens.neutral0,
                        minimumSize: const Size(0, SeyirTokens.tapTarget),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        elevation: isHaykirPressed ? 2 : 4,
                      ),
                    ),
                  ),
                ],
              ),
              
              const SizedBox(height: 8),
              
              // ✅ Haykırış Bilgileri
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.tint(Colors.orange.shade700),
                  borderRadius: BorderRadius.circular(SeyirTokens.radiusSm),
                  border: Border.all(color: palette.tintBorder(Colors.orange.shade700)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.campaign, size: 30, color: Colors.orange),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.haykir.adi,
                            style: palette.title(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(MdiIcons.formatQuoteOpen, size: 30, color: palette.textSecondary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.haykir.slogan,
                            style: palette.body(color: palette.textSecondary),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(MdiIcons.flag, size: 30, color: Colors.green),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.haykir.direme,
                            style: palette.headline(weight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(MdiIcons.timerAlertOutline, size: 25, color: Colors.orange),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'KalanSure: ${widget.haykir.kalanSure}, ::: ${_formatHaykirBaslangicTarihi()}',
                            style: palette.caption(
                              weight: FontWeight.w600,
                              color: palette.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              
              const SizedBox(height: 12),
              
              // ✅ Başarı Animasyonu ve Partikül Efektleri
              if (showSuccessAnimation && _fadeAnimation != null && _scaleAnimation != null)
                FadeTransition(
                  opacity: _fadeAnimation!,
                  child: ScaleTransition(
                    scale: _scaleAnimation!,
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.orange.shade100, Colors.yellow.shade100],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.orange.shade300, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.orange.withOpacity(0.3),
                            blurRadius: 8,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.celebration, color: Colors.orange, size: 28),
                          const SizedBox(width: 8),
                          const Text(
                            ' Haykırışınız Aktif! ',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Icon(Icons.celebration, color: Colors.orange, size: 28),
                        ],
                      ),
                    ),
                  ),
                ),
              
              // ✅ Sosyal Medya İkonları (sadece showSocialIcons true ise göster)
              if (showSocialIcons && _fadeAnimation != null && _scaleAnimation != null)
                FadeTransition(
                  opacity: _fadeAnimation!,
                  child: ScaleTransition(
                    scale: _scaleAnimation!,
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.purple.shade50, Colors.blue.shade50],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.purple.shade200, width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.purple.withOpacity(0.2),
                            blurRadius: 10,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // Başlık
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(MdiIcons.chartLine, color: Colors.purple.shade700, size: 20),
                              const SizedBox(width: 8),
                              Text(
                                'Etkileşim istatistikleri',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.purple.shade700,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          // İkonlar
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                            children: [
                              // Yorum - ✅ Yorum yazma dialogu aç
                              _buildSocialIconButton(
                                icon: MdiIcons.commentOutline,
                                label: 'Yorum',
                                count: commentCount,
                                color: Colors.green,
                                isActive: showComments,
                                onTap: () {
                                  setState(() {
                                    showComments = !showComments;
                                  });
                                  if (showComments && widget.haykirData != null && widget.haykirData!['id'] != null) {
                                    final haykirId = widget.haykirData!['id'].toString();
                                    _comments = HiveDatabaseService.getHaykirComments(haykirId);
                                  }
                                },
                              ),
                              
                              // Retweet - ✅ İlk retweet'te dialog aç, sonra sadece geri al/tekrar yap (Grup-19 ile yapılmışsa geri alınamaz)
                              _buildSocialIconButton(
                                icon: MdiIcons.repeat,
                                label: 'Retweet',
                                count: retweetCount,
                                color: Colors.orange,
                                isActive: isRetweeted,
                                isDisabled: _isRetweetDisabled() || _isRetweetPermanent(),
                                onTap: (_isRetweetDisabled() || _isRetweetPermanent())
                                    ? null 
                                    : () {
                                        // Eğer daha önce retweet yapılmışsa
                                        if (isRetweeted) {
                                          // Grup-19 ile yapılmışsa geri alınamaz
                                          if (_isRetweetPermanent()) {
                                            showAppSnack(context, '⚠️ Grup-19 ile yapılan retweet geri alınamaz!', backgroundColor: Colors.orange, duration: Duration(seconds: 3));
                                            return;
                                          }
                                          // Sadece ben ile yapılmışsa geri al
                                          _undoRetweet();
                                        } else {
                                          // İlk retweet: Dialog aç
                                          _showHaykirGroupSelectionDialog();
                                        }
                                      },
                              ),
                              
                              // Beğen
                              _buildSocialIconButton(
                                icon: isLiked ? MdiIcons.heart : MdiIcons.heartOutline,
                                label: 'Beğen',
                                count: likeCount,
                                color: Colors.red,
                                isActive: isLiked,
                                onTap: () async {
                                  if (widget.haykirData == null || widget.haykirData!['id'] == null) return;
                                  final haykirId = widget.haykirData!['id'].toString();
                                  final newIsLiked = !isLiked;
                                  
                                  // ✅ Kına yapılmışsa kaldır
                                  if (newIsLiked && isKina) {
                                    await HiveDatabaseService.updateHaykirInteractionStats(
                                      haykirId: haykirId,
                                      userEmail: widget.userEmail ?? '',
                                      action: 'kina', // Kına'yı kaldır
                                    );
                                  }
                                  
                                  await HiveDatabaseService.updateHaykirInteractionStats(
                                    haykirId: haykirId,
                                    userEmail: widget.userEmail ?? '',
                                    isLiked: newIsLiked,
                                  );
                                  
                                  setState(() {
                                    isLiked = newIsLiked;
                                    if (newIsLiked) {
                                      likeCount++;
                                      isKina = false; // ✅ Kına'yı kaldır
                                    } else {
                                      likeCount = likeCount > 0 ? likeCount - 1 : 0;
                                    }
                                  });
                                },
                              ),
                              
                              // Kına - ✅ Beğen gibi stil, gri arka plan, beyaz icon
                              _buildSocialIconButton(
                                icon: MdiIcons.handWaveOutline,
                                label: 'Kına',
                                count: kinaCount,
                                color: Colors.grey, // ✅ Gri renk
                                isActive: isKina, // ✅ Aktif durumu
                                shakeAnimation: _shakeAnimation,
                                onTap: () async {
                                  if (widget.haykirData == null || widget.haykirData!['id'] == null) return;
                                  final haykirId = widget.haykirData!['id'].toString();
                                  final newIsKina = !isKina;
                                  final messenger = ScaffoldMessenger.of(context);
                                  
                                  // ✅ Beğen yapılmışsa kaldır
                                  if (newIsKina && isLiked) {
                                    await HiveDatabaseService.updateHaykirInteractionStats(
                                      haykirId: haykirId,
                                      userEmail: widget.userEmail ?? '',
                                      isLiked: false, // Beğen'i kaldır
                                    );
                                  }
                                  
                                  await HiveDatabaseService.updateHaykirInteractionStats(
                                    haykirId: haykirId,
                                    userEmail: widget.userEmail ?? '',
                                    action: 'kina',
                                  );

                                  if (!mounted) return;
                                  
                                  setState(() {
                                    isKina = newIsKina;
                                    if (newIsKina) {
                                      kinaCount++;
                                      isLiked = false; // ✅ Beğen'i kaldır
                                      likeCount = likeCount > 0 ? likeCount - 1 : 0;
                                    } else {
                                      kinaCount = kinaCount > 0 ? kinaCount - 1 : 0;
                                    }
                                  });
                                  
                                  // ✅ Shake animasyonunu başlat (tokat efekti)
                                  if (newIsKina) {
                                    _shakeController?.reset();
                                    _shakeController?.forward();
                                  }

                                  showAppSnackOn(messenger, newIsKina ? '👋 Kına gönderildi!' : '❌ Kına kaldırıldı!', backgroundColor: Colors.grey, duration: const Duration(seconds: 1));
                                },
                              ),
                            ],
                          ),
                          
                          // ✅ Yorumlar bölümü
                          if (showComments) ...[
                            const SizedBox(height: SeyirTokens.space4),
                            Container(
                              padding: const EdgeInsets.all(SeyirTokens.space3),
                              decoration: BoxDecoration(
                                color: palette.card,
                                borderRadius: SeyirTokens.radiusMdAll,
                                border: Border.all(color: palette.border),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Yorum yazma alanı
                                  Row(
                                    children: [
                                      Expanded(
                                        child: TextField(
                                          controller: _commentController,
                                          decoration: InputDecoration(
                                            hintText: 'Yorumunuzu yazın...',
                                            border: OutlineInputBorder(
                                              borderRadius: SeyirTokens.radiusSmAll,
                                            ),
                                            filled: true,
                                            fillColor: palette.surface,
                                            contentPadding: const EdgeInsets.symmetric(
                                              horizontal: SeyirTokens.space3,
                                              vertical: SeyirTokens.space2,
                                            ),
                                          ),
                                          maxLines: 2,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton(
                                        icon: Icon(Icons.send, color: SeyirTokens.brandDeep),
                                        onPressed: () async {
                                          if (_commentController.text.trim().isEmpty) return;
                                          if (widget.haykirData == null || widget.haykirData!['id'] == null) return;
                                          
                                          final haykirId = widget.haykirData!['id'].toString();
                                          final commentText = _commentController.text.trim();
                                          final messenger = ScaffoldMessenger.of(context);
                                          
                                          final result = await HiveDatabaseService.addHaykirComment(
                                            haykirId: haykirId,
                                            userEmail: widget.userEmail ?? '',
                                            commentText: commentText,
                                          );

                                          if (!mounted) return;
                                          if (result['success'] == true) {
                                            _commentController.clear();
                                            _loadInteractionStats(); // Yorumları yeniden yükle
                                            showAppSnackOn(messenger, '✅ Yorum eklendi!', backgroundColor: SeyirTokens.accept, duration: const Duration(seconds: 1));
                                          } else {
                                            showAppSnackOn(messenger, result['error']?.toString() ?? 'Yorum eklenemedi', backgroundColor: SeyirTokens.reject, duration: const Duration(seconds: 3));
                                          }
                                        },
                                      ),
                                    ],
                                  ),
                                  
                                  const SizedBox(height: 12),
                                  
                                  // Yorumlar listesi
                                  if (_comments.isEmpty)
                                    Padding(
                                      padding: const EdgeInsets.all(16.0),
                                      child: Center(
                                        child: Text(
                                          'Henüz yorum yok. İlk yorumu siz yapın!',
                                          style: palette.body(color: palette.textSecondary),
                                        ),
                                      ),
                                    )
                                  else
                                    ..._comments.map((comment) {
                                      return Container(
                                        margin: const EdgeInsets.only(bottom: SeyirTokens.space2),
                                        padding: const EdgeInsets.all(SeyirTokens.space2),
                                        decoration: BoxDecoration(
                                          color: palette.surface,
                                          borderRadius: SeyirTokens.radiusSmAll,
                                          border: Border.all(color: palette.border),
                                        ),
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                CircleAvatar(
                                                  radius: 12,
                                                  backgroundColor: palette.tint(SeyirTokens.brandDeep),
                                                  child: Text(
                                                    (comment['userName']?.toString() ?? 'U').substring(0, 1).toUpperCase(),
                                                    style: palette.caption(
                                                      color: palette.foreground(SeyirTokens.brandDeep),
                                                      weight: FontWeight.bold,
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                ContentReportMenuButton(
                                                  contentType: 'haykir-yorum',
                                                  contentId: comment['id']?.toString().isNotEmpty == true
                                                      ? comment['id'].toString()
                                                      : '${comment['userName'] ?? ''}-${comment['commentText'] ?? ''}',
                                                  authorEmail: comment['userEmail']?.toString() ??
                                                      comment['userName']?.toString(),
                                                  reporterEmail: widget.userEmail,
                                                  summary: comment['commentText']?.toString(),
                                                ),
                                                Expanded(
                                                  child: Text(
                                                    comment['userName']?.toString() ?? 'Bilinmeyen',
                                                    style: palette.caption(
                                                      weight: FontWeight.bold,
                                                      color: palette.textPrimary,
                                                    ),
                                                  ),
                                                ),
                                                Text(
                                                  _formatCommentTime(comment['createdAt']?.toString()),
                                                  style: palette.caption(
                                                    color: palette.textMuted,
                                                  ),
                                                ),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            ExpandableCommentText(
                                              text: comment['commentText']?.toString() ?? '',
                                              style: palette.body(),
                                              maxLines: 4,
                                            ),
                                          ],
                                        ),
                                      );
                                    }).toList(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
  
  // ✅ Yorum zamanını formatla
  String _formatCommentTime(String? createdAt) {
    if (createdAt == null || createdAt.isEmpty) return '';
    try {
      final created = DateTime.parse(createdAt);
      final now = DateTime.now();
      final difference = now.difference(created);
      
      if (difference.inDays > 0) {
        return '${difference.inDays} gün önce';
      } else if (difference.inHours > 0) {
        return '${difference.inHours} saat önce';
      } else if (difference.inMinutes > 0) {
        return '${difference.inMinutes} dakika önce';
      } else {
        return 'Az önce';
      }
    } catch (e) {
      return '';
    }
  }

  Widget _buildSocialIconButton({
    required IconData icon,
    required String label,
    required int count,
    required Color color,
    VoidCallback? onTap,
    bool isActive = false,
    bool isDisabled = false,
    Animation<double>? shakeAnimation,
  }) {
    // ✅ Kına için özel stil (gri arka plan, beyaz icon)
    final isKinaButton = label == 'Kına';
    final isDisabledOrNull = isDisabled || onTap == null;
    final iconColor = isKinaButton && isActive 
        ? SeyirTokens.neutral0 // ✅ Kına aktifken beyaz icon
        : (isDisabledOrNull ? Colors.grey[400] : (isActive ? color : Colors.grey[600]));
    final backgroundColor = isKinaButton && isActive
        ? Colors.grey[600] // ✅ Kına aktifken gri arka plan
        : (isDisabledOrNull ? Colors.grey[200] : (isActive ? color.withOpacity(0.2) : Colors.grey[100]));
    
    // ✅ Step-2: Widget ID oluştur (unique identifier)
    final widgetId = 'haykir_page_${label}_${icon.codePoint}';
    
    Widget iconWidget = Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: backgroundColor,
        shape: BoxShape.circle,
      ),
      child: Icon(
        icon,
        color: iconColor,
        size: isActive && isKinaButton ? 26 : 22, // ✅ Kına aktifken büyüt
      ),
    );
    
    // ✅ Shake animasyonu varsa uygula (tokat efekti)
    if (shakeAnimation != null) {
      iconWidget = AnimatedBuilder(
        animation: shakeAnimation,
        builder: (context, child) {
          return Transform.rotate(
            angle: shakeAnimation.value * 0.4, // ✅ Rotasyon açısı (tokat efekti için daha belirgin)
            child: Transform.translate(
              offset: Offset(shakeAnimation.value * 8, shakeAnimation.value.abs() * 2), // ✅ Yatay ve dikey titreşim
              child: child,
            ),
          );
        },
        child: iconWidget,
      );
    }
    
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isDisabledOrNull ? null : onTap,
          onLongPress: () {
            // ✅ Step-2: Uzun basınca widget'ı kaydet
            if (widget.userEmail != null && widget.userEmail!.isNotEmpty) {
              final isAlreadySaved = HiveDatabaseService.isWidgetSaved(
                userEmail: widget.userEmail!,
                widgetId: widgetId,
              );
              
              if (isAlreadySaved) {
                // Widget zaten kayıtlıysa sil
                HiveDatabaseService.deleteSavedWidget(
                  userEmail: widget.userEmail!,
                  widgetId: widgetId,
                );
                showAppSnack(context, '❌ "$label" kayıttan kaldırıldı', backgroundColor: Colors.grey[700], duration: const Duration(seconds: 2));
              } else {
                // Widget'ı kaydet
                HiveDatabaseService.saveWidget(
                  userEmail: widget.userEmail!,
                  widgetId: widgetId,
                  label: label,
                  iconCodePoint: icon.codePoint.toString(),
                  colorValue: color.value,
                  count: count,
                  isActive: isActive,
                  isDisabled: false,
                  sourcePage: 'haykir_page',
                );
                showAppSnack(context, '✅ "$label" kaydedilenler arşivine eklendi', backgroundColor: Colors.purple, duration: const Duration(seconds: 2), action: SnackBarAction(
                      label: 'Görüntüle',
                      textColor: SeyirTokens.neutral0,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => SavedWidgetsPage(userEmail: widget.userEmail),
                          ),
                        );
                      },
                    ));
              }
            } else {
              showAppSnack(context, '⚠️ Kaydetmek için giriş yapmalısınız', backgroundColor: Colors.orange, duration: Duration(seconds: 2));
            }
          },
          borderRadius: BorderRadius.circular(12),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: EdgeInsets.symmetric(
              vertical: isActive && isKinaButton ? 14 : 12, // ✅ Kına aktifken büyüt
              horizontal: 4,
            ),
            decoration: BoxDecoration(
              gradient: isActive && isKinaButton
                  ? LinearGradient(
                      colors: [Colors.grey[600]!, Colors.grey[700]!], // ✅ Kına için gri gradient
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : (isActive
                      ? LinearGradient(
                          colors: [color.withOpacity(0.2), color.withOpacity(0.1)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isActive && isKinaButton 
                    ? Colors.grey[700]! // ✅ Kına aktifken gri border
                    : (isActive ? color : Colors.grey[300]!),
                width: isActive ? 2 : 1,
              ),
              boxShadow: isActive
                  ? [
                      BoxShadow(
                        color: isKinaButton 
                            ? Colors.grey.withOpacity(0.4) // ✅ Kına için gri shadow
                            : color.withOpacity(0.3),
                        blurRadius: isActive && isKinaButton ? 12 : 8, // ✅ Kına aktifken daha büyük shadow
                        spreadRadius: isActive && isKinaButton ? 2 : 1,
                      ),
                    ]
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                iconWidget,
                const SizedBox(height: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: isActive && isKinaButton ? 11 : 10, // ✅ Kına aktifken büyüt
                    color: isActive && isKinaButton 
                        ? SeyirTokens.neutral0 // ✅ Kına aktifken beyaz text
                        : (isActive ? color : Colors.grey[600]),
                    fontWeight: isActive ? FontWeight.bold : FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (count > 0) ...[
                  const SizedBox(height: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      count.toString(),
                      style: TextStyle(
                        fontSize: SeyirTokens.typeCaption,
                        color: color,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ✅ Haykır grup seçim dialog'unu göster
  void _showHaykirGroupSelectionDialog() {
    String? selectedOption;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.orange.withOpacity(0.1), Colors.red.withOpacity(0.05)],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Başlık
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.campaign, size: 24, color: Colors.orange[700]),
                          const SizedBox(width: 8),
                          const Text(
                            'Haykır paylaş',
                            style: TextStyle(
                              fontSize: SeyirTokens.typeHeadline,
                              fontWeight: FontWeight.bold,
                              color: SeyirTokens.warning,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    
                    // Radio butonlar - Sadece "Grup 19" ve "Sadece ben"
                    Column(
                      children: [
                        _buildRadioOption(
                          dialogContext,
                          'grup19',
                          'Grup 19',
                          'Grup19 olarak kaydettiğiniz 19 kişiye davet gönder',
                          Icons.group,
                          Colors.purple,
                          selectedOption,
                          (value) {
                            setDialogState(() {
                              selectedOption = value;
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                        _buildRadioOption(
                          dialogContext,
                          'sadece_ben',
                          'Sadece ben',
                          'Sadece kendi seyir defterinize yayınlamak için paylaş',
                          Icons.person,
                          Colors.blue,
                          selectedOption,
                          (value) {
                            setDialogState(() {
                              selectedOption = value;
                            });
                          },
                        ),
                      ],
                    ),
                    
                    const SizedBox(height: 24),
                    
                    // Butonlar
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.grey[300],
                              foregroundColor: Colors.black87,
                              minimumSize: const Size(0, 48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text(
                              'İptal',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: selectedOption != null 
                                ? () {
                                    Navigator.of(dialogContext).pop();
                                    _processHaykirRetweet(selectedOption!);
                                  }
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: selectedOption != null ? Colors.orange : Colors.grey,
                              foregroundColor: SeyirTokens.neutral0,
                              minimumSize: const Size(0, 48),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text(
                              'Devam et',
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // Radio seçenek widget'ı - Grup19 ve Sadece ben seçenekleri için
  Widget _buildRadioOption(
    BuildContext context,
    String value,
    String title,
    String subtitle,
    IconData icon,
    Color color,
    String? selectedOption,
    Function(String?) onChanged,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: selectedOption == value ? color.withOpacity(0.1) : SeyirTokens.neutral0,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: selectedOption == value ? color : Colors.grey[300]!,
          width: selectedOption == value ? 2 : 1,
        ),
      ),
      child: RadioListTile<String>(
        value: value,
        groupValue: selectedOption,
        onChanged: onChanged,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: selectedOption == value ? color : Colors.black87,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        activeColor: color,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
    );
  }

  // ✅ Haykır retweet ve davet gönderme işlemini gerçekleştir
  Future<void> _processHaykirRetweet(String selectedOption) async {
    if (widget.haykirData == null || widget.haykirData!['id'] == null) return;
    if (widget.userEmail == null || widget.userEmail!.isEmpty) return;
    
    final haykirId = widget.haykirData!['id'].toString();
    final haykirData = HiveDatabaseService.getHaykir(haykirId);
    if (haykirData == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final davaProvider = Provider.of<DavaProvider>(context, listen: false);
    
    try {
      // ✅ Adım 1: Retweet istatistiğini güncelle
      await HiveDatabaseService.updateHaykirInteractionStats(
        haykirId: haykirId,
        userEmail: widget.userEmail!,
        action: 'retweet',
      );
      
      // ✅ Adım 2: Retweet basan kişinin seyir defterine haykır paylaşımı ekle (her zaman)
      try {
        final postId = 'haykir_retweet_${haykirId}_${DateTime.now().millisecondsSinceEpoch}';
        final haykirPostData = {
          'id': postId,
          'type': 'haykir',
          'createdAt': DateTime.now().toIso8601String(),
          'authorEmail': widget.userEmail,
          'payload': {
            'haykirId': haykirId,
            'adi': haykirData['adi'] ?? '',
            'slogan': haykirData['slogan'] ?? '',
            'direme': haykirData['direme'] ?? '',
            'detaylar': haykirData['detaylar'] ?? '',
            'createdAt': haykirData['createdAt'] ?? DateTime.now().toIso8601String(),
            'isRetweet': true,
            'shareCount': 0,
            'commentCount': 0,
            'retweetCount': 0,
            'likeCount': 0,
            'kinaCount': 0,
            'isSaved': false,
            'isLiked': false,
          },
        };
        await davaProvider.addHomeFeedPost(haykirPostData);
      } catch (e) {
        appLog('⚠️ Retweet seyir defterine eklenirken hata: $e');
      }
      
      // ✅ Adım 3: Seçeneğe göre işlem yap
      if (selectedOption == 'grup19') {
        // ✅ Grup 19 seçildi: Grup19 olarak kaydedilen kişilere davet gönder (davet gönderen kişi de dahil)
        final invitationRecipients = await HiveDatabaseService.pickInvitationRecipients(
          widget.userEmail!,
          'Grup19',
          excludedEmails: [], // ✅ Davet gönderen kişi de davet alır
        );
        
        // ✅ Kendine de davet gönder (Grup19 listesinde olmasa bile)
        final currentUserInvitation = {
          'id': 'haykir_invitation_${DateTime.now().millisecondsSinceEpoch}_${widget.userEmail}',
          'haykirId': haykirId,
          'davaId': haykirId,
          'haykirAdi': haykirData['adi'] ?? '',
          'slogan': haykirData['slogan'] ?? '',
          'direme': haykirData['direme'] ?? '',
          'detaylar': haykirData['detaylar'] ?? '',
          'createdAt': haykirData['createdAt'] ?? DateTime.now().toIso8601String(),
          'groupName': 'Grup19',
          'invitedAt': DateTime.now().toIso8601String(),
          'isRead': false,
          'userEmail': widget.userEmail!,
          'displayName': widget.userEmail!,
          'type': 'haykir',
          'davaAdi': haykirData['adi'] ?? '',
          'davaKategori': 'Haykır',
          'davaKonusu': haykirData['slogan'] ?? '',
          'davaci': widget.userEmail!,
          'davali': '',
          'isOpened': false,
          'yorumSayisi': 0,
          'retweetSayisi': 0,
          'begeniSayisi': 0,
          'begenmemeSayisi': 0,
          'userLiked': false,
          'userDisliked': false,
          'userRetweeted': false,
          'yorumlar': <Map<String, dynamic>>[],
        };
        HiveDatabaseService.addInvitation(widget.userEmail!, currentUserInvitation);
        appLog('✅ Kendine davet gönderildi: ${widget.userEmail}');

        // ✅ Haykır başlatan kişiyi bul (authorEmail veya userEmail)
        final authorEmail = haykirData['userEmail']?.toString() ?? '';
        
        // ✅ Haykır başlatan kişi varsa ve davet gönderen kişiden farklıysa, ona da davet gönder
        // ✅ NOT: Haykır başlatan kişi Grup19 listesinde olsa bile ona ayrıca davet gönderilir
        bool authorAlreadyInList = false;
        if (authorEmail.isNotEmpty && authorEmail != widget.userEmail) {
          // Haykır başlatan kişi zaten Grup19 listesinde mi kontrol et (sadece bilgi için)
          authorAlreadyInList = invitationRecipients.any((r) => r.email == authorEmail);
          
          // ✅ Haykır başlatan kişiye her zaman davet gönder (Grup19 listesinde olsa bile)
          final authorInvitation = {
            'id': 'haykir_invitation_${DateTime.now().millisecondsSinceEpoch}_$authorEmail',
            'haykirId': haykirId,
            'davaId': haykirId, // ✅ addInvitation fonksiyonu için gerekli
            'haykirAdi': haykirData['adi'] ?? '',
            'slogan': haykirData['slogan'] ?? '',
            'direme': haykirData['direme'] ?? '',
            'detaylar': haykirData['detaylar'] ?? '',
            'createdAt': haykirData['createdAt'] ?? DateTime.now().toIso8601String(),
            'groupName': 'Grup19',
            'invitedAt': DateTime.now().toIso8601String(),
            'isRead': false,
            'userEmail': authorEmail,
            'displayName': authorEmail,
            // ✅ Davet sayfasında gösterilecek format
            'type': 'haykir',
            'davaAdi': haykirData['adi'] ?? '',
            'davaKategori': 'Haykır',
            'davaKonusu': haykirData['slogan'] ?? '',
            'davaci': widget.userEmail!,
            'davali': '',
            'isOpened': false,
            'yorumSayisi': 0,
            'retweetSayisi': 0,
            'begeniSayisi': 0,
            'begenmemeSayisi': 0,
            'userLiked': false,
            'userDisliked': false,
            'userRetweeted': false,
            'yorumlar': <Map<String, dynamic>>[],
          };
          
          // ✅ Haykır başlatan kişiye davet gönder
          HiveDatabaseService.addInvitation(authorEmail, authorInvitation);
          appLog('✅ Haykır başlatan kişiye davet gönderildi: $authorEmail (Grup19 listesinde: $authorAlreadyInList)');
        }

        // ✅ Haykır davetlerini kaydet (davet gönderen kişi dahil)
        for (final recipient in invitationRecipients) {
          final haykirInvitation = {
            'id': 'haykir_invitation_${DateTime.now().millisecondsSinceEpoch}_${recipient.email}',
            'haykirId': haykirId,
            'davaId': haykirId, // ✅ addInvitation fonksiyonu için gerekli
            'haykirAdi': haykirData['adi'] ?? '',
            'slogan': haykirData['slogan'] ?? '',
            'direme': haykirData['direme'] ?? '',
            'detaylar': haykirData['detaylar'] ?? '',
            'createdAt': haykirData['createdAt'] ?? DateTime.now().toIso8601String(),
            'groupName': 'Grup19',
            'invitedAt': DateTime.now().toIso8601String(),
            'isRead': false,
            'userEmail': recipient.email,
            'displayName': recipient.judgeName.isNotEmpty ? recipient.judgeName : recipient.email,
            // ✅ Davet sayfasında gösterilecek format
            'type': 'haykir',
            'davaAdi': haykirData['adi'] ?? '',
            'davaKategori': 'Haykır',
            'davaKonusu': haykirData['slogan'] ?? '',
            'davaci': widget.userEmail!,
            'davali': '',
            'isOpened': false,
            'yorumSayisi': 0,
            'retweetSayisi': 0,
            'begeniSayisi': 0,
            'begenmemeSayisi': 0,
            'userLiked': false,
            'userDisliked': false,
            'userRetweeted': false,
            'yorumlar': <Map<String, dynamic>>[],
          };
          
          // ✅ Haykır davetini kaydet (invitation sistemi kullanarak)
          HiveDatabaseService.addInvitation(recipient.email, haykirInvitation);
        }

        final totalInvitations = invitationRecipients.length + (authorEmail.isNotEmpty && authorEmail != widget.userEmail && !authorAlreadyInList ? 1 : 0);
        appLog('✅ Haykır retweet: Grup19 için ${invitationRecipients.length} kişiye + haykır başlatan kişiye davet gönderildi (Toplam: $totalInvitations)');

        // ✅ Grup-19 ile retweet yapıldığında kalıcı hale getir (geri alınamaz)
        try {
          final grup19Retweets = List<String>.from(haykirData['grup19Retweets'] ?? []);
          if (!grup19Retweets.contains(widget.userEmail!)) {
            grup19Retweets.add(widget.userEmail!);
            haykirData['grup19Retweets'] = grup19Retweets;
            await HiveDatabaseService.updateHaykir(haykirId, haykirData);
            appLog('✅ Grup-19 retweet kalıcı olarak işaretlendi: ${widget.userEmail}');
          }
        } catch (e) {
          appLog('⚠️ Grup-19 retweet kalıcı işaretleme hatası: $e');
        }

        if (mounted) {
          showAppSnackOn(messenger, '✅ Grup19\'a gönderildi! $totalInvitations kişiye davet gönderildi (Grup19 + haykır başlatan kişi). Bu retweet geri alınamaz.', backgroundColor: Colors.orange, duration: const Duration(seconds: 4));
        }
      } else if (selectedOption == 'sadece_ben') {
        // ✅ Sadece ben seçildi: Sadece kendi seyir defterine kaydet (zaten yukarıda yapıldı)
        // ✅ Bu kullanıcı için retweet'i devre dışı bırak
        try {
          // Haykır verisinde retweetDisabledUsers listesini güncelle
          final retweetDisabledUsers = List<String>.from(haykirData['retweetDisabledUsers'] ?? []);
          if (!retweetDisabledUsers.contains(widget.userEmail!)) {
            retweetDisabledUsers.add(widget.userEmail!);
            haykirData['retweetDisabledUsers'] = retweetDisabledUsers;
            await HiveDatabaseService.updateHaykir(haykirId, haykirData);
            appLog('✅ Retweet devre dışı bırakıldı: ${widget.userEmail}');
          }
        } catch (e) {
          appLog('⚠️ Retweet devre dışı bırakma hatası: $e');
        }
        
        if (mounted) {
          showAppSnackOn(messenger, '✅ Seyir defterinize eklendi! Artık retweet yapamazsınız.', backgroundColor: Colors.orange, duration: const Duration(seconds: 3));
        }
      }
      
      // ✅ Adım 4: Retweet sayısını ve durumunu güncelle
      if (!mounted) return;
      setState(() {
        retweetCount++;
        isRetweeted = true;
      });
    } catch (e) {
      appLog('❌ Haykır retweet hatası: $e');
      if (!mounted) return;
      showAppSnackOn(messenger, '❌ Hata: $e', backgroundColor: Colors.red);
    }
  }

  // ✅ Retweet'i geri al
  Future<void> _undoRetweet() async {
    if (widget.haykirData == null || widget.haykirData!['id'] == null) return;
    if (widget.userEmail == null || widget.userEmail!.isEmpty) return;
    
    final haykirId = widget.haykirData!['id'].toString();
    
    // ✅ Grup-19 ile yapılmışsa geri alınamaz
    if (_isRetweetPermanent()) {
      if (mounted) {
        showAppSnack(context, '⚠️ Grup-19 ile yapılan retweet geri alınamaz!', backgroundColor: Colors.orange, duration: Duration(seconds: 3));
      }
      return;
    }
    
    final messenger = ScaffoldMessenger.of(context);
    final davaProvider = Provider.of<DavaProvider>(context, listen: false);

    try {
      // ✅ Adım 1: Retweet istatistiğini geri al (action: 'retweet' ile toggle yapılır)
      await HiveDatabaseService.updateHaykirInteractionStats(
        haykirId: haykirId,
        userEmail: widget.userEmail!,
        action: 'retweet', // Toggle işlemi
      );
      
      // ✅ Adım 2: Seyir defterindeki retweet post'unu bul ve kaldır
      try {
        final homeFeedPosts = davaProvider.homeFeedPosts;
        
        // Kullanıcının bu haykır için retweet post'unu bul
        final retweetPost = homeFeedPosts.firstWhere(
          (post) => 
            post['type'] == 'haykir' &&
            post['authorEmail'] == widget.userEmail &&
            post['payload']?['haykirId'] == haykirId &&
            post['payload']?['isRetweet'] == true,
          orElse: () => <String, dynamic>{},
        );
        
        if (retweetPost.isNotEmpty && retweetPost['id'] != null) {
          await davaProvider.removeHomeFeedPost(retweetPost['id']);
          appLog('✅ Retweet post seyir defterinden kaldırıldı: ${retweetPost['id']}');
        }
      } catch (e) {
        appLog('⚠️ Retweet post kaldırılırken hata: $e');
      }
      
      // ✅ Adım 3: State'i güncelle
      if (!mounted) return;
      setState(() {
        isRetweeted = false;
        retweetCount = retweetCount > 0 ? retweetCount - 1 : 0;
      });

      showAppSnackOn(messenger, '✅ Retweet geri alındı', backgroundColor: Colors.orange, duration: const Duration(seconds: 2));
    } catch (e) {
      appLog('❌ Retweet geri alma hatası: $e');
      if (!mounted) return;
      showAppSnackOn(messenger, '❌ Hata: $e', backgroundColor: Colors.red);
    }
  }

}