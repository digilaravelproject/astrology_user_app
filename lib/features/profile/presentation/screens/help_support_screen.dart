import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';
import 'package:astro_user/core/constants/app_strings.dart';
import 'package:astro_user/core/theme/app_colors.dart';
import 'package:astro_user/core/widgets/app_text.dart';
import 'package:astro_user/core/widgets/custom_app_bar.dart';
import 'package:astro_user/core/widgets/custom_button.dart';
import 'package:astro_user/features/auth/presentation/controllers/auth_controller.dart';
import 'package:astro_user/features/profile/presentation/controllers/profile_controller.dart';
import 'package:astro_user/features/profile/presentation/screens/contact_success_screen.dart';

class HelpSupportScreen extends StatefulWidget {
  const HelpSupportScreen({super.key});

  @override
  State<HelpSupportScreen> createState() => _HelpSupportScreenState();
}

class _HelpSupportScreenState extends State<HelpSupportScreen> {
  final ProfileController _controller = Get.find<ProfileController>();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  final TextEditingController _messageController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final user =
        Get.isRegistered<AuthController>()
            ? Get.find<AuthController>().currentUser.value
            : null;
    _nameController = TextEditingController(text: user?.name ?? '');
    _emailController = TextEditingController();
    _phoneController = TextEditingController(text: user?.mobile ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _submitForm() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final message = _messageController.text.trim();

    final successMessage = await _controller.submitContactUs(
      name: name,
      email: email,
      phone: phone,
      message: message,
    );

    if (successMessage != null && mounted) {
      Get.off(
        () => ContactSuccessScreen(
          message: successMessage,
          name: name,
          email: email,
          phone: phone,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBackgroundColor,
      appBar: CustomAppBar(
        title: AppStrings.customerSupport,
        centerTitle: true,
      ),
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeaderCard(),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.cardColor,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.borderColor),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryColor.withValues(alpha: 0.05),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildInputField(
                        label: 'Full Name'.tr,
                        hint: 'Enter your full name'.tr,
                        controller: _nameController,
                        icon: Iconsax.user_copy,
                        maxLength: 255,
                        textInputAction: TextInputAction.next,
                        validator: (val) {
                          final trimmed = val?.trim() ?? '';
                          if (trimmed.isEmpty) {
                            return 'Name is required'.tr;
                          }
                          if (trimmed.length > 255) {
                            return 'Name must be within 255 characters'.tr;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      _buildInputField(
                        label: 'Email Address'.tr,
                        hint: 'Enter your email address'.tr,
                        controller: _emailController,
                        icon: Iconsax.sms_copy,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        validator: (val) {
                          final trimmed = val?.trim() ?? '';
                          if (trimmed.isEmpty) {
                            return 'Email is required'.tr;
                          }
                          if (!GetUtils.isEmail(trimmed)) {
                            return 'Please enter a valid email address'.tr;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      _buildInputField(
                        label: 'Phone Number'.tr,
                        hint: 'Enter your phone number'.tr,
                        controller: _phoneController,
                        icon: Iconsax.call_copy,
                        keyboardType: TextInputType.phone,
                        maxLength: 20,
                        textInputAction: TextInputAction.next,
                        validator: (val) {
                          final trimmed = val?.trim() ?? '';
                          if (trimmed.isEmpty) {
                            return 'Phone number is required'.tr;
                          }
                          if (trimmed.length > 20) {
                            return 'Phone must be within 20 characters'.tr;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      _buildInputField(
                        label: 'Message'.tr,
                        hint: 'Write your query or message here...'.tr,
                        controller: _messageController,
                        icon: Iconsax.message_text_copy,
                        keyboardType: TextInputType.multiline,
                        maxLines: 5,
                        minLines: 4,
                        maxLength: 5000,
                        textInputAction: TextInputAction.newline,
                        validator: (val) {
                          final trimmed = val?.trim() ?? '';
                          if (trimmed.isEmpty) {
                            return 'Message is required'.tr;
                          }
                          if (trimmed.length > 5000) {
                            return 'Message must be within 5000 characters'.tr;
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 24),
                      Obx(
                        () => CustomButton(
                          text: 'Send Message'.tr,
                          fontSize: 16,
                          height: 52,
                          borderRadius: 14,
                          isLoading: _controller.isLoading.value,
                          onTap: _submitForm,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: AppText(
                  'Available 24/7 for your help'.tr,
                  fontSize: 12,
                  color: AppColors.textColorSecondary.withValues(alpha: 0.75),
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppColors.primaryColor.withValues(alpha: 0.18),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Iconsax.headphone_copy,
              color: Colors.white,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(
                  'Contact Us'.tr,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
                const SizedBox(height: 4),
                AppText(
                  'Have a question or need assistance? Fill out the form below and we will get back to you soon.'
                      .tr,
                  fontSize: 12.5,
                  color: Colors.white.withValues(alpha: 0.9),
                  height: 1.4,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInputField({
    required String label,
    required String hint,
    required TextEditingController controller,
    required IconData icon,
    required String? Function(String?) validator,
    TextInputType keyboardType = TextInputType.text,
    TextInputAction textInputAction = TextInputAction.next,
    int maxLines = 1,
    int minLines = 1,
    int? maxLength,
  }) {
    final isMultiLine = maxLines > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            AppText(
              label,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textColorPrimary,
            ),
            const SizedBox(width: 3),
            const AppText(
              '*',
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryColor,
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          textInputAction: textInputAction,
          maxLines: maxLines,
          minLines: minLines,
          maxLength: maxLength,
          validator: validator,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: AppColors.textColorPrimary,
          ),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: GoogleFonts.poppins(
              fontSize: 13.5,
              color: AppColors.textColorHint,
            ),
            prefixIcon:
                isMultiLine
                    ? Padding(
                      padding: const EdgeInsets.only(bottom: 62),
                      child: Icon(icon, color: AppColors.primaryColor, size: 20),
                    )
                    : Icon(icon, color: AppColors.primaryColor, size: 20),
            counterText: '',
            filled: true,
            fillColor: AppColors.fieldBackground,
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.borderColor),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.primaryColor,
                width: 1.5,
              ),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppColors.errorColor),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(
                color: AppColors.errorColor,
                width: 1.5,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
