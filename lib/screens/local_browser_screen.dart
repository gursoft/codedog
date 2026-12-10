import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/ftp_profile.dart';
import '../services/workspace.dart';
import '../state/profiles.dart';
import '../widgets/common.dart';
import 'editor_screen.dart';
import 'remote_browser_screen.dart';

/// Telefondaki dosyaları gezer. Dosya + klasörleri seçip FTP ile gönderir.
/// [selectMode] = true ise seçilen yolları geri döndürür.
class LocalBrowserScreen extends StatefulWidget {
  const LocalBrowserScreen({super.key, this.selectMode = false});
  final bool selectMode;

  @override
  State<LocalBrowserScreen> createState() => _LocalBrowserScreenState();
}

class _LocalBrowserScreenState extends State<LocalBrowserScreen> {
  late Directory _root = Workspace.root;
  late Directory _dir = Workspace.root;
  List<FileSystemEntity> _entries = [];
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    _load(_dir);
  }

  /// Klasörü listeler. Başarısız olursa mevcut görünüm (ve kök) değişmez.
  bool _load(Directory d, {Directory? newRoot}) {
    List<FileSystemEntity> list;
    try {
      list = d.listSync(followLinks: false);
    } catch (e) {
      if (mounted) toast(context, S.of(context).f('error', [e]));
      return false;
    }
    list.sort((a, b) {
      final ad = a is Directory, bd = b is Directory;
      if (ad != bd) return ad ? -1 : 1;
      return p.basename(a.path).toLowerCase().compareTo(p.basename(b.path).toLowerCase());
    });
    setState(() {
      if (newRoot != null) _root = newRoot;
      _dir = d;
      _entries = list;
      _selected.clear();
    });
    return true;
  }

  bool get _atRoot => p.equals(_dir.path, _root.path);

  Future<void> _pickPhoneFolder() async {
    // iOS: seçilen klasöre yalnızca güvenlik kapsamlı (geçici) erişim verilir,
    // dosya sistemi API'si onu doğrudan gezemez. Bu yüzden dosyalar içe aktarılır.
    if (Platform.isIOS) return _importFiles();
    final s = S.of(context);
    if (!await Workspace.ensureStoragePermission()) {
      if (mounted) toast(context, s.t('storagePermission'));
      return;
    }
    final path = await FilePicker.platform.getDirectoryPath();
    if (path == null || !mounted) return;
    final dir = Directory(path);
    _load(dir, newRoot: dir);
  }

  /// Seçilen dosyaları (file_picker'ın uygulama içine kopyaladığı) bulunulan klasöre alır.
  Future<void> _importFiles() async {
    final s = S.of(context);
    final r = await FilePicker.platform.pickFiles(allowMultiple: true);
    if (r == null || !mounted) return;
    var n = 0;
    for (final f in r.files) {
      final src = f.path;
      if (src == null) continue;
      try {
        await File(src).copy(p.join(_dir.path, f.name));
        n++;
      } catch (e) {
        if (mounted) toast(context, s.f('error', [e]));
      }
    }
    _load(_dir);
    if (mounted) {
      toast(context, s.f('imported', [n]));
      if (Platform.isIOS) {
        showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            content: Text(s.t('iosFolderHint')),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
          ),
        );
      }
    }
  }

  void _backToWorkspace() => _load(Workspace.root, newRoot: Workspace.root);

  Future<void> _open(FileSystemEntity e) async {
    if (_selected.isNotEmpty || widget.selectMode && e is! Directory) return _toggle(e);
    if (e is Directory) {
      _load(e);
      return;
    }
    if (e is File && Workspace.isTextFile(e.path)) {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => EditorScreen(file: e)));
      _load(_dir);
    }
  }

  bool get _allSelected => _entries.isNotEmpty && _selected.length == _entries.length;

  void _toggleAll() => setState(() {
        if (_allSelected) {
          _selected.clear();
        } else {
          _selected
            ..clear()
            ..addAll(_entries.map((e) => e.path));
        }
      });

  Widget _selectAllButton(S s) => IconButton(
        tooltip: s.t('selectAll'),
        onPressed: _entries.isEmpty ? null : _toggleAll,
        icon: Icon(_allSelected ? Icons.check_box : Icons.check_box_outlined),
      );

  void _toggle(FileSystemEntity e) => setState(() {
        if (!_selected.remove(e.path)) _selected.add(e.path);
      });

  Future<void> _sendFtp(List<String> paths) async {
    final s = S.of(context);
    final profiles = context.read<ProfilesState>().profiles;
    if (profiles.isEmpty) {
      toast(context, s.t('noServers').replaceAll('\n', ' '));
      return;
    }
    final profile = await showModalBottomSheet<FtpProfile>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          ListTile(title: Text(s.t('chooseServer'), style: Theme.of(ctx).textTheme.titleMedium)),
          for (final pr in profiles)
            ListTile(
              leading: const Icon(Icons.dns_outlined),
              title: Text(pr.name),
              subtitle: Text(pr.host),
              onTap: () => Navigator.pop(ctx, pr),
            ),
        ]),
      ),
    );
    if (profile == null || !mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => RemoteBrowserScreen(profile: profile, pendingUploads: paths)),
    );
    if (mounted) setState(_selected.clear);
  }

  Future<void> _delete() async {
    final s = S.of(context);
    final names = _selected.map(p.basename).join(', ');
    if (!await confirm(context, s.f('deleteConfirm', [names]), okLabel: s.t('delete'))) return;
    for (final path in _selected) {
      try {
        if (await FileSystemEntity.isDirectory(path)) {
          await Directory(path).delete(recursive: true);
        } else {
          await File(path).delete();
        }
      } catch (e) {
        if (mounted) toast(context, s.f('error', [e]));
      }
    }
    _load(_dir);
  }

  Future<void> _newFolder() async {
    final s = S.of(context);
    final name = await askText(context, s.t('newFolder'), s.t('folderName'));
    if (name == null || name.isEmpty) return;
    await Directory(p.join(_dir.path, name)).create();
    _load(_dir);
  }

  Future<void> _newFile() async {
    final s = S.of(context);
    final name = await askText(context, s.t('newFile'), s.t('fileName'), initial: 'index.php');
    if (name == null || name.isEmpty) return;
    final f = File(p.join(_dir.path, name));
    if (!await f.exists()) await f.writeAsString(name.endsWith('.php') ? '<?php\n\n' : '');
    _load(_dir);
    if (mounted) _open(f);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final selecting = _selected.isNotEmpty;
    final inWorkspace = p.equals(_root.path, Workspace.root.path);
    final rel = p.relative(_dir.path, from: _root.path);
    final crumb = '${inWorkspace ? s.t('workspace') : p.basename(_root.path)}${rel == '.' ? '' : '/$rel'}';

    return PopScope(
      canPop: _atRoot && !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (selecting) {
          setState(_selected.clear);
        } else {
          _load(_dir.parent);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          leading: _atRoot
              ? (widget.selectMode ? const BackButton() : null)
              : IconButton(icon: const Icon(Icons.arrow_upward), onPressed: () => _load(_dir.parent)),
          title: Text(selecting ? s.f('selected', [_selected.length]) : s.t('local')),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(28),
            child: Container(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(crumb, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis),
            ),
          ),
          actions: [
            if (widget.selectMode) ...[
              _selectAllButton(s),
              IconButton(
                icon: const Icon(Icons.check),
                onPressed: selecting ? () => Navigator.pop(context, _selected.toList()) : null,
              ),
            ] else if (selecting) ...[
              _selectAllButton(s),
              IconButton(
                tooltip: s.t('sendFtp'),
                onPressed: () => _sendFtp(_selected.toList()),
                icon: const Icon(Icons.cloud_upload_outlined),
              ),
              IconButton(tooltip: s.t('delete'), onPressed: _delete, icon: const Icon(Icons.delete_outline)),
            ] else ...[
              IconButton(tooltip: s.t('refresh'), onPressed: () => _load(_dir), icon: const Icon(Icons.refresh)),
              IconButton(tooltip: s.t('newFolder'), onPressed: _newFolder, icon: const Icon(Icons.create_new_folder_outlined)),
              IconButton(tooltip: s.t('newFile'), onPressed: _newFile, icon: const Icon(Icons.note_add_outlined)),
              PopupMenuButton<String>(
                onSelected: (v) {
                  switch (v) {
                    case 'pick':
                      _pickPhoneFolder();
                    case 'ws':
                      _backToWorkspace();
                    case 'all':
                      _toggleAll();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(value: 'all', enabled: _entries.isNotEmpty, child: Text(s.t('selectAll'))),
                  PopupMenuItem(
                      value: 'pick', child: Text(s.t(Platform.isIOS ? 'importFiles' : 'pickFolder'))),
                  if (!inWorkspace) PopupMenuItem(value: 'ws', child: Text(s.t('workspace'))),
                ],
              ),
            ],
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () async => _load(_dir),
          child: _entries.isEmpty
            ? ListView(children: [const SizedBox(height: 160), Center(child: Text(s.t('empty')))])
            : ListView.builder(
                padding: const EdgeInsets.only(bottom: 24),
                itemCount: _entries.length,
                itemBuilder: (_, i) {
                  final e = _entries[i];
                  final name = p.basename(e.path);
                  final isDir = e is Directory;
                  final sel = _selected.contains(e.path);
                  int? size;
                  if (e is File) {
                    try {
                      size = e.lengthSync();
                    } catch (_) {}
                  }
                  return ListTile(
                    selected: sel,
                    leading: sel ? const Icon(Icons.check_circle, size: 28) : FileTypeIcon(name: name, isDir: isDir),
                    title: Text(name),
                    subtitle: isDir ? null : Text(formatSize(size)),
                    onTap: () => _open(e),
                    onLongPress: () => _toggle(e),
                    trailing: widget.selectMode || selecting
                        ? Checkbox(value: sel, onChanged: (_) => _toggle(e))
                        : IconButton(
                            tooltip: s.t('sendFtp'),
                            icon: const Icon(Icons.cloud_upload_outlined),
                            onPressed: () => _sendFtp([e.path]),
                          ),
                  );
                },
              ),
        ),
      ),
    );
  }
}
