import 'dart:convert';
import 'package:astro_user/core/utils/logger.dart';
import 'package:astro_user/core/services/websocket/websocket_state.dart';
import 'package:astro_user/features/call/presentation/widgets/floating_call_bubble.dart';
import 'package:astro_user/core/services/local_notification_service.dart';
import 'package:get/get.dart';

class CallWsHandler {
  static void handleCallAccepted(dynamic rawData) {
    try {
      Map<String, dynamic> eventData = {};
      if (rawData is String) {
        eventData = jsonDecode(rawData);
      } else if (rawData is Map) {
        eventData = Map<String, dynamic>.from(rawData);
      }
      final session = eventData['session'];
      if (session != null) {
        final int sessionId =
            session['id'] is int
                ? session['id']
                : (int.tryParse(session['id']?.toString() ?? '') ?? 0);
        WebSocketState.callSessionStatusUpdates[sessionId] = 'ongoing';
        WebSocketState.callSessionStatusUpdates.refresh();
      }
      WebSocketState.callAcceptedData.value = eventData;
    } catch (e) {
      Logger.e('CallWsHandler: error handling CallAccepted -> $e');
    }
  }

  static void handleCallDismissed(dynamic rawData) {
    try {
      Map<String, dynamic> eventData = {};
      if (rawData is String) {
        eventData = jsonDecode(rawData);
      } else if (rawData is Map) {
        eventData = Map<String, dynamic>.from(rawData);
      }
      final session = eventData['session'];
      final int sessionId =
          session != null && session['id'] != null
              ? (session['id'] is int
                  ? session['id']
                  : (int.tryParse(session['id']?.toString() ?? '') ?? 0))
              : 0;

      final activeBubbleSid = FloatingCallBubble.sessionId;
      if (sessionId != 0 && activeBubbleSid == sessionId) {
        LocalNotificationService.cancelOngoingCallNotification(sessionId);
        FloatingCallBubble.dismiss(stopForegroundService: false);
      }

      if (sessionId != 0) {
        final String? reason = eventData['reason']?.toString();
        WebSocketState.callSessionStatusUpdates[sessionId] =
            reason ?? 'dismissed';
        WebSocketState.callSessionStatusUpdates.refresh();
        WebSocketState.callDismissedSessionId.value = sessionId;
      }
      WebSocketState.callDismissedData.value = eventData;
    } catch (e) {
      Logger.e('CallWsHandler: error handling CallDismissed -> $e');
    }
  }

  static void handleCallEnded(dynamic rawData) {
    try {
      Map<String, dynamic> eventData = {};
      if (rawData is String) {
        eventData = jsonDecode(rawData);
      } else if (rawData is Map) {
        eventData = Map<String, dynamic>.from(rawData);
      }
      final session = eventData['session'];
      final int sessionId =
          session != null && session['id'] != null
              ? (session['id'] is int
                  ? session['id']
                  : (int.tryParse(session['id']?.toString() ?? '') ?? 0))
              : 0;

      final activeBubbleSid = FloatingCallBubble.sessionId;
      if (sessionId != 0 && activeBubbleSid == sessionId) {
        LocalNotificationService.cancelOngoingCallNotification(sessionId);
        FloatingCallBubble.dismiss(stopForegroundService: false);
      }

      if (sessionId != 0) {
        WebSocketState.callSessionStatusUpdates[sessionId] = 'completed';
        WebSocketState.callSessionStatusUpdates.refresh();
        WebSocketState.callEndedSessionId.value = sessionId;
      }
      WebSocketState.callEndedData.value = eventData;
    } catch (e) {
      Logger.e('CallWsHandler: error handling CallEnded -> $e');
    }
  }

  static void handleIceCandidateSent(dynamic rawData) {
    try {
      Map<String, dynamic> eventData = {};
      if (rawData is String) {
        eventData = jsonDecode(rawData);
      } else if (rawData is Map) {
        eventData = Map<String, dynamic>.from(rawData);
      }
      WebSocketState.iceCandidateData.value = eventData;
    } catch (e) {
      Logger.e('CallWsHandler: error handling IceCandidateSent -> $e');
    }
  }

  static void handleWebRtcSdpUpdated(dynamic rawData) {
    try {
      Map<String, dynamic> eventData = {};
      if (rawData is String) {
        eventData = jsonDecode(rawData);
      } else if (rawData is Map) {
        eventData = Map<String, dynamic>.from(rawData);
      }
      WebSocketState.sdpUpdateData.value = eventData;
    } catch (e) {
      Logger.e('CallWsHandler: error handling WebRtcSdpUpdated -> $e');
    }
  }

  static void handleCallMediaStatusUpdated(dynamic rawData) {
    try {
      Map<String, dynamic> eventData = {};
      if (rawData is String) {
        eventData = Map<String, dynamic>.from(jsonDecode(rawData));
      } else if (rawData is Map) {
        eventData = Map<String, dynamic>.from(rawData);
      }
      eventData['_received_at_ms'] = DateTime.now().millisecondsSinceEpoch;
      WebSocketState.callMediaStatusData.value = eventData;
    } catch (e) {
      Logger.e('CallWsHandler: error handling CallMediaStatusUpdated -> $e');
    }
  }
}
