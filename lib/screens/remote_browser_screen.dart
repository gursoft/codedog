import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../models/ftp_profile.dart';
import '../services/ftp_service.dart';
import '../services/workspace.dart';
import '../services/transfer.dart';
import '../widgets/common.dart';
import '../widgets/transfer_dialog.dart';
import 'editor_screen.dart';
import 'local_browser_screen.dart';

/// FTP sunucusunu gezer. [pendingUploads] verilirse "hedef seçme" modunda açılır:
/// kullanıcı klasöre girer ve "Buraya yükle" ile dosya/klasörleri gönderir.
class RemoteBrowserScreen extends StatefulWidget {
  const RemoteBrowserScreen({super.key, required this.profile, this.pendingUploads});

  final FtpProfile profile;
  final List<String>? pendingUploads;

  @override
  State<RemoteBrowserScreen> createState() => _RemoteBrowserScreenState();
}

class _RemoteBrowserScreenState extends State<RemoteBrowserScreen> {
  late final FtpService _ftp = FtpService(widget.profile);
  late String _cwd = widget.profile.startDir.isEmpty ? '/' : widget.profile.startDir;
  List<RemoteEntry> _entries = [];
  final Set<String> _selected = {};
  bool _loading = true;
  String? _error;

  bool get _pickMode => widget.pendingUploads != null;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _ftp.disconnect();
    super.dispose();
  }

  Future<void> _open() async {
    try {
      await _ftp.connect();
      await _load(_cwd);
    } catch (e) {
      if (mounted) setState(() {
        _loading = false;
        _error = S.of(context).f('connectFail', [e]);
      });
    }
  }

  Future<void> _load(String dir) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await _ftp.list(dir);
      if (!mounted) return;
      setState(() {
        _cwd = dir;
        _entries = list;
        _selected.clear();
        _loading = false;
      });
    } catch (e) {
      if (mounted) setState(() {
        _loading = false;
        _error = S.of(context).f('error', [e]);
      });
    }
  }

  // --------------------------------------------------------------- actions

  Future<void> _openEntry(RemoteEntry e) async {
    if (_selected.isNotEmpty) return _toggle(e);
    if (e.isDir) return _load(FtpService.join(_cwd, e.name));
    if (_pickMode) return;
    if (!Workspace.isTextFile(e.name)) return _download([e]);
    try {
      final file = await _ftp.downloadToTemp(_cwd, e.name, Workspace.temp);
      if (!mounted) return;
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => EditorScreen(file: file, remote: RemoteTarget(_ftp, _cwd, e.name)),
        ),
      );
      _load(_cwd);
    } catch (err) {
      if (mounted) toast(context, S.of(context).f('error', [err]));
    }
  }

  bool get _allSelected => _entries.isNotEmpty && _selected.length == _entries.length;

  void _toggleAll() => setState(() {
        if (_allSelected) {
          _selected.clear();
        } else {
          _selected
            ..clear()
            ..addAll(_entries.map((e) => e.name));
        }
      });

  Widget _selectAllButton(S s) => IconButton(
        tooltip: s.t('selectAll'),
        onPressed: _entries.isEmpty ? null : _toggleAll,
        icon: Icon(_allSelected ? Icons.check_box : Icons.check_box_outlined),
      );

  void _toggle(RemoteEntry e) => setState(() {
        if (!_selected.remove(e.name)) _selected.add(e.name);
      });

  List<RemoteEntry> get _selectedEntries => _entries.where((e) => _selected.contains(e.name)).toList();

  Future<void> _download(List<RemoteEntry> entries) async {
    final s = S.of(context);
    final target = Workspace.downloadsFor(widget.profile.name);
    final n = await runTransfer(
      context,
      widget.profile,
      TransferSession(
        profileId: widget.profile.id,
        kind: TransferKind.download,
        sources: entries.map((e) => '${e.isDir ? 'd' : 'f'}:${e.name}').toList(),
        localBase: target.path,
        remoteBase: _cwd,
      ),
    );
    if (n != null && mounted) {
      toast(context, s.f('downloaded', [n, '${s.t('workspace')}/Downloads/${widget.profile.name}']));
      setState(_selected.clear);
    }
  }

  Future<void> _delete(List<RemoteEntry> entries) async {
    final s = S.of(context);
    final names = entries.map((e) => e.name).join(', ');
    if (!await confirm(context, s.f('deleteConfirm', [names]), okLabel: s.t('delete'))) return;
    if (!mounted) return;
    await runWithProgress<void>(context, (cb) async {
      for (var i = 0; i < entries.length; i++) {
        cb(TransferStatus(entries[i].name, i, entries.length));
        await _ftp.delete(_cwd, entries[i]);
      }
    });
    _load(_cwd);
  }

  Future<void> _rename(RemoteEntry e) async {
    final s = S.of(context);
    final name = await askText(context, s.t('rename'), s.t('fileName'), initial: e.name);
    if (name == null || name.isEmpty || name == e.name) return;
    try {
      await _ftp.rename(_cwd, e.name, name);
    } catch (err) {
      if (mounted) toast(context, s.f('error', [err]));
    }
    _load(_cwd);
  }

  Future<void> _newFolder() async {
    final s = S.of(context);
    final name = await askText(context, s.t('newFolder'), s.t('folderName'));
    if (name == null || name.isEmpty) return;
    try {
      await _ftp.makeDir(_cwd, name);
    } catch (err) {
      if (mounted) toast(context, s.f('error', [err]));
    }
    _load(_cwd);
  }

  Future<void> _newFile() async {
    final s = S.of(context);
    final name = await askText(context, s.t('newFile'), s.t('fileName'), initial: 'index.php');
    if (name == null || name.isEmpty) return;
    try {
      await _ftp.createEmptyFile(_cwd, name, Workspace.temp);
      await _load(_cwd);
      final e = _entries.where((x) => x.name == name).firstOrNull;
      if (e != null) _openEntry(e);
    } catch (err) {
      if (mounted) toast(context, s.f('error', [err]));
    }
  }

  Future<void> _upload(List<String> paths) async {
    if (paths.isEmpty) return;
    final s = S.of(context);
    final n = await runTransfer(
      context,
      widget.profile,
      TransferSession(
        profileId: widget.profile.id,
        kind: TransferKind.upload,
        sources: paths,
        localBase: '',
        remoteBase: _cwd,
      ),
    );
    if (n != null && mounted) toast(context, s.f('uploaded', [n]));
    await _load(_cwd);
  }

  Future<void> _uploadMenu() async {
    final s = S.of(context);
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.upload_file),
            title: Text(s.t('uploadFiles')),
            onTap: () => Navigator.pop(ctx, 'files'),
          ),
          // iOS'ta seçilen klasör doğrudan okunamaz; klasörler çalışma alanından gönderilir.
          if (!Platform.isIOS)
            ListTile(
              leading: const Icon(Icons.drive_folder_upload),
              title: Text(s.t('uploadFolder')),
              onTap: () => Navigator.pop(ctx, 'folder'),
            ),
          ListTile(
            leading: const Icon(Icons.workspaces_outline),
            title: Text(s.t('uploadFromWorkspace')),
            onTap: () => Navigator.pop(ctx, 'workspace'),
          ),
        ]),
      ),
    );
    if (!mounted || choice == null) return;
    switch (choice) {
      case 'files':
        final r = await FilePicker.platform.pickFiles(allowMultiple: true);
        if (r != null) await _upload(r.files.map((f) => f.path).whereType<String>().toList());
      case 'folder':
        if (!await Workspace.ensureStoragePermission()) {
          if (mounted) toast(context, s.t('storagePermission'));
          return;
        }
        final dir = await FilePicker.platform.getDirectoryPath();
        if (dir != null) await _upload([dir]);
      case 'workspace':
        final picked = await Navigator.push<List<String>>(
          context,
          MaterialPageRoute(builder: (_) => const LocalBrowserScreen(selectMode: true)),
        );
        if (picked != null) await _upload(picked);
    }
  }

  // -------------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final selecting = _selected.isNotEmpty;
    final atRoot = _cwd == '/';

    return PopScope(
      canPop: atRoot && !selecting,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (selecting) {
          setState(_selected.clear);
        } else {
          _load(FtpService.parent(_cwd));
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: selecting
              ? Text(s.f('selected', [_selected.length]))
              : Text(_pickMode ? s.t('chooseDestination') : widget.profile.name),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(28),
            child: Container(
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(_cwd, style: Theme.of(context).textTheme.bodySmall, overflow: TextOverflow.ellipsis),
            ),
          ),
          actions: selecting
              ? [
                  _selectAllButton(s),
                  IconButton(
                    tooltip: s.t('download'),
                    onPressed: () => _download(_selectedEntries),
                    icon: const Icon(Icons.download),
                  ),
                  IconButton(
                    tooltip: s.t('delete'),
                    onPressed: () => _delete(_selectedEntries),
                    icon: const Icon(Icons.delete_outline),
                  ),
                ]
              : [
                  IconButton(tooltip: s.t('refresh'), onPressed: () => _load(_cwd), icon: const Icon(Icons.refresh)),
                  if (!_pickMode) _selectAllButton(s),
                  IconButton(
                      tooltip: s.t('newFolder'), onPressed: _newFolder, icon: const Icon(Icons.create_new_folder_outlined)),
                  if (!_pickMode)
                    IconButton(tooltip: s.t('newFile'), onPressed: _newFile, icon: const Icon(Icons.note_add_outlined)),
                ],
        ),
        floatingActionButton: _loading || _error != null
            ? null
            : _pickMode
                ? FloatingActionButton.extended(
                    onPressed: () async {
                      await _upload(widget.pendingUploads!);
                      if (mounted) Navigator.pop(context);
                    },
                    icon: const Icon(Icons.cloud_upload),
                    label: Text(s.t('uploadHere')),
                  )
                : FloatingActionButton.extended(
                    onPressed: _uploadMenu,
                    icon: const Icon(Icons.cloud_upload_outlined),
                    label: Text(s.t('upload')),
                  ),
        body: _buildBody(s),
      ),
    );
  }

  Widget _buildBody(S s) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off, size: 48),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _open, child: Text(s.t('refresh'))),
          ]),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: () => _load(_cwd),
      child: _entries.isEmpty
          ? ListView(children: [
              const SizedBox(height: 120),
              Center(child: Text(s.t('empty'))),
            ])
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 96),
              itemCount: _entries.length,
              itemBuilder: (_, i) {
                final e = _entries[i];
                final sel = _selected.contains(e.name);
                return ListTile(
                  selected: sel,
                  leading: sel
                      ? const Icon(Icons.check_circle, size: 28)
                      : FileTypeIcon(name: e.name, isDir: e.isDir),
                  title: Text(e.name),
                  subtitle: e.isDir ? null : Text(formatSize(e.size)),
                  onTap: () => _openEntry(e),
                  onLongPress: _pickMode ? null : () => _toggle(e),
                  trailing: _pickMode
                      ? null
                      : PopupMenuButton<String>(
                          onSelected: (v) {
                            switch (v) {
                              case 'open':
                                _openEntry(e);
                              case 'download':
                                _download([e]);
                              case 'rename':
                                _rename(e);
                              case 'delete':
                                _delete([e]);
                            }
                          },
                          itemBuilder: (_) => [
                            PopupMenuItem(value: 'open', child: Text(s.t(e.isDir ? 'open' : 'edit'))),
                            PopupMenuItem(value: 'download', child: Text(s.t('download'))),
                            PopupMenuItem(value: 'rename', child: Text(s.t('rename'))),
                            PopupMenuItem(value: 'delete', child: Text(s.t('delete'))),
                          ],
                        ),
                );
              },
            ),
    );
  }
}
