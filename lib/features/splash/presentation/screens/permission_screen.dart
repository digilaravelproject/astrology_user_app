import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:astro_user/core/theme/app_colors.dart';
import 'package:astro_user/core/widgets/app_text.dart';
import 'package:astro_user/routes/route_helper.dart';
import 'package:astro_user/core/services/storage/shared_prefs.dart';
import 'package:astro_user/core/constants/app_constants.dart';
import 'package:astro_user/core/services/websocket/websocket_service.dart';
import 'package:astro_user/core/services/cold_start_detector.dart';
import 'package:astro_user/core/services/permissions/app_permission_service.dart';

class PermissionScreen extends StatefulWidget {
  const PermissionScreen({super.key});

  @override
  State<PermissionScreen> createState() => _PermissionScreenState();
}

class _PermissionScreenState extends State<PermissionScreen> with WidgetsBindingObserver {
  bool isCameraGranted = false;
  bool isMicrophoneGranted = false;
  bool isNotificationGranted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
  
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkPermissions();
    }
  }

  Future<void> _checkPermissions() async {
    isCameraGranted = await Permission.camera.isGranted;
    isMicrophoneGranted = await Permission.microphone.isGranted;
    isNotificationGranted = await Permission.notification.isGranted;
    if (mounted) {
      setState(() {});
    }

    if (_allPermissionsGranted) {
      _navigateToNext();
    }
  }

  bool get _allPermissionsGranted {
    return isCameraGranted && isMicrophoneGranted && isNotificationGranted;
  }

  void _navigateToNext() {
    final isLoggedIn = SharedPrefs.getBool(AppConstants.isLoggedIn) ?? false;
    
    // Keep flag updated for telemetry/legacy checks
    SharedPrefs.setBool(AppConstants.hasSeenPermission, true);

    if (isLoggedIn) {
      try {
        if (Get.isRegistered<WebSocketService>()) {
          Get.find<WebSocketService>().connect();
        } else {
          Get.put(WebSocketService(), permanent: true).connect();
        }
      } catch (e) {
        debugPrint('[PERMISSION_SCREEN] WebSocket connect skipped: $e');
      }
      final String currentRoute = Get.currentRoute.toLowerCase();
      if (currentRoute.contains('call') ||
          currentRoute.contains('chat') ||
          currentRoute.contains('live')) {
        return;
      }
      if (ColdStartDetector.currentIntent != null &&
          ColdStartDetector.currentIntent!.type != ColdStartType.none) {
        Get.offAllNamed(RouteHelper.getSplashRoute());
      } else {
        Get.offAllNamed(RouteHelper.getDashboardRoute());
      }
    } else {
      Get.offAllNamed(RouteHelper.getLoginRoute());
    }
  }

  Future<void> _requestPermissions() async {
    List<Permission> permissions = [
      Permission.camera,
      Permission.microphone,
      Permission.notification,
    ];
    
    await permissions.request();
    await _checkPermissions();
    
    // Check if any permanently denied
    if (!_allPermissionsGranted) {
      bool cameraPermanentlyDenied = await Permission.camera.isPermanentlyDenied;
      bool micPermanentlyDenied = await Permission.microphone.isPermanentlyDenied;
      bool notifPermanentlyDenied = await Permission.notification.isPermanentlyDenied;
      
      if (cameraPermanentlyDenied ||
          micPermanentlyDenied ||
          notifPermanentlyDenied ||
          (!isNotificationGranted && GetPlatform.isAndroid)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Some permissions are disabled. Please enable them in settings.'.tr),
              action: SnackBarAction(
                label: 'Settings'.tr,
                onPressed: () {
                  AppPermissionService.openSettings();
                },
              ),
            ),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Size size = MediaQuery.of(context).size;
    final double scale = (size.width / 375.0).clamp(0.85, 1.12);
    final bool isCompact = size.height < 720;

    final double horizontalPadding = (size.width * 0.05).clamp(16.0, 24.0);
    final double verticalPadding = isCompact ? 12.0 : 16.0;
    final double heroIconSize = (isCompact ? 48.0 : 58.0).clamp(44.0, 64.0);
    final double titleFontSize = (21.0 * scale).clamp(18.0, 23.0);
    final double subtitleFontSize = (13.0 * scale).clamp(11.5, 14.0);
    final double itemTitleFontSize = (14.5 * scale).clamp(13.0, 16.0);
    final double itemDescFontSize = (12.0 * scale).clamp(11.0, 13.0);
    final double buttonFontSize = (15.0 * scale).clamp(13.5, 16.0);
    final double itemSpacing = isCompact ? 12.0 : 14.0;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: verticalPadding,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(height: isCompact ? 12 : 20),
                      Center(
                        child: Icon(
                          Icons.security_rounded,
                          size: heroIconSize,
                          color: AppColors.primaryColor,
                        ),
                      ),
                      SizedBox(height: isCompact ? 14 : 18),
                      AppText(
                        'Required Permissions'.tr,
                        fontSize: titleFontSize,
                        fontWeight: FontWeight.bold,
                      ),
                      const SizedBox(height: 6),
                      AppText(
                        'To provide you with the best experience, we need access to the following permissions.'.tr,
                        color: Colors.grey.shade600,
                        fontSize: subtitleFontSize,
                      ),
                      SizedBox(height: isCompact ? 18 : 24),
                      _buildPermissionItem(
                        icon: Icons.camera_alt_outlined,
                        title: 'Camera'.tr,
                        description: 'Required for video calls with astrologers.',
                        isGranted: isCameraGranted,
                        titleFontSize: itemTitleFontSize,
                        descFontSize: itemDescFontSize,
                        isCompact: isCompact,
                      ),
                      SizedBox(height: itemSpacing),
                      _buildPermissionItem(
                        icon: Icons.mic_none_outlined,
                        title: 'Microphone'.tr,
                        description: 'Required for voice and video calls.',
                        isGranted: isMicrophoneGranted,
                        titleFontSize: itemTitleFontSize,
                        descFontSize: itemDescFontSize,
                        isCompact: isCompact,
                      ),
                      SizedBox(height: itemSpacing),
                      _buildPermissionItem(
                        icon: Icons.notifications_none_outlined,
                        title: 'Notifications'.tr,
                        description: 'To notify you about upcoming sessions and messages.',
                        isGranted: isNotificationGranted,
                        titleFontSize: itemTitleFontSize,
                        descFontSize: itemDescFontSize,
                        isCompact: isCompact,
                      ),
                      const SizedBox(height: 12),
                    ],
                  ),
                ),
              ),
              if (!_allPermissionsGranted)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: _requestPermissions,
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(
                          vertical: isCompact ? 12 : 14,
                        ),
                        side: BorderSide(color: AppColors.primaryColor, width: 2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: AppText(
                        'Allow Permissions'.tr,
                        color: AppColors.primaryColor,
                        fontWeight: FontWeight.bold,
                        fontSize: buttonFontSize,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPermissionItem({
    required IconData icon,
    required String title,
    required String description,
    required bool isGranted,
    required double titleFontSize,
    required double descFontSize,
    required bool isCompact,
  }) {
    final double iconContainerPadding = isCompact ? 8 : 10;
    final double iconSize = isCompact ? 20 : 22;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(iconContainerPadding),
          decoration: BoxDecoration(
            color: isGranted ? Colors.green.withOpacity(0.1) : AppColors.primaryColor.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: isGranted ? Colors.green : AppColors.primaryColor,
            size: iconSize,
          ),
        ),
        SizedBox(width: isCompact ? 10 : 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                title,
                fontWeight: FontWeight.bold,
                fontSize: titleFontSize,
              ),
              const SizedBox(height: 2),
              AppText(
                description,
                color: Colors.grey.shade600,
                fontSize: descFontSize,
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        if (isGranted)
          Icon(
            Icons.check_circle,
            color: Colors.green,
            size: isCompact ? 20 : 22,
          )
        else
          Icon(
            Icons.cancel,
            color: Colors.grey.shade400,
            size: isCompact ? 20 : 22,
          ),
      ],
    );
  }
}
