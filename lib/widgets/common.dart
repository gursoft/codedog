import 'package:file_icon/file_icon.dart';
import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../services/ftp_service.dart';

/// Dosya türüne göre yaygın (Seti / VS Code tarzı) global ikon.
class FileTypeIcon extends StatelessWidget {
  const FileTypeIcon({super.key, required this.name, required this.isDir, this.size = 28});
  final String name;
  final bool isDir;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (isDir) {
      return Icon(Icons.folder_rounded, size: size, color: const Color(0xFFF5B841));
    }
    return SizedBox(
      width: size,
      height: size,
      child: Center(child: FileIcon(name, size: size)),
    );
  }
}

String formatSize(int? bytes) {
  if (bytes == null || bytes < 0) return '';
  const units = ['B', 'KB', 'MB', 'GB'];
  var v = bytes.toDouble();
  var i = 0;
  while (v >= 1024 && i < units.length - 1) {
    v /= 1024;
    i++;
  }
  return '${v.toStringAsFixed(i == 0 ? 0 : 1)} ${units[i]}';
}

Future<String?> askText(BuildContext context, String title, String label, {String initial = ''}) {
  final s = S.of(context);
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        autocorrect: false,
        decoration: InputDecoration(labelText: label),
        onSubmitted: (v) => Navigator.pop(ctx, v.trim()),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(s.t('cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, ctrl.text.trim()), child: Text(s.t('save'))),
      ],
    ),
  );
}

Future<bool> confirm(BuildContext context, String message, {String? okLabel}) async {
  final s = S.of(context);
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(s.t('cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(okLabel ?? s.t('yes'))),
      ],
    ),
  );
  return r ?? false;
}

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

/// Uzun süren bir aktarımı ilerleme diyaloğu ile çalıştırır.
Future<T?> runWithProgress<T>(
  BuildContext context,
  Future<T> Function(TransferCallback onProgress) job,
) async {
  final s = S.of(context);
  final status = ValueNotifier<TransferStatus?>(null);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(s.t('transferring')),
        content: ValueListenableBuilder<TransferStatus?>(
          valueListenable: status,
          builder: (_, st, __) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(value: st == null || st.total == 0 ? null : st.done / st.total),
              const SizedBox(height: 12),
              Text(st == null ? '…' : '${st.done} / ${st.total}  ${st.current}',
                  maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    ),
  );
  try {
    final r = await job((st) => status.value = st);
    return r;
  } catch (e) {
    if (context.mounted) toast(context, s.f('error', [e]));
    return null;
  } finally {
    if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    status.dispose();
  }
}
