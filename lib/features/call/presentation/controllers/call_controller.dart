import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:astro_user/core/services/diagnostics/audio_debug_logger.dart';
import 'package:astro_user/core/services/webrtc/webrtc_service.dart';
import 'package:astro_user/core/services/websocket/websocket_service.dart';
import 'call_session_controller.dart';
import 'call_webrtc_controller.dart';

class CallController extends GetxController {
  final CallSessionController session;
  final CallWebRTCController webrtc;
  final WebRTCService webrtcService = WebRTCService();

  CallController({required this.session, required this.webrtc});

  RxString get status => session.status;
  RxInt get durationSeconds => session.durationSeconds;
  
  bool get isCallScreenVisible => session.isCallScreenVisible;
  set isCallScreenVisible(bool val) => session.isCallScreenVisible = val;

  bool get isAcceptedLocally => session.isAcceptedLocally;
  set isAcceptedLocally(bool val) => session.isAcceptedLocally = val;

  int? get sessionId => session.sessionId;
  set sessionId(int? val) => session.sessionId = val;

  String? get providerName => session.providerName;
  set providerName(String? val) => session.providerName = val;

  String? get providerImage => session.providerImage;
  set providerImage(String? val) => session.providerImage = val;

  int? get providerId => session.providerId;
  set providerId(int? val) => session.providerId = val;
  int? get subSessionId => session.subSessionId;
  set subSessionId(int? val) => session.subSessionId = val;
  bool get isPackageCall => session.isPackageCall;
  set isPackageCall(bool val) => session.isPackageCall = val;
  bool get isChatAlsoActive => session.isChatAlsoActive;
  RxInt get currentPingMs => webrtcService.currentPingMs;
  RxBool get isMicSilencedBySystem => webrtcService.isMicSilencedBySystem;
  RxBool isMuted = false.obs;
  RxBool isSpeakerOn = false.obs;

  int get packageMasterSeconds => WebSocketService.packageRemainingSeconds.value;

  void toggleMute() {
    isMuted.value = !isMuted.value;
    webrtcService.toggleMute(isMuted.value);
  }

  void toggleSpeaker() {
    final s = status.value;
    final hasActiveCall = sessionId != null ||
        webrtcService.hasActiveResources ||
        (s != 'idle' &&
            s != 'completed' &&
            s != 'cancelled' &&
            s != 'rejected' &&
            s != 'missed');
    if (!hasActiveCall) {
      AudioDebugLogger.instance.logAsync(
        'CallController',
        'toggleSpeaker_ignored_idle',
        extra: {'status': s},
      );
      return;
    }
    isSpeakerOn.value = !isSpeakerOn.value;
    webrtcService.toggleSpeaker(isSpeakerOn.value, force: true);
  }

  Future<void> initiateCall({
    required int providerId,
    required String providerName,
    required String providerImage,
    bool isPackageSession = false,
  }) => webrtc.initiateCall(
    providerId: providerId,
    providerName: providerName,
    providerImage: providerImage,
    isPackageSession: isPackageSession,
  );

  Future<void> cancelCall() => webrtc.cancelCall();
  Future<void> endCall() => webrtc.endCall();
  Future<void> terminateChannelOnly() => webrtc.terminateChannelOnly();
  Future<void> terminateEntireSession() => webrtc.terminateEntireSession();
  
  void minimizeToBubble(BuildContext context, String name, String image, {bool shouldPop = true}) {
    session.minimizeToBubble(context, name, image, shouldPop: shouldPop);
  }

  void cleanUp() => session.cleanUp();
  Future<void> checkCurrentActiveCallSession() => webrtc.checkCurrentActiveCallSession();
}
