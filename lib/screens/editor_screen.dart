import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../editor/code_editor.dart';
import '../editor/php_highlighter.dart';
import '../l10n/strings.dart';
import '../services/ftp_service.dart';
import '../state/settings.dart';
import '../widgets/common.dart';

/// Uzak dosya bilgisi: kaydedince sunucuya geri yüklenir.
class RemoteTarget {
  RemoteTarget(this.ftp, this.dir, this.name);
  final FtpService ftp;
  final String dir;
  final String name;
}

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.file, this.remote});

  final File file;
  final RemoteTarget? remote;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  PhpCodeController? _controller;
  final _undo = UndoHistoryController();
  final _focus = FocusNode();
  bool _dirty = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final bytes = await widget.file.readAsBytes();
      final text = utf8.decode(bytes, allowMalformed: false);
      if (!mounted) return;
      final settings = context.read<SettingsState>();
      setState(() {
        _controller = PhpCodeController(
          text: text,
          colors: settings.colorsFor(Theme.of(context).brightness),
          fontSize: settings.fontSize,
        );
      });
    } catch (_) {
      if (mounted) setState(() => _error = S.of(context).t('binaryFile'));
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _undo.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final s = S.of(context);
    final c = _controller;
    if (c == null) return;
    setState(() => _saving = true);
    try {
      await widget.file.writeAsString(c.text, flush: true);
      final r = widget.remote;
      if (r != null) await r.ftp.uploadAs(widget.file, r.dir, r.name);
      if (!mounted) return;
      setState(() => _dirty = false);
      toast(context, s.t(r != null ? 'savedRemote' : 'saved'));
    } catch (e) {
      if (mounted) toast(context, s.f('error', [e]));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _find() async {
    final s = S.of(context);
    final c = _controller;
    if (c == null) return;
    final q = await askText(context, s.t('find'), s.t('find'));
    if (q == null || q.isEmpty) return;
    final from = c.selection.isValid ? c.selection.end : 0;
    var i = c.text.indexOf(q, from);
    if (i < 0) i = c.text.indexOf(q);
    if (i < 0) return;
    c.selection = TextSelection(baseOffset: i, extentOffset: i + q.length);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final settings = context.watch<SettingsState>();
    final title = widget.remote?.name ?? p.basename(widget.file.path);

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final leave = await confirm(context, s.t('unsaved'), okLabel: s.t('discard'));
        if (leave && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: Row(children: [
            FileTypeIcon(name: title, isDir: false, size: 22),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${_dirty ? '● ' : ''}$title', overflow: TextOverflow.ellipsis),
                  if (widget.remote != null)
                    Text(
                      '${widget.remote!.ftp.profile.name}:${widget.remote!.dir}',
                      style: Theme.of(context).textTheme.bodySmall,
                      overflow: TextOverflow.ellipsis,
                    ),
                ],
              ),
            ),
          ]),
          actions: [
            ValueListenableBuilder<UndoHistoryValue>(
              valueListenable: _undo,
              builder: (_, v, __) => Row(children: [
                IconButton(
                  tooltip: s.t('undo'),
                  onPressed: v.canUndo ? _undo.undo : null,
                  icon: const Icon(Icons.undo),
                ),
                IconButton(
                  tooltip: s.t('redo'),
                  onPressed: v.canRedo ? _undo.redo : null,
                  icon: const Icon(Icons.redo),
                ),
              ]),
            ),
            IconButton(tooltip: s.t('find'), onPressed: _find, icon: const Icon(Icons.search)),
            IconButton(
              tooltip: s.t('save'),
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(widget.remote != null ? Icons.cloud_upload_outlined : Icons.save_outlined),
            ),
          ],
        ),
        body: _error != null
            ? Center(child: Text(_error!))
            : _controller == null
                ? const Center(child: CircularProgressIndicator())
                : CodeEditor(
                    controller: _controller!,
                    undoController: _undo,
                    focusNode: _focus,
                    settings: settings,
                    brightness: Theme.of(context).brightness,
                    onChanged: () {
                      if (!_dirty) setState(() => _dirty = true);
                    },
                  ),
      ),
    );
  }
}
