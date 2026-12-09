import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Supported application languages.
enum AppLanguage {
  indonesian('id', 'Bahasa Indonesia'),
  english('en', 'English');

  const AppLanguage(this.code, this.label);
  final String code;
  final String label;
}

/// Supported speech recognition & TTS locales.
enum SpeechLocale {
  indonesian('id-ID', 'Bahasa Indonesia (ID)'),
  english('en-US', 'English (US)');

  const SpeechLocale(this.code, this.label);
  final String code;
  final String label;
}

/// Preferences state model including Voice Assistant settings.
class AppPreferencesState {
  const AppPreferencesState({
    this.language = AppLanguage.indonesian,
    this.pushNotifications = true,
    this.dailyInsights = true,
    this.voiceAssistantEnabled = true,
    this.autoReadResponse = false,
    this.speechLocale = SpeechLocale.indonesian,
    this.speechSpeed = 0.5,
  });

  final AppLanguage language;
  final bool pushNotifications;
  final bool dailyInsights;
  final bool voiceAssistantEnabled;
  final bool autoReadResponse;
  final SpeechLocale speechLocale;
  final double speechSpeed;

  AppPreferencesState copyWith({
    AppLanguage? language,
    bool? pushNotifications,
    bool? dailyInsights,
    bool? voiceAssistantEnabled,
    bool? autoReadResponse,
    SpeechLocale? speechLocale,
    double? speechSpeed,
  }) {
    return AppPreferencesState(
      language: language ?? this.language,
      pushNotifications: pushNotifications ?? this.pushNotifications,
      dailyInsights: dailyInsights ?? this.dailyInsights,
      voiceAssistantEnabled:
          voiceAssistantEnabled ?? this.voiceAssistantEnabled,
      autoReadResponse: autoReadResponse ?? this.autoReadResponse,
      speechLocale: speechLocale ?? this.speechLocale,
      speechSpeed: speechSpeed ?? this.speechSpeed,
    );
  }
}

/// Controller managing user preferences.
class AppPreferencesController extends StateNotifier<AppPreferencesState> {
  AppPreferencesController() : super(const AppPreferencesState());

  void setLanguage(AppLanguage language) {
    state = state.copyWith(language: language);
  }

  void togglePushNotifications() {
    state = state.copyWith(pushNotifications: !state.pushNotifications);
  }

  void toggleDailyInsights() {
    state = state.copyWith(dailyInsights: !state.dailyInsights);
  }

  void toggleVoiceAssistant() {
    state = state.copyWith(voiceAssistantEnabled: !state.voiceAssistantEnabled);
  }

  void toggleAutoReadResponse() {
    state = state.copyWith(autoReadResponse: !state.autoReadResponse);
  }

  void setSpeechLocale(SpeechLocale locale) {
    state = state.copyWith(speechLocale: locale);
  }

  void setSpeechSpeed(double speed) {
    state = state.copyWith(speechSpeed: speed.clamp(0.25, 1.0));
  }
}

final preferencesProvider =
    StateNotifierProvider<AppPreferencesController, AppPreferencesState>((ref) {
      return AppPreferencesController();
    });
