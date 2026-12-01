// lib/screens/forgot_password_page.dart
// Şifremi unuttum. Firebase Auth geçilene kadar sıfırlama bağlantısı gönderilmez.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../theme/seyir_tokens.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, this.initialEmail});

  /// Girişte yazılan adres. Alan boş görünmesin diye doldurulur.
  final String? initialEmail;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final TextEditingController _emailController = TextEditingController();
  String? _errorText;
  String? _resultMessage;
  bool _resultOk = false;
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialEmail?.trim() ?? '';
    if (initial.isNotEmpty) {
      _emailController.text = initial;
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    if (!AuthProvider.isValidEmail(email)) {
      setState(() {
        _errorText = 'Geçerli bir e-posta adresi giriniz.';
        _resultMessage = null;
        _resultOk = false;
      });
      return;
    }

    final AuthProvider? auth = _auth();
    if (auth == null) {
      setState(() {
        _errorText = null;
        _resultOk = false;
        _resultMessage = AuthProvider.passwordResetUnavailableMessage;
      });
      return;
    }

    setState(() {
      _sending = true;
      _errorText = null;
      _resultMessage = null;
    });

    final error = await auth.sendPasswordResetEmail(email);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _resultOk = error == null;
      _resultMessage = error ??
          'Şifre sıfırlama bağlantısı e-posta adresinize gönderildi.';
    });
  }

  AuthProvider? _auth() {
    try {
      return Provider.of<AuthProvider>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = SeyirPalette.of(context);
    final onBrand = palette.onSolid(SeyirTokens.brand);
    final info = _resultMessage == AuthProvider.passwordResetUnavailableMessage;
    return Scaffold(
      backgroundColor: palette.surface,
      appBar: AppBar(
        title: Text('Şifremi Unuttum', style: palette.display()),
        backgroundColor: palette.surface,
        foregroundColor: palette.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(SeyirTokens.space4),
            child: Container(
              constraints: const BoxConstraints(maxWidth: 400),
              padding: const EdgeInsets.all(SeyirTokens.space6),
              decoration: BoxDecoration(
                color: palette.card,
                borderRadius: SeyirTokens.radiusLgAll,
                border: Border.all(color: palette.border),
                boxShadow: palette.cardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Şifre Sıfırlama',
                    style: palette.display(color: SeyirTokens.brandDeep),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: SeyirTokens.space4),
                  Text(
                    'Şifre sıfırlama henüz kullanılamıyor. Giriş yerel hesapla yapıldığı için e-posta bağlantısı gönderilmiyor.',
                    style: palette.body(
                      weight: FontWeight.w400,
                      color: palette.textPrimary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: SeyirTokens.space6),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    enabled: !_sending,
                    onSubmitted: (_) => _submit(),
                    style: palette.body(weight: FontWeight.w400).copyWith(
                      fontSize: SeyirTokens.typeTitle,
                    ),
                    decoration: InputDecoration(
                      labelText: 'E-posta',
                      hintText: 'ornek@email.com',
                      labelStyle: palette.body(color: palette.textSecondary),
                      hintStyle: palette.body(
                        weight: FontWeight.w400,
                        color: palette.textMuted,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: SeyirTokens.radiusSmAll,
                        borderSide: BorderSide(color: palette.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: SeyirTokens.radiusSmAll,
                        borderSide: BorderSide(color: palette.border),
                      ),
                      focusedBorder: const OutlineInputBorder(
                        borderRadius: SeyirTokens.radiusSmAll,
                        borderSide: BorderSide(color: SeyirTokens.brand, width: 2),
                      ),
                      errorText: _errorText,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: SeyirTokens.space4,
                        vertical: SeyirTokens.space3,
                      ),
                    ),
                  ),
                  const SizedBox(height: SeyirTokens.space6),
                  SizedBox(
                    width: double.infinity,
                    height: SeyirTokens.tapTarget,
                    child: ElevatedButton(
                      onPressed: _sending ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: SeyirTokens.brand,
                        foregroundColor: onBrand,
                        disabledBackgroundColor:
                            SeyirTokens.brand.withValues(alpha: 0.6),
                        disabledForegroundColor: onBrand,
                        minimumSize: const Size(
                          double.infinity,
                          SeyirTokens.tapTarget,
                        ),
                        padding: const EdgeInsets.symmetric(
                          vertical: SeyirTokens.space3,
                        ),
                        shape: const RoundedRectangleBorder(
                          borderRadius: SeyirTokens.radiusSmAll,
                        ),
                      ),
                      child: _sending
                          ? SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: onBrand,
                              ),
                            )
                          : Text(
                              'Şifre sıfırla',
                              style: TextStyle(
                                fontSize: SeyirTokens.typeTitle,
                                color: onBrand,
                              ),
                            ),
                    ),
                  ),
                  if (_resultMessage != null) ...[
                    const SizedBox(height: SeyirTokens.space4),
                    Container(
                      padding: const EdgeInsets.all(SeyirTokens.space3),
                      decoration: BoxDecoration(
                        color: info
                            ? palette.surfaceMuted
                            : _resultOk
                                ? palette.brandSoft
                                : SeyirTokens.reject.withValues(
                                    alpha: palette.isDark ? 0.22 : 0.10,
                                  ),
                        borderRadius: SeyirTokens.radiusSmAll,
                        border: Border.all(
                          color: info
                              ? palette.border
                              : _resultOk
                                  ? SeyirTokens.brand
                                  : SeyirTokens.reject,
                        ),
                      ),
                      child: Text(
                        _resultMessage!,
                        style: palette.body(
                          weight: FontWeight.w400,
                          color: info
                              ? palette.textPrimary
                              : _resultOk
                                  ? SeyirTokens.brandDeep
                                  : SeyirTokens.reject,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
