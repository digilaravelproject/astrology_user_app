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
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 40),
              Center(
                child: Icon(
                  Icons.security_rounded,
                  size: 80,
                  color: AppColors.primaryColor,
                ),
              ),
              const SizedBox(height: 30),
              AppText('Required Permissions'.tr,
                fontSize: 24,
                fontWeight: FontWeight.bold,
              ),
              const SizedBox(height: 10),
              AppText('To provide you with the best experience, we need access to the following permissions.'.tr,
                color: Colors.grey.shade600,
                fontSize: 14,
              ),
              const SizedBox(height: 40),
              _buildPermissionItem(
                icon: Icons.camera_alt_outlined,
                title: 'Camera'.tr,
                description: 'Required for video calls with astrologers.',
                isGranted: isCameraGranted,
              ),
              const SizedBox(height: 20),
              _buildPermissionItem(
                icon: Icons.mic_none_outlined,
                title: 'Microphone'.tr,
                description: 'Required for voice and video calls.',
                isGranted: isMicrophoneGranted,
              ),
              const SizedBox(height: 20),
              _buildPermissionItem(
                icon: Icons.notifications_none_outlined,
                title: 'Notifications'.tr,
                description: 'To notify you about upcoming sessions and messages.',
                isGranted: isNotificationGranted,
              ),
              const Spacer(),
              if (!_allPermissionsGranted)
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _requestPermissions,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: BorderSide(color: AppColors.primaryColor, width: 2),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: AppText('Allow Permissions'.tr,
                      color: AppColors.primaryColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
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
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isGranted ? Colors.green.withOpacity(0.1) : AppColors.primaryColor.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(
            icon,
            color: isGranted ? Colors.green : AppColors.primaryColor,
            size: 24,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppText(
                title,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
              const SizedBox(height: 4),
              AppText(
                description,
                color: Colors.grey.shade600,
                fontSize: 13,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (isGranted)
          const Icon(
            Icons.check_circle,
            color: Colors.green,
          )
        else
          Icon(
            Icons.cancel,
            color: Colors.grey.shade400,
          ),
      ],
    );
  }
}
