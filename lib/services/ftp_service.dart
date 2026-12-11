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
  late FTPConnect _ftp = _create();

  FTPConnect _create() => FTPConnect(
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
  bool _aborted = false;

  /// Kontrol bağlantısını tamamen yeniler. Kütüphane bir aktarım sonrası sunucu
  /// cevaplarını kaydırırsa (ör. "RangeError ... -1") temiz bir oturum açar.
  Future<void> _reconnectRaw() async {
    try {
      await _ftp.disconnect();
    } catch (_) {}
    _ftp = _create();
    _cwd = null;
    _connected = false;
    final ok = await _ftp.connect();
    if (!ok) throw Exception('Login failed');
    try {
      await _ftp.setTransferType(TransferType.binary);
    } catch (_) {}
    _connected = true;
  }

  /// Tekrarlanabilir işlemler: hata olursa bir kez yeniden bağlanıp yeniden dener.
  Future<T> _runRetry<T>(Future<T> Function() job) => _run(() async {
        try {
          return await job();
        } catch (_) {
          if (_aborted) rethrow;
          await Future<void>.delayed(const Duration(milliseconds: 400));
          await _reconnectRaw();
          return await job();
        }
      });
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
        _cwd = null;
      });

  static String join(String dir, String name) => p.posix.join(dir, name);
  static String parent(String path) => path == '/' ? '/' : p.posix.dirname(path);

  String? _cwd;

  /// Gerekmedikçe CWD komutu göndermez (her dosyada bir tur kazanılır).
  Future<void> _cd(String dir) async {
    if (_cwd == dir) return;
    final ok = await _ftp.changeDirectory(dir);
    if (!ok) {
      _cwd = null;
      throw Exception('cd $dir');
    }
    _cwd = dir;
  }

  /// İptal için: kuyruğu beklemeden bağlantıyı kapatır, süren aktarım hata ile biter.
  void abort() {
    _aborted = true;
    _connected = false;
    _cwd = null;
    try {
      _ftp.disconnect();
    } catch (_) {}
  }

  /// Tek dosya indirir (paralel aktarım işçileri için).
  Future<void> downloadOne(String remoteDir, String name, File target) => _runRetry(() async {
        await _cd(remoteDir);
        await target.parent.create(recursive: true);
        final ok = await _ftp.downloadFile(name, target);
        if (!ok) throw Exception('download $name');
      });

  /// Klasör oluşturur; zaten varsa hata vermez.
  Future<void> makeDirQuiet(String parentDir, String name) => _runRetry(() async {
        try {
          await _cd(parentDir);
          await _ftp.makeDirectory(name);
        } catch (_) {}
      });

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

  Future<List<RemoteEntry>> list(String dir) => _runRetry(() => _listRaw(dir));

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

  // ---------------------------------------------------- single-file helpers

  /// Editörde açmak için tek dosyayı geçici klasöre indirir.
  Future<File> downloadToTemp(String remoteDir, String name, Directory tempDir) => _runRetry(() async {
        final target = File(p.join(tempDir.path, '${DateTime.now().microsecondsSinceEpoch}_$name'));
        await _cd(remoteDir);
        final ok = await _ftp.downloadFile(name, target);
        if (!ok) throw Exception('download $name');
        return target;
      });

  /// Editörden kaydedilen dosyayı sunucuya geri yükler (aynı adla).
  Future<void> uploadAs(File local, String remoteDir, String remoteName) => _runRetry(() async {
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
