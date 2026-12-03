import 'dart:math' as math;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/api_client.dart';
import '../../core/app_theme.dart';
import '../../core/widgets.dart';

String? _normalizeOtpPhoneNumber(String input) {
  return RegExp(r'^[6-9][0-9]{9}$').hasMatch(input) ? '+91$input' : null;
}

class _IndianOtpPhoneFormatter extends TextInputFormatter {
  static final _validInput = RegExp(r'^\d{0,10}$');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) =>
      _validInput.hasMatch(newValue.text) ? newValue : oldValue;
}

const _loginHindiTranslations = <String, String>{
  'Welcome back': 'वापसी पर स्वागत है',
  'Sign in to your assigned healthcare workspace.':
      'अपने निर्धारित स्वास्थ्य सेवा कार्यक्षेत्र में साइन इन करें।',
  'Mobile number': 'मोबाइल नंबर',
  'Password': 'पासवर्ड',
  'Enter your password.': 'अपना पासवर्ड दर्ज करें।',
  'Forgot password?': 'पासवर्ड भूल गए?',
  'Verification code': 'सत्यापन कोड',
  'Verification code for': 'इस नंबर के लिए सत्यापन कोड',
  'Enter the 6-digit verification code.': '6 अंकों का सत्यापन कोड दर्ज करें।',
  'If your account supports phone-code sign-in, a code may arrive; SMS delivery is not confirmed.':
      'यदि आपका खाता फोन कोड साइन-इन का समर्थन करता है, तो कोड आ सकता है; SMS डिलीवरी की पुष्टि नहीं हुई है।',
  'Enter a valid 10-digit Indian mobile number.':
      'मान्य 10 अंकों का भारतीय मोबाइल नंबर दर्ज करें।',
  'Enter 10 digits starting with 6–9.':
      '6–9 से शुरू होने वाले 10 अंक दर्ज करें।',
  'Enter a valid 10–15 digit mobile number.':
      'मान्य 10–15 अंकों का मोबाइल नंबर दर्ज करें।',
  'Sign-in could not be completed. Please retry.':
      'साइन इन पूरा नहीं हो सका। कृपया फिर से कोशिश करें।',
  'The verification request could not be completed. Please retry.':
      'सत्यापन अनुरोध पूरा नहीं हो सका। कृपया फिर से कोशिश करें।',
  'Code verification could not be completed. Please retry.':
      'कोड सत्यापन पूरा नहीं हो सका। कृपया फिर से कोशिश करें।',
  'Sign in': 'साइन इन करें',
  'Verify code': 'कोड सत्यापित करें',
  'Send OTP': 'OTP भेजें',
  'Resend code': 'कोड फिर से भेजें',
  'Use password instead': 'इसके बजाय पासवर्ड इस्तेमाल करें',
  'Sign in with phone OTP': 'फोन OTP से साइन इन करें',
  'Your role and permissions are assigned by the backend. Public role selection and demo sign-in are disabled.':
      'आपकी भूमिका और अनुमतियाँ बैकएंड द्वारा निर्धारित की जाती हैं। सार्वजनिक भूमिका चयन और डेमो साइन इन बंद हैं।',
  'Have an activation token? Activate account':
      'क्या आपके पास सक्रियण टोकन है? खाता सक्रिय करें',
  'Invalid phone number or password.': 'फोन नंबर या पासवर्ड गलत है।',
  'Your account is inactive. Contact an administrator.':
      'आपका खाता निष्क्रिय है। व्यवस्थापक से संपर्क करें।',
  'Complete account activation before signing in.':
      'साइन इन करने से पहले खाता सक्रिय करें।',
  'This account cannot sign in. Contact an administrator.':
      'यह खाता साइन इन नहीं कर सकता। व्यवस्थापक से संपर्क करें।',
  'Too many requests. Wait a little and try again.':
      'बहुत अधिक अनुरोध किए गए। थोड़ी देर प्रतीक्षा करके फिर कोशिश करें।',
  'Too many sign-in attempts. Wait a few minutes before trying again.':
      'बहुत अधिक साइन-इन प्रयास हुए। फिर कोशिश करने से पहले कुछ मिनट प्रतीक्षा करें।',
  'Too many OTP requests. Try again later.':
      'बहुत अधिक OTP अनुरोध हुए। बाद में फिर कोशिश करें।',
  'Too many verification attempts. Request a new code.':
      'बहुत अधिक सत्यापन प्रयास हुए। नया कोड माँगें।',
  'The SMS provider rejected authentication. No code was sent. Contact support before trying again.':
      'SMS सेवा ने प्रमाणीकरण अस्वीकार किया। कोई कोड नहीं भेजा गया। फिर कोशिश करने से पहले सहायता से संपर्क करें।',
  'The authentication service is temporarily unavailable. Try again shortly.':
      'प्रमाणीकरण सेवा अभी उपलब्ध नहीं है। थोड़ी देर बाद फिर कोशिश करें।',
  'Some submitted information is invalid. Check the form and retry.':
      'दी गई कुछ जानकारी मान्य नहीं है। फ़ॉर्म जाँचकर फिर कोशिश करें।',
};

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key, this.apiClient});

  final ApiClient? apiClient;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  ApiClient get _apiClient => widget.apiClient ?? ApiClient.instance;

  // Render the welcome screen immediately. A stored session may still redirect
  // to /home after secure storage has been restored.
  @override
  void initState() {
    super.initState();
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      await _apiClient.restoreSession();
      if (!_apiClient.hasStoredSession) {
        return;
      }
      try {
        final profile = await _apiClient.get('/users/me');
        if (profile.isNotEmpty && mounted) {
          Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
          return;
        }
      } on ApiException catch (error) {
        if (error.statusCode == 401 || error.statusCode == 403) {
          await _apiClient.clearSession();
        } else {
          debugPrint(
            'Saved session could not be validated; sign-in remains available.',
          );
        }
      }
    } on ApiException {
      debugPrint(
        'Saved session could not be restored; sign-in remains available.',
      );
    } catch (_) {
      debugPrint(
        'Saved session could not be restored; sign-in remains available.',
      );
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.canvas,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: math.max(0, constraints.maxHeight - 40).toDouble(),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Card(
                      margin: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Center(
                              child: ChikitshaaLogo(
                                key: ValueKey('chikitshaa-logo'),
                                width: 132,
                                height: 48,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              'Welcome to Chikitshaa',
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(
                                    color: AppColors.navy,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Sign in with the account created for you by the platform administrator or ASHA worker.',
                              style: TextStyle(
                                color: AppColors.muted,
                                height: 1.45,
                              ),
                            ),
                            const SizedBox(height: 22),
                            SizedBox(
                              height: 48,
                              child: ElevatedButton(
                                onPressed: () =>
                                    Navigator.pushNamed(context, '/login'),
                                child: const Text('Sign in'),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.apiClient});

  final ApiClient? apiClient;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  ApiClient get _apiClient => widget.apiClient ?? ApiClient.instance;

  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _smsCode = TextEditingController();
  Timer? _resendTimer;
  bool _busy = false;
  bool _obscure = true;
  final bool _otpMode = false;
  bool _codeSent = false;
  bool _hindi = false;
  int _resendSeconds = 0;
  String? _error;
  String? _otpNotice;

  String _text(String english) =>
      _hindi ? _loginHindiTranslations[english] ?? english : english;

  String _localizedError(String message) {
    if (!_hindi) return message;

    final cooldown = RegExp(
      r'^Please wait (\d+) seconds before requesting another code\.$',
    ).firstMatch(message);
    if (cooldown != null) {
      return '${cooldown.group(1)} सेकंड बाद ही अगला कोड माँगें।';
    }

    final rateLimit = RegExp(
      r'^Too many OTP requests; try again in (\d+) seconds\.$',
    ).firstMatch(message);
    if (rateLimit != null) {
      return '${rateLimit.group(1)} सेकंड बाद फिर कोशिश करें।';
    }

    final verificationLimit = RegExp(
      r'^Too many verification attempts; request a new code in (\d+) seconds\.$',
    ).firstMatch(message);
    if (verificationLimit != null) {
      return '${verificationLimit.group(1)} सेकंड बाद नया कोड माँगें।';
    }

    return _text(message);
  }

  @override
  void initState() {
    super.initState();
    if (!_apiClient.validateConfiguration()) {
      _error = _apiClient.configuration.errorMessage;
    }
  }

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phone.dispose();
    _password.dispose();
    _smsCode.dispose();
    super.dispose();
  }

  String? _validatePhone(String? value) {
    if (_otpMode) {
      return _normalizeOtpPhoneNumber(value ?? '') == null
          ? _text('Enter a valid 10-digit Indian mobile number.')
          : null;
    }
    return !RegExp(r'^[6-9][0-9]{9}$').hasMatch((value ?? '').trim())
        ? _text('Enter a valid 10-digit Indian mobile number.')
        : null;
  }

  void _onPhoneChanged(String value) {
    if (_codeSent) {
      _resendTimer?.cancel();
      _smsCode.clear();
    }
    setState(() {
      _codeSent = false;
      _resendSeconds = 0;
      _otpNotice = null;
      _error = null;
    });
  }

  Future<void> _login() async {
    if (_busy) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await _apiClient.login(_phone.text.trim(), _password.text);
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
            () => _error = 'Sign-in could not be completed. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendOtp() async {
    if (_busy) return;
    final phoneNumber = _normalizeOtpPhoneNumber(_phone.text);
    if (phoneNumber == null) {
      setState(() {
        _error = _text('Enter a valid 10-digit Indian mobile number.');
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _otpNotice = null;
    });
    try {
      await _apiClient.requestOtp(phoneNumber);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _otpNotice = 'If your account supports phone-code sign-in, a code may '
            'arrive; SMS delivery is not confirmed.';
      });
      _startResendCountdown();
    } on ApiException catch (error) {
      if (mounted) {
        if (error.statusCode == 502) {
          _resendTimer?.cancel();
          _smsCode.clear();
          setState(() {
            _codeSent = false;
            _resendSeconds = 0;
            _otpNotice = null;
            _error = error.message;
          });
        } else {
          setState(() => _error = error.message);
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'The verification request could not be completed. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyOtp() async {
    if (_busy) return;
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final phoneNumber = _normalizeOtpPhoneNumber(_phone.text);
      if (phoneNumber == null) return;
      await _apiClient.verifyOtp(
        phoneNumber,
        _smsCode.text.trim(),
      );
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() =>
            _error = 'Code verification could not be completed. Please retry.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startResendCountdown() {
    _resendTimer?.cancel();
    setState(() => _resendSeconds = 60);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
      } else if (_resendSeconds <= 1) {
        timer.cancel();
        setState(() => _resendSeconds = 0);
      } else {
        setState(() => _resendSeconds--);
      }
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.canvas,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              return SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: 420,
                      minHeight:
                          math.max(0.0, constraints.maxHeight - 48).toDouble(),
                    ),
                    child: Center(
                      child: Card(
                        margin: EdgeInsets.zero,
                        color: AppColors.surface,
                        elevation: 1,
                        shadowColor: const Color(0x140D2438),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                          side: const BorderSide(color: AppColors.border),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Center(
                                child: ChikitshaaLogo(width: 140, height: 40),
                              ),
                              const SizedBox(height: 20),
                              _loginForm(),
                            ],
                          ),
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

  Widget _loginForm() => Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _text('Welcome back'),
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: AppColors.navy,
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _hindi = !_hindi),
                  child: Text(_hindi ? 'English' : 'हिन्दी'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              _text('Sign in to your assigned healthcare workspace.'),
              style: const TextStyle(color: AppColors.muted, height: 1.45),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('login-mobile-number'),
              controller: _phone,
              enabled: !_busy,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: _otpMode
                  ? [_IndianOtpPhoneFormatter()]
                  : tenDigitMobileInputFormatters(),
              onChanged: _onPhoneChanged,
              decoration: InputDecoration(
                labelText: _text('Mobile number'),
                prefixIcon: const Icon(Icons.phone_outlined),
                prefixText: _otpMode ? '+91 ' : null,
              ),
              validator: _validatePhone,
            ),
            if (!_otpMode) ...[
              const SizedBox(height: 8),
              TextFormField(
                controller: _password,
                enabled: !_busy,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) {
                  if (!_busy) _login();
                },
                decoration: InputDecoration(
                  labelText: _text('Password'),
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? 'Show password' : 'Hide password',
                    onPressed: () => setState(() => _obscure = !_obscure),
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                  ),
                ),
                validator: (value) => (value ?? '').isEmpty
                    ? _text('Enter your password.')
                    : null,
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () =>
                      Navigator.pushNamed(context, '/forgot-password'),
                  child: Text(_text('Forgot password?')),
                ),
              ),
            ],
            if (_otpMode && _codeSent) ...[
              const SizedBox(height: 8),
              TextFormField(
                controller: _smsCode,
                enabled: !_busy,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                maxLength: 6,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                decoration: InputDecoration(
                  labelText: _text('Verification code'),
                  prefixIcon: const Icon(Icons.password_outlined),
                  helperText:
                      '${_text('Verification code for')} +91${_phone.text.trim()}',
                ),
                validator: (value) => (value ?? '').trim().length == 6
                    ? null
                    : _text('Enter the 6-digit verification code.'),
              ),
            ],
            if (_error != null) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEEEE),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(Icons.error_outline, color: AppColors.danger),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _localizedError(_error!),
                        style: const TextStyle(color: AppColors.danger),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
            if (_otpNotice != null) ...[
              Text(
                _text(_otpNotice!),
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
              const SizedBox(height: 8),
            ],
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                key: const ValueKey('login-submit'),
                onPressed: _busy ||
                        (!_otpMode && _phone.text.trim().length != 10) ||
                        (_otpMode &&
                            (!_codeSent &&
                                _normalizeOtpPhoneNumber(_phone.text) == null))
                    ? null
                    : _otpMode
                        ? (_codeSent ? _verifyOtp : _sendOtp)
                        : _login,
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_text(
                        _otpMode
                            ? _codeSent
                                ? 'Verify code'
                                : 'Send OTP'
                            : 'Sign in',
                      )),
              ),
            ),
            if (_otpMode && _codeSent) ...[
              TextButton(
                onPressed: _busy || _resendSeconds > 0 ? null : _sendOtp,
                child: Text(_resendSeconds > 0
                    ? '${_text('Resend code')} ($_resendSeconds)'
                    : _text('Resend code')),
              ),
            ],
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.mutedSurface,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.admin_panel_settings_outlined,
                    color: AppColors.muted,
                    size: 17,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Your role and permissions are managed by the platform.',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                padding: const EdgeInsets.symmetric(vertical: 8),
              ),
              onPressed: () => Navigator.pushNamed(context, '/register'),
              child: const Text(
                'Have an activation token? Activate account',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      );
}

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});
  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _token = TextEditingController();
  final _password = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _busy = false;
  bool _obscurePassword = true;
  bool _obscureConfirmation = true;
  bool _hindi = false;
  bool _activated = false;
  String? _message;

  String _text(String english, String hindi) => _hindi ? hindi : english;

  Future<void> _activate() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await ApiClient.instance.post('/auth/activate',
          body: {'token': _token.text.trim(), 'new_password': _password.text});
      if (!mounted) return;
      setState(() {
        _activated = true;
        _message = _text(
          'Account activated. Redirecting to sign in…',
          'खाता सक्रिय हो गया। साइन इन पृष्ठ पर जा रहे हैं…',
        );
      });
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _message = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _token.dispose();
    _password.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: AppColors.canvas,
      appBar: AppBar(
        title: Text(_text('Activate account', 'खाता सक्रिय करें')),
        actions: [
          TextButton(
            onPressed: () => setState(() => _hindi = !_hindi),
            child: Text(_hindi ? 'English' : 'हिन्दी'),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: 480,
                minHeight: math.max(0, constraints.maxHeight - 32).toDouble(),
              ),
              child: Center(
                child: Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Align(
                            alignment: Alignment.center,
                            child: SizedBox(
                              width: 140,
                              height: 40,
                              child: ChikitshaaLogo(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _text('Set your password', 'अपना पासवर्ड बनाएं'),
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 8),
                          Text(_text(
                            'Enter the one-time token shared with you. Your password must contain at least 12 characters.',
                            'आपके साथ साझा किया गया एक बार इस्तेमाल होने वाला टोकन दर्ज करें। पासवर्ड कम से कम 12 अक्षरों का होना चाहिए।',
                          )),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _token,
                            maxLength: 200,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText:
                                  _text('Activation token', 'सक्रियण टोकन'),
                              prefixIcon: const Icon(Icons.key_outlined),
                            ),
                            validator: (value) =>
                                (value ?? '').trim().length < 20
                                    ? _text('Enter a valid activation token.',
                                        'मान्य सक्रियण टोकन दर्ज करें।')
                                    : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _password,
                            maxLength: 128,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.next,
                            decoration: InputDecoration(
                              labelText: _text('New password', 'नया पासवर्ड'),
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword),
                                icon: Icon(_obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined),
                              ),
                            ),
                            validator: (value) => (value ?? '').length < 12
                                ? _text('Use at least 12 characters.',
                                    'कम से कम 12 अक्षरों का पासवर्ड रखें।')
                                : null,
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _confirmPassword,
                            maxLength: 128,
                            obscureText: _obscureConfirmation,
                            textInputAction: TextInputAction.done,
                            decoration: InputDecoration(
                              labelText: _text(
                                  'Confirm password', 'पासवर्ड की पुष्टि करें'),
                              prefixIcon: const Icon(Icons.lock_outline),
                              suffixIcon: IconButton(
                                onPressed: () => setState(() =>
                                    _obscureConfirmation =
                                        !_obscureConfirmation),
                                icon: Icon(_obscureConfirmation
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined),
                              ),
                            ),
                            validator: (value) => value != _password.text
                                ? _text('Passwords do not match.',
                                    'दोनों पासवर्ड मेल नहीं खाते।')
                                : null,
                            onFieldSubmitted: (_) {
                              if (!_busy) _activate();
                            },
                          ),
                          if (_message != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              _message!,
                              style: TextStyle(
                                color: _activated
                                    ? Theme.of(context).colorScheme.primary
                                    : Theme.of(context).colorScheme.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          ElevatedButton(
                            onPressed: _busy ? null : _activate,
                            child: _busy
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2),
                                  )
                                : Text(_text(
                                    'Activate account', 'खाता सक्रिय करें')),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ));
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});
  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _token = TextEditingController();
  final _password = TextEditingController();
  bool _confirming = false;
  bool _busy = false;
  bool _obscurePassword = true;
  bool _complete = false;
  String? _message;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      if (!_confirming) {
        await ApiClient.instance.post('/auth/password-reset/request',
            body: {'phone': _phone.text.trim()});
        if (!mounted) return;
        setState(() {
          _confirming = true;
          _message =
              'If the account is eligible, a reset token will be delivered through the configured channel.';
        });
      } else {
        await ApiClient.instance.post('/auth/password-reset/confirm', body: {
          'token': _token.text.trim(),
          'new_password': _password.text
        });
        if (!mounted) return;
        setState(() {
          _complete = true;
          _message = 'Password reset completed. Return to sign in.';
        });
      }
    } catch (e) {
      if (mounted) setState(() => _message = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _phone.dispose();
    _token.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: AppColors.canvas,
        appBar: AppBar(title: const Text('Password recovery')),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Align(
                              alignment: Alignment.center,
                              child: SizedBox(
                                width: 180,
                                height: 48,
                                child: ChikitshaaLogo(),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Text(
                              _complete
                                  ? 'Password reset complete'
                                  : 'Recover your account',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(
                                    color: AppColors.navy,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _confirming
                                  ? 'Enter the reset token and choose a new password.'
                                  : 'Request a password reset for your registered mobile number.',
                              style: const TextStyle(
                                color: AppColors.muted,
                                height: 1.45,
                              ),
                            ),
                            if (!_confirming) ...[
                              const SizedBox(height: 20),
                              TextFormField(
                                controller: _phone,
                                keyboardType: TextInputType.phone,
                                textInputAction: TextInputAction.done,
                                decoration: const InputDecoration(
                                  labelText: 'Registered mobile number',
                                  prefixIcon: Icon(Icons.phone_outlined),
                                ),
                                validator: (value) => !RegExp(r'^\d{10,15}$')
                                        .hasMatch((value ?? '').trim())
                                    ? 'Enter a valid 10–15 digit mobile number.'
                                    : null,
                              ),
                            ],
                            if (_confirming && !_complete) ...[
                              const SizedBox(height: 20),
                              TextFormField(
                                controller: _token,
                                textInputAction: TextInputAction.next,
                                decoration: const InputDecoration(
                                  labelText: 'Reset token',
                                  prefixIcon: Icon(Icons.key_outlined),
                                ),
                                validator: (value) =>
                                    (value ?? '').trim().isEmpty
                                        ? 'Enter your reset token.'
                                        : null,
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _password,
                                obscureText: _obscurePassword,
                                textInputAction: TextInputAction.done,
                                decoration: InputDecoration(
                                  labelText:
                                      'New password (at least 12 characters)',
                                  prefixIcon:
                                      const Icon(Icons.lock_outline_rounded),
                                  suffixIcon: IconButton(
                                    tooltip: _obscurePassword
                                        ? 'Show password'
                                        : 'Hide password',
                                    onPressed: () => setState(() =>
                                        _obscurePassword = !_obscurePassword),
                                    icon: Icon(
                                      _obscurePassword
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                  ),
                                ),
                                validator: (value) => (value ?? '').length < 12
                                    ? 'Use at least 12 characters.'
                                    : null,
                              ),
                            ],
                            if (_message != null) ...[
                              const SizedBox(height: 14),
                              Text(
                                _message!,
                                style: TextStyle(
                                  color: _complete
                                      ? AppColors.success
                                      : AppColors.danger,
                                ),
                              ),
                            ],
                            const SizedBox(height: 20),
                            if (_complete)
                              OutlinedButton(
                                onPressed: () =>
                                    Navigator.pushNamedAndRemoveUntil(
                                  context,
                                  '/login',
                                  (_) => false,
                                ),
                                child: const Text('Return to sign in'),
                              )
                            else
                              ElevatedButton(
                                onPressed: _busy ? null : _submit,
                                child: _busy
                                    ? const SizedBox(
                                        height: 20,
                                        width: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : Text(_confirming
                                        ? 'Reset password'
                                        : 'Request reset token'),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
