import 'package:flutter/material.dart';

import '../components/app_top_bar.dart';
import '../components/primary_button.dart';
import '../components/tip_banner.dart';
import '../core/session.dart';
import '../styles/global.dart';
import '../utils/notifications.dart';
import 'app_layout.dart';
import 'auth_api.dart';

/// Post-OTP screen allowing a verified user to set a password for future logins.
class SetPasswordScreen extends StatefulWidget {
  final Map<String, dynamic> authResult;
  final int generation;

  const SetPasswordScreen({
    super.key,
    required this.authResult,
    required this.generation,
  });

  @override
  State<SetPasswordScreen> createState() => _SetPasswordScreenState();
}

class _SetPasswordScreenState extends State<SetPasswordScreen> {
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _busy = false;

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _enterApp() async {
    final session = SessionScope.of(context);
    await session.login(widget.authResult, widget.generation);
  }

  Future<void> _saveAndEnter() async {
    if (_busy) return;
    final password = _passwordController.text;
    final confirm = _confirmController.text;
    if (password.length < 8) {
      AppNotifications.showToast(context, 'كلمة السر يجب أن لا تقل عن ٨ أحرف');
      return;
    }
    if (password != confirm) {
      AppNotifications.showToast(context, 'كلمتا السر غير متطابقتين');
      return;
    }
    setState(() => _busy = true);
    try {
      final token = widget.authResult['accessToken'] as String;
      await AuthApi.setPassword(token, password);
      if (!mounted) return;
      AppNotifications.showToast(context, 'تم حفظ كلمة السر بنجاح');
      await _enterApp();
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
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const AppTopBar(
        title: 'إنشاء كلمة سر',
        showShare: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 24, 18, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 82,
                height: 82,
                decoration: const BoxDecoration(
                  color: Color(0xFFFBE08E),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.lock_outline_rounded,
                  size: 38,
                  color: AppColors.navyDark,
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'أنشئ كلمة سر لحسابك',
              style: AppTextStyles.h1,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'تم تأكيد حسابك بنجاح. اختر كلمة سر حتى تتمكن من الدخول مباشرةً في المرات القادمة.',
              style: AppTextStyles.bodySecondary,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            const Text(
              'كلمة السر الجديدة',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _passwordController,
              obscureText: _obscurePassword,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              decoration: InputDecoration(
                hintText: '8 أحرف على الأقل',
                prefixIcon: IconButton(
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'تأكيد كلمة السر',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _confirmController,
              obscureText: _obscureConfirm,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.right,
              decoration: InputDecoration(
                hintText: 'أعد كتابة كلمة السر',
                prefixIcon: IconButton(
                  icon: Icon(
                    _obscureConfirm
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: () =>
                      setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
            ),
            const SizedBox(height: 20),
            const TipBanner(
              title: 'دخول أسرع وأكثر أماناً',
              body: 'يمكنك تسجيل الدخول لاحقاً برقم الموبايل أو البريد الإلكتروني مع كلمة السر.',
              icon: Icons.security_rounded,
              iconBg: AppColors.goldSoft,
              iconColor: AppColors.navy,
              backgroundColor: AppColors.surfaceMuted,
              borderColor: Colors.transparent,
            ),
            const SizedBox(height: 24),
            if (_busy)
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: LinearProgressIndicator(),
              ),
            PrimaryButton(
              label: 'حفظ كلمة السر والدخول',
              trailingIcon: Icons.arrow_forward_rounded,
              backgroundColor: AppColors.terracotta,
              height: 52,
              onPressed: _saveAndEnter,
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: _busy ? null : _enterApp,
              child: const Text(
                'تخطي الآن',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
