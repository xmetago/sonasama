import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // TextInputFormatter için
import 'package:its19/utils/feather_icons.dart';
import 'package:provider/provider.dart';
import 'package:its19/screens/forgot_password_page.dart';
import 'package:its19/screens/home_page.dart';
import 'package:its19/screens/privacy_policy_page.dart';
import 'package:flutter/gestures.dart';
import 'package:its19/screens/terms_conditions_page.dart';
import 'package:flutter_material_design_icons/flutter_material_design_icons.dart';
import 'package:its19/services/hive_database_service.dart';
import 'package:its19/services/friend_category_service.dart';
import 'package:its19/services/chat_service.dart';
import 'package:its19/models/registration_model.dart';
import 'package:its19/providers/auth_provider.dart';
import 'package:its19/providers/dava_provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:its19/services/local_notification_service.dart';
import 'package:its19/utils/timeago_helper.dart';
import 'package:its19/theme/app_theme.dart';
import 'package:its19/theme/seyir_tokens.dart';
import 'package:its19/utils/app_theme.dart';
import 'package:its19/utils/country_display_utils.dart';
import 'package:its19/utils/country_picker_extension.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:its19/screens/tutorial_case_page.dart';
import 'package:its19/screens/gunun_haykirisi_page.dart';
import 'package:its19/utils/debug_seed_gate.dart';
import 'package:its19/utils/app_logger.dart';

void main() async {
  // Flutter binding'i başlat (dosya sistemi ve async işlemler için gerekli)
  WidgetsFlutterBinding.ensureInitialized();
  
  // Firebase'i başlat (opsiyonel - Firebase yapılandırması yoksa hata vermez)
  try {
    await Firebase.initializeApp();
    appLog('✅ Firebase başlatıldı');
  } catch (e) {
    appLog('⚠️ Firebase başlatılamadı (opsiyonel): $e');
    appLog('💡 Firebase kullanmak için firebase_options.dart dosyası gerekli');
  }
  
  // Hive veritabanını başlat
  await HiveDatabaseService.initialize();
  
  // FriendCategoryService'i başlat
  await FriendCategoryService.initialize();
  
  // ChatService'i başlat
  await ChatService.initialize();
  
  // Yerel bildirim servisini başlat
  await LocalNotificationService.initialize();
  
  // Bildirim izinlerini iste
  await LocalNotificationService.requestPermissions();
  
  // Timeago'yu Türkçe olarak başlat
  TimeAgoHelper.initialize();
  
  // Provider'ları MultiProvider ile sarmalayarak uygulamayı başlat
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => DavaProvider()),
      ],
      child: const WhoBoomApp(),
    ),
  );
  
  // Test kullanıcılarını arka planda ekle (yalnızca debug derlemesi)
  if (shouldSeedDebugData()) {
    _initializeTestDataInBackground();
  }
}

/// Test verilerini arka planda yükler
/// UI thread'i bloklamadan test kullanıcıları ve ayarları oluşturur
/// İşlemleri küçük parçalara bölerek UI thread'ine nefes alma fırsatı verir
Future<void> _initializeTestDataInBackground() async {
  if (!shouldSeedDebugData()) return;
  try {
    appLog('📦 Arka planda test verileri yükleniyor...');
    
    // UI thread'ine nefes alma fırsatı ver
    await Future.delayed(const Duration(milliseconds: 100));
    
    // Test kullanıcılarını ekle
    await _addTestUsers();
    
    // UI thread'ine nefes alma fırsatı ver
    await Future.delayed(const Duration(milliseconds: 50));
    
    // Mevcut tüm kullanıcılar için varsayılan ayarları oluştur
    await HiveDatabaseService.createDefaultSettingsForAllUsers();
    
    // UI thread'ine nefes alma fırsatı ver
    await Future.delayed(const Duration(milliseconds: 50));
    
    // whoboom@whoboom.com kullanıcısı için test arkadaş kategorileri oluştur
    await HiveDatabaseService.createTestFriendCategories('whoboom@whoboom.com');

    final adminUser = HiveDatabaseService.getRegistrationByEmail('whoboom@whoboom.com');
    if (adminUser != null) {
      await FriendCategoryService.migrateLegacyCategoriesIfNeeded(
        ownerUserId: adminUser.id,
        ownerEmail: adminUser.email,
        allUsers: HiveDatabaseService.getAllRegistrations(),
      );
    }
    
    appLog('✅ Test verileri başarıyla yüklendi!');
  } catch (e) {
    appLog('❌ Test verileri yüklenirken hata: $e');
  }
}

/// Test kullanıcılarını veritabanına ekler
/// Admin ve normal kullanıcı örnekleri oluşturur
Future<void> _addTestUsers() async {
  if (!shouldSeedDebugData()) return;
  try {
    // Admin kullanıcısı
    final adminUser = RegistrationModel(
      id: 'admin_user',
      judgeName: 'Admin Yargıç',
      email: 'whoboom@whoboom.com',
      password: 'Nk05354904105-*/',
      country: 'Türkiye',
      oath: true,
      createdAt: DateTime.now(),
      lastLoginAt: DateTime.now(),
      isEmailVerified: true,
      isActive: true,
      isAdmin: true, // Admin yetkisi
    );

    // Test kullanıcısı 2
    final user2 = RegistrationModel(
      id: 'test_user_2',
      judgeName: 'Test Yargıç 2',
      email: 'whosdoom@gmail.com',
      password: 'Nk05354904105-*/',
      country: 'Türkiye',
      oath: true,
      createdAt: DateTime.now(),
      lastLoginAt: DateTime.now(),
      isEmailVerified: true,
      isActive: true,
      isAdmin: false, // Normal kullanıcı
    );

    // Canan kullanıcısı
    final cananUser = RegistrationModel(
      id: 'canan_user',
      judgeName: 'Canan Yargıç',
      email: 'canan@whoboom.com',
      password: 'Nk05354904105-*/',
      country: 'Türkiye',
      oath: true,
      createdAt: DateTime.now(),
      lastLoginAt: DateTime.now(),
      isEmailVerified: true,
      isActive: true,
      isAdmin: false, // Normal kullanıcı
    );

    // Fatih kullanıcısı (sıradan kullanıcı)
    final fatihUser = RegistrationModel(
      id: 'fatih_user',
      judgeName: 'Fatih Yargıç',
      email: 'fatih@whoboom.com',
      password: 'Nk05354904105-*/',
      country: 'Türkiye',
      oath: true,
      createdAt: DateTime.now(),
      lastLoginAt: DateTime.now(),
      isEmailVerified: true,
      isActive: true,
      isAdmin: false, // Sıradan kullanıcı - admin değil
    );

    // Test Yargıç 1
    final yargic1 = RegistrationModel(
      id: 'yargic1_user',
      judgeName: 'Yargıç 1',
      email: 'email1@gmail.com',
      password: '1',
      country: 'Türkiye',
      oath: true,
      createdAt: DateTime.now(),
      lastLoginAt: DateTime.now(),
      isEmailVerified: true,
      isActive: true,
      isAdmin: false, // Normal kullanıcı
    );

    // Test Yargıç 2
    final yargic2 = RegistrationModel(
      id: 'yargic2_user',
      judgeName: 'Yargıç 2',
      email: 'email2@gmail.com',
      password: '1',
      country: 'Türkiye',
      oath: true,
      createdAt: DateTime.now(),
      lastLoginAt: DateTime.now(),
      isEmailVerified: true,
      isActive: true,
      isAdmin: false, // Normal kullanıcı
    );

    // 50 Test Yargıç Listesi
    final testCountries = [
      'Türkiye', 'Almanya', 'Fransa', 'İtalya', 'İspanya', 'Hollanda', 'Belçika', 'Avusturya', 'İsviçre', 'Polonya',
      'Çek Cumhuriyeti', 'Macaristan', 'Romanya', 'Bulgaristan', 'Yunanistan', 'Portekiz', 'İrlanda', 'Danimarka', 'Finlandiya', 'İsveç',
      'Norveç', 'Ukrayna', 'Rusya', 'Beyaz Rusya', 'Letonya', 'Litvanya', 'Estonya', 'Slovakya', 'Slovenya', 'Hırvatistan',
      'Sırbistan', 'Bosna Hersek', 'Kosova', 'Makedonya', 'Arnavutluk', 'Karadağ', 'Moldova', 'Gürcistan', 'Ermenistan', 'Azerbaycan',
      'Kazakistan', 'Özbekistan', 'Türkmenistan', 'Kırgızistan', 'Tacikistan', 'Moğolistan', 'Çin', 'Japonya', 'Güney Kore', 'Kuzey Kore'
    ];

    final testYargiclar = <RegistrationModel>[];
    
    for (int i = 1; i <= 50; i++) {
      final country = testCountries[i % testCountries.length];
      final yargic = RegistrationModel(
        id: 'test_yargic_$i',
        judgeName: 'Test Yargıç $i',
        email: 'testyargic$i@gmail.com',
        password: '1',
        country: country,
        oath: true,
        createdAt: DateTime.now(),
        lastLoginAt: DateTime.now(),
        isEmailVerified: true,
        isActive: true,
        isAdmin: false, // Normal kullanıcı
      );
      testYargiclar.add(yargic);
    }

    // Kullanıcıları veritabanına ekle veya güncelle
    // Her işlemden sonra UI thread'ine nefes alma fırsatı ver
    final existingAdmin = HiveDatabaseService.getRegistrationByEmail(adminUser.email);
    if (existingAdmin == null) {
      await HiveDatabaseService.addRegistration(adminUser);
      appLog('Admin kullanıcısı eklendi: ${adminUser.email}');
    } else {
      // Mevcut admin kullanıcısını güncelle
      final updatedAdmin = existingAdmin.copyWith(
        isActive: true,
        isEmailVerified: true,
        isAdmin: true,
        loginAttempts: 0,
      );
      await HiveDatabaseService.updateRegistration(updatedAdmin);
      appLog('Admin kullanıcısı güncellendi: ${adminUser.email}');
      appLog('Admin durumu: isActive=${updatedAdmin.isActive}, isEmailVerified=${updatedAdmin.isEmailVerified}, canLogin=${updatedAdmin.canLogin}');
    }
    await Future.delayed(const Duration(milliseconds: 10));

    final existingUser2 = HiveDatabaseService.getRegistrationByEmail(user2.email);
    if (existingUser2 == null) {
      await HiveDatabaseService.addRegistration(user2);
      appLog('Test kullanıcısı 2 eklendi: ${user2.email}');
    } else {
      // Mevcut test kullanıcısını güncelle
      final updatedUser2 = existingUser2.copyWith(
        isActive: true,
        isEmailVerified: true,
        isAdmin: false,
        loginAttempts: 0,
      );
      await HiveDatabaseService.updateRegistration(updatedUser2);
      appLog('Test kullanıcısı 2 güncellendi: ${user2.email}');
      appLog('Test kullanıcısı durumu: isActive=${updatedUser2.isActive}, isEmailVerified=${updatedUser2.isEmailVerified}, canLogin=${updatedUser2.canLogin}');
    }
    await Future.delayed(const Duration(milliseconds: 10));

    // Canan kullanıcısını ekle veya güncelle
    final existingCanan = HiveDatabaseService.getRegistrationByEmail(cananUser.email);
    if (existingCanan == null) {
      await HiveDatabaseService.addRegistration(cananUser);
      appLog('Canan kullanıcısı eklendi: ${cananUser.email}');
    } else {
      // Mevcut Canan kullanıcısını güncelle
      final updatedCanan = existingCanan.copyWith(
        isActive: true,
        isEmailVerified: true,
        isAdmin: false,
        loginAttempts: 0,
      );
      await HiveDatabaseService.updateRegistration(updatedCanan);
      appLog('Canan kullanıcısı güncellendi: ${cananUser.email}');
      appLog('Canan kullanıcısı durumu: isActive=${updatedCanan.isActive}, isEmailVerified=${updatedCanan.isEmailVerified}, canLogin=${updatedCanan.canLogin}');
    }
    await Future.delayed(const Duration(milliseconds: 10));

    // Fatih kullanıcısını ekle veya güncelle
    final existingFatih = HiveDatabaseService.getRegistrationByEmail(fatihUser.email);
    if (existingFatih == null) {
      await HiveDatabaseService.addRegistration(fatihUser);
      appLog('Fatih kullanıcısı eklendi: ${fatihUser.email}');
    } else {
      // Mevcut Fatih kullanıcısını güncelle - sıradan kullanıcı olarak
      final updatedFatih = existingFatih.copyWith(
        isActive: true,
        isEmailVerified: true,
        isAdmin: false,
        loginAttempts: 0,
      );
      await HiveDatabaseService.updateRegistration(updatedFatih);
      appLog('Fatih kullanıcısı güncellendi: ${fatihUser.email}');
    }
    await Future.delayed(const Duration(milliseconds: 10));

    // Test Yargıç 1'i ekle veya güncelle
    final existingYargic1 = HiveDatabaseService.getRegistrationByEmail(yargic1.email);
    if (existingYargic1 == null) {
      await HiveDatabaseService.addRegistration(yargic1);
      appLog('Test Yargıç 1 eklendi: ${yargic1.email}');
    } else {
      // Mevcut test yargıcını güncelle
      final updatedYargic1 = existingYargic1.copyWith(
        isActive: true,
        isEmailVerified: true,
        isAdmin: false,
        loginAttempts: 0,
      );
      await HiveDatabaseService.updateRegistration(updatedYargic1);
      appLog('Test Yargıç 1 güncellendi: ${yargic1.email}');
    }
    await Future.delayed(const Duration(milliseconds: 10));

    // Test Yargıç 2'yi ekle veya güncelle
    final existingYargic2 = HiveDatabaseService.getRegistrationByEmail(yargic2.email);
    if (existingYargic2 == null) {
      await HiveDatabaseService.addRegistration(yargic2);
      appLog('Test Yargıç 2 eklendi: ${yargic2.email}');
    } else {
      // Mevcut test yargıcını güncelle
      final updatedYargic2 = existingYargic2.copyWith(
        isActive: true,
        isEmailVerified: true,
        isAdmin: false,
        loginAttempts: 0,
      );
      await HiveDatabaseService.updateRegistration(updatedYargic2);
      appLog('Test Yargıç 2 güncellendi: ${yargic2.email}');
    }
    await Future.delayed(const Duration(milliseconds: 10));

     // Sadece ilk 5 test yargıcını ekle (performans için)
     appLog('İlk 5 test yargıcı ekleniyor...');
     final testYargiclarSubset = testYargiclar.take(5).toList();
     for (int i = 0; i < testYargiclarSubset.length; i++) {
       final yargic = testYargiclarSubset[i];
       final existingYargic = HiveDatabaseService.getRegistrationByEmail(yargic.email);
       
       if (existingYargic == null) {
         await HiveDatabaseService.addRegistration(yargic);
         appLog('Test Yargıç ${i + 1} eklendi: ${yargic.email} (${yargic.country})');
       } else {
         // Mevcut test yargıcını güncelle
         final updatedYargic = existingYargic.copyWith(
           isActive: true,
           isEmailVerified: true,
           isAdmin: false,
           loginAttempts: 0,
         );
         await HiveDatabaseService.updateRegistration(updatedYargic);
         appLog('Test Yargıç ${i + 1} güncellendi: ${yargic.email} (${yargic.country})');
       }
       // Her yargıç işleminden sonra UI thread'ine nefes alma fırsatı ver
       if (i < testYargiclarSubset.length - 1) {
         await Future.delayed(const Duration(milliseconds: 10));
       }
     }
     appLog('${testYargiclarSubset.length} test yargıcı işlemi tamamlandı!');

    // Özel kullanıcıların admin yetkilerini kontrol et (örn. testyargic3 admin olmamalı)
    await HiveDatabaseService.setUserAdminStatus('testyargic3@gmail.com', false);

    // Tüm kullanıcıları listele (sadece sayı)
    final allUsers = HiveDatabaseService.getAllRegistrations();
    appLog('✅ Toplam kullanıcı sayısı: ${allUsers.length}');
    appLog('✅ Test kullanıcıları hazır.');
  } catch (e) {
    appLog('Test kullanıcıları eklenirken hata: $e');
  }
}

class WhoBoomApp extends StatelessWidget {
  const WhoBoomApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'WhoBoom',
      debugShowCheckedModeBanner: false, // O çirkin debug bandını kaldıralım
      theme: WhoBoomTheme.light,
      darkTheme: WhoBoomTheme.dark,
      themeMode: ThemeMode.system,
      home: const WhoBoomLoginPage(),
    );
  }
}

class WhoBoomLoginPage extends StatefulWidget {
  const WhoBoomLoginPage({super.key});

  @override
  _WhoBoomLoginPageState createState() => _WhoBoomLoginPageState();
}

class _WhoBoomLoginPageState extends State<WhoBoomLoginPage> {
  bool _showPassword = false;
  bool _isLogin = true;
  bool _rememberMe = false;
  bool _pendingHaykirAfterLogin = false;
  bool _submitting = false;
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _judgeNameController = TextEditingController();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  final FocusNode _judgeNameFocus = FocusNode();
  final _formData = {
    'name': '',
    'judgeName': '',
    'email': '',
    'password': '',
    'country': '',
    'activationCode': '',
    'oath': false,
  };
  final _errors = <String, String>{};

  @override
  void initState() {
    super.initState();
    _emailFocus.addListener(_handleEmailFocus);
    _loadRememberedCredentials();
  }

  @override
  void dispose() {
    _emailFocus.removeListener(_handleEmailFocus);
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _judgeNameFocus.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _judgeNameController.dispose();
    super.dispose();
  }

  void _handleEmailFocus() {
    if (_emailFocus.hasFocus || !mounted) return;
    _commitEmail();
    if ((_formData['email'] as String).isEmpty) return;
    _validateField('email');
  }

  void _commitEmail() {
    final email = HiveDatabaseService.normalizeEmail(_emailController.text);
    if (_emailController.text != email) {
      _emailController.value = TextEditingValue(
        text: email,
        selection: TextSelection.collapsed(offset: email.length),
      );
    }
    _formData['email'] = email;
  }

  void _commitFields() {
    _commitEmail();
    _formData['password'] = _passwordController.text;
    _formData['judgeName'] = _judgeNameController.text.trim();
  }

  /// Kaydedilmiş giriş bilgilerini yükle
  Future<void> _loadRememberedCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('remembered_password');
      final rememberedEmail = prefs.getString('remembered_email');
      final rememberMe = prefs.getBool('remember_me') ?? false;

      if (rememberMe && rememberedEmail != null && rememberedEmail.isNotEmpty) {
        final email = HiveDatabaseService.normalizeEmail(rememberedEmail);
        if (!mounted || email.isEmpty) return;
        setState(() {
          _rememberMe = true;
          _emailController.text = email;
          _formData['email'] = email;
        });
      }
    } catch (e) {
      appLog('Kaydedilmiş bilgiler yüklenirken hata: $e');
    }
  }

  /// Giriş bilgilerini kaydet veya sil
  Future<void> _saveRememberedCredentials() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('remembered_password');
      if (_rememberMe) {
        final email = HiveDatabaseService.normalizeEmail(_emailController.text);
        await prefs.setString('remembered_email', email);
        await prefs.setBool('remember_me', true);
      } else {
        await prefs.remove('remembered_email');
        await prefs.setBool('remember_me', false);
      }
    } catch (e) {
      appLog('Bilgiler kaydedilirken hata: $e');
    }
  }

  void _handleInputChange(String field, dynamic value) {
    setState(() {
      _formData[field] = value;
      if (_errors.containsKey(field)) {
        _errors.remove(field);
      }
    });

    // E-posta hatası yazarken değil, alandan çıkınca veya gönderimde görünür.
    if (field == 'email') return;
    _validateField(field);
  }

  void _validateField(String field) {
    final newErrors = <String, String>{};
    
    switch (field) {
      case 'judgeName':
        if (!_isLogin) {
          final judgeName = _formData['judgeName'] as String;
          if (judgeName.isNotEmpty) {
            if (judgeName.contains(RegExp(r'\s'))) {
              newErrors['judgeName'] = 'Yargıç adı boşluk içeremez.';
            } else
            if (judgeName.length < 8) {
              newErrors['judgeName'] = 'Yargıç adı en az 8 karakter olmalıdır.';
            } else if (judgeName.length > 171) {
              newErrors['judgeName'] = 'Yargıç adı en fazla 171 karakter olabilir.';
            } else if (!RegExp(r'^[a-zA-ZğüşıöçĞÜŞİÖÇ]+$').hasMatch(judgeName)) {
              newErrors['judgeName'] = 'Yargıç adı sadece harf içermelidir.';
            } else {
              // Kayıt sırasında Yargıç Adı benzersizlik kontrolü
              final existingByJudgeName =
                  HiveDatabaseService.getRegistrationByJudgeName(judgeName);
              if (existingByJudgeName != null) {
                newErrors['judgeName'] = 'Bu Yargıç Adı zaten kullanımda.';
              }
            }
          }
        }
        break;
        
      case 'email':
        final email = HiveDatabaseService.normalizeEmail(_emailController.text);
        _formData['email'] = email;
        if (email.isNotEmpty) {
          if (!RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$').hasMatch(email)) {
            newErrors['email'] = 'Geçerli bir e-posta adresi giriniz.';
          } else if (email.length > 254) {
            newErrors['email'] = 'E-posta adresi çok uzun.';
          } else if (!_isLogin) {
            // Kayıt sırasında e-posta benzersizlik kontrolü
            final existingRegistration = HiveDatabaseService.getRegistrationByEmail(email);
            if (existingRegistration != null) {
              newErrors['email'] = 'Bu e-posta adresi zaten kayıtlı.';
            }
          }
        }
        break;
        
      case 'password':
        final password = _formData['password'] as String;
        if (password.isNotEmpty && !_isLogin) {
          // Şifre validasyonu sadece kayıt sırasında
          if (password.length < 8) {
            newErrors['password'] = 'Şifre en az 8 karakter olmalıdır.';
          } else if (password.length > 19) {
            newErrors['password'] = 'Şifre en fazla 19 karakter olabilir.';
          } else if (!RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]').hasMatch(password)) {
            newErrors['password'] = 'Şifre en az bir büyük harf, bir küçük harf, bir rakam ve bir özel karakter içermelidir.';
          }
        }
        break;
        
      case 'country':
        if (!_isLogin) {
          final country = _formData['country'] as String;
          if (country.isEmpty) {
            newErrors['country'] = 'Lütfen ülkenizi seçiniz.';
          }
        }
        break;
    }
    
    setState(() {
      _errors.remove(field);
      if (newErrors.containsKey(field)) {
        _errors[field] = newErrors[field]!;
      }
    });
  }

  bool _validateForm() {
    final newErrors = <String, String>{};
    _formData['judgeName'] = _judgeNameController.text.trim();

    if (!_isLogin) {
      // Yargıç Adı Kontrolü
      final judgeName = _formData['judgeName'] as String;
      if (judgeName.isEmpty) {
        newErrors['judgeName'] = 'Yargıç adı boş olamaz.';
      } else if (judgeName.contains(RegExp(r'\s'))) {
        newErrors['judgeName'] = 'Yargıç adı boşluk içeremez.';
      } else if (judgeName.length < 8) {
        newErrors['judgeName'] = 'Yargıç adı en az 8 karakter olmalıdır.';
      } else if (judgeName.length > 171) {
        newErrors['judgeName'] = 'Yargıç adı en fazla 171 karakter olabilir.';
      } else if (!RegExp(r'^[a-zA-ZğüşıöçĞÜŞİÖÇ]+$').hasMatch(judgeName)) {
        newErrors['judgeName'] = 'Yargıç adı sadece harf içermelidir.';
      } else {
        final existingByJudgeName =
            HiveDatabaseService.getRegistrationByJudgeName(judgeName);
        if (existingByJudgeName != null) {
          newErrors['judgeName'] = 'Bu Yargıç Adı zaten kullanımda.';
        }
      }

      // Ülke Kontrolü
      final country = _formData['country'] as String;
      if (country.isEmpty) {
        newErrors['country'] = 'Lütfen ülkenizi seçiniz.';
      }

      // Yemin Kontrolü
      if (!(_formData['oath'] as bool)) {
        newErrors['oath'] = 'Lütfen önce yemin ediniz.';
      }
    }

    // E-posta Kontrolü (kırpılmış ve küçük harf)
    final email = HiveDatabaseService.normalizeEmail(_emailController.text);
    _formData['email'] = email;
    if (email.isEmpty) {
      newErrors['email'] = 'E-posta adresi boş olamaz.';
    } else if (!RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$').hasMatch(email)) {
      newErrors['email'] = 'Geçerli bir e-posta adresi giriniz.';
    } else if (email.length > 254) {
      newErrors['email'] = 'E-posta adresi çok uzun.';
    }

    // Şifre Kontrolü
    final password = _passwordController.text;
    _formData['password'] = password;
    if (password.isEmpty) {
      newErrors['password'] = 'Şifre boş olamaz.';
    } else if (!_isLogin) {
      // Şifre validasyonu sadece kayıt sırasında
      if (password.length < 8) {
        newErrors['password'] = 'Şifre en az 8 karakter olmalıdır.';
      } else if (password.length > 19) {
        newErrors['password'] = 'Şifre en fazla 19 karakter olabilir.';
      } else if (!RegExp(r'^(?=.*[a-z])(?=.*[A-Z])(?=.*\d)(?=.*[@$!%*?&])[A-Za-z\d@$!%*?&]').hasMatch(password)) {
        newErrors['password'] = 'Şifre en az bir büyük harf, bir küçük harf, bir rakam ve bir özel karakter içermelidir.';
      }
    }

    // E-posta Benzersizlik Kontrolü (Kayıt sırasında)
    if (!_isLogin) {
      final existingRegistration = HiveDatabaseService.getRegistrationByEmail(email);
      if (existingRegistration != null) {
        newErrors['email'] = 'Bu e-posta adresi zaten kayıtlı.';
      }
    }

    setState(() {
      _errors.clear();
      _errors.addAll(newErrors);
    });

    return newErrors.isEmpty;
  }

  void _showModernAlert({
    required String title,
    required String message,
    required IconData icon,
    required Color color,
  }) {
    final palette = SeyirPalette.of(context);
    showDialog(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          backgroundColor: palette.card,
          surfaceTintColor: palette.card,
          shape: const RoundedRectangleBorder(
            borderRadius: SeyirTokens.radiusLgAll,
          ),
          icon: Icon(icon, color: color, size: SeyirTokens.space6),
          title: Text(
            title,
            style: palette.headline(),
            textAlign: TextAlign.center,
          ),
          content: Text(
            message,
            style: palette.body(weight: FontWeight.w400),
            textAlign: TextAlign.center,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(
                'Tamam',
                style: palette.title(color: SeyirTokens.brandDeep),
              ),
            ),
          ],
        );
      },
    );
  }

  void _showModernError(String message, {String title = 'İşlem tamamlanamadı'}) {
    _showModernAlert(
      title: title,
      message: message,
      icon: FeatherIcons.alertCircle,
      color: SeyirTokens.reject,
    );
  }

  /// Günün Davası modalını gösterir
  /// Ekranı kaplayan tam ekran modal, sağ altta X ikonu ile kapatılabilir
  void _showGununDavasiModal() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TutorialCasePage(
          isAuthenticated: false,
          userEmail: null,
          onRequestLogin: () {
            if (!mounted) return;
            setState(() => _isLogin = true);
            Navigator.of(context).maybePop();
          },
        ),
      ),
    );
  }

  /// Günün Haykırışı sayfasını gösterir (Günün Davası gibi tam sayfa, sonda HAYDİ HAYKIR)
  void _showHaykiraKatilModal() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GununHaykirisiPage(
          isAuthenticated: false,
          userEmail: null,
          onRequestLogin: () {
            if (!mounted) return;
            setState(() {
              _isLogin = true;
              _pendingHaykirAfterLogin = true;
            });
            Navigator.of(context).maybePop();
          },
        ),
      ),
    );
  }

  Future<void> _handleSubmit() async {
    if (_submitting) return;
    _commitFields();
    if (!_validateForm()) return;

    _submitting = true;
    setState(() {});

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final davaProvider = Provider.of<DavaProvider>(context, listen: false);

    try {
      if (_isLogin) {
        final email = HiveDatabaseService.normalizeEmail(_emailController.text);
        final password = _passwordController.text;

        final success = await authProvider.login(email, password);
        if (!mounted) return;

        if (success) {
          await _saveRememberedCredentials();
          if (!mounted) return;

          final sessionEmail = authProvider.currentUser?.email ?? email;
          await davaProvider.loadUserData(sessionEmail);
          if (!mounted) return;

          final openHaykirAfterLogin = _pendingHaykirAfterLogin;
          _pendingHaykirAfterLogin = false;

          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              settings: const RouteSettings(name: HomePage.routeName),
              builder: (context) => HomePage(
                userEmail: sessionEmail,
                openHaykirOnStart: openHaykirAfterLogin,
              ),
            ),
          );
        } else {
          _showModernError(
            authProvider.error ?? 'E-posta veya şifre hatalı. Lütfen tekrar deneyin.',
            title: 'Giriş yapılamadı',
          );
        }
      } else {
        final registration = RegistrationModel(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          judgeName: _judgeNameController.text.trim(),
          email: HiveDatabaseService.normalizeEmail(_emailController.text),
          password: _passwordController.text,
          country: _formData['country'] as String,
          oath: _formData['oath'] as bool,
          createdAt: DateTime.now(),
          lastLoginAt: DateTime.now(),
          isEmailVerified: true,
          isActive: true,
        );

        final success = await authProvider.register(registration);
        if (!mounted) return;

        if (success) {
          final sessionEmail = authProvider.currentUser?.email ?? registration.email;
          await davaProvider.loadUserData(sessionEmail);
          if (!mounted) return;

          final openHaykirAfterRegister = _pendingHaykirAfterLogin;
          _pendingHaykirAfterLogin = false;

          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              settings: const RouteSettings(name: HomePage.routeName),
              builder: (context) => HomePage(
                userEmail: sessionEmail,
                openHaykirOnStart: openHaykirAfterRegister,
              ),
            ),
          );
        } else {
          _showModernError(
            authProvider.error ?? 'Kayıt olurken bir hata oluştu. Lütfen tekrar deneyin.',
            title: 'Kayıt olunamadı',
          );
        }
      }
    } catch (e) {
      if (!mounted) return;
      _showModernError('Bir hata oluştu. Lütfen tekrar deneyin.');
    } finally {
      _submitting = false;
      if (mounted) setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    final onBrand = palette.onSolid(SeyirTokens.brand);
    final linkColor = palette.isDark ? SeyirTokens.brand : SeyirTokens.brandDeep;
    return Scaffold(
      backgroundColor: palette.surface,
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final available = constraints.maxHeight - SeyirTokens.space4 * 2;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(SeyirTokens.space4),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: available > 0 ? available : 0,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.card,
                        borderRadius: SeyirTokens.radiusLgAll,
                        border: Border.all(color: palette.border),
                        boxShadow: palette.cardShadow,
                      ),
                      child: Column(
                        children: [
                          _buildHeader(onBrand),
                          Padding(
                            padding: const EdgeInsets.all(SeyirTokens.space4),
                            child: _buildModeToggle(palette, onBrand),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: SeyirTokens.space6,
                            ),
                            child: AutofillGroup(
                              child: Column(
                                children: [
                                  if (!_isLogin) ...[
                                    _buildTextField(
                                      label: 'Yargıç Adı',
                                      icon: FeatherIcons.anchor,
                                      placeholder: '',
                                      field: 'judgeName',
                                      error: _errors['judgeName'],
                                      controller: _judgeNameController,
                                      focusNode: _judgeNameFocus,
                                      autofocus: true,
                                      textInputAction: TextInputAction.next,
                                      onSubmitted: (_) => _emailFocus.requestFocus(),
                                      onChanged: (value) =>
                                          _handleInputChange('judgeName', value),
                                      inputFormatters: [
                                        FilteringTextInputFormatter.allow(
                                          RegExp(r'[a-zA-ZğüşıöçĞÜŞİÖÇ]'),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: SeyirTokens.space4),
                                  ],
                                  _buildTextField(
                                    key: const Key('login-email'),
                                    label: 'E-posta',
                                    icon: FeatherIcons.mail,
                                    placeholder: '',
                                    field: 'email',
                                    error: _errors['email'],
                                    controller: _emailController,
                                    focusNode: _emailFocus,
                                    autofocus: _isLogin,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    autofillHints: const [AutofillHints.email],
                                    onSubmitted: (_) => _passwordFocus.requestFocus(),
                                    onChanged: (value) =>
                                        _handleInputChange('email', value),
                                  ),
                                  const SizedBox(height: SeyirTokens.space4),
                                  _buildTextField(
                                    key: const Key('login-password'),
                                    label: 'Şifre',
                                    icon: FeatherIcons.lock,
                                    placeholder: '',
                                    field: 'password',
                                    error: _errors['password'],
                                    controller: _passwordController,
                                    focusNode: _passwordFocus,
                                    obscureText: !_showPassword,
                                    textInputAction: TextInputAction.done,
                                    autofillHints: _isLogin
                                        ? const [AutofillHints.password]
                                        : const [AutofillHints.newPassword],
                                    onSubmitted: (_) => _handleSubmit(),
                                    onChanged: (value) =>
                                        _handleInputChange('password', value),
                                    suffixIcon: IconButton(
                                      tooltip: _showPassword
                                          ? 'Şifreyi gizle'
                                          : 'Şifreyi göster',
                                      constraints: const BoxConstraints(
                                        minWidth: SeyirTokens.tapTarget,
                                        minHeight: SeyirTokens.tapTarget,
                                      ),
                                      style: IconButton.styleFrom(
                                        minimumSize: const Size(
                                          SeyirTokens.tapTarget,
                                          SeyirTokens.tapTarget,
                                        ),
                                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                      ),
                                      icon: Icon(
                                        _showPassword
                                            ? FeatherIcons.eyeOff
                                            : FeatherIcons.eye,
                                        size: SeyirTokens.space6,
                                        color: palette.textSecondary,
                                      ),
                                      onPressed: () => setState(
                                        () => _showPassword = !_showPassword,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: SeyirTokens.space4),
                                  if (_isLogin) ...[
                                    Row(
                                      children: [
                                        Checkbox(
                                          value: _rememberMe,
                                          onChanged: (value) {
                                            setState(() {
                                              _rememberMe = value ?? false;
                                            });
                                          },
                                          activeColor: SeyirTokens.brand,
                                          checkColor: onBrand,
                                          materialTapTargetSize:
                                              MaterialTapTargetSize.padded,
                                        ),
                                        GestureDetector(
                                          onTap: () {
                                            setState(() {
                                              _rememberMe = !_rememberMe;
                                            });
                                          },
                                          child: Text(
                                            'Beni anımsa',
                                            style: palette.body(
                                              color: palette.textSecondary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: SeyirTokens.space2),
                                  ],
                                  if (!_isLogin) ...[
                                    _buildCountryField(palette, linkColor),
                                    _buildOath(palette, linkColor),
                                    if (_errors['oath'] != null)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          top: SeyirTokens.space1,
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(
                                              FeatherIcons.alertCircle,
                                              size: SeyirTokens.typeBody,
                                              color: SeyirTokens.reject,
                                            ),
                                            const SizedBox(width: SeyirTokens.space1),
                                            Expanded(
                                              child: Text(
                                                _errors['oath']!,
                                                style: palette.body(
                                                  color: SeyirTokens.reject,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    const SizedBox(height: SeyirTokens.space6),
                                  ],
                                  Consumer<AuthProvider>(
                                    builder: (context, authProvider, _) {
                                      final busy =
                                          _submitting || authProvider.isLoading;
                                      return SizedBox(
                                        width: double.infinity,
                                        height: SeyirTokens.tapTarget,
                                        child: ElevatedButton(
                                          key: const Key('login-submit'),
                                          onPressed: busy ? null : _handleSubmit,
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: SeyirTokens.brand,
                                            foregroundColor: onBrand,
                                            disabledBackgroundColor: SeyirTokens
                                                .brand
                                                .withValues(alpha: 0.5),
                                            disabledForegroundColor: onBrand,
                                            minimumSize: const Size(
                                              double.infinity,
                                              SeyirTokens.tapTarget,
                                            ),
                                            elevation: 0,
                                            shape: const RoundedRectangleBorder(
                                              borderRadius: SeyirTokens.radiusMdAll,
                                            ),
                                            textStyle: const TextStyle(
                                              fontSize: SeyirTokens.typeTitle,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          child: busy
                                              ? SizedBox(
                                                  width: SeyirTokens.space6,
                                                  height: SeyirTokens.space6,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                    color: onBrand,
                                                  ),
                                                )
                                              : Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Image.asset(
                                                      'lib/icons/00_giris_mini_gavel.png',
                                                      width: SeyirTokens.space4,
                                                      height: SeyirTokens.space4,
                                                      fit: BoxFit.contain,
                                                    ),
                                                    const SizedBox(
                                                      width: SeyirTokens.space2,
                                                    ),
                                                    Flexible(
                                                      child: Text(
                                                        _isLogin
                                                            ? 'Giriş yap'
                                                            : 'Kaydol',
                                                        maxLines: 1,
                                                        overflow:
                                                            TextOverflow.ellipsis,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                        ),
                                      );
                                    },
                                  ),
                                  if (_isLogin)
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: SeyirTokens.space4,
                                      ),
                                      child: TextButton(
                                        onPressed: () {
                                          Navigator.of(context).push(
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  ForgotPasswordPage(
                                                initialEmail:
                                                    _emailController.text.trim(),
                                              ),
                                            ),
                                          );
                                        },
                                        style: TextButton.styleFrom(
                                          minimumSize: const Size(
                                            SeyirTokens.tapTarget,
                                            SeyirTokens.tapTarget,
                                          ),
                                          foregroundColor: linkColor,
                                        ),
                                        child: Text(
                                          'Şifreni mi unuttun?',
                                          style: palette.body(color: linkColor),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                          if (_isLogin) ...[
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                SeyirTokens.space4,
                                SeyirTokens.space4,
                                SeyirTokens.space4,
                                SeyirTokens.space2,
                              ),
                              child: Column(
                                children: [
                                  _buildLinkRow(
                                    palette,
                                    icon: Icon(
                                      MdiIcons.gavel,
                                      size: SeyirTokens.typeHeadline,
                                      color: linkColor,
                                    ),
                                    title: 'Günün Davası',
                                    subtitle: 'Sessizliğin Kırılması',
                                    onTap: _showGununDavasiModal,
                                  ),
                                  const SizedBox(height: SeyirTokens.space2),
                                  _buildLinkRow(
                                    palette,
                                    icon: Image.asset(
                                      'lib/icons/00_giris_haykira_katil_icon.png',
                                      width: SeyirTokens.typeHeadline,
                                      height: SeyirTokens.typeHeadline,
                                      fit: BoxFit.contain,
                                    ),
                                    title: 'Haykıra Katıl',
                                    subtitle: 'Ses ver, tarafını seç!',
                                    onTap: _showHaykiraKatilModal,
                                  ),
                                ],
                              ),
                            ),
                          ],
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              SeyirTokens.space6,
                              SeyirTokens.space3,
                              SeyirTokens.space6,
                              SeyirTokens.space4,
                            ),
                            child: Text(
                              'Düşün; ölç ve biç. Tanrının adaletine katıl',
                              textAlign: TextAlign.center,
                              style: palette.body(
                                color: palette.textSecondary,
                                weight: FontWeight.w600,
                                fontStyle: FontStyle.italic,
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
      ),
    );
  }

  Widget _buildHeader(Color onBrand) {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        color: SeyirTokens.brand,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(SeyirTokens.radiusLg),
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: SeyirTokens.space4,
        vertical: SeyirTokens.space3,
      ),
      child: Row(
        children: [
          Image.asset(
            'lib/icons/00_giris_gavel_ust_icon.png',
            width: SeyirTokens.tapTarget,
            height: 36,
            fit: BoxFit.contain,
          ),
          const SizedBox(width: SeyirTokens.space3),
          Expanded(
            child: Text(
              'Hükmünü ver, adaleti sağla.',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: SeyirTokens.typeHeadline,
                fontWeight: FontWeight.w700,
                color: onBrand,
                height: 1.25,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModeToggle(SeyirPalette palette, Color onBrand) {
    return Container(
      decoration: BoxDecoration(
        color: palette.surfaceMuted,
        borderRadius: SeyirTokens.radiusSmAll,
      ),
      child: Row(
        children: [
          Expanded(
            child: TextButton(
              style: TextButton.styleFrom(
                backgroundColor: _isLogin ? SeyirTokens.brand : Colors.transparent,
                foregroundColor: _isLogin ? onBrand : palette.textSecondary,
                minimumSize: const Size(0, SeyirTokens.tapTarget),
                shape: const RoundedRectangleBorder(
                  borderRadius: SeyirTokens.radiusSmAll,
                ),
              ),
              onPressed: () => setState(() => _isLogin = true),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'lib/icons/00_giris_mini_gavel.png',
                    width: SeyirTokens.space4,
                    height: SeyirTokens.space4,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(width: SeyirTokens.space2),
                  Flexible(
                    child: Text(
                      'Giriş',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: SeyirTokens.typeTitle,
                        fontWeight: FontWeight.w600,
                        color: _isLogin ? onBrand : palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: TextButton(
              style: TextButton.styleFrom(
                backgroundColor: !_isLogin ? SeyirTokens.brand : Colors.transparent,
                foregroundColor: !_isLogin ? onBrand : palette.textSecondary,
                minimumSize: const Size(0, SeyirTokens.tapTarget),
                shape: const RoundedRectangleBorder(
                  borderRadius: SeyirTokens.radiusSmAll,
                ),
              ),
              onPressed: () => setState(() => _isLogin = false),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    FeatherIcons.userPlus,
                    size: SeyirTokens.space4,
                    color: !_isLogin ? onBrand : palette.textSecondary,
                  ),
                  const SizedBox(width: SeyirTokens.space2),
                  Flexible(
                    child: Text(
                      'Kaydol',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: SeyirTokens.typeTitle,
                        fontWeight: FontWeight.w600,
                        color: !_isLogin ? onBrand : palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLinkRow(
    SeyirPalette palette, {
    required Widget icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: palette.surfaceMuted,
      borderRadius: SeyirTokens.radiusSmAll,
      child: InkWell(
        onTap: onTap,
        borderRadius: SeyirTokens.radiusSmAll,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: SeyirTokens.tapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: SeyirTokens.space3,
              vertical: SeyirTokens.space2,
            ),
            child: Row(
              children: [
                icon,
                const SizedBox(width: SeyirTokens.space2),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: title, style: palette.title()),
                        TextSpan(
                          text: '  $subtitle',
                          style: palette.body(
                            color: palette.textSecondary,
                            weight: FontWeight.w400,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Icon(Icons.chevron_right, color: palette.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCountryField(SeyirPalette palette, Color linkColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(FeatherIcons.globe, size: SeyirTokens.space4, color: linkColor),
            const SizedBox(width: SeyirTokens.space1),
            Text('Ülkeniz', style: palette.title(color: linkColor)),
          ],
        ),
        const SizedBox(height: SeyirTokens.space2),
        GestureDetector(
          onTap: () => _openCountryPicker(palette),
          child: Container(
            width: double.infinity,
            constraints: const BoxConstraints(minHeight: SeyirTokens.tapTarget),
            padding: const EdgeInsets.symmetric(
              horizontal: SeyirTokens.space4,
              vertical: SeyirTokens.space3,
            ),
            decoration: BoxDecoration(
              border: Border.all(
                color: _errors['country'] != null
                    ? SeyirTokens.reject
                    : palette.border,
              ),
              borderRadius: SeyirTokens.radiusSmAll,
              color: palette.surface,
            ),
            alignment: Alignment.centerLeft,
            child: Text(
              (_formData['country'] as String?)?.isNotEmpty == true
                  ? CountryDisplayUtils.getDisplayName(
                      _formData['country'] as String,
                    )
                  : CountryDisplayUtils.kurdistanHebrew,
              style: palette.body(weight: FontWeight.w400),
            ),
          ),
        ),
        if (_errors['country'] != null)
          Padding(
            padding: const EdgeInsets.only(top: SeyirTokens.space1),
            child: Row(
              children: [
                const Icon(
                  FeatherIcons.alertCircle,
                  size: SeyirTokens.typeBody,
                  color: SeyirTokens.reject,
                ),
                const SizedBox(width: SeyirTokens.space1),
                Expanded(
                  child: Text(
                    _errors['country']!,
                    style: palette.body(color: SeyirTokens.reject),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _openCountryPicker(SeyirPalette palette) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: palette.card,
      shape: const RoundedRectangleBorder(borderRadius: SeyirTokens.sheetTop),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          left: SeyirTokens.space4,
          right: SeyirTokens.space4,
          top: SeyirTokens.space4,
          bottom: MediaQuery.viewInsetsOf(sheetContext).bottom + SeyirTokens.space4,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.public, color: SeyirTokens.sectionPeople),
              title: Text('Ülke Seç', style: palette.title()),
              trailing: const Icon(Icons.arrow_forward_ios, size: SeyirTokens.space4),
              onTap: () {
                Navigator.pop(sheetContext);
                showCountryPickerWithKurdistan(
                  context: context,
                  showPhoneCode: false,
                  onSelect: (String countryName) {
                    _handleInputChange('country', countryName);
                  },
                );
              },
            ),
            const Divider(),
            ListTile(
              leading: const Icon(Icons.flag, size: SeyirTokens.space6, color: SeyirTokens.warning),
              title: Text(
                CountryDisplayUtils.kurdistanHebrew,
                style: palette.title(),
              ),
              onTap: () {
                _handleInputChange('country', CountryDisplayUtils.kurdistanDbName);
                Navigator.pop(sheetContext);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOath(SeyirPalette palette, Color linkColor) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: _formData['oath'] as bool,
          onChanged: (value) => _handleInputChange('oath', value ?? false),
          activeColor: SeyirTokens.brand,
          checkColor: palette.onSolid(SeyirTokens.brand),
          materialTapTargetSize: MaterialTapTargetSize.padded,
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: SeyirTokens.space3),
            child: Text.rich(
              TextSpan(
                style: palette.body(
                  color: palette.textSecondary,
                  weight: FontWeight.w400,
                ),
                children: [
                  const TextSpan(text: 'Adil bir yargıç olacağıma, '),
                  TextSpan(
                    text: 'gizlilik',
                    style: TextStyle(
                      color: linkColor,
                      decoration: TextDecoration.underline,
                    ),
                    recognizer: TapGestureRecognizer()
                      ..onTap = () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: palette.card,
                          shape: const RoundedRectangleBorder(
                            borderRadius: SeyirTokens.sheetTop,
                          ),
                          builder: (context) => const PrivacyPolicyPage(),
                        );
                      },
                  ),
                  const TextSpan(text: ' ve '),
                  TextSpan(
                    text: 'koşullarınızı',
                    style: TextStyle(
                      color: linkColor,
                      decoration: TextDecoration.underline,
                    ),
                    recognizer: TapGestureRecognizer()
                      ..onTap = () {
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: palette.card,
                          shape: const RoundedRectangleBorder(
                            borderRadius: SeyirTokens.sheetTop,
                          ),
                          builder: (context) => const TermsConditionsPage(),
                        );
                      },
                  ),
                  const TextSpan(
                    text: ' kabul ettiğime dair tüm mukaddesatım üzerine yemin ederim.',
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTextField({
    Key? key,
    required String label,
    required IconData icon,
    required String placeholder,
    required String field,
    String? error,
    bool obscureText = false,
    Function(String)? onChanged,
    TextInputType? keyboardType,
    Widget? suffixIcon,
    List<TextInputFormatter>? inputFormatters,
    TextEditingController? controller,
    FocusNode? focusNode,
    TextInputAction? textInputAction,
    Iterable<String>? autofillHints,
    bool autofocus = false,
    ValueChanged<String>? onSubmitted,
  }) {
    final palette = SeyirPalette.of(context);
    final linkColor = palette.isDark ? SeyirTokens.brand : SeyirTokens.brandDeep;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: SeyirTokens.space4, color: linkColor),
            const SizedBox(width: SeyirTokens.space1),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: palette.title(color: linkColor),
              ),
            ),
          ],
        ),
        const SizedBox(height: SeyirTokens.space1),
        TextField(
          key: key,
          controller: controller,
          focusNode: focusNode,
          autofocus: autofocus,
          obscureText: obscureText,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          autofillHints: autofillHints,
          autocorrect: field == 'judgeName',
          enableSuggestions: field == 'judgeName',
          onSubmitted: onSubmitted,
          style: palette.body(weight: FontWeight.w400).copyWith(
            fontSize: SeyirTokens.typeTitle,
          ),
          inputFormatters: inputFormatters ??
              [
                FilteringTextInputFormatter.allow(RegExp(r'[\s\S]')),
              ],
          decoration: InputDecoration(
            hintText: placeholder.isNotEmpty ? placeholder : null,
            errorText: error,
            errorStyle: palette.body(color: SeyirTokens.reject),
            errorMaxLines: 3,
            suffixIcon: suffixIcon,
            filled: true,
            fillColor: palette.surface,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: SeyirTokens.space4,
              vertical: SeyirTokens.space3,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: SeyirTokens.radiusSmAll,
              borderSide: BorderSide(color: palette.border),
            ),
            focusedBorder: const OutlineInputBorder(
              borderRadius: SeyirTokens.radiusSmAll,
              borderSide: BorderSide(color: SeyirTokens.brand, width: 2),
            ),
            errorBorder: const OutlineInputBorder(
              borderRadius: SeyirTokens.radiusSmAll,
              borderSide: BorderSide(color: SeyirTokens.reject),
            ),
            focusedErrorBorder: const OutlineInputBorder(
              borderRadius: SeyirTokens.radiusSmAll,
              borderSide: BorderSide(color: SeyirTokens.reject, width: 2),
            ),
            border: OutlineInputBorder(
              borderRadius: SeyirTokens.radiusSmAll,
              borderSide: BorderSide(color: palette.border),
            ),
          ),
          onChanged: onChanged,
        ),
      ],
    );
  }

  Widget _buildPasswordStrengthIndicator(String password) {
    if (password.isEmpty) return const SizedBox.shrink();
    
    int strength = 0;
    String message = '';
    Color color = Colors.grey;
    
    if (password.length >= 8) strength++;
    if (RegExp(r'[a-z]').hasMatch(password)) strength++;
    if (RegExp(r'[A-Z]').hasMatch(password)) strength++;
    if (RegExp(r'\d').hasMatch(password)) strength++;
    if (RegExp(r'[@$!%*?&]').hasMatch(password)) strength++;
    
    switch (strength) {
      case 0:
      case 1:
        message = 'Çok Zayıf';
        color = AppTheme.errorColor;
        break;
      case 2:
        message = 'Zayıf';
        color = AppTheme.warningColor;
        break;
      case 3:
        message = 'Orta';
        color = AppTheme.primaryColor;
        break;
      case 4:
        message = 'Güçlü';
        color = AppTheme.successColor;
        break;
      case 5:
        message = 'Çok Güçlü';
        color = AppTheme.successColor;
        break;
    }
    
    return Container(
      margin: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 4,
                decoration: BoxDecoration(
                  color: AppTheme.primaryUltraLight,
                  borderRadius: BorderRadius.circular(2),
                ),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: strength / 5,
                  child: Container(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                message,
                style: TextStyle(
                  fontSize: 12,
                  color: color,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCharacterCounter(String text, int maxLength) {
    if (maxLength == 0) return const SizedBox.shrink();
    
    return Container(
      margin: const EdgeInsets.only(top: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Text(
            '${text.length}/$maxLength',
            style: TextStyle(
              fontSize: 12,
              color: text.length > maxLength ? AppTheme.errorColor : AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}