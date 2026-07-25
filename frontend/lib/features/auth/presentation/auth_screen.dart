import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:game_catch/core/theme.dart';
import 'package:game_catch/core/supabase_config.dart';
import 'package:game_catch/core/localization.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _otpController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _isOtpSent = false;
  bool _usePasswordMode = false;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // 1. Send OTP code to user email
  Future<void> _sendOtpCode() async {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _errorMessage = AppLanguage.currentLanguage.value == 'ru'
            ? 'Введите корректный E-mail адрес'
            : 'Enter a valid email address';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await SupabaseConfig.client.auth.signInWithOtp(
        email: email,
        emailRedirectTo: 'gamecatch://login-callback',
      );

      if (mounted) {
        setState(() {
          _isOtpSent = true;
          _isLoading = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              AppLanguage.currentLanguage.value == 'ru'
                  ? 'Код подтверждения отправлен на $email'
                  : 'Verification code sent to $email',
            ),
            backgroundColor: AppColors.accent,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e is AuthException ? e.message : e.toString();
        });
      }
    }
  }

  // 2. Verify OTP code entered by user
  Future<void> _verifyOtpCode() async {
    final email = _emailController.text.trim();
    final otpToken = _otpController.text.trim();

    if (otpToken.length < 6) {
      setState(() {
        _errorMessage = AppLanguage.currentLanguage.value == 'ru'
            ? 'Введите 6-значный код из письма'
            : 'Enter 6-digit code from email';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      try {
        final response = await SupabaseConfig.client.auth.verifyOTP(
          email: email,
          token: otpToken,
          type: OtpType.email,
        );
        if (response.session != null) return;
      } catch (_) {
        await SupabaseConfig.client.auth.verifyOTP(
          email: email,
          token: otpToken,
          type: OtpType.signup,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e is AuthException ? e.message : e.toString();
        });
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  // 3. Sign in or Sign up with Password
  Future<void> _signInWithPassword() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text.trim();

    if (email.isEmpty || password.length < 6) {
      setState(() {
        _errorMessage = AppLanguage.currentLanguage.value == 'ru'
            ? 'Введите E-mail и пароль (мин. 6 символов)'
            : 'Enter Email and password (min 6 chars)';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // Try to sign in first (for existing users)
      await SupabaseConfig.client.auth.signInWithPassword(
        email: email,
        password: password,
      );
    } catch (e) {
      // If sign in fails, try sign up
      try {
        final res = await SupabaseConfig.client.auth.signUp(
          email: email,
          password: password,
        );

        if (mounted) {
          // If user exists already (identities is empty), signUp won't create a new user or send OTP code
          final user = res.user;
          if (user != null && (user.identities == null || user.identities!.isEmpty)) {
            setState(() {
              _errorMessage = AppLanguage.currentLanguage.value == 'ru'
                  ? 'Пользователь уже зарегистрирован через OTP. Войдите по коду или воспользуйтесь Google.'
                  : 'User already registered via OTP. Please sign in via code or Google.';
            });
          } else if (res.session == null) {
            // Confirmation code sent to email for new user
            setState(() {
              _isOtpSent = true;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  AppLanguage.currentLanguage.value == 'ru'
                      ? 'Код подтверждения регистрации отправлен на $email'
                      : 'Registration verification code sent to $email',
                ),
                backgroundColor: AppColors.accent,
              ),
            );
          }
        }
      } catch (signupError) {
        if (mounted) {
          setState(() {
            _errorMessage = signupError is AuthException ? signupError.message : signupError.toString();
          });
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // 4. Sign in via Google OAuth
  Future<void> _signInWithGoogle() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      await SupabaseConfig.client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: 'gamecatch://login-callback',
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = e is AuthException ? e.message : e.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRu = AppLanguage.currentLanguage.value == 'ru';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Game Logo Icon & Title
                Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const LinearGradient(
                      colors: [AppColors.accent, Colors.cyanAccent],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.accent.withOpacity(0.4),
                        blurRadius: 20,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.pets,
                      size: 48,
                      color: Colors.black,
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                Text(
                  'CATCH ALL',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    fontFamily: 'monospace',
                    letterSpacing: 3,
                    foreground: Paint()
                      ..shader = const LinearGradient(
                        colors: [Colors.white, AppColors.accent],
                      ).createShader(const Rect.fromLTWH(0.0, 0.0, 200.0, 70.0)),
                  ),
                ),
                const SizedBox(height: 8),

                Text(
                  isRu ? 'Исследуй мир и собирай питомцев' : 'Explore the world and catch pets',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 40),

                // Error alert message if any
                if (_errorMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.redAccent.withOpacity(0.4)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline, color: Colors.redAccent, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _errorMessage!,
                            style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                ],

                // Form Container
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: AppColors.accent.withOpacity(0.2),
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 15,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                setState(() {
                                  _usePasswordMode = false;
                                  _isOtpSent = false;
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                      color: !_usePasswordMode ? AppColors.accent : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  isRu ? 'По коду OTP' : 'OTP Code',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: !_usePasswordMode ? AppColors.accent : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                setState(() {
                                  _usePasswordMode = true;
                                  _isOtpSent = false;
                                });
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                      color: _usePasswordMode ? AppColors.accent : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  isRu ? 'По паролю' : 'Password',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    color: _usePasswordMode ? AppColors.accent : AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      Text(
                        _isOtpSent
                            ? (isRu ? 'Ввод кода подтверждения' : 'Enter Verification Code')
                            : (_usePasswordMode
                                ? (isRu ? 'Вход / Регистрация по паролю' : 'Sign In / Register by Password')
                                : (isRu ? 'Вход / Регистрация по коду' : 'Sign In / Register by Code')),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _isOtpSent
                            ? (isRu
                                ? 'Код отправлен на ${_emailController.text}'
                                : 'Code sent to ${_emailController.text}')
                            : (_usePasswordMode
                                ? (isRu
                                    ? 'Введите ваш E-mail и пароль'
                                    : 'Enter your Email and password')
                                : (isRu
                                    ? 'Укажите E-mail для получения 6-значного кода'
                                    : 'Enter email to receive a 6-digit code')),
                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                      ),
                      const SizedBox(height: 16),

                      if (!_isOtpSent) ...[
                        // Email input field
                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                          decoration: InputDecoration(
                            hintText: 'yourname@email.com',
                            hintStyle: TextStyle(color: AppColors.textSecondary.withOpacity(0.5)),
                            labelText: 'E-mail',
                            labelStyle: const TextStyle(color: AppColors.accent),
                            prefixIcon: const Icon(Icons.email_outlined, color: AppColors.accent),
                            filled: true,
                            fillColor: AppColors.background,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        
                        if (_usePasswordMode) ...[
                          const SizedBox(height: 12),
                          // Password input field
                          TextField(
                            controller: _passwordController,
                            obscureText: true,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            decoration: InputDecoration(
                              hintText: '••••••••',
                              hintStyle: TextStyle(color: AppColors.textSecondary.withOpacity(0.5)),
                              labelText: isRu ? 'Пароль' : 'Password',
                              labelStyle: const TextStyle(color: AppColors.accent),
                              prefixIcon: const Icon(Icons.lock_outline, color: AppColors.accent),
                              filled: true,
                              fillColor: AppColors.background,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(16),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ],

                        const SizedBox(height: 20),

                        // Action Button
                        ElevatedButton(
                          onPressed: _isLoading
                              ? null
                              : (_usePasswordMode ? _signInWithPassword : _sendOtpCode),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accent,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 4,
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.black),
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _usePasswordMode
                                          ? (isRu ? 'ВОЙТИ / ЗАРЕГИСТРИРОВАТЬСЯ' : 'SIGN IN / REGISTER')
                                          : (isRu ? 'ПОЛУЧИТЬ КОД' : 'GET CODE'),
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    const Icon(Icons.arrow_forward_rounded, size: 18),
                                  ],
                                ),
                        ),
                      ] else ...[
                        // OTP Code input field
                        TextField(
                          controller: _otpController,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 8,
                            fontFamily: 'monospace',
                          ),
                          decoration: InputDecoration(
                            hintText: '123456',
                            hintStyle: TextStyle(
                              color: AppColors.textSecondary.withOpacity(0.3),
                              letterSpacing: 8,
                            ),
                            filled: true,
                            fillColor: AppColors.background,
                            counterText: '',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(16),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Action Button: Confirm Code
                        ElevatedButton(
                          onPressed: _isLoading ? null : _verifyOtpCode,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accent,
                            foregroundColor: Colors.black,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation<Color>(Colors.black),
                                  ),
                                )
                              : Text(
                                  isRu ? 'ПОДТВЕРДИТЬ И ВОЙТИ' : 'VERIFY & SIGN IN',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                        ),

                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _isOtpSent = false;
                              _otpController.clear();
                            });
                          },
                          child: Text(
                            isRu ? 'Изменить E-mail' : 'Change E-mail',
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 28),

                // Divider: OR
                Row(
                  children: [
                    Expanded(child: Divider(color: AppColors.textSecondary.withOpacity(0.2))),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Text(
                        isRu ? 'ИЛИ' : 'OR',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Expanded(child: Divider(color: AppColors.textSecondary.withOpacity(0.2))),
                  ],
                ),
                const SizedBox(height: 24),

                // Google OAuth Button
                OutlinedButton(
                  onPressed: _isLoading ? null : _signInWithGoogle,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: BorderSide(color: Colors.white.withOpacity(0.2)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    backgroundColor: AppColors.surface,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.g_mobiledata_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        isRu ? 'Войти через Google' : 'Sign in with Google',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
