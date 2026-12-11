import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// PHP renklendirmede kullanılan token türleri.
enum Tok { keyword, string, comment, variable, number, function, constant, tag, operator, plain, background }

class SyntaxDefaults {
  static const Map<Tok, Color> dark = {
    Tok.keyword: Color(0xFFC678DD),
    Tok.string: Color(0xFF98C379),
    Tok.comment: Color(0xFF7F848E),
    Tok.variable: Color(0xFFE06C75),
    Tok.number: Color(0xFFD19A66),
    Tok.function: Color(0xFF61AFEF),
    Tok.constant: Color(0xFFD19A66),
    Tok.tag: Color(0xFFE5C07B),
    Tok.operator: Color(0xFF56B6C2),
    Tok.plain: Color(0xFFABB2BF),
    Tok.background: Color(0xFF1E1F26),
  };

  static const Map<Tok, Color> light = {
    Tok.keyword: Color(0xFFA626A4),
    Tok.string: Color(0xFF50A14F),
    Tok.comment: Color(0xFF8E908C),
    Tok.variable: Color(0xFFE45649),
    Tok.number: Color(0xFF986801),
    Tok.function: Color(0xFF4078F2),
    Tok.constant: Color(0xFF986801),
    Tok.tag: Color(0xFFC18401),
    Tok.operator: Color(0xFF0184BC),
    Tok.plain: Color(0xFF383A42),
    Tok.background: Color(0xFFFAFAFA),
  };
}

class SettingsState extends ChangeNotifier {
  late SharedPreferences _prefs;

  ThemeMode themeMode = ThemeMode.system;

  /// null = telefon diline göre otomatik.
  Locale? locale;

  bool autocomplete = true;
  bool lineNumbers = true;
  bool wordWrap = false;
  double fontSize = 14;

  /// Aktarımlarda aynı anda kaç FTP bağlantısı kullanılacağı.
  bool multiConnection = true;
  int connectionCount = 3;
  int get effectiveConnections => multiConnection ? connectionCount : 1;

  final Map<Tok, Color> darkColors = Map.of(SyntaxDefaults.dark);
  final Map<Tok, Color> lightColors = Map.of(SyntaxDefaults.light);

  Map<Tok, Color> colorsFor(Brightness b) => b == Brightness.dark ? darkColors : lightColors;

  Future<void> load() async {
    _prefs = await SharedPreferences.getInstance();
    themeMode = ThemeMode.values[_prefs.getInt('themeMode') ?? 0];
    final lang = _prefs.getString('locale');
    locale = (lang == null || lang.isEmpty) ? null : Locale(lang);
    autocomplete = _prefs.getBool('autocomplete') ?? true;
    lineNumbers = _prefs.getBool('lineNumbers') ?? true;
    wordWrap = _prefs.getBool('wordWrap') ?? false;
    fontSize = _prefs.getDouble('fontSize') ?? 14;
    multiConnection = _prefs.getBool('multiConnection') ?? true;
    connectionCount = (_prefs.getInt('connectionCount') ?? 3).clamp(2, 8);
    for (final t in Tok.values) {
      final d = _prefs.getInt('c_dark_${t.name}');
      if (d != null) darkColors[t] = Color(d);
      final l = _prefs.getInt('c_light_${t.name}');
      if (l != null) lightColors[t] = Color(l);
    }
  }

  void setThemeMode(ThemeMode m) {
    themeMode = m;
    _prefs.setInt('themeMode', m.index);
    notifyListeners();
  }

  void setLocale(Locale? l) {
    locale = l;
    _prefs.setString('locale', l?.languageCode ?? '');
    notifyListeners();
  }

  void setAutocomplete(bool v) {
    autocomplete = v;
    _prefs.setBool('autocomplete', v);
    notifyListeners();
  }

  void setLineNumbers(bool v) {
    lineNumbers = v;
    _prefs.setBool('lineNumbers', v);
    notifyListeners();
  }

  void setWordWrap(bool v) {
    wordWrap = v;
    _prefs.setBool('wordWrap', v);
    notifyListeners();
  }

  void setMultiConnection(bool v) {
    multiConnection = v;
    _prefs.setBool('multiConnection', v);
    notifyListeners();
  }

  void setConnectionCount(int v) {
    connectionCount = v.clamp(2, 8);
    _prefs.setInt('connectionCount', connectionCount);
    notifyListeners();
  }

  void setFontSize(double v) {
    fontSize = v;
    _prefs.setDouble('fontSize', v);
    notifyListeners();
  }

  void setColor(Brightness b, Tok t, Color c) {
    colorsFor(b)[t] = c;
    // ignore: deprecated_member_use
    _prefs.setInt('c_${b == Brightness.dark ? 'dark' : 'light'}_${t.name}', c.value);
    notifyListeners();
  }

  void resetColors(Brightness b) {
    final defaults = b == Brightness.dark ? SyntaxDefaults.dark : SyntaxDefaults.light;
    colorsFor(b)
      ..clear()
      ..addAll(defaults);
    for (final t in Tok.values) {
      _prefs.remove('c_${b == Brightness.dark ? 'dark' : 'light'}_${t.name}');
    }
    notifyListeners();
  }
}
