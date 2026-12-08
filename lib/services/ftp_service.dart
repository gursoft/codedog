import 'dart:async';
import 'dart:io';

import 'package:ftpconnect/ftpconnect.dart';
import 'package:path/path.dart' as p;

import '../models/ftp_profile.dart';

/// Uzak dosya / klasör girdisi.
class RemoteEntry {
  RemoteEntry({required this.name, required this.isDir, this.size, this.modified});
  final String name;
  final bool isDir;
  final int? size;
  final DateTime? modified;
}

/// Aktarım ilerlemesi (UI'da gösterilir).
class TransferStatus {
  TransferStatus(this.current, this.done, this.total);
  final String current;
  final int done;
  final int total;
}

typedef TransferCallback = void Function(TransferStatus status);

/// Tek bir FTP bağlantısını yönetir.
/// Bu dosya, `ftpconnect` paketine dokunan TEK yerdir.
/// Paket sürümü değişirse yalnızca burası güncellenir.
class FtpService {
  FtpService(this.profile);

  final FtpProfile profile;
  late final FTPConnect _ftp = FTPConnect(
    profile.host,
    port: profile.port,
    user: profile.user.isEmpty ? 'anonymous' : profile.user,
    pass: profile.password,
    // Enum adları paket sürümüne göre FTP/ftp şeklinde değişebildiği için adla eşleştirilir.
    securityType: SecurityType.values.firstWhere(
      (v) => v.name.toLowerCase() == profile.protocol.name,
      orElse: () => SecurityType.values.first,
    ),
    timeout: 30,
  );

  bool _connected = false;
  Future<void> _lock = Future.value();

  /// FTP protokolü aynı anda tek komut çalıştırır; işlemleri sıraya koyar.
  Future<T> _run<T>(Future<T> Function() job) {
    final completer = Completer<T>();
    _lock = _lock.then((_) async {
      try {
        completer.complete(await job());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    });
    return completer.future;
  }

  Future<void> connect() => _run(() async {
        if (_connected) return;
        final ok = await _ftp.connect();
        if (!ok) throw Exception('Login failed');
        try {
          await _ftp.setTransferType(TransferType.binary);
        } catch (_) {}
        _connected = true;
      });

  Future<void> disconnect() => _run(() async {
        if (!_connected) return;
        try {
          await _ftp.disconnect();
        } catch (_) {}
        _connected = false;
      });

  static String join(String dir, String name) => p.posix.join(dir, name);
  static String parent(String path) => path == '/' ? '/' : p.posix.dirname(path);

  Future<void> _cd(String dir) async {
    final ok = await _ftp.changeDirectory(dir);
    if (!ok) throw Exception('cd $dir');
  }

  Future<List<RemoteEntry>> _listRaw(String dir) async {
    await _cd(dir);
    final entries = await _ftp.listDirectoryContent();
    final out = <RemoteEntry>[];
    for (final e in entries) {
      if (e.name == '.' || e.name == '..' || e.name.isEmpty) continue;
      out.add(RemoteEntry(
        name: e.name,
        isDir: e.type.name.toLowerCase() == 'dir',
        size: e.size,
        modified: e.modifyTime,
      ));
    }
    out.sort((a, b) {
      if (a.isDir != b.isDir) return a.isDir ? -1 : 1;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return out;
  }

  Future<List<RemoteEntry>> list(String dir) => _run(() => _listRaw(dir));

  Future<void> makeDir(String parentDir, String name) => _run(() async {
        await _cd(parentDir);
        await _ftp.makeDirectory(name);
      });

  Future<void> rename(String dir, String oldName, String newName) => _run(() async {
        await _cd(dir);
        final ok = await _ftp.rename(oldName, newName);
        if (!ok) throw Exception('rename');
      });

  Future<void> delete(String dir, RemoteEntry entry) => _run(() async {
        if (entry.isDir) {
          await _deleteDirRecursive(join(dir, entry.name));
          await _cd(dir);
          await _ftp.deleteEmptyDirectory(entry.name);
        } else {
          await _cd(dir);
          final ok = await _ftp.deleteFile(entry.name);
          if (!ok) throw Exception('delete ${entry.name}');
        }
      });

  Future<void> _deleteDirRecursive(String dir) async {
    final children = await _listRaw(dir);
    for (final c in children) {
      if (c.isDir) {
        await _deleteDirRecursive(join(dir, c.name));
        await _cd(dir);
        await _ftp.deleteEmptyDirectory(c.name);
      } else {
        await _cd(dir);
        await _ftp.deleteFile(c.name);
      }
    }
  }

  // ---------------------------------------------------------------- upload

  /// Yerel dosya ve klasörleri (içerikleriyle birlikte) [remoteDir] içine yükler.
  Future<int> uploadPaths(List<String> localPaths, String remoteDir, {TransferCallback? onProgress}) =>
      _run(() async {
        var total = 0;
        for (final path in localPaths) {
          total += await _countLocal(path);
        }
        var done = 0;
        void tick(String name) {
          done++;
          onProgress?.call(TransferStatus(name, done, total));
        }

        for (final path in localPaths) {
          final type = FileSystemEntity.typeSync(path);
          if (type == FileSystemEntityType.directory) {
            await _uploadDir(Directory(path), remoteDir, tick);
          } else if (type == FileSystemEntityType.file) {
            await _uploadFile(File(path), remoteDir, tick);
          }
        }
        return done;
      });

  Future<int> _countLocal(String path) async {
    final type = FileSystemEntity.typeSync(path);
    if (type == FileSystemEntityType.file) return 1;
    if (type != FileSystemEntityType.directory) return 0;
    var n = 0;
    await for (final e in Directory(path).list(recursive: true, followLinks: false)) {
      if (e is File) n++;
    }
    return n;
  }

  Future<void> _uploadFile(File file, String remoteDir, void Function(String) tick) async {
    await _cd(remoteDir);
    final name = p.basename(file.path);
    final ok = await _ftp.uploadFile(file, sRemoteName: name);
    if (!ok) throw Exception('upload $name');
    tick(name);
  }

  Future<void> _uploadDir(Directory dir, String remoteParent, void Function(String) tick) async {
    final name = p.basename(dir.path);
    final remoteDir = join(remoteParent, name);
    await _cd(remoteParent);
    // Klasör zaten varsa makeDirectory false döner; sorun değil.
    try {
      await _ftp.makeDirectory(name);
    } catch (_) {}
    final children = dir.listSync(followLinks: false)
      ..sort((a, b) => a.path.compareTo(b.path));
    for (final c in children) {
      if (c is Directory) {
        await _uploadDir(c, remoteDir, tick);
      } else if (c is File) {
        await _uploadFile(c, remoteDir, tick);
      }
    }
  }

  // -------------------------------------------------------------- download

  /// Uzak dosya / klasörleri (alt klasörleriyle) [localDir] içine indirir.
  Future<int> downloadEntries(String remoteDir, List<RemoteEntry> entries, Directory localDir,
          {TransferCallback? onProgress}) =>
      _run(() async {
        var total = 0;
        for (final e in entries) {
          total += e.isDir ? await _countRemote(join(remoteDir, e.name)) : 1;
        }
        var done = 0;
        void tick(String name) {
          done++;
          onProgress?.call(TransferStatus(name, done, total));
        }

        await localDir.create(recursive: true);
        for (final e in entries) {
          if (e.isDir) {
            await _downloadDir(join(remoteDir, e.name), Directory(p.join(localDir.path, e.name)), tick);
          } else {
            await _downloadFile(remoteDir, e.name, File(p.join(localDir.path, e.name)), tick);
          }
        }
        return done;
      });

  Future<int> _countRemote(String dir) async {
    var n = 0;
    for (final c in await _listRaw(dir)) {
      n += c.isDir ? await _countRemote(join(dir, c.name)) : 1;
    }
    return n;
  }

  Future<void> _downloadFile(String remoteDir, String name, File target, void Function(String) tick) async {
    await _cd(remoteDir);
    await target.parent.create(recursive: true);
    final ok = await _ftp.downloadFile(name, target);
    if (!ok) throw Exception('download $name');
    tick(name);
  }

  Future<void> _downloadDir(String remoteDir, Directory localDir, void Function(String) tick) async {
    await localDir.create(recursive: true);
    final children = await _listRaw(remoteDir);
    for (final c in children) {
      if (c.isDir) {
        await _downloadDir(join(remoteDir, c.name), Directory(p.join(localDir.path, c.name)), tick);
      } else {
        await _downloadFile(remoteDir, c.name, File(p.join(localDir.path, c.name)), tick);
      }
    }
  }

  // ---------------------------------------------------- single-file helpers

  /// Editörde açmak için tek dosyayı geçici klasöre indirir.
  Future<File> downloadToTemp(String remoteDir, String name, Directory tempDir) => _run(() async {
        final target = File(p.join(tempDir.path, '${DateTime.now().microsecondsSinceEpoch}_$name'));
        await _downloadFile(remoteDir, name, target, (_) {});
        return target;
      });

  /// Editörden kaydedilen dosyayı sunucuya geri yükler (aynı adla).
  Future<void> uploadAs(File local, String remoteDir, String remoteName) => _run(() async {
        await _cd(remoteDir);
        final ok = await _ftp.uploadFile(local, sRemoteName: remoteName);
        if (!ok) throw Exception('upload $remoteName');
      });

  /// Sunucuda boş yeni dosya oluşturur.
  Future<void> createEmptyFile(String remoteDir, String name, Directory tempDir) async {
    final tmp = File(p.join(tempDir.path, 'new_${DateTime.now().microsecondsSinceEpoch}'));
    await tmp.writeAsString('');
    await uploadAs(tmp, remoteDir, name);
    await tmp.delete();
  }
}
