import 'package:astro_user/core/services/config/env_config.dart';
import 'app_urls.dart';

class AppConstants {
    static String appName = EnvConfig.appName;
    static String baseUrl = AppUrls.apiUrl;
    static const String fontFamily = 'Poppins';
    static const String defaultTag = 'PCB_APP'; // default tag for log checking

    static const bool isHandleInternetScreen = true;
    static const bool isHandleErrorScreen = false;
    static const bool handleError = true; // manages logic-level error flow.
    static const bool showToaster = false; // manages UI-level notifications.
    // TEST/DIAGNOSTIC BUILD: kept true for field .txt log export — confirm before final production release.
    static const bool showAudioDebugLogsExport = true; // controls visibility of Export Audio Debug Logs in profile UI.
    // Diagnostic A/B toggle for WebRTC hardware AEC/NS/AGC on Android OEMs (set false only when testing SW processing).
    static const bool useHardwareAudioProcessing = true;
    // Phase 5 feature flags (safe defaults; opt-in for pilot testing)
    static const bool enableCoreTelecom = false;
    static const bool supportsLiveKitCalls = false;

    // API base URLs
    static String imageUrl = '$baseUrl';

    // API endpoints
    // Add your endpoints here

    // Shared Preferences keys
    static const String theme = 'theme';
    static const String language = 'language';
    static const String token = 'token';
    static const String userData = 'user_data';
    static const String isLoggedIn = 'is_logged_in';
    static const String hasSeenPermission = 'has_seen_permission';
    
    // Default Settings
    static const String defaultLanguage = 'en';

    // Expertise Skills
    static const List<String> skillList = [
        'Vedic',
        'Tarot',
        'Numerology',
        'Life Coach',
        'Palmistry',
        'Vastu',
        'Face Reading'
    ];
    // Call-related constants
    static const String outgoingRingPath = 'audio/user_app_sound.mp3';
    static const String incomingRingPath = 'audio/user_app_sound.mp3'; // Unused in user app, but updated for consistency
    static const String webrtcStunServer = 'stun:stun.l.google.com:19302';
    
    // LiveKit TURN Server Config (fallback hostname; primary creds come from /call/turn-credentials)
    static const String liveKitTurnServerUrl = 'turn:turn.suryapathkundli.com:3478';
    static const String liveKitTurnUsername = 'livekit';
    static const String liveKitTurnCredential = 'livekit_secret_2024';


}
