import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:astro_user/core/constants/app_strings.dart';
import 'package:astro_user/core/theme/app_colors.dart';
import 'package:astro_user/core/widgets/app_text.dart';
import 'package:astro_user/core/widgets/custom_app_bar.dart';
import 'package:astro_user/core/widgets/custom_button.dart';

class ContactSuccessScreen extends StatelessWidget {
  final String message;
  final String name;
  final String email;
  final String phone;

  const ContactSuccessScreen({
    super.key,
    required this.message,
    required this.name,
    required this.email,
    required this.phone,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundColor,
      appBar: CustomAppBar(
        title: AppStrings.customerSupport,
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            children: [
              const Spacer(),
              Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  color: AppColors.lightPink,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryColor.withValues(alpha: 0.14),
                      blurRadius: 28,
                      spreadRadius: 6,
                    ),
                  ],
                ),
                child: const Center(
                  child: Icon(
                    Iconsax.tick_circle,
                    color: AppColors.primaryColor,
                    size: 68,
                  ),
                ),
              ),
              const SizedBox(height: 28),
              AppText(
                'Query Submitted!'.tr,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.textColorPrimary,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              AppText(
                message,
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: AppColors.textColorSecondary,
                textAlign: TextAlign.center,
                height: 1.5,
              ),
              const SizedBox(height: 28),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppColors.scaffoldBackgroundColor,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.borderColor),
                ),
                child: Column(
                  children: [
                    _buildSummaryRow('Name'.tr, name),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1, color: AppColors.dividerColor),
                    ),
                    _buildSummaryRow('Email'.tr, email),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 12),
                      child: Divider(height: 1, color: AppColors.dividerColor),
                    ),
                    _buildSummaryRow('Phone'.tr, phone),
                  ],
                ),
              ),
              const Spacer(),
              CustomButton(
                text: 'Done'.tr,
                fontSize: 16,
                height: 52,
                borderRadius: 14,
                onTap: () => Get.back(),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSummaryRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(
          label,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: AppColors.textColorSecondary,
        ),
        const SizedBox(width: 16),
        Expanded(
          child: AppText(
            value,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textColorPrimary,
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }
}
