import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:astro_user/core/constants/app_urls.dart';
import 'package:astro_user/core/services/network/api_client.dart';
import 'package:astro_user/core/services/websocket/websocket_service.dart';
import 'package:astro_user/core/services/local_notification_service.dart';
import 'package:astro_user/core/services/permissions/app_permission_service.dart';
import 'package:astro_user/core/utils/logger.dart';
import 'package:astro_user/core/utils/custom_snackbar.dart';
import 'package:astro_user/features/call/presentation/widgets/floating_call_bubble.dart';
import 'package:astro_user/features/live/presentation/controllers/live_controller.dart';
import 'package:astro_user/features/call/presentation/pages/call_screen.dart';
import 'package:astro_user/core/utils/session_bottom_sheet_helper.dart';
import 'package:astro_user/features/chat/presentation/pages/chat_screen.dart';
import 'package:astro_user/features/chat/presentation/bindings/chat_binding.dart';
import 'call_controller.dart';
import 'package:astro_user/routes/app_routes.dart';
import 'package:astro_user/routes/route_helper.dart';
import 'package:astro_user/features/wallet/presentation/widgets/recharge_bottom_sheet.dart';

class CallWebRTCController extends GetxController {
  final ApiClient _apiClient = Get.find<ApiClient>();
  CallController get _orchestrator => Get.find<CallController>();

  var isInitiatingLiveCall = false.obs;
  bool _isCheckingCurrentSession = false;

  void _popCallScreenIfVisible(bool wasCallScreenVisible) {
    if (wasCallScreenVisible ||
        Get.currentRoute == '/CallScreen' ||
        Get.currentRoute == '/call-screen' ||
        Get.currentRoute == '/call' ||
        Get.currentRoute == AppRoutes.callScreen) {
      if (Get.isDialogOpen ?? false) Get.back();
      if (Get.previousRoute.isNotEmpty &&
          Get.previousRoute != '/' &&
          Get.previousRoute != AppRoutes.splash) {
        Get.back();
      } else {
        Get.offAllNamed(RouteHelper.getDashboardRoute());
      }
    }
  }

  Future<void> initiateLiveCall({
    required int providerId,
    required String providerName,
    required String providerImage,
    required int liveSessionId,
  }) async {
    try {
      final hasMicPermission =
          await AppPermissionService.ensureMicrophonePermission();
      if (!hasMicPermission) {
        return;
      }

      _orchestrator.session.isSummaryShown = false;
      _orchestrator.session.providerId = providerId;
      _orchestrator.session.providerName = providerName;
      _orchestrator.session.providerImage = providerImage;
      _orchestrator.session.isPackageCall = false;
      _orchestrator.session.isLiveCall = true;
      _orchestrator.session.liveSessionId = liveSessionId;

      isInitiatingLiveCall.value = true;

      // Mute LiveKit audio and ensure microphone FGS is active before grabbing mic hardware
      if (Get.isRegistered<LiveController>()) {
        Get.find<LiveController>().isAudioOn.value = false;
      }
      await _orchestrator.session.showOngoingNotification();

      // Delay to ensure any UI or LiveKit state updates before grabbing the microphone hardware
      await Future.delayed(const Duration(milliseconds: 1500));
      
      final offerDescription = await _orchestrator.webrtcService.createOffer(0);

      final response = await _apiClient.post(
        AppUrls.initiateCall,
        data: {
          'provider_id': providerId,
          'offer': offerDescription.sdp,
          'live_session_id': liveSessionId,
        },
        handleError: true,
        showErrorScreen: false,
      );

      isInitiatingLiveCall.value = false;

      if (response.isSuccess) {
        final bodyMap = response.body;
        final sessionData = bodyMap is Map 
            ? (bodyMap['session'] ?? bodyMap['call_session'] ?? bodyMap['data']?['session'] ?? bodyMap['data']?['call_session']) 
            : null;
        if (sessionData != null) {
          _orchestrator.session.sessionId = int.tryParse(sessionData['id']?.toString() ?? '') ?? 0;
          _orchestrator.webrtcService.activeSessionId = _orchestrator.sessionId;
          
          final sessionStatus = sessionData['status']?.toString() ?? 'initiated';

          if (sessionStatus == 'waiting') {
            _orchestrator.status.value = 'waiting';
            CustomSnackbar.showInfo('Astrologer busy. You are in queue.');
          } else {
            _orchestrator.status.value = 'ringing';
            // Do not play ringtone for live call, just wait
            // _orchestrator.session.startRingtone(isIncoming: false);
          }
          _orchestrator.session.startRingingTimeout();
          _orchestrator.minimizeToBubble(
            Get.context!,
            _orchestrator.session.providerName ?? 'Astrologer',
            _orchestrator.session.providerImage ?? '',
            shouldPop: false,
          );
        }
      } else {
        _orchestrator.status.value = 'idle';
        final errorMessage = response.body?['message']?.toString() ?? 'Failed to initiate live call.';
        _orchestrator.session.cleanUp();
        
        if (errorMessage.toLowerCase().contains('insufficient balance')) {
          CustomSnackbar.showError(errorMessage);
          Get.bottomSheet(
            const RechargeBottomSheet(),
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
          );
        } else {
          CustomSnackbar.showError(errorMessage);
        }
      }
    } catch (e) {
      Logger.e('CallWebRTCController: initiateLiveCall error -> $e');
      isInitiatingLiveCall.value = false;
      _orchestrator.status.value = 'idle';
      _orchestrator.session.cleanUp();
      CustomSnackbar.showError(
        'Could not start call audio. Please check microphone permission and try again.',
      );
    }
  }

  Future<void> initiateCall({
    required int providerId,
    required String providerName,
    required String providerImage,
    bool isPackageSession = false,
  }) async {
    try {
      final hasMicPermission =
          await AppPermissionService.ensureMicrophonePermission();
      if (!hasMicPermission) {
        _orchestrator.status.value = 'idle';
        final wasVisible = _orchestrator.isCallScreenVisible;
        _orchestrator.session.cleanUp();
        if (wasVisible) Get.back();
        return;
      }

      _orchestrator.session.isSummaryShown = false;
      _orchestrator.session.providerId = providerId;
      _orchestrator.session.providerName = providerName;
      _orchestrator.session.providerImage = providerImage;
      _orchestrator.session.isPackageCall = isPackageSession;

      _orchestrator.status.value = 'dialing';
      await _orchestrator.session.showOngoingNotification();
      final offerDescription = await _orchestrator.webrtcService.createOffer(0);

      // Unified endpoint: POST /call/initiate
      // When isPackageSession is true, flag it so backend marks session as prepaid and attaches PackageSubSession
      final response = await _apiClient.post(
        AppUrls.initiateCall,
        data: {
          'provider_id': providerId,
          'offer': offerDescription.sdp,
          if (isPackageSession) 'is_package_session': true,
          if (isPackageSession) 'is_package': true,
        },
        handleError: true,
        showErrorScreen: false,
      );

      if (response.isSuccess) {
        final bodyMap = response.body;
        final sessionData = bodyMap is Map 
            ? (bodyMap['session'] ?? bodyMap['call_session'] ?? bodyMap['data']?['session'] ?? bodyMap['data']?['call_session']) 
            : null;
        if (sessionData != null) {
          _orchestrator.session.sessionId = int.tryParse(sessionData['id']?.toString() ?? '') ?? 0;
          _orchestrator.webrtcService.activeSessionId = _orchestrator.sessionId;
          // Detect session_type from new API response
          final sType = sessionData['session_type']?.toString();
          _orchestrator.session.isPackageCall = sType == 'prepaid' || isPackageSession;

          // Save activeSubSessionId if returned by backend for package calls
          final subSessionData = bodyMap is Map ? (bodyMap['sub_session'] ?? bodyMap['data']?['sub_session']) : null;
          final subSessionId = int.tryParse(subSessionData?['id']?.toString() ?? bodyMap?['sub_session_id']?.toString() ?? bodyMap?['data']?['sub_session_id']?.toString() ?? '');
          if (subSessionId != null && subSessionId > 0) {
            _orchestrator.subSessionId = subSessionId;
            PackageSessionService.activeSubSessionId = subSessionId;
          }

          final sessionStatus = sessionData['status']?.toString() ?? 'initiated';

          if (sessionStatus == 'waiting') {
            _orchestrator.status.value = 'waiting';
            CustomSnackbar.showInfo('Astrologer busy. You are in queue.');
          } else {
            _orchestrator.status.value = 'ringing';
            _orchestrator.session.startRingtone(isIncoming: false);
          }
          _orchestrator.session.startRingingTimeout();
        }
      } else {
        _orchestrator.status.value = 'idle';
        final errorMessage = response.body?['message']?.toString() ?? 'Failed to initiate call.';
        final wasVisible = _orchestrator.isCallScreenVisible;
        _orchestrator.session.cleanUp();
        if (wasVisible) Get.back();

        if (errorMessage.toLowerCase().contains('insufficient balance')) {
          CustomSnackbar.showError(errorMessage);
          Get.bottomSheet(
            const RechargeBottomSheet(),
            isScrollControlled: true,
            backgroundColor: Colors.transparent,
          );
        } else {
          CustomSnackbar.showError(errorMessage);
        }
      }
    } catch (e) {
      Logger.e('CallWebRTCController: initiateCall error -> $e');
      _orchestrator.status.value = 'idle';
      final wasVisible = _orchestrator.isCallScreenVisible;
      _orchestrator.session.cleanUp();
      if (wasVisible) Get.back();
      CustomSnackbar.showError(
        'Could not start call audio. Please check microphone permission and try again.',
      );
    }
  }

  bool _isCancelling = false;

  Future<void> cancelCall({bool showSnackbar = true}) async {
    if (_isCancelling) return;
    _isCancelling = true;

    final sid = _orchestrator.sessionId;
    if (sid == null || sid <= 0) {
      final wasVisible = _orchestrator.isCallScreenVisible;
      _orchestrator.session.cleanUp();
      if (wasVisible) Get.back();
      _isCancelling = false;
      return;
    }
    try {
      final response = await _apiClient.post(
        AppUrls.cancelCall(sid),
        handleError: false,
        showErrorScreen: false,
      );
      if (response.isSuccess) {
        _orchestrator.status.value = 'cancelled';
        if (showSnackbar) {
          CustomSnackbar.showSuccess('Call cancelled.');
        }
      }
    } catch (e) {
    } finally {
      final wasVisible = _orchestrator.isCallScreenVisible;
      _orchestrator.session.cleanUp();
      if (wasVisible) Get.back();
      _isCancelling = false;
    }
  }

  Future<void> endCall() async {
    if (_orchestrator.sessionId == null) {
      final wasCallScreenVisible = _orchestrator.isCallScreenVisible;
      _orchestrator.session.isSwitchingChannel = false;
      _orchestrator.session.cleanUp();
      FloatingCallBubble.dismiss(stopForegroundService: true);
      _popCallScreenIfVisible(wasCallScreenVisible);
      return;
    }
    try {
      // Unified endpoint: POST /call/{sessionId}/end
      // Backend auto-detects session_type (normal/prepaid) and settles billing accordingly
      final response = await _apiClient.post(
          AppUrls.endCallSession(_orchestrator.sessionId!),
          handleError: true,
          showErrorScreen: false,
      );
      if (response.isSuccess) {
        _orchestrator.session.isSwitchingChannel = false;
        if (_orchestrator.session.isSummaryShown) {
          _popCallScreenIfVisible(_orchestrator.isCallScreenVisible);
          return;
        }
        _orchestrator.session.isSummaryShown = true;
        _orchestrator.status.value = 'completed';
        
        final wasCallScreenVisible = _orchestrator.isCallScreenVisible;
        _orchestrator.session.cleanUp();
        FloatingCallBubble.dismiss(stopForegroundService: true);
        _popCallScreenIfVisible(wasCallScreenVisible);
      } else {
        _orchestrator.session.isSwitchingChannel = false;
        final wasCallScreenVisible = _orchestrator.isCallScreenVisible;
        _orchestrator.session.cleanUp();
        FloatingCallBubble.dismiss(stopForegroundService: true);
        _popCallScreenIfVisible(wasCallScreenVisible);
      }
    } catch (e) {
      Logger.e('CallWebRTCController: endCall error -> $e');
      final wasCallScreenVisible = _orchestrator.isCallScreenVisible;
      _orchestrator.session.isSwitchingChannel = false;
      _orchestrator.session.cleanUp();
      FloatingCallBubble.dismiss(stopForegroundService: true);
      _popCallScreenIfVisible(wasCallScreenVisible);
    }
  }

  Future<void> terminateChannelOnly() async {
    // Unified endpoint: /call/{id}/end handles session_type automatically
    await endCall();
  }

  Future<void> terminateEntireSession() async {
    // Unified endpoint: /call/{id}/end handles both normal & prepaid session_type
    await endCall();
  }

  Future<void> handleCallAccepted(String answerSdp) async {
    _orchestrator.session.isSwitchingChannel = false;
    _orchestrator.session.isSummaryShown = false;
    await _orchestrator.session.stopRingtone();
    _orchestrator.session.ringingTimer?.cancel();
    _orchestrator.isAcceptedLocally = true;
    _orchestrator.status.value = 'ongoing';
    _orchestrator.durationSeconds.value = 0;

    final acceptedMillis = DateTime.now().millisecondsSinceEpoch;
    final currentSid = _orchestrator.sessionId;
    if (currentSid != null && currentSid > 0) {
      LocalNotificationService.cancelIncomingCallNotification(currentSid);
    }
    _orchestrator.session.startCallTimer(startedAtMillis: acceptedMillis);
    _orchestrator.session.showOngoingNotification(startedAtMillis: acceptedMillis);

    // Update FloatingCallBubble to reflect active call
    FloatingCallBubble.updateStatus('ongoing');

    // If CallScreen is currently not visible, navigate directly to CallScreen
    if (!_orchestrator.isCallScreenVisible) {
      Get.toNamed(AppRoutes.callScreen);
    }

    try {
      await _orchestrator.webrtcService.setRemoteAnswer(answerSdp);
      _orchestrator.webrtcService.toggleSpeaker(
        _orchestrator.isSpeakerOn.value,
      );
    } catch (e) {
      Logger.e('CallWebRTCController: error in setRemoteAnswer -> $e');
    }
  }

  Future<void> checkCurrentActiveCallSession() async {
    if (_isCheckingCurrentSession) return;
    _isCheckingCurrentSession = true;
    try {
      final response = await _apiClient.get(AppUrls.currentCallSession, handleError: false, showErrorScreen: false);
      if (response.isSuccess && response.body != null) {
        final bodyMap = response.body;
        final session = bodyMap is Map 
            ? (bodyMap['data'] is Map 
                ? (bodyMap['data']['session'] ?? (bodyMap['data']['id'] != null ? bodyMap['data'] : null))
                : (bodyMap['session'] ?? (bodyMap['id'] != null ? bodyMap : null)))
            : null;
        if (session != null) {
          final sessionStatus = session['status']?.toString();
          if (sessionStatus == 'ongoing' || sessionStatus == 'ringing' || sessionStatus == 'dialing' || sessionStatus == 'waiting') {
            if (Get.isRegistered<LiveController>()) {
              Get.find<LiveController>().isAudioOn.value = false;
            }
            _orchestrator.session.isSummaryShown = false;
            _orchestrator.session.sessionId = int.tryParse(session['id']?.toString() ?? '');
            _orchestrator.webrtcService.activeSessionId = _orchestrator.sessionId;
            if (_orchestrator.isAcceptedLocally && (sessionStatus == 'initiated' || sessionStatus == 'ringing' || sessionStatus == 'dialing')) {
              debugPrint('[CallWebRTCController] User call already accepted locally. Keeping status=${_orchestrator.status.value}');
            } else {
              _orchestrator.status.value = sessionStatus!;
            }
            
            // New API: use session_type field. Fallback to old flags for backward compatibility.
            final sType = session['session_type']?.toString();
            _orchestrator.session.isPackageCall = 
                sType == 'prepaid' ||
                session['is_prepaid'] == true ||
                session['is_package_session'] == true ||
                session['billing_mode'] == 'prepaid';
                
            _orchestrator.session.isLiveCall = sType == 'live';
            _orchestrator.session.liveSessionId = int.tryParse(session['live_session_id']?.toString() ?? '');
            
            _orchestrator.session.providerId = int.tryParse(session['provider_id']?.toString() ?? '');
            final provider = session['provider'];
            _orchestrator.session.providerName = provider?['name']?.toString() ?? 'Astrologer';
            _orchestrator.session.providerImage = provider?['image']?.toString() ?? provider?['profile_image']?.toString() ?? '';
            
            if (sessionStatus == 'ongoing') {
              final startedAtStr = session['started_at']?.toString();
              int? startedAtMillis;
              if (startedAtStr != null) {
                final startedAt = DateTime.tryParse(startedAtStr)?.toLocal();
                if (startedAt != null) {
                  startedAtMillis = startedAt.millisecondsSinceEpoch;
                  _orchestrator.durationSeconds.value = DateTime.now().difference(startedAt).inSeconds;
                  _orchestrator.session.startCallTimer(startedAtMillis: startedAtMillis);
                }
              }

              final hasMic = await AppPermissionService.isMicrophoneGranted();
              if (hasMic) {
                if (startedAtMillis != null) {
                  _orchestrator.session.showOngoingNotification(startedAtMillis: startedAtMillis);
                }
                final answer = session['answer']?.toString() ?? session['answer_sdp']?.toString();
                if (answer != null && answer.isNotEmpty) {
                  if (_orchestrator.webrtcService.peerConnection == null &&
                      !_orchestrator.webrtcService.isStreamInitializing) {
                    await _orchestrator.webrtcService.createOffer(_orchestrator.sessionId!);
                    await _orchestrator.webrtcService.setRemoteAnswer(answer);
                    _orchestrator.webrtcService.toggleSpeaker(_orchestrator.isSpeakerOn.value);
                  }
                }
              } else {
                Logger.w('CallWebRTCController: Mic permission missing during active call resume.');
                if (_orchestrator.isCallScreenVisible) {
                  await AppPermissionService.ensureMicrophonePermission();
                }
              }

              // Process missed ICE candidates from API response
              if (session['ice_candidates'] is List) {
                 final candidatesList = session['ice_candidates'] as List;
                 for (var ice in candidatesList) {
                   final candidateStr = ice['candidate'];
                   if (candidateStr != null) {
                     _orchestrator.webrtcService.addRemoteCandidate(candidateStr.toString());
                   }
                 }
              }
            } else if (sessionStatus == 'ringing' || sessionStatus == 'dialing') {
              if (!_orchestrator.session.isLiveCall) {
                _orchestrator.session.startRingtone(isIncoming: false);
              }
              _orchestrator.session.startRingingTimeout();
            }
            
            final minutes = (_orchestrator.durationSeconds.value ~/ 60).toString().padLeft(2, '0');
            final seconds = (_orchestrator.durationSeconds.value % 60).toString().padLeft(2, '0');
            LocalNotificationService.showOngoingCallNotification(
              sessionId: _orchestrator.sessionId!,
              title: '${_orchestrator.session.providerName} • ${_orchestrator.session.isLiveCall ? "Live Audio Call" : "Call"}',
              body: 'Tap to return to call session',
              startedAtMillis: () {
                if (sessionStatus == 'ongoing' && session['started_at'] != null) {
                  String isoUtc = session['started_at'].toString().trim().replaceAll(' ', 'T');
                  if (!isoUtc.endsWith('Z') && !isoUtc.contains('+') && !isoUtc.contains('-')) isoUtc += 'Z';
                  return DateTime.tryParse(isoUtc)?.toLocal().millisecondsSinceEpoch;
                }
                return null;
              }(),
            );

            if (!_orchestrator.isCallScreenVisible) {
              FloatingCallBubble.show(
                context: Get.context!,
                sessionId: _orchestrator.sessionId!,
                name: _orchestrator.session.providerName ?? 'Astrologer',
                imageUrl: _orchestrator.session.providerImage ?? "",
                startedAt: session['started_at']?.toString(),
                status: _orchestrator.status.value,
                onTap: () {
                  FloatingCallBubble.dismiss();
                  Get.toNamed(AppRoutes.callScreen);
                },
              );
            }
          } else {
            _orchestrator.session.cleanUp();
          }
        } else {
          _orchestrator.session.cleanUp();
        }
      } else {
        _orchestrator.session.cleanUp();
      }
    } catch (e) {
    } finally {
      _isCheckingCurrentSession = false;
    }
  }
}
