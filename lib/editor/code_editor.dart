import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../state/settings.dart';
import 'php_highlighter.dart';
import 'php_language.dart';

class _Suggestion {
  _Suggestion(this.label, this.insert, this.kind);
  final String label;
  final String insert; // `|` = imleç konumu
  final String kind; // kw, fn, var, cls, snip
}

/// Satır numaralı, renklendirmeli, mobil sembol çubuklu ve
/// (isteğe bağlı) kod tamamlamalı PHP editörü.
class CodeEditor extends StatefulWidget {
  const CodeEditor({
    super.key,
    required this.controller,
    required this.undoController,
    required this.focusNode,
    required this.settings,
    required this.brightness,
    this.onChanged,
  });

  final PhpCodeController controller;
  final UndoHistoryController undoController;
  final FocusNode focusNode;
  final SettingsState settings;
  final Brightness brightness;
  final VoidCallback? onChanged;

  @override
  State<CodeEditor> createState() => _CodeEditorState();
}

class _CodeEditorState extends State<CodeEditor> {
  final _vScroll = ScrollController();
  final _hScroll = ScrollController();
  String _lastText = '';
  bool _internalEdit = false;
  List<_Suggestion> _suggestions = const [];
  String _prefix = '';

  static final _wordBeforeCursor = RegExp(r'[\$A-Za-z_][\w]*$');
  static final _varsInDoc = RegExp(r'\$[A-Za-z_]\w*');

  @override
  void initState() {
    super.initState();
    _lastText = widget.controller.text;
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _vScroll.dispose();
    _hScroll.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- editing

  void _onControllerChanged() {
    if (_internalEdit) return;
    final c = widget.controller;
    final text = c.text;
    if (text != _lastText) {
      final old = _lastText;
      _lastText = text;
      _maybeAutoIndent(old, text);
      widget.onChanged?.call();
    }
    _updateSuggestions();
    setState(() {}); // satır sayısı / genişlik güncellenir
  }

  void _maybeAutoIndent(String old, String now) {
    final sel = widget.controller.selection;
    if (!sel.isCollapsed || now.length != old.length + 1 || sel.baseOffset < 1) return;
    if (now[sel.baseOffset - 1] != '\n') return;
    final before = now.substring(0, sel.baseOffset - 1);
    final lineStart = before.lastIndexOf('\n') + 1;
    final prevLine = before.substring(lineStart);
    var indent = RegExp(r'^[ \t]*').firstMatch(prevLine)!.group(0)!;
    final trimmed = prevLine.trimRight();
    if (trimmed.endsWith('{') || trimmed.endsWith('(') || trimmed.endsWith('[') || trimmed.endsWith(':')) {
      indent += '    ';
    }
    if (indent.isEmpty) return;
    _replaceRange(sel.baseOffset, sel.baseOffset, indent, cursorAt: indent.length);
  }

  void _replaceRange(int start, int end, String insert, {int? cursorAt}) {
    final c = widget.controller;
    final text = c.text.replaceRange(start, end, insert);
    final cursor = start + (cursorAt ?? insert.length);
    _internalEdit = true;
    c.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: cursor));
    _internalEdit = false;
    _lastText = text;
    widget.onChanged?.call();
    _updateSuggestions();
    setState(() {});
  }

  /// Sembol çubuğundan metin ekleme.
  void _insert(String s) {
    final c = widget.controller;
    final sel = c.selection.isValid ? c.selection : TextSelection.collapsed(offset: c.text.length);
    var insert = s;
    int? cursorAt;
    const pairs = {'(': ')', '[': ']', '{': '}', '"': '"', "'": "'"};
    if (pairs.containsKey(s)) {
      final selected = sel.textInside(c.text);
      insert = '$s$selected${pairs[s]}';
      cursorAt = 1 + selected.length;
    }
    _replaceRange(sel.start, sel.end, insert, cursorAt: cursorAt);
    widget.focusNode.requestFocus();
  }

  // ------------------------------------------------------------ completion

  void _updateSuggestions() {
    if (!widget.settings.autocomplete) {
      _suggestions = const [];
      return;
    }
    final c = widget.controller;
    final sel = c.selection;
    if (!sel.isValid || !sel.isCollapsed) {
      _suggestions = const [];
      return;
    }
    final before = c.text.substring(0, sel.baseOffset);
    final m = _wordBeforeCursor.firstMatch(before);
    if (m == null || m.group(0)!.length < 2 && !m.group(0)!.startsWith(r'$')) {
      _suggestions = const [];
      return;
    }
    _prefix = m.group(0)!;
    final low = _prefix.toLowerCase();
    final out = <_Suggestion>[];
    final seen = <String>{};

    void add(String label, String insert, String kind) {
      if (seen.contains(label) || label == _prefix) return;
      if (!label.toLowerCase().startsWith(low)) return;
      seen.add(label);
      out.add(_Suggestion(label, insert, kind));
    }

    if (_prefix.startsWith(r'$')) {
      for (final g in PhpLanguage.superGlobals) {
        add(g, g, 'var');
      }
      for (final v in _varsInDoc.allMatches(c.text)) {
        final name = v.group(0)!;
        if (v.end == sel.baseOffset) continue; // şu an yazılan kelime
        add(name, name, 'var');
      }
    } else {
      PhpLanguage.snippets.forEach((k, v) => add(k, v, 'snip'));
      for (final k in PhpLanguage.keywords) {
        add(k, k, 'kw');
      }
      for (final f in PhpLanguage.functions) {
        add(f, '$f(|)', 'fn');
      }
      for (final cl in PhpLanguage.classes) {
        add(cl, cl, 'cls');
      }
    }
    out.sort((a, b) {
      if (a.kind == 'snip' && b.kind != 'snip') return -1;
      if (b.kind == 'snip' && a.kind != 'snip') return 1;
      return a.label.length.compareTo(b.label.length);
    });
    _suggestions = out.take(40).toList();
  }

  void _applySuggestion(_Suggestion s) {
    final c = widget.controller;
    final offset = c.selection.baseOffset;
    final start = offset - _prefix.length;
    // Mevcut satırın girintisini parçacığın tüm satırlarına uygula.
    final lineStart = c.text.lastIndexOf('\n', math.max(0, start - 1)) + 1;
    final indent = RegExp(r'^[ \t]*').firstMatch(c.text.substring(lineStart))!.group(0)!;
    var insert = s.insert.replaceAll('\n', '\n$indent');
    var cursor = insert.indexOf('|');
    if (cursor >= 0) {
      insert = insert.replaceFirst('|', '');
    } else {
      cursor = insert.length;
    }
    _replaceRange(start, offset, insert, cursorAt: cursor);
    _suggestions = const [];
    widget.focusNode.requestFocus();
  }

  // ---------------------------------------------------------------- layout

  double _charWidth(TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: 'MMMMMMMMMM', style: style),
      textDirection: TextDirection.ltr,
    )..layout();
    return tp.width / 10;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.settings;
    final colors = s.colorsFor(widget.brightness);
    widget.controller
      ..colors = colors
      ..fontSize = s.fontSize;

    final mono = TextStyle(
      fontFamily: 'monospace',
      fontFamilyFallback: const ['Menlo', 'Courier New', 'monospace'],
      fontSize: s.fontSize,
      height: 1.4,
      color: colors[Tok.plain],
    );
    final lines = '\n'.allMatches(widget.controller.text).length + 1;
    final showNumbers = s.lineNumbers && !s.wordWrap;
    final gutterDigits = math.max(2, lines.toString().length);
    final cw = _charWidth(mono);

    final field = TextField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      undoController: widget.undoController,
      maxLines: null,
      keyboardType: TextInputType.multiline,
      autocorrect: false,
      enableSuggestions: false,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      textCapitalization: TextCapitalization.none,
      style: mono,
      cursorColor: Theme.of(context).colorScheme.secondary,
      decoration: const InputDecoration.collapsed(hintText: ''),
    );

    final editor = LayoutBuilder(builder: (context, box) {
      final gutterW = showNumbers ? gutterDigits * cw + 20 : 0.0;
      final avail = box.maxWidth - gutterW - 12;
      final longest = widget.controller.text.split('\n').fold<int>(0, (m, l) => math.max(m, l.length));
      final contentW = math.max(avail, longest * cw + 48);

      return Container(
        color: colors[Tok.background],
        child: SingleChildScrollView(
          controller: _vScroll,
          padding: const EdgeInsets.only(bottom: 200),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showNumbers)
                Container(
                  width: gutterW,
                  padding: const EdgeInsets.only(right: 8, top: 8),
                  decoration: BoxDecoration(
                    border: Border(right: BorderSide(color: colors[Tok.comment]!.withOpacity(0.25))),
                  ),
                  child: Text(
                    List.generate(lines, (i) => '${i + 1}').join('\n'),
                    textAlign: TextAlign.right,
                    style: mono.copyWith(color: colors[Tok.comment]!.withOpacity(0.7)),
                  ),
                ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 8, top: 8, right: 4),
                  child: s.wordWrap
                      ? field
                      : SingleChildScrollView(
                          controller: _hScroll,
                          scrollDirection: Axis.horizontal,
                          child: SizedBox(width: contentW, child: field),
                        ),
                ),
              ),
            ],
          ),
        ),
      );
    });

    return Column(
      children: [
        Expanded(child: editor),
        if (_suggestions.isNotEmpty) _suggestionBar(context),
        _symbolBar(context),
      ],
    );
  }

  Widget _suggestionBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    IconData icon(String kind) => switch (kind) {
          'fn' => Icons.functions,
          'var' => Icons.data_object,
          'cls' => Icons.category_outlined,
          'snip' => Icons.auto_awesome,
          _ => Icons.key,
        };
    return Material(
      color: scheme.surfaceContainerHighest,
      child: SizedBox(
        height: 40,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          itemCount: _suggestions.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, i) {
            final sg = _suggestions[i];
            return ActionChip(
              visualDensity: VisualDensity.compact,
              avatar: Icon(icon(sg.kind), size: 16),
              label: Text(sg.label, style: const TextStyle(fontFamily: 'monospace')),
              onPressed: () => _applySuggestion(sg),
            );
          },
        ),
      ),
    );
  }

  Widget _symbolBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const keys = [
      '⇥', r'$', ';', '->', '=>', '(', ')', '{', '}', '[', ']', "'", '"', '=', '<', '>', '/', r'\',
      '&', '|', '!', '?', ':', '.', '_', '<?php', '?>',
    ];
    return Material(
      color: scheme.surfaceContainer,
      child: SizedBox(
        height: 44,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          children: [
            for (final k in keys)
              InkWell(
                onTap: () => _insert(k == '⇥' ? '    ' : k),
                child: Container(
                  alignment: Alignment.center,
                  constraints: const BoxConstraints(minWidth: 40),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(k, style: const TextStyle(fontFamily: 'monospace', fontSize: 17)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
