import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'l10n/strings.dart';
import 'screens/home_screen.dart';
import 'services/background.dart';
import 'services/workspace.dart';
import 'state/profiles.dart';
import 'state/settings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Workspace.init();
  BackgroundKeeper.init();
  final settings = SettingsState();
  await settings.load();
  final profiles = ProfilesState();
  await profiles.load();

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: settings),
      ChangeNotifierProvider.value(value: profiles),
    ],
    child: const CodeDogApp(),
  ));
}

/// Marka renkleri (logo ile uyumlu).
class Brand {
  static const night = Color(0xFF111725); // logo arka planı
  static const cyan = Color(0xFF22B8E0); // köpek çizgisi
  static const amber = Color(0xFFF5A524); // tasma / künye
}

class CodeDogApp extends StatelessWidget {
  const CodeDogApp({super.key});

  ThemeData _theme(Brightness b) {
    final scheme = ColorScheme.fromSeed(seedColor: Brand.cyan, brightness: b).copyWith(
      secondary: Brand.amber,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: b,
      appBarTheme: AppBarTheme(
        centerTitle: false,
        backgroundColor: b == Brightness.dark ? Brand.night : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsState>();
    return MaterialApp(
      title: 'CodeDog',
      debugShowCheckedModeBanner: false,
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      themeMode: settings.themeMode,
      locale: settings.locale,
      supportedLocales: S.supported,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Telefon dili Türkçe ise TR, diğer tüm dillerde EN.
      localeResolutionCallback: (device, supported) {
        if (device != null && device.languageCode == 'tr') return const Locale('tr');
        return const Locale('en');
      },
      home: const HomeScreen(),
    );
  }
}
