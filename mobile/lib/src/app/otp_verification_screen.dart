import '../core/session.dart';
import 'app_layout.dart';
import 'auth_api.dart';
import 'set_password_screen.dart';

import 'dart:async';

import 'package:flutter/material.dart';

import '../components/app_top_bar.dart';
import '../components/primary_button.dart';
import '../components/tip_banner.dart';
import '../storage/app_storage.dart';
import '../styles/global.dart';
import '../utils/formatters.dart';
import '../utils/notifications.dart';
import 'tabs/tabs_layout.dart';

/// Screens 2 & 3: OTP Email/Phone Verification ("أكّد بريدك الإلكتروني").
class OtpVerificationScreen extends StatefulWidget {
  final AuthApi? auth;
  final String? pendingName;
  final String? pendingPhone;
  final String? pendingEmail;
  const OtpVerificationScreen({
    super.key,
    this.auth,
    this.pendingName,
    this.pendingPhone,
    this.pendingEmail,
  });

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  static const count = AuthApi.enabled ? 6 : 4;
  final List<TextEditingController> _controllers = AuthApi.enabled
      ? List.generate(count, (_) => TextEditingController())
      : [
          TextEditingController(text: '4'),
          TextEditingController(),
          TextEditingController(),
          TextEditingController(),
        ];
  final List<FocusNode> _focusNodes = List.generate(count, (_) => FocusNode());
  int _secondsLeft = AuthApi.enabled ? 30 : 28;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _secondsLeft = AuthApi.enabled ? 30 : 28);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsLeft <= 1) {
        timer.cancel();
        setState(() => _secondsLeft = 0);
      } else {
        setState(() => _secondsLeft--);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _controllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _onDigitChanged(int index, String value) {
    if (value.isNotEmpty && index < _focusNodes.length - 1) {
      _focusNodes[index + 1].requestFocus();
    } else if (value.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
  }

  bool _busy = false;
  Future<void> _resend() async {
    if (_busy) return;
    _busy = true;
    try {
      await widget.auth!.request();
      if (!mounted) return;
      for (final c in _controllers) {
        c.clear();
      }
      _focusNodes.first.requestFocus();
      _startTimer();
    } catch (error) {
      if (mounted) {
        AppNotifications.showToast(
          context,
          error is ApiFailure
              ? ApiFailure.message(error)
              : AuthError.message(error),
        );
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _verifyAndStart() async {
    if (_busy) return;
    if (AuthApi.enabled) {
      _busy = true;
      try {
        final session = SessionScope.of(context);
        final generation = session.generation;
        final result = await widget.auth!.verify(
          _controllers.map((c) => c.text).join(),
        );
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        final user = result['user'];
        if (user is Map<String, dynamic> && user['hasPassword'] == false) {
          await Navigator.of(context).pushReplacement(
            MaterialPageRoute<void>(
              builder: (_) => SetPasswordScreen(
                authResult: result,
                generation: generation,
              ),
            ),
          );
          return;
        }
        await session.login(result, generation);
        return;
      } catch (error) {
        if (mounted) {
          AppNotifications.showToast(
            context,
            error is ApiFailure
                ? ApiFailure.message(error)
                : AuthError.message(error),
          );
        }
        return;
      } finally {
        _busy = false;
      }
    }
    // Only persist user details & email after OTP confirmation.
    final storage = AppStorageScope.of(context);
    storage.updateUserInfo(
      name: widget.pendingName,
      phone: widget.pendingPhone,
      email: widget.pendingEmail,
    );
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => const TabsLayout()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final storage = AppStorageScope.of(context);
    final formattedPhone = AppFormatters.formatPhoneDisplay(
      widget.auth?.phone ?? widget.pendingPhone ?? storage.phoneNumber,
    );
    final displayEmail = (widget.auth?.email ?? widget.pendingEmail ?? '').trim();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const AppTopBar(
        title: 'تأكيد رقم الهاتف',
        shareLabel: 'تأكيد رقم الهاتف في مغترب',
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        child: Column(
          children: [
            // Step Progress + Encrypted Lock Row
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,

                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: const BoxDecoration(
                          color: AppColors.terracotta,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'الخطوة ٢ من ٢: إثبات الهوية',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),

                const Icon(
                  Icons.lock_outline_rounded,
                  size: 15,
                  color: AppColors.gold,
                ),
                const SizedBox(width: 4),
                const Text(
                  AuthApi.enabled ? 'تجريبي' : 'مشفر وآمن',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 30),

            // Center Gold Shield Emblem
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 88,
                  height: 88,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFBE08E),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.verified_user_outlined,
                    size: 40,
                    color: AppColors.navyDark,
                  ),
                ),
                Positioned(
                  bottom: -2,
                  left: -2,
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: AppColors.terracotta,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.background, width: 2),
                    ),
                    child: const Icon(
                      Icons.sms_outlined,
                      size: 15,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            const Text('أكّد رقمك', style: AppTextStyles.h1),
            const SizedBox(height: 8),
            Text(
              AuthApi.enabled
                  ? (displayEmail.isNotEmpty
                        ? 'أدخل الرمز المكوّن من ٦ أرقام المرسل إلى بريدك الإلكتروني'
                        : 'أدخل الرمز المكوّن من ٦ أرقام للتحقق')
                  : 'بعتنا كود تحقق من ٤ أرقام لتأكيد حسابك',
              style: AppTextStyles.bodySecondary,
              textAlign: TextAlign.center,
            ),
            if (displayEmail.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.infoSoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Icon(
                      Icons.email_outlined,
                      size: 16,
                      color: AppColors.navy,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      displayEmail,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navyDark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),

            // Phone Chip with Edit
            InkWell(
              onTap: () => Navigator.pop(context),
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Wrap(
                  alignment: WrapAlignment.center,
                  crossAxisAlignment: WrapCrossAlignment.center,

                  children: [
                    Text(
                      formattedPhone,
                      textDirection: TextDirection.ltr,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.navyDark,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.edit_note_rounded,
                      size: 18,
                      color: AppColors.terracotta,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 26),

            // OTP Boxes (LTR order)
            Directionality(
              textDirection: TextDirection.ltr,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: List.generate(count, (index) {
                  return Container(
                    width: AuthApi.enabled
                        ? (MediaQuery.sizeOf(context).width - 60).clamp(
                                150,
                                300,
                              ) /
                              6
                        : 62,
                    height: 58,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      boxShadow: AppShadows.card,
                    ),
                    child: TextField(
                      controller: _controllers[index],
                      focusNode: _focusNodes[index],
                      maxLength: 1,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        color: AppColors.navyDark,
                      ),
                      onChanged: (val) => _onDigitChanged(index, val),
                      decoration: InputDecoration(
                        filled: false,
                        counterText: '',
                        hintText: '▪',
                        hintStyle: TextStyle(
                          fontSize: 18,
                          color: AppColors.textMuted.withValues(alpha: 0.45),
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          borderSide: const BorderSide(
                            color: AppColors.navy,
                            width: 1.5,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 20),

            // Countdown Timer
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,

              children: [
                const Icon(
                  Icons.access_time_rounded,
                  size: 16,
                  color: AppColors.gold,
                ),
                const SizedBox(width: 6),
                const Text(
                  'إعادة إرسال الكود بعد ',
                  style: AppTextStyles.bodySecondary,
                ),
                Text(
                  AppFormatters.countdown(_secondsLeft),
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.terracotta,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            GestureDetector(
              onTap: AuthApi.enabled
                  ? (_secondsLeft == 0 ? _resend : null)
                  : _secondsLeft == 0
                  ? () {
                      _startTimer();
                      AppNotifications.showToast(
                        context,
                        'تم إعادة إرسال رمز التحقق بنجاح',
                      );
                    }
                  : null,
              child: Text(
                'لم يصلك الرمز؟ أعد الإرسال الآن',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: _secondsLeft == 0
                      ? AppColors.terracotta
                      : AppColors.textMuted,
                ),
              ),
            ),
            const SizedBox(height: 26),

            // Tip Card
            const TipBanner(
              title: 'نصيحة للمغتربين الجدد',
              body: 'احتفظ برقم هاتفك المصري نشطاً لتسهيل استخراج تصاريح الإقامة وتوصيل الخدمات في محافظتك.',
            ),
            const SizedBox(height: 28),

            // Confirm & Start CTA
            PrimaryButton(
              label: 'تأكيد وابدأ',
              trailingIcon: Icons.arrow_forward_rounded,
              backgroundColor: AppColors.navyDark,
              height: 52,
              onPressed: _verifyAndStart,
            ),
            const SizedBox(height: 16),

            // Change Phone Number
            InkWell(
              onTap: () => Navigator.pop(context),
              child: const Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,

                children: [
                  Icon(
                    Icons.phonelink_erase_outlined,
                    size: 16,
                    color: AppColors.navy,
                  ),
                  SizedBox(width: 6),
                  Text(
                    'غيّر رقم الموبايل',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: AppColors.navy,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
