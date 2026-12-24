import 'app_layout.dart';
import 'auth_api.dart';
import '../core/session.dart';
import '../data/account.dart';

import 'package:flutter/material.dart';

import '../components/app_top_bar.dart';
import '../components/primary_button.dart';
import '../components/tip_banner.dart';
import '../storage/app_storage.dart';
import '../storage/mock_data.dart';
import '../styles/global.dart';
import '../utils/notifications.dart';
import 'otp_verification_screen.dart';

/// Screen 1: Registration & Login
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _hasSelectedGovernorate = false;
  bool _usePasswordLogin = true;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  bool _loadingLocations = false;
  Future<void> _openGovernoratePicker(AppStorage storage) async {
    if (_loadingLocations || _sending) return;
    FocusScope.of(context).unfocus();
    List<String> choices;
    if (AuthApi.enabled) {
      setState(() => _loadingLocations = true);
      final session = SessionScope.of(context);
      try {
        final rows = await Locations(session.api).load();
        if (!mounted) return;
        choices = rows.map((e) => e['name'] as String).toList();
        if (choices.isEmpty) {
          AppNotifications.showToast(context, 'لا توجد محافظات متاحة حالياً');
          return;
        }
      } catch (e) {
        if (mounted) {
          AppNotifications.showToast(context, ApiFailure.message(e));
        }
        return;
      } finally {
        if (mounted) setState(() => _loadingLocations = false);
      }
    } else {
      choices = MockData.governorates;
    }
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.75,
      ),
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
      ),
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.lg,
            AppSpacing.xxl,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'اختر المحافظة المستقر فيها حالياً',
                style: AppTextStyles.h3,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.md),
              ...choices.map((gov) {
                final selected =
                    gov == storage.selectedGovernorate &&
                    _hasSelectedGovernorate;
                return ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  leading: Icon(
                    Icons.location_city_rounded,
                    color: selected ? AppColors.terracotta : AppColors.navy,
                  ),
                  title: Text(
                    gov,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  trailing: selected
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppColors.terracotta,
                        )
                      : null,
                  onTap: () {
                    storage.setGovernorate(gov);
                    setState(() => _hasSelectedGovernorate = true);
                    Navigator.pop(ctx);
                  },
                );
              }),
            ],
          ),
        ),
      ),
    );
  }

  bool _isValidEmail(String email) =>
      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email);

  bool _sending = false;
  Future<void> _submit(AppStorage storage) async {
    if (_sending) return;
    final email = _emailController.text.trim().toLowerCase();
    if (AuthApi.enabled) {
      final register = storage.isNewcomerMode;
      // Existing account login with password
      if (!register && _usePasswordLogin) {
        final id = _identifierController.text.trim();
        final password = _passwordController.text;
        final isEmail = id.contains('@');
        final normalizedPhone = id.replaceAll(RegExp(r'\s+'), '');
        if (id.isEmpty || password.isEmpty) {
          AppNotifications.showToast(
            context,
            'أدخل رقم الموبايل أو البريد الإلكتروني وكلمة السر',
          );
          return;
        }
        setState(() => _sending = true);
        try {
          final session = SessionScope.of(context);
          final generation = session.generation;
          final result = await AuthApi.loginWithPassword(
            email: isEmail ? id.toLowerCase() : '',
            phone: isEmail
                ? ''
                : (normalizedPhone.startsWith('1')
                      ? '+20$normalizedPhone'
                      : normalizedPhone),
            password: password,
          );
          if (!mounted) return;
          await session.login(result, generation);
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
          if (mounted) setState(() => _sending = false);
        }
        return;
      }
      final name = register ? _nameController.text.trim() : '';
      final phone = _phoneController.text.replaceAll(RegExp(r'\s+'), '');
      if (register && (name.isEmpty || !_hasSelectedGovernorate)) {
        AppNotifications.showToast(context, 'أدخل الاسم واختر المحافظة');
        return;
      }
      if (!_isValidEmail(email)) {
        AppNotifications.showToast(context, 'أدخل بريداً إلكترونياً صحيحاً');
        return;
      }
      final gov = register ? storage.selectedGovernorate : '';
      // Email is NOT saved to storage or DB here — only after OTP verify succeeds.
      final auth = AuthApi(
        phone.startsWith('1') ? '+20$phone' : phone,
        name,
        gov,
        email,
      );
      setState(() => _sending = true);
      try {
        await auth.request();
        if (!mounted) return;
        setState(() => _sending = false);
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => OtpVerificationScreen(auth: auth),
          ),
        );
      } catch (error) {
        if (mounted) {
          AppNotifications.showToast(context, AuthError.message(error));
        }
      } finally {
        if (mounted) setState(() => _sending = false);
      }
      return;
    }
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    if (email.isNotEmpty && !_isValidEmail(email)) {
      AppNotifications.showToast(context, 'أدخل بريداً إلكترونياً صحيحاً');
      return;
    }
    // Never save email/phone/name before OTP is confirmed.
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => OtpVerificationScreen(
          pendingName: name.isEmpty ? 'أحمد عبد الرحمن' : name,
          pendingPhone: phone.isEmpty ? '010 1234 5678' : phone,
          pendingEmail: email,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final storage = AppStorageScope.of(context);
    final notice = AuthApi.enabled ? SessionScope.of(context).notice : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SingleChildScrollView(
        child: Column(
          children: [
            if (_loadingLocations || _sending) const LinearProgressIndicator(),
            if (notice != null)
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(notice),
                ),
              ),
            // Top Dark Navy Hero Section (reusing DottedHeaderPainter from app_top_bar.dart)
            Container(
              width: double.infinity,
              decoration: const BoxDecoration(
                color: AppColors.navy,
                borderRadius: BorderRadius.vertical(
                  bottom: Radius.circular(32),
                ),
              ),
              child: CustomPaint(
                painter: const DottedHeaderPainter(),
                child: Stack(
                  children: [
                    Positioned(
                      bottom: -AppSpacing.xxl,
                      left: -30,
                      child: Container(
                        width: 210,
                        height: 210,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.xl,
                          14,
                          AppSpacing.xl,
                          46,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Brand + Step Pill Row
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                  child: Image.asset(
                                    'assets/branding/ghorba_logo.png',
                                    width: 42,
                                    height: 42,
                                    fit: BoxFit.cover,
                                    excludeFromSemantics: true,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'مُغْتَرِب',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                    Text(
                                      'دليلك وونيسك في مصر',
                                      style: TextStyle(
                                        color: Colors.white.withValues(
                                          alpha: 0.72,
                                        ),
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),

                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 11,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.pill,
                                    ),
                                  ),
                                  child: Wrap(
                                    alignment: WrapAlignment.center,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,

                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: const BoxDecoration(
                                          color: AppColors.orangeAction,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      const Text(
                                        'خطوة واحدة للبداية',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 22),
                            const Text(
                              'أهلاً بيك في محافظتك\nالجديدة',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 27,
                                fontWeight: FontWeight.w900,
                                height: 1.25,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'لسة واصل جديد؟ متقلقش، إحنا معاك خطوة بخطوة من أول خط المواصلات لحد أجدع صحاب وجيران.',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 13.5,
                                height: 1.55,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Overlapping White Registration Card
            Transform.translate(
              offset: const Offset(0, -AppSpacing.xxl),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.xl),
                        border: Border.all(color: AppColors.border),
                        boxShadow: AppShadows.elevated,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Segmented Toggle
                          Container(
                            padding: const EdgeInsets.all(AppSpacing.xs),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(AppRadius.md),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: _SegmentTab(
                                    label: 'أول مرة في المحافظة',
                                    active: storage.isNewcomerMode,
                                    onTap: () => storage.setNewcomerMode(true),
                                  ),
                                ),
                                Expanded(
                                  child: _SegmentTab(
                                    label: 'عندي حساب مسبقاً',
                                    active: !storage.isNewcomerMode,
                                    onTap: () => storage.setNewcomerMode(false),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),

                          if (storage.isNewcomerMode) ...[
                            // Full Name Field
                            const _FieldLabel(
                              icon: Icons.person_outline_rounded,
                              label: 'الاسم بالكامل',
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextField(
                              controller: _nameController,
                              decoration: const InputDecoration(
                                hintText: 'مثال: أحمد عبد الرحمن',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),

                            // Governorate Selector
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const _FieldLabel(
                                  icon: Icons.explore_outlined,
                                  label: 'المحافظة الحالية',
                                  iconColor: AppColors.terracotta,
                                ),

                                GestureDetector(
                                  onTap: () => _openGovernoratePicker(storage),
                                  child: const Text(
                                    'أنت ساكن فين دلوقتي؟',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.terracotta,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            InkWell(
                              onTap: () => _openGovernoratePicker(storage),
                              borderRadius: BorderRadius.circular(AppRadius.md),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceMuted,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.md,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.apartment_rounded,
                                      size: 19,
                                      color: AppColors.navy,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _hasSelectedGovernorate
                                            ? storage.selectedGovernorate
                                            : 'اختر المحافظة المستقرة فيها حالياً',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: _hasSelectedGovernorate
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: _hasSelectedGovernorate
                                              ? AppColors.textPrimary
                                              : AppColors.textSecondary,
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      color: AppColors.textSecondary,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],

                          if (!storage.isNewcomerMode && AuthApi.enabled) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: ChoiceChip(
                                    label: const Text('دخول بكلمة السر'),
                                    selected: _usePasswordLogin,
                                    showCheckmark: false,
                                    onSelected: (_) =>
                                        setState(() => _usePasswordLogin = true),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ChoiceChip(
                                    label: const Text('برمز التحقق (Gmail)'),
                                    selected: !_usePasswordLogin,
                                    showCheckmark: false,
                                    onSelected: (_) => setState(
                                      () => _usePasswordLogin = false,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],

                          if (!storage.isNewcomerMode &&
                              AuthApi.enabled &&
                              _usePasswordLogin) ...[
                            const _FieldLabel(
                              icon: Icons.person_outline_rounded,
                              label: 'رقم الموبايل أو البريد الإلكتروني (Gmail)',
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextField(
                              controller: _identifierController,
                              keyboardType: TextInputType.emailAddress,
                              textDirection: TextDirection.ltr,
                              textAlign: TextAlign.right,
                              autocorrect: false,
                              decoration: const InputDecoration(
                                hintText: '01012345678 أو example@gmail.com',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            const _FieldLabel(
                              icon: Icons.lock_outline_rounded,
                              label: 'كلمة السر',
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              textDirection: TextDirection.ltr,
                              textAlign: TextAlign.right,
                              decoration: InputDecoration(
                                hintText: 'أدخل كلمة السر',
                                prefixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    color: AppColors.textSecondary,
                                  ),
                                  onPressed: () => setState(
                                    () => _obscurePassword = !_obscurePassword,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ] else ...[
                            // Phone Number
                            const _FieldLabel(
                              icon: Icons.phone_android_rounded,
                              label: 'رقم الموبايل',
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _phoneController,
                                    keyboardType: TextInputType.phone,
                                    textDirection: TextDirection.ltr,
                                    textAlign: TextAlign.right,
                                    decoration: const InputDecoration(
                                      hintText: '010 1234 5678',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Container(
                                  height: 48,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: AppSpacing.md,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceMuted,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.md,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Text(
                                        '+20',
                                        textDirection: TextDirection.ltr,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: AppColors.textPrimary,
                                          fontSize: 13.5,
                                        ),
                                      ),
                                      const SizedBox(width: AppSpacing.sm),
                                      _EgyptFlagIcon(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppSpacing.lg),

                            // Email (Gmail) for OTP Delivery
                            const _FieldLabel(
                              icon: Icons.email_outlined,
                              label: 'البريد الإلكتروني (Gmail)',
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            TextField(
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textDirection: TextDirection.ltr,
                              textAlign: TextAlign.right,
                              autocorrect: false,
                              decoration: const InputDecoration(
                                hintText: 'example@gmail.com',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],

                          // Privacy Assurance Card (using shared TipBanner component)
                          TipBanner(
                            title: 'خصوصيتك وأمانك أولويتنا',
                            body: AuthApi.enabled
                                ? (!storage.isNewcomerMode && _usePasswordLogin
                                      ? 'ادخل مباشرة بكلمة السر الخاصة بك، أو بدّل إلى رمز التحقق عبر Gmail.'
                                      : 'سنرسل رمز التحقق على بريدك الإلكتروني (Gmail)، ولن يتم حفظ البريد إلا بعد تأكيد الرمز بنجاح.')
                                : 'هنبعتلك كود التحقق على بريدك الإلكتروني، ولن يتم حفظ الإيميل قبل إدخال الكود وتأكيده.',
                            icon: Icons.verified_user_outlined,
                            iconBg: AppColors.goldSoft,
                            iconColor: AppColors.navy,
                            backgroundColor: AppColors.surfaceMuted,
                            borderColor: Colors.transparent,
                          ),
                          const SizedBox(height: AppSpacing.lg),

                          // Primary Submit CTA (using shared PrimaryButton component)
                          PrimaryButton(
                            label: AuthApi.enabled &&
                                    !storage.isNewcomerMode &&
                                    _usePasswordLogin
                                ? 'تسجيل الدخول'
                                : 'ابعت كود التأكيد',
                            trailingIcon: Icons.arrow_forward_rounded,
                            backgroundColor: AppColors.terracotta,
                            onPressed: () => _submit(storage),
                          ),
                          const SizedBox(height: 14),

                          // Terms & Privacy text
                          RichText(
                            textAlign: TextAlign.center,
                            text: const TextSpan(
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                                height: 1.5,
                              ),
                              children: [
                                TextSpan(
                                  text: 'باستمرارك، فأنت توافق تلقائياً على ',
                                ),
                                TextSpan(
                                  text: 'شروط الاستخدام',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                                TextSpan(text: ' و '),
                                TextSpan(
                                  text: 'سياسة الخصوصية',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                                TextSpan(text: ' لتطبيق مغترب.'),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Bottom Community Social Proof Pill
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: AppSpacing.md,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 78,
                            height: 30,
                            child: Stack(
                              children: const [
                                Positioned(
                                  right: 0,
                                  child: _CityCircle(
                                    label: 'القاهرة',
                                    color: AppColors.navy,
                                  ),
                                ),
                                Positioned(
                                  right: 22,
                                  child: _CityCircle(
                                    label: 'إسكندرية',
                                    color: AppColors.orangeAction,
                                  ),
                                ),
                                Positioned(
                                  right: 44,
                                  child: _CityCircle(
                                    label: 'أسيوط',
                                    color: AppColors.gold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '١٢,٠٠٠+ مغترب ومغتربة',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                Text(
                                  'موجودين ومستعدين يدلوك على الطريق',
                                  style: AppTextStyles.caption,
                                ),
                              ],
                            ),
                          ),
                          const Icon(
                            Icons.groups_rounded,
                            color: AppColors.terracotta,
                            size: 22,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Support Link
                    GestureDetector(
                      onTap: () => AppNotifications.showSupportSheet(context),
                      child: const Wrap(
                        alignment: WrapAlignment.center,
                        crossAxisAlignment: WrapCrossAlignment.center,

                        children: [
                          Icon(
                            Icons.support_agent_outlined,
                            size: 16,
                            color: AppColors.gold,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'محتاج مساعدة في تسجيل الدخول؟ ',
                            style: AppTextStyles.bodySecondary,
                          ),
                          Text(
                            'كلم الدعم الفني',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.terracotta,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentTab extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;

  const _SegmentTab({
    required this.label,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? AppColors.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          boxShadow: active ? AppShadows.card : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            color: active ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color iconColor;

  const _FieldLabel({
    required this.icon,
    required this.label,
    this.iconColor = AppColors.navy,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,

      children: [
        Icon(icon, size: 17, color: iconColor),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: AppColors.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _EgyptFlagIcon extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        width: 22,
        height: 15,
        child: Column(
          children: [
            Expanded(child: Container(color: const Color(0xFFCE1126))),
            Expanded(
              child: Container(
                color: Colors.white,
                child: const Center(
                  child: Icon(Icons.star, size: 4, color: Color(0xFFC09300)),
                ),
              ),
            ),
            Expanded(child: Container(color: Colors.black)),
          ],
        ),
      ),
    );
  }
}

class _CityCircle extends StatelessWidget {
  final String label;
  final Color color;

  const _CityCircle({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 1.5),
      ),
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.clip,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 7.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }
}
