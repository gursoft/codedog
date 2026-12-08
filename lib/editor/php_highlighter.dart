import 'package:flutter/material.dart';

import '../state/settings.dart';
import 'php_language.dart';

/// PHP (ve PHP dışındaki HTML) kodunu renklendiren TextEditingController.
class PhpCodeController extends TextEditingController {
  PhpCodeController({super.text, required this.colors, this.fontSize = 14});

  Map<Tok, Color> colors;
  double fontSize;

  static final RegExp _phpToken = RegExp(
    r'(/\*[\s\S]*?(?:\*/|$))' // 1 block comment
    r'|((?://|#(?!\[))[^\n]*?(?=\?>|\n|$))' // 2 line comment (stops at ?>)
    r"|('(?:\\[\s\S]|[^'\\])*'?)" // 3 single quoted string
    r'|("(?:\\[\s\S]|[^"\\])*"?)' // 4 double quoted string
    r'|(\$+[A-Za-z_\x80-￿][\w\x80-￿]*)' // 5 variable
    r'|(\b0[xX][0-9a-fA-F_]+\b|\b\d[\d_]*(?:\.\d+)?(?:[eE][+-]?\d+)?\b)' // 6 number
    r'|(\?>)' // 7 close tag
    r'|([A-Za-z_\x80-￿][\w\x80-￿]*)' // 8 identifier
    r'|([-+*/%=!<>&|^~?:.@]+|[\[\]{}();,])', // 9 operator / punctuation
  );

  static final RegExp _openTag = RegExp(r'<\?(?:php\b|=)?', caseSensitive: false);
  static final RegExp _htmlToken = RegExp(
    r'(<!--[\s\S]*?(?:-->|$))' // 1 html comment
    r'|(</?[A-Za-z][\w:-]*)' // 2 tag name
    r'|(/?>)' // 3 tag end
    r'|("[^"]*"|' "'[^']*')", // 4 attribute value
  );

  TextStyle _s(Tok t, {bool bold = false, bool italic = false}) => TextStyle(
        color: colors[t],
        fontWeight: bold ? FontWeight.w600 : null,
        fontStyle: italic ? FontStyle.italic : null,
      );

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final base = (style ?? const TextStyle()).copyWith(
      color: colors[Tok.plain],
      fontFamily: 'monospace',
      fontFamilyFallback: const ['Menlo', 'Courier New', 'monospace'],
      fontSize: fontSize,
      height: 1.4,
    );
    final spans = <TextSpan>[];
    final src = text;
    var i = 0;
    while (i < src.length) {
      final open = _openTag.firstMatch(src.substring(i));
      final htmlEnd = open == null ? src.length : i + open.start;
      if (htmlEnd > i) _html(src.substring(i, htmlEnd), spans);
      if (open == null) break;
      spans.add(TextSpan(text: open.group(0), style: _s(Tok.tag, bold: true)));
      i = htmlEnd + open.group(0)!.length;
      i = _php(src, i, spans);
    }
    return TextSpan(style: base, children: spans);
  }

  /// PHP bloğunu `?>` görene kadar renklendirir, kaldığı indeksi döner.
  int _php(String src, int start, List<TextSpan> spans) {
    var pos = start;
    for (final m in _phpToken.allMatches(src, start)) {
      if (m.start > pos) spans.add(TextSpan(text: src.substring(pos, m.start)));
      final tok = m.group(0)!;
      if (m.group(1) != null || m.group(2) != null) {
        spans.add(TextSpan(text: tok, style: _s(Tok.comment, italic: true)));
      } else if (m.group(3) != null || m.group(4) != null) {
        spans.add(TextSpan(text: tok, style: _s(Tok.string)));
      } else if (m.group(5) != null) {
        spans.add(TextSpan(text: tok, style: _s(Tok.variable)));
      } else if (m.group(6) != null) {
        spans.add(TextSpan(text: tok, style: _s(Tok.number)));
      } else if (m.group(7) != null) {
        spans.add(TextSpan(text: tok, style: _s(Tok.tag, bold: true)));
        return m.end;
      } else if (m.group(8) != null) {
        spans.add(TextSpan(text: tok, style: _identStyle(src, m.end, tok)));
      } else {
        spans.add(TextSpan(text: tok, style: _s(Tok.operator)));
      }
      pos = m.end;
    }
    if (pos < src.length) spans.add(TextSpan(text: src.substring(pos)));
    return src.length;
  }

  TextStyle? _identStyle(String src, int end, String word) {
    final lower = word.toLowerCase();
    if (PhpLanguage.keywords.contains(lower)) return _s(Tok.keyword, bold: true);
    if (PhpLanguage.constants.contains(lower) || RegExp(r'^[A-Z][A-Z0-9_]+$').hasMatch(word)) {
      return _s(Tok.constant);
    }
    var j = end;
    while (j < src.length && (src[j] == ' ' || src[j] == '\t')) {
      j++;
    }
    if (j < src.length && src[j] == '(') return _s(Tok.function);
    return null;
  }

  void _html(String chunk, List<TextSpan> spans) {
    var pos = 0;
    for (final m in _htmlToken.allMatches(chunk)) {
      if (m.start > pos) spans.add(TextSpan(text: chunk.substring(pos, m.start)));
      final tok = m.group(0)!;
      if (m.group(1) != null) {
        spans.add(TextSpan(text: tok, style: _s(Tok.comment, italic: true)));
      } else if (m.group(2) != null || m.group(3) != null) {
        spans.add(TextSpan(text: tok, style: _s(Tok.keyword)));
      } else {
        spans.add(TextSpan(text: tok, style: _s(Tok.string)));
      }
      pos = m.end;
    }
    if (pos < chunk.length) spans.add(TextSpan(text: chunk.substring(pos)));
  }
}
