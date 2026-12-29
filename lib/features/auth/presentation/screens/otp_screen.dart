import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:astro_user/core/constants/app_strings.dart';
import 'package:astro_user/core/constants/image_constants.dart';
import 'package:astro_user/core/theme/app_colors.dart';
import 'package:astro_user/core/widgets/app_text.dart';
import 'package:astro_user/core/widgets/custom_button.dart';
import 'package:astro_user/features/auth/presentation/controllers/auth_controller.dart';

class OtpScreen extends StatefulWidget {
  const OtpScreen({super.key});

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  final authController = Get.find<AuthController>();
  late final List<TextEditingController> _digitControllers;
  late final List<FocusNode> _focusNodes;

  @override
  void initState() {
    super.initState();
    _digitControllers = List.generate(4, (_) => TextEditingController());
    _focusNodes = List.generate(4, (_) => FocusNode());
  }

  @override
  void dispose() {
    for (final c in _digitControllers) {
      c.dispose();
    }
    for (final f in _focusNodes) {
      f.dispose();
    }
    super.dispose();
  }

  void _syncOtpToController() {
    authController.otpController.text =
        _digitControllers.map((c) => c.text).join();
  }

  void _handleDigitChanged(int index, String value) {
    if (authController.otpError.value.isNotEmpty) {
      authController.otpError.value = '';
    }

    // Support pasting full 4-digit OTP
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 1) {
      for (int i = 0; i < 4; i++) {
        _digitControllers[i].text = i < digits.length ? digits[i] : '';
      }
      _syncOtpToController();
      if (authController.otpController.text.length == 4) {
        FocusScope.of(context).unfocus();
        authController.verifyOtp();
      } else {
        _focusNodes[digits.length.clamp(0, 3)].requestFocus();
      }
      return;
    }

    _syncOtpToController();
    if (digits.isNotEmpty) {
      if (index < 3) {
        _focusNodes[index + 1].requestFocus();
      } else {
        FocusScope.of(context).unfocus();
        if (authController.otpController.text.length == 4) {
          authController.verifyOtp();
        }
      }
    } else if (index > 0) {
      _focusNodes[index - 1].requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Stack(
        children: [
          Positioned.fill(child: Container(color: Colors.white)),
          Positioned.fill(
            child: Opacity(
              opacity: 0.4,
              child: Image.asset(
                ImageConstants.loginBackground,
                fit: BoxFit.cover,
              ),
            ),
          ),
          Scaffold(
            backgroundColor: Colors.transparent,
            resizeToAvoidBottomInset: true,
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 25,
                  vertical: 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(height: size.height * 0.06),
                    AppText(
                      AppStrings.verification,
                      fontSize: 25,
                      fontWeight: FontWeight.w600,
                      color: AppColors.black,
                      height: 1.1,
                      letterSpacing: -1,
                    ),
                    const SizedBox(height: 15),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Obx(
                        () => AppText(
                          '${AppStrings.enterOtpSent}\n${AppStrings.countryCodePrefix} ${authController.currentMobile.value}',
                          textAlign: TextAlign.center,
                          fontSize: 14,
                          color: AppColors.black.withOpacity(0.5),
                          fontWeight: FontWeight.w400,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    SizedBox(height: size.height * 0.08),
                    _buildOtpInput(),
                    Obx(() {
                      final msg = authController.otpError.value;
                      if (msg.isEmpty) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: AppText(
                          msg,
                          fontSize: 12.5,
                          color: Colors.red.shade700,
                          fontWeight: FontWeight.w500,
                          textAlign: TextAlign.center,
                        ),
                      );
                    }),
                    SizedBox(height: size.height * 0.07),
                    Obx(() {
                      final isBusy =
                          authController.isVerifyingOtp.value ||
                          authController.isLoading.value;
                      return CustomButton(
                        text: AppStrings.verify,
                        isLoading: isBusy,
                        onTap:
                            isBusy
                                ? null
                                : () {
                                  FocusScope.of(context).unfocus();
                                  _syncOtpToController();
                                  authController.verifyOtp();
                                },
                      );
                    }),
                    const SizedBox(height: 36),
                    _buildResendSection(),
                  ],
                ),
              ),
            ),
          ),
          _buildBackButton(),
        ],
      ),
    );
  }

  Widget _buildOtpInput() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(
        4,
        (index) => Container(
          width: 68,
          height: 68,
          decoration: BoxDecoration(
            color: AppColors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: AppColors.deepPink.withOpacity(0.35),
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.deepPink.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Center(
            child: TextField(
              controller: _digitControllers[index],
              focusNode: _focusNodes[index],
              autofocus: index == 0,
              textAlign: TextAlign.center,
              keyboardType: TextInputType.number,
              style: GoogleFonts.poppins(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: AppColors.textColorPrimary,
              ),
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              decoration: const InputDecoration(
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                counterText: '',
                contentPadding: EdgeInsets.zero,
              ),
              onChanged: (value) => _handleDigitChanged(index, value),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildResendSection() {
    return Obx(() {
      final isTimerActive =
          authController.resendTimerSeconds.value > 0 &&
          !authController.canResendOtp.value;
      final isLoading = authController.isLoading.value;
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppText(
            AppStrings.didntReceiveCode,
            color: AppColors.textColorSecondary,
            fontSize: 14,
          ),
          const SizedBox(width: 4),
          if (isTimerActive)
            AppText(
              'Resend in 00:${authController.resendTimerSeconds.value.toString().padLeft(2, '0')}',
              color: AppColors.textColorSecondary,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            )
          else
            GestureDetector(
              onTap: isLoading ? null : () => authController.resendOtp(),
              child: AppText(
                AppStrings.resend,
                color: isLoading ? AppColors.textColorSecondary : AppColors.deepPink,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
        ],
      );
    });
  }

  Widget _buildBackButton() {
    return Positioned(
      top: 50,
      left: 20,
      child: IconButton(
        icon: const Icon(
          Icons.arrow_back_ios_new,
          size: 20,
          color: AppColors.black,
        ),
        onPressed: () => Get.back(),
      ),
    );
  }
}
