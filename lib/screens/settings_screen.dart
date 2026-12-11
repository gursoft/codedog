import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../editor/php_highlighter.dart';
import '../l10n/strings.dart';
import '../state/settings.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final st = context.watch<SettingsState>();
    final brightness = Theme.of(context).brightness;
    final themeName = brightness == Brightness.dark ? s.t('themeDark') : s.t('themeLight');

    return ListView(
      padding: const EdgeInsets.only(bottom: 32),
      children: [
        _Header(s.t('appearance')),
        ListTile(
          title: Text(s.t('theme')),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SegmentedButton<ThemeMode>(
              segments: [
                ButtonSegment(value: ThemeMode.system, icon: const Icon(Icons.brightness_auto), label: Text(s.t('themeSystem'))),
                ButtonSegment(value: ThemeMode.light, icon: const Icon(Icons.light_mode), label: Text(s.t('themeLight'))),
                ButtonSegment(value: ThemeMode.dark, icon: const Icon(Icons.dark_mode), label: Text(s.t('themeDark'))),
              ],
              selected: {st.themeMode},
              onSelectionChanged: (v) => st.setThemeMode(v.first),
            ),
          ),
        ),
        ListTile(
          title: Text(s.t('language')),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              ChoiceChip(
                avatar: const Icon(Icons.phone_android, size: 18),
                label: Text(s.t('langAuto')),
                selected: st.locale == null,
                onSelected: (_) => st.setLocale(null),
              ),
              _FlagChip(flag: '🇹🇷', label: 'Türkçe', selected: st.locale?.languageCode == 'tr',
                  onTap: () => st.setLocale(const Locale('tr'))),
              _FlagChip(flag: '🇬🇧', label: 'English', selected: st.locale?.languageCode == 'en',
                  onTap: () => st.setLocale(const Locale('en'))),
            ]),
          ),
        ),
        _Header(s.t('editor')),
        SwitchListTile(
          secondary: const Icon(Icons.auto_awesome),
          title: Text(s.t('autocomplete')),
          subtitle: Text(s.t('autocompleteDesc')),
          value: st.autocomplete,
          onChanged: st.setAutocomplete,
        ),
        SwitchListTile(
          secondary: const Icon(Icons.format_list_numbered),
          title: Text(s.t('lineNumbers')),
          value: st.lineNumbers,
          onChanged: st.setLineNumbers,
        ),
        SwitchListTile(
          secondary: const Icon(Icons.wrap_text),
          title: Text(s.t('wordWrap')),
          value: st.wordWrap,
          onChanged: st.setWordWrap,
        ),
        ListTile(
          leading: const Icon(Icons.format_size),
          title: Text('${s.t('fontSize')}: ${st.fontSize.round()}'),
          subtitle: Slider(
            value: st.fontSize,
            min: 10,
            max: 24,
            divisions: 14,
            onChanged: st.setFontSize,
          ),
        ),
        _Header(s.t('transfers')),
        SwitchListTile(
          secondary: const Icon(Icons.call_split),
          title: Text(s.t('multiConnection')),
          subtitle: Text(s.t('multiConnectionDesc')),
          value: st.multiConnection,
          onChanged: st.setMultiConnection,
        ),
        if (st.multiConnection)
          ListTile(
            leading: const Icon(Icons.lan_outlined),
            title: Text(s.f('connectionCount', [st.connectionCount])),
            subtitle: Slider(
              value: st.connectionCount.toDouble(),
              min: 2,
              max: 8,
              divisions: 6,
              label: '${st.connectionCount}',
              onChanged: (v) => st.setConnectionCount(v.round()),
            ),
          ),
        _Header(s.t('syntaxColors')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(s.f('syntaxColorsDesc', [themeName]), style: Theme.of(context).textTheme.bodySmall),
        ),
        const SizedBox(height: 8),
        _Preview(colors: st.colorsFor(brightness), fontSize: st.fontSize),
        for (final t in Tok.values)
          ListTile(
            dense: true,
            leading: _Swatch(color: st.colorsFor(brightness)[t]!),
            title: Text(s.t('tok_${t.name}')),
            trailing: Text(_hex(st.colorsFor(brightness)[t]!), style: const TextStyle(fontFamily: 'monospace')),
            onTap: () async {
              final c = await showDialog<Color>(
                context: context,
                builder: (_) => _ColorDialog(initial: st.colorsFor(brightness)[t]!, title: s.t('tok_${t.name}')),
              );
              if (c != null) st.setColor(brightness, t, c);
            },
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: TextButton.icon(
              onPressed: () => st.resetColors(brightness),
              icon: const Icon(Icons.restart_alt),
              label: Text(s.t('resetColors')),
            ),
          ),
        ),
        _Header(s.t('security')),
        ListTile(leading: const Icon(Icons.lock_outline), subtitle: Text(s.t('securityDesc'))),
        _Header(s.t('about')),
        ListTile(
          leading: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset('assets/logo/codedog_mark.png', width: 40, height: 40)),
          title: const Text('CodeDog', style: TextStyle(fontWeight: FontWeight.w700)),
          subtitle: const Text('v1.0.0 · PHP Editor & FTP'),
        ),
      ],
    );
  }
}

String _hex(Color c) {
  // ignore: deprecated_member_use
  final v = c.value & 0xFFFFFF;
  return '#${v.toRadixString(16).padLeft(6, '0').toUpperCase()}';
}

class _Header extends StatelessWidget {
  const _Header(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(color: Theme.of(context).colorScheme.primary, fontWeight: FontWeight.w700)),
      );
}

class _FlagChip extends StatelessWidget {
  const _FlagChip({required this.flag, required this.label, required this.selected, required this.onTap});
  final String flag;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ChoiceChip(
        avatar: Text(flag, style: const TextStyle(fontSize: 18)),
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        onSelected: (_) => onTap(),
      );
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
      );
}

/// Renk ayarlarının canlı önizlemesi.
class _Preview extends StatelessWidget {
  const _Preview({required this.colors, required this.fontSize});
  final Map<Tok, Color> colors;
  final double fontSize;

  static const sample = '<?php\n// CodeDog\n\$name = "dünya";\n\$count = 42;\nif (\$count > 0 && true) {\n    echo strtoupper(\$name);\n}\n?>';

  @override
  Widget build(BuildContext context) {
    final ctrl = PhpCodeController(text: sample, colors: colors, fontSize: fontSize);
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: colors[Tok.background], borderRadius: BorderRadius.circular(12)),
      child: Text.rich(ctrl.buildTextSpan(context: context, withComposing: false)),
    );
  }
}

class _ColorDialog extends StatefulWidget {
  const _ColorDialog({required this.initial, required this.title});
  final Color initial;
  final String title;

  @override
  State<_ColorDialog> createState() => _ColorDialogState();
}

class _ColorDialogState extends State<_ColorDialog> {
  late Color _color = widget.initial;
  late final _hexCtrl = TextEditingController(text: _hex(widget.initial));

  static const palette = [
    0xFFE06C75, 0xFFBE5046, 0xFFE45649, 0xFFD19A66, 0xFF986801, 0xFFE5C07B, 0xFFC18401, 0xFF98C379,
    0xFF50A14F, 0xFF56B6C2, 0xFF0184BC, 0xFF61AFEF, 0xFF4078F2, 0xFFC678DD, 0xFFA626A4, 0xFFF59E0B,
    0xFF7C3AED, 0xFFABB2BF, 0xFF7F848E, 0xFF383A42, 0xFF1E1F26, 0xFF282C34, 0xFFFAFAFA, 0xFFFFFFFF,
  ];

  void _fromHex(String v) {
    final h = v.replaceAll('#', '').trim();
    if (h.length == 6) {
      final n = int.tryParse(h, radix: 16);
      if (n != null) setState(() => _color = Color(0xFF000000 | n));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final c in palette)
              GestureDetector(
                onTap: () => setState(() {
                  _color = Color(c);
                  _hexCtrl.text = _hex(_color);
                }),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: Color(c),
                    shape: BoxShape.circle,
                    border: Border.all(
                      // ignore: deprecated_member_use
                      color: _color.value == c ? Theme.of(context).colorScheme.primary : Theme.of(context).dividerColor,
                      // ignore: deprecated_member_use
                      width: _color.value == c ? 3 : 1,
                    ),
                  ),
                ),
              ),
          ]),
          const SizedBox(height: 16),
          Row(children: [
            _Swatch(color: _color),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _hexCtrl,
                decoration: InputDecoration(labelText: s.t('hexColor')),
                onChanged: _fromHex,
              ),
            ),
          ]),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(s.t('cancel'))),
        FilledButton(onPressed: () => Navigator.pop(context, _color), child: Text(s.t('save'))),
      ],
    );
  }
}
