import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/ftp_profile.dart';
import '../services/background.dart';
import '../services/transfer.dart';
import '../state/profiles.dart';
import '../state/settings.dart';
import 'common.dart';

/// Aktarımı ilerleme + iptal penceresiyle çalıştırır. Kesilirse kaldığı yerden
/// devam etmeyi sorar. Aktarılan toplam dosya sayısını döner (iptal/vazgeç: null).
Future<int?> runTransfer(BuildContext context, FtpProfile profile, TransferSession session) async {
  final s = S.of(context);
  final cancel = CancelToken();
  final progress = ValueNotifier<TransferProgress?>(null);
  final nav = Navigator.of(context, rootNavigator: true);
  final connections = context.read<SettingsState>().effectiveConnections;

  await session.save();
  await BackgroundKeeper.start('CodeDog', s.t('transferring'));
  if (!context.mounted) return null;

  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(s.t('transferring')),
        content: ValueListenableBuilder<TransferProgress?>(
          valueListenable: progress,
          builder: (_, pr, __) {
            final scanning = pr == null || pr.scanning;
            final done = pr?.done ?? 0, total = pr?.total ?? 0;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(value: scanning || total == 0 ? null : done / total),
                const SizedBox(height: 12),
                Text(scanning ? s.f('scanning', [total]) : '$done / $total'),
                const SizedBox(height: 4),
                Text(pr?.current ?? '', maxLines: 2, overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall),
              ],
            );
          },
        ),
        actions: [
          TextButton(onPressed: cancel.cancel, child: Text(s.t('cancel'))),
        ],
      ),
    ),
  );

  int? result;
  Object? error;
  var lastNotify = DateTime.now();
  try {
    result = await TransferRunner(profile, session, connections: connections).run(
      cancel: cancel,
      onProgress: (pr) {
        progress.value = pr;
        final now = DateTime.now();
        if (now.difference(lastNotify).inMilliseconds > 800) {
          lastNotify = now;
          BackgroundKeeper.update(pr.scanning ? s.f('scanning', [pr.total]) : '${pr.done} / ${pr.total}');
        }
      },
    );
  } on TransferCancelled {
    error = null;
  } catch (e) {
    error = e;
  } finally {
    if (nav.canPop()) nav.pop();
    progress.dispose();
    await BackgroundKeeper.stop();
  }

  if (!context.mounted) return result;
  if (cancel.cancelled) {
    toast(context, s.t('transferCancelled'));
    return null;
  }
  if (error != null) {
    final again = await confirm(
      context,
      s.f('transferFailed', [session.done, session.total, error]),
      okLabel: s.t('resume'),
    );
    if (again && context.mounted) return runTransfer(context, profile, session);
    await TransferSession.clear();
    return null;
  }
  return result;
}

/// Uygulama açılışında yarım kalan aktarım varsa sorar.
Future<void> checkPendingTransfer(BuildContext context) async {
  final session = await TransferSession.load();
  if (session == null || !context.mounted) return;
  final s = S.of(context);
  final profile =
      context.read<ProfilesState>().profiles.where((p) => p.id == session.profileId).firstOrNull;
  if (profile == null) {
    await TransferSession.clear();
    return;
  }
  final go = await confirm(
    context,
    s.f('pendingTransfer', [profile.name, session.done, session.planned ? session.total : '?']),
    okLabel: s.t('resume'),
  );
  if (!context.mounted) return;
  if (!go) {
    await TransferSession.clear();
    return;
  }
  final n = await runTransfer(context, profile, session);
  if (n != null && context.mounted) toast(context, s.f(session.kind == TransferKind.download ? 'downloadedShort' : 'uploaded', [n]));
}
