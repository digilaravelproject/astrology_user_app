import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:get/get.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:astro_user/core/constants/app_urls.dart';
import 'package:astro_user/core/theme/app_colors.dart';
import 'package:astro_user/features/call/presentation/controllers/call_controller.dart';
import 'package:astro_user/features/chat/presentation/pages/chat_screen.dart';
import 'package:astro_user/features/chat/presentation/bindings/chat_binding.dart';
import 'package:astro_user/core/services/network/api_client.dart';
import 'package:astro_user/core/utils/custom_snackbar.dart';
import 'package:astro_user/core/utils/session_bottom_sheet_helper.dart';
import 'package:astro_user/features/call/presentation/widgets/floating_call_bubble.dart';
import 'package:astro_user/core/services/websocket/websocket_service.dart';
import 'package:astro_user/core/utils/call_time_utils.dart';
import 'package:astro_user/routes/route_helper.dart';

class CallScreen extends StatefulWidget {
  const CallScreen({super.key});

  @override
  State<CallScreen> createState() => _CallScreenState();
}

class _CallScreenState extends State<CallScreen> {
  late final CallController controller;

  @override
  void initState() {
    super.initState();
    controller = Get.find<CallController>();
    controller.isCallScreenVisible = true;
    controller.session.isSwitchingChannel = false;

    // Check if call is already ended/completed or stale idle
    final st = controller.status.value.toLowerCase();
    final isCallTerminated = st == 'completed' || st == 'ended' || st == 'cancelled' || st == 'rejected';
    final isStaleIdle = st == 'idle' && controller.sessionId == null;

    if (isCallTerminated || isStaleIdle) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        FloatingCallBubble.dismiss(stopForegroundService: true);
        if (Navigator.of(context).canPop()) {
          Get.back();
        } else {
          Get.offAllNamed(RouteHelper.getDashboardRoute());
        }
      });
      return;
    }

    // Keep screen awake during active call UI; native proximity lock turns screen off near ear
    try { WakelockPlus.enable(); } catch (_) {}

    // Defer dismiss to avoid setState() during build (keep active call FGS running!)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      FloatingCallBubble.dismiss(stopForegroundService: false);
    });
  }

  @override
  void dispose() {
    try { WakelockPlus.disable(); } catch (_) {}
    controller.isCallScreenVisible = false;
    // Minimize to bubble if the call is still active
    if (controller.status.value == 'ongoing' || 
        controller.status.value == 'ringing' || 
        controller.status.value == 'dialing' || 
        controller.status.value == 'waiting') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = Get.context;
        if (ctx != null && controller.sessionId != null && controller.providerName != null) {
          controller.minimizeToBubble(ctx, controller.providerName!, controller.providerImage ?? "", shouldPop: false);
        }
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final isCallActive = controller.status.value == 'ongoing' ||
          controller.status.value == 'ringing' ||
          controller.status.value == 'dialing' ||
          controller.status.value == 'waiting';

      return PopScope(
        canPop: !isCallActive,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          if (isCallActive) {
            if (controller.status.value == 'ongoing') {
              if (controller.sessionId != null && controller.providerName != null) {
                controller.minimizeToBubble(
                  context,
                  controller.providerName!,
                  controller.providerImage ?? "",
                  shouldPop: false,
                );
              }
            }
            if (Navigator.of(context).canPop()) {
              Get.back();
            } else {
              Get.offAllNamed(RouteHelper.getDashboardRoute());
            }
          }
        },
        child: Scaffold(
          body: Obx(() {
          final status = controller.status.value;
        final formattedTime = CallTimeUtils.formatDuration(
          controller.durationSeconds.value,
        );
        final bool isPackage = controller.isPackageCall ||
            (controller.subSessionId != null && controller.subSessionId! > 0) ||
            (PackageSessionService.activeSubSessionId != null && PackageSessionService.activeSubSessionId! > 0);

        return GestureDetector(
          // Disabled accidental swipe-to-chat for non-tech/elderly callers; explicit button remains.
          child: Stack(
            fit: StackFit.expand,
            children: [
            // Blurred profile background image
            if (controller.providerImage != null && controller.providerImage!.isNotEmpty)
              CachedNetworkImage(
                imageUrl: controller.providerImage!.startsWith('http')
                    ? controller.providerImage!
                    : '${AppUrls.baseImageUrl}${controller.providerImage!.startsWith('/') ? controller.providerImage!.substring(1) : controller.providerImage}',
                fit: BoxFit.cover,
                errorWidget: (context, url, error) => Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Color(0xFF2E1A47), Color(0xFF1A0E2E)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              )
            else
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFF2E1A47), Color(0xFF1A0E2E)],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            
            // Soft overlay blur mapping
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 25, sigmaY: 25),
              child: Container(
                color: Colors.black.withValues(alpha: 0.55),
              ),
            ),

            // Top-down smooth dark shadow overlay
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.6),
                    Colors.transparent,
                    Colors.black.withValues(alpha: 0.5),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),

            // Main Content Layout
            SafeArea(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Top Bar: Call Status / Sub-Title / Timer
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Align(
                          alignment: Alignment.center,
                          child: Column(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.08),
                                  borderRadius: BorderRadius.circular(30),
                                  border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
                                ),
                                child: Text(
                                  _formatStatusLabel(status),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              if (status == 'ongoing') ...[
                                Text(
                                  formattedTime,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 38,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.5,
                                  ),
                                ),
                                Obx(() {
                                  final bool reconnecting = controller.isReconnecting.value;
                                  final bool micBlocked = controller.isMicSilencedBySystem.value;
                                  final bool focusPaused = controller.webrtcService.isAudioFocusLost.value;
                                  final int ping = controller.currentPingMs.value;
                                  final bool slowNet = ping >= 350;

                                  if (!reconnecting && !micBlocked && !focusPaused && !slowNet) {
                                    return const SizedBox.shrink();
                                  }

                                  final IconData bannerIcon;
                                  final String bannerText;
                                  final MaterialColor bannerColor;
                                  if (reconnecting) {
                                    bannerIcon = Icons.wifi_off_rounded;
                                    bannerText = 'Reconnecting...';
                                    bannerColor = Colors.amber;
                                  } else if (micBlocked) {
                                    bannerIcon = Icons.mic_off_rounded;
                                    bannerText = 'Mic blocked by another app — please close it';
                                    bannerColor = Colors.amber;
                                  } else if (focusPaused) {
                                    bannerIcon = Icons.phone_paused_rounded;
                                    bannerText = 'Call paused — other call active';
                                    bannerColor = Colors.lightBlue;
                                  } else {
                                    bannerIcon = Icons.signal_cellular_alt_1_bar_rounded;
                                    bannerText = ping >= 650
                                        ? 'Very slow internet — please stay on the line'
                                        : 'Slow internet — voice may lag slightly';
                                    bannerColor = ping >= 650 ? Colors.deepOrange : Colors.amber;
                                  }

                                  return Container(
                                    margin: const EdgeInsets.only(top: 10),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    decoration: BoxDecoration(
                                      color: bannerColor.shade700.withValues(alpha: 0.28),
                                      borderRadius: BorderRadius.circular(24),
                                      border: Border.all(
                                        color: bannerColor.shade200.withValues(alpha: 0.75),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (reconnecting)
                                          SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor: AlwaysStoppedAnimation<Color>(
                                                bannerColor.shade100,
                                              ),
                                            ),
                                          )
                                        else
                                          Icon(
                                            bannerIcon,
                                            color: bannerColor.shade100,
                                            size: 16,
                                          ),
                                        const SizedBox(width: 8),
                                        Flexible(
                                          child: Text(
                                            bannerText,
                                            style: TextStyle(
                                              color: bannerColor.shade50,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                            maxLines: 2,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Middle Area: Pulsing profile image with premium borders
                  Column(
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          _buildPulseCircle(delay: 0),
                          _buildPulseCircle(delay: 1),
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: LinearGradient(
                                colors: [Colors.white.withValues(alpha: 0.4), Colors.white.withValues(alpha: 0.1)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: CircleAvatar(
                              radius: 76,
                              backgroundColor: Colors.black26,
                              child: CircleAvatar(
                                radius: 72,
                                backgroundImage: controller.providerImage != null && controller.providerImage!.isNotEmpty
                                    ? CachedNetworkImageProvider(
                                        controller.providerImage!.startsWith('http')
                                            ? controller.providerImage!
                                            : '${AppUrls.baseImageUrl}${controller.providerImage!.startsWith('/') ? controller.providerImage!.substring(1) : controller.providerImage}'
                                      )
                                    : null,
                                child: controller.providerImage == null || controller.providerImage!.isEmpty
                                    ? const Icon(Icons.person, size: 68, color: Colors.white70)
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      Text(
                        controller.providerName ?? 'Astrologer',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                      if (status == 'ongoing' &&
                          controller.isRemoteMuted.value) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.shade700.withValues(alpha: 0.35),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(
                              color: Colors.redAccent.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.mic_off_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  '${controller.providerName ?? 'Astrologer'} muted microphone',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      if (status != 'ongoing') ...[
                        const SizedBox(height: 8),
                        Text(
                          _formatStatusSubtitle(status),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7),
                            fontSize: 15,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
                  ),

                  // Bottom Controls Panel: Translucent Glassmorphic Panel
                  Container(
                    margin: const EdgeInsets.all(20),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(30),
                      border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.25),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Mute button
                        _buildControlButton(
                          icon: controller.isMuted.value ? Icons.mic_off : Icons.mic,
                          label: 'Mute'.tr,
                          isActive: controller.isMuted.value,
                          onPressed: () => controller.toggleMute(),
                        ),

                        // Switch to Chat (visible during package call)
                        if (isPackage)
                          _buildControlButton(
                            icon: Icons.message,
                            label: 'Chat'.tr,
                            isActive: false,
                            onPressed: () => _showSwitchToChatDialog(context),
                          ),

                        _buildEndCallButton(onPressed: () => _onEndTapped()),

                        // Speaker button
                        _buildControlButton(
                          icon: controller.isSpeakerOn.value ? Icons.volume_up : Icons.volume_down,
                          label: 'Speaker'.tr,
                          isActive: controller.isSpeakerOn.value,
                          onPressed: () => controller.toggleSpeaker(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        );
      }),
    ),
  );
  });
}

  /// Decides which end dialog to show based on session state
  void _onEndTapped() {
    if (controller.isPackageCall) {
      if (controller.isChatAlsoActive) {
        _showGranularEndModal(context);
      } else {
        _showSingleEndDialog(context);
      }
    } else {
      // Normal (non-package) call — cancelCall()/endCall() handle screen dismissal safely.
      if (controller.status.value == 'ringing' || 
          controller.status.value == 'dialing' || 
          controller.status.value == 'waiting') {
        controller.cancelCall();
      } else {
        controller.endCall();
      }
    }
  }

  /// Case A: Both Chat + Call active — 3-option granular modal
  void _showGranularEndModal(BuildContext context) {
    final rem = WebSocketService.packageRemainingSeconds.value;
    final m = (rem ~/ 60).toString().padLeft(2, '0');
    final s = (rem % 60).toString().padLeft(2, '0');

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle bar
            Container(
              width: 40, height: 4,
              margin: const EdgeInsets.only(bottom: 16),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            // Title
            Row(
              children: [
                Icon(Icons.help_outline_rounded, color: Color(0xFF6B21A8), size: 22),
                SizedBox(width: 8),
                Text('End Consultation Options'.tr,
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: Color(0xFF1A1A2E)),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Package time remaining: $m:$s',
                style: TextStyle(fontSize: 13, color: Colors.orange.shade700, fontWeight: FontWeight.w500),
              ),
            ),
            const SizedBox(height: 20),

            // Option 1: End Call Only
            _buildEndOption(
              icon: Icons.call_end_rounded,
              iconColor: Colors.blue.shade700,
              bgColor: Colors.blue.shade50,
              title: 'End Call Only (Continue Chatting)'.tr,
              subtitle: 'Hangs up audio and returns you to the active chat thread.'.tr,
              onTap: () {
                Navigator.of(ctx).pop();
                controller.terminateChannelOnly();
              },
            ),
            const SizedBox(height: 12),

            // Option 2: End Entire Session
            _buildEndOption(
              icon: Icons.cancel_rounded,
              iconColor: Colors.red,
              bgColor: Colors.red.shade50,
              title: 'End Entire Session'.tr,
              subtitle: 'Completes consultation and finalises package time.'.tr,
              onTap: () {
                Navigator.of(ctx).pop();
                controller.terminateEntireSession();
              },
            ),
            const SizedBox(height: 12),

            // Option 3: Cancel
            SizedBox(
              width: double.infinity,
              child: TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text('Cancel'.tr, style: TextStyle(color: Colors.grey, fontSize: 15)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Case B: Call only (no active chat) — simple confirmation
  void _showSingleEndDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
        actionsPadding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.call_end_rounded,
                color: Colors.red,
                size: 20,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'End Consultation'.tr,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1A1A2E),
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to end this consultation?'.tr,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey.shade700,
            height: 1.4,
          ),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    side: BorderSide(color: Colors.grey.shade300),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'Cancel'.tr,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    controller.terminateEntireSession();
                  },
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    backgroundColor: Colors.red.shade600,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(
                    'End Session'.tr,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatStatusLabel(String status) {
    switch (status.toLowerCase()) {
      case 'ongoing':
        return 'Ongoing Call';
      case 'dialing':
        return 'DIALING';
      case 'ringing':
        return 'RINGING';
      case 'waiting':
        return 'WAITING';
      case 'initiated':
        return 'CONNECTING';
      case 'completed':
      case 'ended':
        return 'CALL ENDED';
      case 'cancelled':
      case 'dismissed':
        return 'CALL CANCELLED';
      case 'rejected':
      case 'declined':
        return 'CALL DECLINED';
      case 'busy':
        return 'ASTROLOGER BUSY';
      case 'missed':
      case 'timeout':
        return 'NO ANSWER';
      case 'failed':
        return 'CALL FAILED';
      default:
        return 'ENDING CALL';
    }
  }

  String _formatStatusSubtitle(String status) {
    switch (status.toLowerCase()) {
      case 'dialing':
        return 'Calling...';
      case 'ringing':
        return 'Ringing...';
      case 'waiting':
        return 'Waiting in queue...';
      case 'initiated':
        return 'Connecting...';
      case 'completed':
      case 'ended':
        return 'Call ended';
      case 'cancelled':
      case 'dismissed':
        return 'Call cancelled';
      case 'rejected':
      case 'declined':
        return 'Call request declined';
      case 'busy':
        return 'Currently busy. Please try again.';
      case 'missed':
      case 'timeout':
        return 'No answer';
      case 'failed':
        return 'Unable to connect';
      default:
        return 'Closing...';
    }
  }

  Widget _buildEndOption({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: iconColor.withValues(alpha: 0.2)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: iconColor.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 20),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14, color: Color(0xFF1A1A2E))),
                  const SizedBox(height: 2),
                  Text(subtitle, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: Colors.grey.shade400),
          ],
        ),
      ),
    );
  }



  void _showSwitchToChatDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.chat_bubble_rounded, color: AppColors.primaryColor, size: 22),
            SizedBox(width: 10),
            Text('Switch to Chat'.tr, style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
          'End the current call and start a chat session with ${controller.providerName ?? "Astrologer"}?',
          style: const TextStyle(fontSize: 14, color: Colors.black87),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel'.tr, style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.of(ctx).pop();
              _switchToChat();
            },
            icon: const Icon(Icons.chat_bubble_rounded, size: 16),
            label: Text('Switch'.tr),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryColor,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }


  Future<void> _switchToChat() async {
    controller.session.isSwitchingChannel = true;
    final providerId = controller.providerId;
    final providerName = controller.providerName ?? 'Astrologer';
    final providerImage = controller.providerImage ?? '';
    final int subSessionId = controller.subSessionId ?? PackageSessionService.activeSubSessionId ?? 0;

    // Show loader
    Get.dialog(const Center(child: CircularProgressIndicator(color: AppColors.deepPink)), barrierDismissible: false);
    
    final bool isPackage = controller.isPackageCall ||
        (subSessionId > 0) ||
        (PackageSessionService.activeSubSessionId != null && PackageSessionService.activeSubSessionId! > 0);

    try {
      if (subSessionId > 0 && isPackage) {
        // Atomic Switch API on Backend:
        // Automatically completes CallSession, marks call_status = disconnected,
        // broadcasts CallEnded to astrologer, and creates ChatSession!
        final switchData = await PackageSessionService.switchChannel(
          subSessionId: subSessionId,
          fromChannel: 'call',
          toChannel: 'chat',
        );

        // Teardown local call WebRTC state
        controller.cleanUp();

        // Restore active package sub session ID for the new chat
        PackageSessionService.activeSubSessionId = subSessionId;

        final chatSession = switchData['chat_session'];
        final int activeChatSessionId = int.tryParse(
          switchData['chat_session_id']?.toString() ??
          (chatSession is Map ? chatSession['id']?.toString() : null) ??
          switchData['session_id']?.toString() ??
          switchData['sub_session']?['chat_session_id']?.toString() ??
          '',
        ) ?? 0;
        final String chatInitialStatus = (chatSession is Map ? chatSession['status']?.toString() : null) ?? 'initiated';

        if (Get.isDialogOpen ?? false) Get.back(); // Dismiss loader

        // Replace CallScreen with ChatScreen
        Get.off(
          () => ChatScreen(
            astrologerName: providerName,
            astrologerImage: providerImage,
            sessionId: activeChatSessionId,
            initialStatus: chatInitialStatus,
            isPackageChat: true,
            subSessionId: subSessionId,
          ),
          binding: ChatBinding(),
        );
        return;
      }

      // Normal non-package call switch
      if (controller.status.value == 'ongoing') {
        await controller.endCall();
      } else {
        await controller.cancelCall();
      }

      final apiClient = Get.find<ApiClient>();
      int activeChatSessionId = 0;
      String chatInitialStatus = 'initiated';

      final response = await apiClient.post(
        AppUrls.initiateChat,
        data: {'provider_id': providerId},
      );
      if (response.isSuccess && response.body != null) {
        final body = response.body['data'] ?? response.body;
        final session = body['session'] ?? body;
        activeChatSessionId = int.tryParse(session['id']?.toString() ?? '') ?? 0;
        chatInitialStatus = session['status']?.toString() ?? 'initiated';
      }

      if (Get.isDialogOpen ?? false) Get.back(); // Dismiss loader

      Get.off(
        () => ChatScreen(
          astrologerName: providerName,
          astrologerImage: providerImage,
          sessionId: activeChatSessionId,
          initialStatus: chatInitialStatus,
          isPackageChat: false,
        ),
        binding: ChatBinding(),
      );
    } catch (e) {
      if (Get.isDialogOpen ?? false) Get.back();
      CustomSnackbar.showError("Failed to switch to chat: $e");
    } finally {
      controller.session.isSwitchingChannel = false;
      if (Get.isDialogOpen ?? false) {
        Get.back();
      }
    }
  }

  Widget _buildPulseCircle({required int delay}) {
    return TweenAnimationBuilder(
      tween: Tween<double>(begin: 1.0, end: 1.8),
      duration: Duration(seconds: 2 + delay),
      curve: Curves.easeOut,
      builder: (context, double value, child) {
        return Container(
          width: 140 * value,
          height: 140 * value,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: (0.15 * (2.0 - value))),
          ),
        );
      },
      onEnd: () {},
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onPressed,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onPressed,
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isActive ? Colors.white : Colors.white12,
              border: Border.all(color: Colors.white24),
            ),
            child: Icon(
              icon,
              color: isActive ? AppColors.primaryColor : Colors.white,
              size: 28,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 12),
        ),
      ],
    );
  }

  Widget _buildEndCallButton({required VoidCallback onPressed}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: onPressed,
          child: Container(
            width: 75,
            height: 75,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.red,
              boxShadow: [
                BoxShadow(
                  color: Colors.red.withValues(alpha: 0.4),
                  blurRadius: 15,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: const Icon(
              Icons.call_end,
              color: Colors.white,
              size: 36,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text('End'.tr,
          style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
