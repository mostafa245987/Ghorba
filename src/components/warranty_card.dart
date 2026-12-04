import 'package:flutter/material.dart';
import '../styles/global.dart';
import 'primary_button.dart';

/// Gold-bordered 14-day warranty certificate card on the Invoice & Rating screen.
class WarrantyCard extends StatelessWidget {
  final VoidCallback onDownloadPdfTap;

  const WarrantyCard({super.key, required this.onDownloadPdfTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.goldSoft.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.goldBorder, width: 1.4),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.gold,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: const Icon(
                  Icons.verified_user_outlined,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مظلة حماية المغترب',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.navy,
                      ),
                    ),
                    Text(
                      'ضمان معتمد ساري لمدة 14 يوماً',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: AppColors.navyDark,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'تاريخ سريان الضمان حتى:',
                      style: AppTextStyles.caption,
                    ),
                    Spacer(),
                    Text(
                      '28 نوفمبر 2024',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AppColors.terracotta,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 6),
                Text(
                  'في حال تكرار نفس عطل التسريب أو ظهور أي خلل في القطع المركبة، يلتزم الفني المعتمد بإعادة الإصلاح مجاناً تماماً، أو يتم تعويضك واسترداد كامل المبلغ بضمان إدارة منصة مغترب.',
                  style: AppTextStyles.bodySecondary,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          PrimaryButton(
            label: 'تحميل شهادة الضمان والفاتورة الرسمية (PDF)',
            leadingIcon: Icons.download_for_offline_outlined,
            backgroundColor: AppColors.navyDark,
            height: 46,
            onPressed: onDownloadPdfTap,
          ),
        ],
      ),
    );
  }
}
