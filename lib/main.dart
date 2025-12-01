import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/l10n.dart';
import 'models/audio_chunk.dart';
import 'models/patient.dart';
import 'models/session.dart';
import 'screens/home_screen.dart';
import 'services/background_uploader.dart';
import 'services/foreground_task.dart';
import 'services/upload_api.dart';
import 'services/phone_interruption_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Hive.initFlutter();
  Hive.registerAdapter(AudioChunkAdapter());
  Hive.registerAdapter(AudioChunkStatusAdapter());
  Hive.registerAdapter(SessionAdapter());
  Hive.registerAdapter(PatientAdapter());
  await Hive.openBox<AudioChunk>('audio_chunks');
  await Hive.openBox<Patient>('patients');
  await Hive.openBox<Session>('sessions');

  await ForegroundRecordingService.init();

  runApp(const ProviderScope(child: MyApp()));
}

/// BackgroundUploader provider (safe version)
final backgroundUploaderProvider = Provider<BackgroundUploader>((ref) {
  final box = Hive.box<AudioChunk>('audio_chunks');
  final debugLogging = ref.watch(debugLoggingProvider);

  final uploader = BackgroundUploader(
    box: box,
    connectivity: Connectivity(),
    uploadApi: UploadApi(),
    enableLogging: debugLogging,
  );

  uploader.start();
  ref.onDispose(() => uploader.dispose());
  return uploader;
});

/// SharedPreferences keys
class _PrefsKeys {
  static const themeMode = 'theme_mode';
  static const localeCode = 'locale_code';
  static const debugLogging = 'debug_logging';
}

/// App locales
enum AppLocale { en, hi }

extension AppLocaleX on AppLocale {
  String get code {
    switch (this) {
      case AppLocale.en:
        return 'en';
      case AppLocale.hi:
        return 'hi';
    }
  }

  static AppLocale fromCode(String code) {
    switch (code) {
      case 'hi':
        return AppLocale.hi;
      case 'en':
      default:
        return AppLocale.en;
    }
  }
}

/// ThemeMode notifier with persistence
class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.system) {
    _loadThemeMode();
  }

  Future<void> _loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_PrefsKeys.themeMode);
    switch (stored) {
      case 'light':
        state = ThemeMode.light;
        break;
      case 'dark':
        state = ThemeMode.dark;
        break;
      case 'system':
      default:
        state = ThemeMode.system;
        break;
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = mode;
    final prefs = await SharedPreferences.getInstance();
    switch (mode) {
      case ThemeMode.light:
        await prefs.setString(_PrefsKeys.themeMode, 'light');
        break;
      case ThemeMode.dark:
        await prefs.setString(_PrefsKeys.themeMode, 'dark');
        break;
      case ThemeMode.system:
        await prefs.setString(_PrefsKeys.themeMode, 'system');
        break;
    }
  }
}

/// Locale notifier with persistence
class LocaleNotifier extends StateNotifier<AppLocale> {
  LocaleNotifier() : super(AppLocale.en) {
    _loadLocale();
  }

  Future<void> _loadLocale() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_PrefsKeys.localeCode);
    if (code != null) state = AppLocaleX.fromCode(code);
  }

  Future<void> setLocale(AppLocale locale) async {
    state = locale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_PrefsKeys.localeCode, locale.code);
  }
}

/// Providers
final themeModeProvider =
StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) => ThemeModeNotifier());

final localeProvider =
StateNotifierProvider<LocaleNotifier, AppLocale>((ref) => LocaleNotifier());

final debugLoggingProvider =
StateNotifierProvider<_DebugLoggingNotifier, bool>((ref) => _DebugLoggingNotifier());

class _DebugLoggingNotifier extends StateNotifier<bool> {
  _DebugLoggingNotifier() : super(false) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    state = prefs.getBool(_PrefsKeys.debugLogging) ?? false;
  }

  Future<void> setValue(bool value) async {
    state = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_PrefsKeys.debugLogging, value);
  }
}

/// Simple manual localization
class AppLocalizations {
  final Locale locale;

  AppLocalizations(this.locale);

  static const _localizedValues = <String, Map<String, String>>{
    'en': {
      'app_title': 'AI Scribe Copilot',
      'home_title': 'AI Scribe Copilot',
      'start_recording': 'Start Recording',
      'open_settings': 'Settings',
      'settings_title': 'Settings',
      'theme_section_title': 'Theme',
      'theme_system': 'System default',
      'theme_light': 'Light',
      'theme_dark': 'Dark',
      'language_section_title': 'Language',
      'language_english': 'English',
      'language_hindi': 'Hindi',
      'patients_title': 'Patients',
      'patients_button': 'Patients',
      'patients_empty': 'No patients yet. Add one to get started.',
      'new_patient': 'New patient',
      'patient_name_label': 'Name',
      'patient_phone_label': 'Phone',
      'patient_name_error': 'Enter a name',
    },
    'hi': {
      'app_title': 'एआई स्क्राइब कोपायलट',
      'home_title': 'एआई स्क्राइब कोपायलट',
      'start_recording': 'रिकॉर्डिंग शुरू करें',
      'open_settings': 'सेटिंग्स',
      'settings_title': 'सेटिंग्स',
      'theme_section_title': 'थीम',
      'theme_system': 'सिस्टम डिफ़ॉल्ट',
      'theme_light': 'लाइट',
      'theme_dark': 'डार्क',
      'language_section_title': 'भाषा',
      'language_english': 'अंग्रेज़ी',
      'language_hindi': 'हिंदी',
      'patients_title': 'रोगी',
      'patients_button': 'रोगी',
      'patients_empty': 'अभी तक कोई रोगी नहीं है। शुरू करने के लिए एक जोड़ें।',
      'new_patient': 'नया रोगी',
      'patient_name_label': 'नाम',
      'patient_phone_label': 'फ़ोन',
      'patient_name_error': 'नाम दर्ज करें',
    },
  };

  String _text(String key) {
    final langMap = _localizedValues[locale.languageCode] ?? _localizedValues['en']!;
    return langMap[key] ?? _localizedValues['en']![key] ?? key;
  }

  String get appTitle => _text('app_title');
  String get homeTitle => _text('home_title');
  String get startRecording => _text('start_recording');
  String get openSettings => _text('open_settings');
  String get settingsTitle => _text('settings_title');
  String get themeSectionTitle => _text('theme_section_title');
  String get themeSystem => _text('theme_system');
  String get themeLight => _text('theme_light');
  String get themeDark => _text('theme_dark');
  String get languageSectionTitle => _text('language_section_title');
  String get languageEnglish => _text('language_english');
  String get languageHindi => _text('language_hindi');
  String get patientsTitle => _text('patients_title');
  String get patientsButton => _text('patients_button');
  String get patientsEmpty => _text('patients_empty');
  String get newPatient => _text('new_patient');
  String get patientNameLabel => _text('patient_name_label');
  String get patientPhoneLabel => _text('patient_phone_label');
  String get patientNameError => _text('patient_name_error');

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations) ??
        AppLocalizations(const Locale('en'));
  }
}

class AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) =>
      L10n.all.map((l) => l.languageCode).contains(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) async => AppLocalizations(locale);

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) => false;
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  Locale _mapAppLocale(AppLocale appLocale) {
    switch (appLocale) {
      case AppLocale.hi:
        return const Locale('hi');
      case AppLocale.en:
      default:
        return const Locale('en');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch background uploader and phone interruption service
    ref.watch(backgroundUploaderProvider);
    ref.watch(phoneInterruptionServiceProvider);

    final themeMode = ref.watch(themeModeProvider);
    final locale = _mapAppLocale(ref.watch(localeProvider));

    return MaterialApp(
      title: 'AI Scribe Copilot',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: ThemeData(
        brightness: Brightness.light,
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        colorSchemeSeed: Colors.teal,
        useMaterial3: true,
      ),
      locale: locale,
      supportedLocales: L10n.all,
      localizationsDelegates: const [
        AppLocalizationsDelegate(),
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const HomeScreen(),
    );
  }
}
