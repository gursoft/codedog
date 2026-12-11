import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/ftp_profile.dart';
import 'ftp_service.dart';

enum TransferKind { download, upload }

/// Aktarılacak tek dosya.
class TransferItem {
  TransferItem(this.local, this.remoteDir, this.name, {this.done = false});
  final String local;
  final String remoteDir;
  final String name;
  bool done;

  Map<String, dynamic> toJson() => {'l': local, 'r': remoteDir, 'n': name, 'd': done};
  factory TransferItem.fromJson(Map<String, dynamic> j) =>
      TransferItem(j['l'] as String, j['r'] as String, j['n'] as String, done: j['d'] as bool? ?? false);
}

/// Diske kaydedilen aktarım oturumu: uygulama kapansa / bağlantı kopsa bile
/// kaldığı yerden devam edilebilir.
class TransferSession {
  TransferSession({
    required this.profileId,
    required this.kind,
    required this.sources,
    required this.localBase,
    required this.remoteBase,
    List<TransferItem>? items,
    this.planned = false,
  }) : items = items ?? [];

  final String profileId;
  final TransferKind kind;

  /// İndirme: "d:ad" / "f:ad" (remoteBase içinde). Yükleme: yerel yollar.
  final List<String> sources;
  final String localBase;
  final String remoteBase;
  List<TransferItem> items;
  bool planned;

  int get done => items.where((i) => i.done).length;
  int get total => items.length;

  Map<String, dynamic> toJson() => {
        'profileId': profileId,
        'kind': kind.name,
        'sources': sources,
        'localBase': localBase,
        'remoteBase': remoteBase,
        'planned': planned,
        'items': items.map((i) => i.toJson()).toList(),
      };

  factory TransferSession.fromJson(Map<String, dynamic> j) => TransferSession(
        profileId: j['profileId'] as String,
        kind: TransferKind.values.byName(j['kind'] as String),
        sources: (j['sources'] as List).cast<String>(),
        localBase: j['localBase'] as String,
        remoteBase: j['remoteBase'] as String,
        planned: j['planned'] as bool? ?? false,
        items: (j['items'] as List).map((e) => TransferItem.fromJson(e as Map<String, dynamic>)).toList(),
      );

  static Future<File> _file() async =>
      File(p.join((await getApplicationSupportDirectory()).path, 'pending_transfer.json'));

  Future<void> save() async {
    final f = await _file();
    await f.parent.create(recursive: true);
    await f.writeAsString(jsonEncode(toJson()), flush: true);
  }

  static Future<TransferSession?> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return null;
      return TransferSession.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static Future<void> clear() async {
    try {
      final f = await _file();
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }
}

class TransferProgress {
  TransferProgress({required this.scanning, required this.done, required this.total, required this.current});
  final bool scanning;
  final int done;
  final int total;
  final String current;
}

class TransferCancelled implements Exception {}

class CancelToken {
  bool cancelled = false;
  final _listeners = <void Function()>[];
  void onCancel(void Function() f) => _listeners.add(f);
  void cancel() {
    if (cancelled) return;
    cancelled = true;
    for (final f in _listeners) {
      f();
    }
  }
}

/// Birden fazla FTP bağlantısıyla paralel tarama + aktarım yapar.
class TransferRunner {
  TransferRunner(this.profile, this.session, {this.connections = 3});

  final FtpProfile profile;
  final TransferSession session;
  final int connections;

  Future<int> run({
    required void Function(TransferProgress) onProgress,
    required CancelToken cancel,
  }) async {
    final conns = <FtpService>[];
    cancel.onCancel(() {
      for (final c in conns) {
        c.abort();
      }
    });
    try {
      final first = FtpService(profile);
      conns.add(first);
      await first.connect();
      for (var i = 1; i < connections; i++) {
        final c = FtpService(profile);
        try {
          await c.connect();
          conns.add(c);
        } catch (_) {
          break; // sunucu daha fazla bağlantıya izin vermiyorsa eldekilerle devam
        }
      }
      if (cancel.cancelled) throw TransferCancelled();

      if (!session.planned) {
        session.items = [];
        if (session.kind == TransferKind.download) {
          await _planDownload(conns, onProgress, cancel);
        } else {
          await _planUpload(first, onProgress, cancel);
        }
        session.planned = true;
        await session.save();
      }

      await _transfer(conns, onProgress, cancel);
      await TransferSession.clear();
      return session.total;
    } catch (e) {
      if (cancel.cancelled) {
        await TransferSession.clear();
        throw TransferCancelled();
      }
      await session.save();
      rethrow;
    } finally {
      for (final c in conns) {
        unawaited(c.disconnect().catchError((_) {}));
      }
    }
  }

  // ------------------------------------------------------------------ plan

  Future<void> _planDownload(
      List<FtpService> conns, void Function(TransferProgress) onProgress, CancelToken cancel) async {
    final queue = <(String, String)>[];
    for (final src in session.sources) {
      final isDir = src.startsWith('d:');
      final name = src.substring(2);
      if (isDir) {
        queue.add((FtpService.join(session.remoteBase, name), p.join(session.localBase, name)));
      } else {
        session.items.add(TransferItem(p.join(session.localBase, name), session.remoteBase, name));
      }
    }
    var active = 0;
    Object? failure;

    Future<void> lister(FtpService start) async {
      var c = start;
      while (failure == null) {
        if (cancel.cancelled) throw TransferCancelled();
        if (queue.isEmpty) {
          if (active == 0) return;
          await Future<void>.delayed(const Duration(milliseconds: 20));
          continue;
        }
        final (remote, local) = queue.removeLast();
        active++;
        try {
          await Directory(local).create(recursive: true);
          List<RemoteEntry> entries;
          try {
            entries = await c.list(remote);
          } catch (_) {
            if (cancel.cancelled) rethrow;
            await Future<void>.delayed(const Duration(milliseconds: 600));
            final fresh = await _reconnect(conns, c);
            if (fresh == null) rethrow;
            c = fresh;
            entries = await c.list(remote);
          }
          for (final e in entries) {
            if (e.isDir) {
              queue.add((FtpService.join(remote, e.name), p.join(local, e.name)));
            } else {
              final lf = File(p.join(local, e.name));
              // Aynı boyutta zaten inmişse atla (hızlı devam).
              final same = e.size != null && lf.existsSync() && lf.lengthSync() == e.size;
              session.items.add(TransferItem(lf.path, remote, e.name, done: same));
            }
          }
          onProgress(TransferProgress(scanning: true, done: 0, total: session.items.length, current: remote));
        } catch (e) {
          failure ??= e;
          rethrow;
        } finally {
          active--;
        }
      }
    }

    await Future.wait(List.of(conns).map(lister));
    if (failure != null) throw failure!;
  }

  Future<void> _planUpload(FtpService c, void Function(TransferProgress) onProgress, CancelToken cancel) async {
    for (final path in session.sources) {
      if (cancel.cancelled) throw TransferCancelled();
      final type = FileSystemEntity.typeSync(path);
      if (type == FileSystemEntityType.file) {
        session.items.add(TransferItem(path, session.remoteBase, p.basename(path)));
      } else if (type == FileSystemEntityType.directory) {
        final rootRemote = FtpService.join(session.remoteBase, p.basename(path));
        await c.makeDirQuiet(session.remoteBase, p.basename(path));
        final entries = await Directory(path).list(recursive: true, followLinks: false).toList();
        entries.sort((a, b) => a.path.length.compareTo(b.path.length)); // üst klasörler önce
        for (final e in entries) {
          if (cancel.cancelled) throw TransferCancelled();
          final rel = p.relative(e.path, from: path).split(p.separator).join('/');
          final remotePath = FtpService.join(rootRemote, rel);
          if (e is Directory) {
            await c.makeDirQuiet(FtpService.parent(remotePath), p.basename(e.path));
          } else if (e is File) {
            session.items.add(TransferItem(e.path, FtpService.parent(remotePath), p.basename(e.path)));
          }
          onProgress(TransferProgress(scanning: true, done: 0, total: session.items.length, current: rel));
        }
      }
    }
  }

  // -------------------------------------------------------------- transfer

  /// Kopan bağlantıyı yenisiyle değiştirir (iptal listesinde de günceller).
  Future<FtpService?> _reconnect(List<FtpService> conns, FtpService old) async {
    old.abort();
    final fresh = FtpService(profile);
    try {
      await fresh.connect();
    } catch (_) {
      return null;
    }
    final i = conns.indexOf(old);
    if (i >= 0) {
      conns[i] = fresh;
    } else {
      conns.add(fresh);
    }
    return fresh;
  }

  Future<void> _transfer(
      List<FtpService> conns, void Function(TransferProgress) onProgress, CancelToken cancel) async {
    final queue = session.items.where((i) => !i.done).toList().reversed.toList(); // removeLast = sıradaki
    var done = session.done;
    final total = session.total;
    var sinceSave = 0;
    var activeWorkers = conns.length;
    Object? lastError;
    onProgress(TransferProgress(scanning: false, done: done, total: total, current: ''));

    Future<void> worker(FtpService start) async {
      FtpService? c = start;
      try {
        while (true) {
          if (cancel.cancelled) throw TransferCancelled();
          if (queue.isEmpty) return;
          final it = queue.removeLast();
          onProgress(TransferProgress(scanning: false, done: done, total: total, current: it.name));
          var attempt = 0;
          while (true) {
            try {
              if (session.kind == TransferKind.download) {
                await c!.downloadOne(it.remoteDir, it.name, File(it.local));
              } else {
                await c!.uploadAs(File(it.local), it.remoteDir, it.name);
              }
              break;
            } catch (e) {
              if (cancel.cancelled) throw TransferCancelled();
              lastError = e;
              attempt++;
              // Sunucu fazla bağlantıyı kesiyor olabilir: diğer işçiler varsa bu işçi
              // dosyayı kuyruğa geri bırakıp çekilir (paralellik otomatik azalır).
              if (attempt >= 3 || (attempt >= 2 && activeWorkers > 1)) {
                queue.add(it);
                return;
              }
              await Future<void>.delayed(Duration(milliseconds: 600 * attempt));
              c = await _reconnect(conns, c!);
              if (c == null) {
                queue.add(it);
                return;
              }
            }
          }
          it.done = true;
          done++;
          onProgress(TransferProgress(scanning: false, done: done, total: total, current: it.name));
          if (++sinceSave >= 10) {
            sinceSave = 0;
            await session.save();
          }
        }
      } finally {
        activeWorkers--;
      }
    }

    await Future.wait(List.of(conns).map(worker));
    if (cancel.cancelled) throw TransferCancelled();
    // Tüm işçiler çekildiyse ve hâlâ dosya varsa: tek bağlantıyla son bir tur dene.
    if (queue.isNotEmpty) {
      final solo = await _reconnect(conns, conns.first);
      if (solo == null) throw lastError ?? Exception('connection');
      activeWorkers = 1;
      await worker(solo);
      if (queue.isNotEmpty) throw lastError ?? Exception('transfer');
    }
  }
}
