import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:get/get.dart';
import 'package:astro_user/core/constants/app_urls.dart';
import 'package:astro_user/core/services/network/api_client.dart';
import 'package:astro_user/core/services/websocket/websocket_service.dart';
import 'package:astro_user/core/services/websocket/websocket_state.dart';
import 'package:astro_user/core/services/local_notification_service.dart';
import 'package:astro_user/core/services/sound_vibration_service.dart';
import 'package:astro_user/core/utils/logger.dart';
import 'package:astro_user/core/utils/call_time_utils.dart';
import 'package:astro_user/core/utils/custom_snackbar.dart';
import 'package:astro_user/features/call/presentation/widgets/floating_call_bubble.dart';
import 'package:astro_user/features/live/presentation/controllers/live_controller.dart';
import 'package:astro_user/features/call/presentation/pages/call_screen.dart';
import 'package:astro_user/core/services/foreground_task_service.dart';
import 'call_controller.dart';
import 'call_webrtc_controller.dart';
import 'package:astro_user/routes/app_routes.dart';
import 'package:astro_user/routes/route_helper.dart';
import 'package:astro_user/core/services/storage/shared_prefs.dart';
import 'package:astro_user/core/constants/app_constants.dart';
import 'package:astro_user/core/utils/session_bottom_sheet_helper.dart';
import 'package:astro_user/core/services/diagnostics/audio_debug_logger.dart';
import 'package:astro_user/core/services/webrtc/call_transport.dart';
import 'package:astro_user/core/services/webrtc/telecom_call_bridge.dart';

class CallSessionController extends GetxController with WidgetsBindingObserver {
  final RxString status = 'idle'.obs;
  final RxInt durationSeconds = 0.obs;
  final RxBool isRemoteMuted = false.obs;
  final RxBool isReconnecting = false.obs;
  static const Duration _reconnectGraceDuration = Duration(seconds: 45);
  Timer? _reconnectGraceTimer;
  int? _subscribedCallChannelSessionId;

  bool isCallScreenVisible = false;
  bool isAcceptedLocally = false;
  bool isPackageCall = false;
  bool isLiveCall = false;
  bool isChatAlsoActive = false;
  bool isSwitchingChannel = false;
  Timer? _switchTimeoutTimer;

  void setSwitchingChannel(bool value) {
    isSwitchingChannel = value;
    _switchTimeoutTimer?.cancel();
    if (value) {
      _switchTimeoutTimer = Timer(const Duration(seconds: 5), () {
        isSwitchingChannel = false;
      });
    }
  }

  int? activeChatSessionId;
  int? subSessionId;

  int? sessionId;
  int? liveSessionId;
  int? providerId;
  String? providerName;
  String? providerImage;

  Timer? callTimer;
  Timer? ringingTimer;
  bool isSummaryShown = false;
  bool _isCleaningUp = false;
  int _cleanupGen = 0;
  int? _lastEndedSessionId;

  StreamSubscription? _acceptedSubscription;
  StreamSubscription? _dismissedSubscription;
  StreamSubscription? _iceSubscription;
  StreamSubscription? _sdpSubscription;
  StreamSubscription? _mediaStatusSubscription;
  StreamSubscription? _endedSubscription;
  StreamSubscription? _endedSessionIdSubscription;
  StreamSubscription? _statusUpdateSubscription;
  StreamSubscription? _packageTerminatedSub;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  late final void Function(dynamic) _fgsTaskDataCallback;

  CallController get _orchestrator => Get.find<CallController>();
  ApiClient get _apiClient => Get.find<ApiClient>();

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    setupWebSocketListeners();
    _setupReconnectListeners();
    _packageTerminatedSub = WebSocketService.isPackageSessionTerminated.listen((isTerminated) {
      if (isTerminated && isPackageCall) {
        handlePackageTerminated();
      }
    });
    _fgsTaskDataCallback = (data) {
      if (data is Map) {
        if (data['action'] == 'hangup') {
          if (sessionId != null) {
            if (status.value == 'dialing' ||
                status.value == 'ringing' ||
                status.value == 'waiting') {
              _orchestrator.webrtc.cancelCall();
            } else {
              _orchestrator.webrtc.endCall();
            }
          }
        } else if (data['action'] == 'tap') {
          if (providerId != null &&
              !isCallScreenVisible &&
              Get.currentRoute != AppRoutes.callScreen &&
              (status.value == 'ongoing' ||
                  status.value == 'ringing' ||
                  status.value == 'dialing' ||
                  status.value == 'waiting')) {
            FloatingCallBubble.dismiss(stopForegroundService: false);
            Get.toNamed(AppRoutes.callScreen);
          }
        }
      }
    };
    ForegroundTaskService.listenTaskData(_fgsTaskDataCallback);
  }

  void setupWebSocketListeners() {
    _acceptedSubscription = WebSocketService.callAcceptedData.listen((data) async {
      if (data.isNotEmpty &&
          (status.value == 'dialing' ||
              status.value == 'ringing' ||
              status.value == 'waiting')) {
        final session = data['session'];
        if (session != null) {
          final incomingSessionId = int.tryParse(session['id']?.toString() ?? '');
          final bool isMatchingSession = (sessionId == null || sessionId == 0 || incomingSessionId == sessionId);
          if (isMatchingSession && incomingSessionId != null && incomingSessionId > 0) {
            if (sessionId == null || sessionId == 0) {
              sessionId = incomingSessionId;
              _orchestrator.sessionId = incomingSessionId;
              _orchestrator.webrtcService.activeSessionId = incomingSessionId;
            }
            String? answer = data['answer']?.toString() ?? session['answer']?.toString();
            if (answer == null || answer.isEmpty) {
              try {
                final response = await _apiClient.get(AppUrls.currentCallSession, handleError: false, showErrorScreen: false);
                if (response.isSuccess && response.body != null) {
                  final dataMap = response.body['data'] ?? response.body;
                  final activeSession = dataMap['session'] ?? dataMap;
                  answer = activeSession['answer']?.toString() ?? activeSession['answer_sdp']?.toString();
                }
              } catch (e) {}
            }
            if (answer != null && answer.isNotEmpty) {
              _orchestrator.webrtc.handleCallAccepted(answer);
            }
          }
        }
      }
    });

    _dismissedSubscription = WebSocketService.callDismissedData.listen((data) {
      if (data.isNotEmpty) {
        final session = data['session'];
        if (session != null) {
          final incomingId = int.tryParse(session['id']?.toString() ?? '');
          if (incomingId == sessionId) {
            final reason = data['reason']?.toString() ?? 'dismissed';
            handleCallDismissed(reason);
          }
        }
      }
    });

    _iceSubscription = WebSocketService.iceCandidateData.listen((data) {
      if (data.isNotEmpty) {
        final session = data['session'];
        if (session != null) {
          final incomingId = int.tryParse(session['id']?.toString() ?? '');
          if (incomingId == sessionId) {
            final candidate = data['candidate']?.toString();
            final receiverId = data['receiverId'] ?? data['receiver_id'];
            if (candidate != null && (receiverId == null || receiverId == WebSocketService.currentUserId)) {
              _orchestrator.webrtcService.addRemoteCandidate(candidate);
            }
          }
        }
      }
    });

    _sdpSubscription = WebSocketState.sdpUpdateData.listen((data) async {
      if (data.isNotEmpty) {
        final senderId = int.tryParse(
          (data['senderId'] ?? data['sender_id'])?.toString() ?? '',
        );
        if (senderId != null &&
            WebSocketState.currentUserId != null &&
            senderId == WebSocketState.currentUserId) {
          return;
        }
        final session = data['session'];
        final incomingId = int.tryParse(session?['id']?.toString() ?? data['session_id']?.toString() ?? '');
        if (incomingId != null && incomingId == sessionId) {
          final sdp = data['sdp']?.toString();
          final type = data['type']?.toString();
          if (sdp != null && sdp.isNotEmpty && type != null) {
            Logger.d('CallSessionController: Received WebRtcSdpUpdated type=$type for session $incomingId');
            if (type == 'offer') {
              final answer = await _orchestrator.webrtcService.handleIncomingOfferAndCreateAnswer(incomingId, sdp);
              if (answer != null) {
                final apiClient = Get.find<ApiClient>();
                await apiClient.post(
                  AppUrls.updateSdp(incomingId),
                  data: {
                    'sdp': answer.sdp,
                    'type': 'answer',
                  },
                  handleError: false,
                  showErrorScreen: false,
                );
                Logger.d('CallSessionController: Dispatched renegotiation answer.');
              }
            } else if (type == 'answer') {
              await _orchestrator.webrtcService.setRemoteAnswer(sdp);
              Logger.d('CallSessionController: Processed renegotiation answer.');
            }
          }
        }
      }
    });

    _mediaStatusSubscription = WebSocketState.callMediaStatusData.listen((data) {
      if (data.isEmpty) return;
      final incomingId = int.tryParse(data['session_id']?.toString() ?? '');
      if (incomingId == null || sessionId == null || incomingId != sessionId) {
        return;
      }
      final role = data['role']?.toString().toLowerCase();
      // User is 'consumer'; ignore self-echoes even if X-Socket-ID was absent.
      if (role == 'consumer') return;
      final rawMuted = data['is_muted'];
      if (rawMuted is bool) {
        isRemoteMuted.value = rawMuted;
      } else if (rawMuted != null) {
        isRemoteMuted.value = rawMuted.toString().toLowerCase() == 'true' ||
            rawMuted.toString() == '1';
      }
    });

    _endedSubscription = WebSocketService.callEndedData.listen((data) {
      if (data.isNotEmpty) {
        final session = data['session'];
        final incomingId = int.tryParse((session != null ? session['id'] : null)?.toString() ?? '') ??
            int.tryParse(data['session_id']?.toString() ?? '') ??
            int.tryParse(data['id']?.toString() ?? '');
        if (incomingId != null &&
            incomingId > 0 &&
            sessionId != null &&
            sessionId! > 0 &&
            incomingId == sessionId) {
          handleCallEnded(data);
        } else if (incomingId != null &&
            incomingId > 0 &&
            (sessionId == null || sessionId == 0) &&
            status.value != 'dialing') {
          handleCallEnded(data);
        } else if (incomingId == null && sessionId != null && sessionId! > 0) {
          // Keep hangup fallback for events that omit session_id (e.g. ForegroundTaskService hangup)
          handleCallEnded(data);
        }
      }
    });

    _endedSessionIdSubscription = WebSocketService.callEndedSessionId.listen((endedId) {
      if (endedId > 0 && sessionId != null && sessionId! > 0 && endedId == sessionId) {
        handleCallEnded({'session_id': endedId});
      }
    });

    _statusUpdateSubscription = WebSocketService.callSessionStatusUpdates.listen((statusMap) {
      final currentId = sessionId;
      if (currentId != null && currentId > 0) {
        final st = statusMap[currentId]?.toLowerCase();
        if (st == 'completed' || st == 'ended') {
          handleCallEnded({'session_id': currentId, 'status': st});
        } else if (st == 'dismissed' || st == 'rejected' || st == 'cancelled') {
          handleCallDismissed(st!);
        }
      }
    });
  }

  void handleCallDismissed(String reason) {
    if (isSwitchingChannel) return;
    status.value = reason;
    final wasCallScreenVisible = isCallScreenVisible;
    cleanUp();
    if (wasCallScreenVisible ||
        Get.currentRoute.toLowerCase().contains('call') ||
        Get.currentRoute == AppRoutes.callScreen) {
      while (Get.isDialogOpen ?? false) {
        Get.back();
      }
      if (Get.key.currentState?.canPop() ?? false) {
        Get.back();
      } else {
        Get.offAllNamed(RouteHelper.getDashboardRoute());
      }
      Future.delayed(const Duration(milliseconds: 300), () {
        if (Get.currentRoute.toLowerCase().contains('call') ||
            Get.currentRoute == AppRoutes.callScreen) {
          Get.offAllNamed(RouteHelper.getDashboardRoute());
        }
      });
    }
    final normalized = reason.toLowerCase();
    if (normalized == 'cancelled') {
      CustomSnackbar.showInfo('Call cancelled.');
    } else if (normalized == 'busy') {
      CustomSnackbar.showInfo('Astrologer is currently busy. Please try again.');
    } else if (normalized == 'rejected' || normalized == 'declined') {
      CustomSnackbar.showInfo('Call request declined.');
    } else {
      CustomSnackbar.showError('Call ended.');
    }
  }

  void handleCallEnded(Map<String, dynamic> data) {
    if (isSwitchingChannel) return;
    final session = data['session'];
    final int? endedId = int.tryParse((session != null ? session['id'] : null)?.toString() ?? '') ??
        int.tryParse(data['session_id']?.toString() ?? '') ??
        int.tryParse(data['id']?.toString() ?? '') ??
        sessionId;
    if (isSummaryShown) return;
    if (endedId != null && endedId > 0 && _lastEndedSessionId == endedId) return;
    if (status.value == 'idle' && sessionId == null && !_orchestrator.webrtcService.hasActiveResources) {
      return;
    }
    if (endedId != null && endedId > 0) {
      _lastEndedSessionId = endedId;
    }
    isSummaryShown = true;
    status.value = 'completed';
    CustomSnackbar.showInfo('Call ended.');
    
    final wasCallScreenVisible = isCallScreenVisible;
    cleanUp();
    FloatingCallBubble.dismiss(stopForegroundService: true);
    if (wasCallScreenVisible ||
        Get.currentRoute.toLowerCase().contains('call') ||
        Get.currentRoute == AppRoutes.callScreen) {
      while (Get.isDialogOpen ?? false) {
        Get.back();
      }
      if (Get.key.currentState?.canPop() ?? false) {
        Get.back();
      } else {
        Get.offAllNamed(RouteHelper.getDashboardRoute());
      }
      Future.delayed(const Duration(milliseconds: 300), () {
        if (Get.currentRoute.toLowerCase().contains('call') ||
            Get.currentRoute == AppRoutes.callScreen) {
          Get.offAllNamed(RouteHelper.getDashboardRoute());
        }
      });
    }
  }

  void handlePackageTerminated() {
    if (isSwitchingChannel) return;
    status.value = 'completed';
    cleanUp();
    if (isCallScreenVisible) Get.back();
    Get.dialog(
      AlertDialog(
        title: Text("Session Expired".tr),
        content: Text("Your prepaid package session has expired. Conversation has ended.".tr),
        actions: [
          TextButton(onPressed: () => Get.back(), child: Text("OK".tr)),
        ],
      ),
    );
  }

  void startRingingTimeout() {
    ringingTimer?.cancel();
    ringingTimer = Timer(const Duration(seconds: 45), () {
      if (status.value == 'ringing' || status.value == 'dialing' || status.value == 'waiting') {
        status.value = 'missed';
        CustomSnackbar.showError('Call unanswered.');

        // Immediately notify backend & astrologer so ringing CallKit is dismissed
        if (Get.isRegistered<CallWebRTCController>()) {
          Get.find<CallWebRTCController>().cancelCall(showSnackbar: false);
        } else {
          final wasVisible = isCallScreenVisible;
          cleanUp();
          if (wasVisible) Get.back();
        }
      }
    });
  }

  StreamSubscription? _globalTimerSub;

  void startCallTimer({int? startedAtMillis}) {
    callTimer?.cancel();
    _globalTimerSub?.cancel();
    _globalTimerSub = ForegroundTaskService.globalElapsedSeconds.listen((val) {
      if (val > 0) durationSeconds.value = val;
    });

    final sid = sessionId;
    if (sid == null) return;
    subscribeToCallChannel(sid);
    
    int? effectiveStartedAtMillis = startedAtMillis;
    if (effectiveStartedAtMillis != null) {
      final candidate = DateTime.fromMillisecondsSinceEpoch(effectiveStartedAtMillis);
      if (candidate.isAfter(DateTime.now())) {
        final fallbackSec = durationSeconds.value > 0
            ? durationSeconds.value
            : (ForegroundTaskService.globalElapsedSeconds.value > 0
                ? ForegroundTaskService.globalElapsedSeconds.value
                : 0);
        effectiveStartedAtMillis = CallTimeUtils.safeStartedAt(
          candidate,
          fallbackSeconds: fallbackSec,
        ).millisecondsSinceEpoch;
      }
      SharedPrefs.setInt('active_call_started_at_$sid', effectiveStartedAtMillis);
    } else {
      effectiveStartedAtMillis = SharedPrefs.getInt('active_call_started_at_$sid');
      if (effectiveStartedAtMillis == null ||
          DateTime.fromMillisecondsSinceEpoch(effectiveStartedAtMillis).isAfter(DateTime.now())) {
        final fallbackSec = durationSeconds.value > 0 ? durationSeconds.value : 0;
        effectiveStartedAtMillis = DateTime.now()
            .subtract(Duration(seconds: fallbackSec))
            .millisecondsSinceEpoch;
        SharedPrefs.setInt('active_call_started_at_$sid', effectiveStartedAtMillis);
      }
    }

    final safeFallback = durationSeconds.value < 0 ? 0 : durationSeconds.value;
    final DateTime startedAt = CallTimeUtils.safeStartedAt(
      DateTime.fromMillisecondsSinceEpoch(effectiveStartedAtMillis),
      fallbackSeconds: safeFallback,
    );
    final initialDiff = CallTimeUtils.computeElapsedSeconds(
      startedAt,
      fallbackSeconds: safeFallback,
    );
    if (initialDiff > durationSeconds.value || durationSeconds.value < 0) {
      durationSeconds.value = initialDiff;
    }

    callTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (ForegroundTaskService.globalElapsedSeconds.value == 0) {
        final diff = CallTimeUtils.computeElapsedSeconds(
          startedAt,
          fallbackSeconds: durationSeconds.value,
        );
        if (diff > durationSeconds.value) {
          durationSeconds.value = diff;
        } else {
          durationSeconds.value = durationSeconds.value < 0 ? 0 : durationSeconds.value + 1;
        }
      }
    });
  }

  Future<void> showOngoingNotification({
    int? startedAtMillis,
    bool allowStart = true,
  }) async {
    DateTime? startedAt;
    if (startedAtMillis != null) {
      startedAt = CallTimeUtils.safeStartedAt(
        DateTime.fromMillisecondsSinceEpoch(startedAtMillis),
        fallbackSeconds: durationSeconds.value,
      );
    }
    final name = providerName ?? 'Astrologer';
    await ForegroundTaskService.startActiveSessionNotification(
      title: 'Active Call with $name',
      type: 'Call',
      startedAt: startedAt,
      allowStart: allowStart,
      sessionId: sessionId,
    );
  }

  void startRingtone({required bool isIncoming}) {
    if (!isIncoming) {
      SoundVibrationService().startRingtone('audio/user_app_sound.mp3', loop: true, vibrate: true);
    }
  }

  Future<void> stopRingtone() => SoundVibrationService().stopRingtone();

  void cleanUp() {
    if (sessionId == null &&
        status.value == 'idle' &&
        !_orchestrator.webrtcService.hasActiveResources &&
        callTimer == null &&
        ringingTimer == null) {
      return;
    }
    if (_isCleaningUp && sessionId == null && !_orchestrator.webrtcService.hasActiveResources) {
      return;
    }
    _isCleaningUp = true;
    final int gen = ++_cleanupGen;
    final sid = sessionId;
    final statusValue = status.value;

    AudioDebugLogger.instance.logAsync(
      'CallSession',
      'cleanUp',
      extra: {'sessionId': sid, 'status': statusValue},
    );
    callTimer?.cancel();
    callTimer = null;
    _globalTimerSub?.cancel();
    _globalTimerSub = null;
    ringingTimer?.cancel();
    ringingTimer = null;
    LocalNotificationService.cancelOngoingCallNotification(sid);
    if (sid != null) {
      SharedPrefs.setBool('session_ended_$sid', true);
      SharedPrefs.remove('active_call_started_at_$sid');
    }
    durationSeconds.value = 0;
    FloatingCallBubble.dismiss(stopForegroundService: false);

    // Clear session identifiers immediately so no late WebSocket/UI events re-bind
    _orchestrator.webrtc.abortPendingInitiation();
    _orchestrator.isMuted.value = false;
    _orchestrator.isSpeakerOn.value = false;
    isRemoteMuted.value = false;
    isReconnecting.value = false;
    _reconnectGraceTimer?.cancel();
    _reconnectGraceTimer = null;
    unsubscribeFromCallChannel(sid);
    sessionId = null;
    subSessionId = null;
    PackageSessionService.activeSubSessionId = null;
    isAcceptedLocally = false;
    providerId = null;
    providerName = null;
    providerImage = null;
    isChatAlsoActive = false;
    activeChatSessionId = null;
    isSwitchingChannel = false;
    _switchTimeoutTimer?.cancel();
    isSummaryShown = false;
    if (isCallScreenVisible) isCallScreenVisible = false;
    status.value = 'idle';

    // Ordered async hardware teardown: stop ringtone -> dispose WebRTC -> stop FGS (only if no newer session started)
    unawaited(TelecomCallBridge.endCall(sessionId: sid?.toString(), reason: statusValue));
    unawaited(() async {
      try {
        await stopRingtone();
        if (gen != _cleanupGen) return;
        await _orchestrator.webrtcService.dispose(fallbackSessionId: sid);
        if (_orchestrator.liveKitTransport != null) {
          await _orchestrator.liveKitTransport!.dispose(fallbackSessionId: sid);
          _orchestrator.activeTransportKind = CallTransportKind.p2p;
        }
        final startedNewSession = gen != _cleanupGen ||
            sessionId != null ||
            isAcceptedLocally ||
            _orchestrator.webrtc.isInitiatingAnyCall ||
            status.value == 'dialing' ||
            status.value == 'ringing' ||
            status.value == 'waiting';
        if (!startedNewSession) {
          await ForegroundTaskService.stopService(
            ownerType: 'Call',
            expectedSessionId: sid,
          );
          if (Get.isRegistered<LiveController>()) {
            final liveCtrl = Get.find<LiveController>();
            final activeLive = liveCtrl.currentSession.value;
            liveCtrl.isAudioOn.value = activeLive != null &&
                activeLive.isBroadcasting &&
                activeLive.isAudioOn;
          }
        }
      } catch (e) {
        Logger.e('CallSessionController: Error during async cleanUp -> $e');
      } finally {
        if (gen == _cleanupGen) {
          final startedNewSession = sessionId != null ||
              isAcceptedLocally ||
              _orchestrator.webrtc.isInitiatingAnyCall ||
              status.value == 'dialing' ||
              status.value == 'ringing' ||
              status.value == 'waiting';
          if (!startedNewSession) {
            status.value = 'idle';
          }
          _isCleaningUp = false;
        }
      }
    }());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    AudioDebugLogger.instance.logAsync(
      'AppLifecycle',
      state.name,
      extra: {'callStatus': status.value, 'sessionId': sessionId},
    );
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (state == AppLifecycleState.paused && status.value == 'ongoing') {
        showOngoingNotification(allowStart: false);
      }
      final ctx = Get.context;
      if (ctx != null && (status.value == 'ongoing' || status.value == 'ringing' || status.value == 'dialing' || status.value == 'waiting') && sessionId != null && providerName != null) {
        minimizeToBubble(
          ctx,
          providerName!,
          providerImage ?? "",
          shouldPop: false,
          allowStartForegroundService: false,
        );
      }
    } else if (state == AppLifecycleState.resumed) {
      if (status.value == 'ongoing') {
        if (ForegroundTaskService.lastStartFailed) {
          unawaited(showOngoingNotification());
        }
        unawaited(_orchestrator.webrtcService.reconcileAudioAfterResume());
      }
      if (_orchestrator.webrtc.isInitiatingAnyCall) {
        return;
      }
      final isLoggedIn = SharedPrefs.getBool(AppConstants.isLoggedIn) ?? false;
      if (isLoggedIn) {
        _orchestrator.webrtc.checkCurrentActiveCallSession();
      }
    }
  }

  void minimizeToBubble(
    BuildContext context,
    String name,
    String image, {
    bool shouldPop = true,
    bool allowStartForegroundService = true,
  }) {
    if (sessionId == null || (status.value != 'ongoing' && status.value != 'ringing' && status.value != 'dialing' && status.value != 'waiting')) return;
    final safeDuration = durationSeconds.value < 0 ? 0 : durationSeconds.value;
    final existingParsed = CallTimeUtils.parseServerTimestamp(
      WebSocketService.sessionStartTimes[sessionId!],
    );
    final startStr = existingParsed != null
        ? CallTimeUtils.safeStartedAt(
            existingParsed,
            fallbackSeconds: safeDuration,
          ).toUtc().toIso8601String()
        : DateTime.now()
            .toUtc()
            .subtract(Duration(seconds: safeDuration))
            .toIso8601String();
    WebSocketService.sessionStartTimes[sessionId!] = startStr;

    FloatingCallBubble.show(
      context: context,
      sessionId: sessionId!,
      name: name,
      imageUrl: image,
      startedAt: status.value == 'ongoing' ? startStr : null,
      status: status.value,
      allowStartForegroundService: allowStartForegroundService,
      onTap: () {
        FloatingCallBubble.dismiss(stopForegroundService: false);
        Get.toNamed(AppRoutes.callScreen);
      },
    );
    if (shouldPop) Get.back();
  }

  void _setupReconnectListeners() {
    _orchestrator.webrtcService.onConnectionStateChanged = (state) {
      if (status.value != 'ongoing') return;
      if (state == RTCIceConnectionState.RTCIceConnectionStateDisconnected ||
          state == RTCIceConnectionState.RTCIceConnectionStateFailed) {
        _markReconnecting();
      } else if (state ==
              RTCIceConnectionState.RTCIceConnectionStateConnected ||
          state == RTCIceConnectionState.RTCIceConnectionStateCompleted) {
        _clearReconnecting();
      }
    };

    _connectivitySubscription?.cancel();
    _connectivitySubscription = Connectivity().onConnectivityChanged.listen((
      results,
    ) {
      if (status.value != 'ongoing') return;
      final isOffline =
          results.isEmpty ||
          results.every((r) => r == ConnectivityResult.none);
      if (isOffline) {
        _markReconnecting();
      } else if (isReconnecting.value) {
        final sid = sessionId;
        if (sid != null && sid > 0) {
          subscribeToCallChannel(sid);
        }
        if (_orchestrator.activeTransportKind != CallTransportKind.livekit) {
          unawaited(_orchestrator.webrtcService.restartIce());
        }
        unawaited(_orchestrator.activeTransport.reconcileAudioAfterResume());
      }
    });
  }

  void _markReconnecting() {
    if (status.value != 'ongoing') return;
    if (!isReconnecting.value) {
      isReconnecting.value = true;
      AudioDebugLogger.instance.logAsync(
        'CallSession',
        'reconnecting_start',
        extra: {'sessionId': sessionId},
      );
    }
    if (_reconnectGraceTimer == null || !_reconnectGraceTimer!.isActive) {
      final activeSid = sessionId;
      _reconnectGraceTimer = Timer(_reconnectGraceDuration, () {
        if (!isReconnecting.value ||
            status.value != 'ongoing' ||
            sessionId != activeSid) {
          return;
        }
        AudioDebugLogger.instance.logAsync(
          'CallSession',
          'reconnect_grace_expired',
          extra: {'sessionId': activeSid},
        );
        CustomSnackbar.showError('Connection lost. Call ended.');
        unawaited(_orchestrator.endCall());
      });
    }
  }

  void _clearReconnecting() {
    _reconnectGraceTimer?.cancel();
    _reconnectGraceTimer = null;
    if (isReconnecting.value) {
      isReconnecting.value = false;
      AudioDebugLogger.instance.logAsync(
        'CallSession',
        'reconnected',
        extra: {'sessionId': sessionId},
      );
    }
  }

  void subscribeToCallChannel(int sid) {
    if (sid <= 0 || _subscribedCallChannelSessionId == sid) return;
    final prev = _subscribedCallChannelSessionId;
    if (prev != null && prev > 0 && prev != sid) {
      unsubscribeFromCallChannel(prev);
    }
    _subscribedCallChannelSessionId = sid;
    try {
      if (Get.isRegistered<WebSocketService>()) {
        unawaited(
          Get.find<WebSocketService>().subscribeToChannel(
            AppUrls.privateCallChannel(sid),
          ),
        );
      }
    } catch (e) {
      Logger.w('CallSessionController: failed to subscribe call channel -> $e');
    }
  }

  void unsubscribeFromCallChannel([int? sid]) {
    final target = sid ?? _subscribedCallChannelSessionId;
    if (target == null || target <= 0) return;
    if (_subscribedCallChannelSessionId == target) {
      _subscribedCallChannelSessionId = null;
    }
    try {
      if (Get.isRegistered<WebSocketService>()) {
        Get.find<WebSocketService>().unsubscribeFromChannel(
          AppUrls.privateCallChannel(target),
        );
      }
    } catch (_) {}
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    ForegroundTaskService.removeTaskDataListener(_fgsTaskDataCallback);
    _switchTimeoutTimer?.cancel();
    _acceptedSubscription?.cancel();
    _dismissedSubscription?.cancel();
    _iceSubscription?.cancel();
    _sdpSubscription?.cancel();
    _mediaStatusSubscription?.cancel();
    _connectivitySubscription?.cancel();
    _reconnectGraceTimer?.cancel();
    _endedSubscription?.cancel();
    _endedSessionIdSubscription?.cancel();
    _statusUpdateSubscription?.cancel();
    _packageTerminatedSub?.cancel();
    unsubscribeFromCallChannel();
    cleanUp();
    super.onClose();
  }
}
