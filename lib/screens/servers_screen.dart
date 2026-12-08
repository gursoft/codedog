import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/ftp_profile.dart';
import '../state/profiles.dart';
import '../widgets/common.dart';
import 'profile_edit_screen.dart';
import 'remote_browser_screen.dart';

class ServersScreen extends StatelessWidget {
  const ServersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final profiles = context.watch<ProfilesState>().profiles;
    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileEditScreen())),
        icon: const Icon(Icons.add),
        label: Text(s.t('addServer')),
      ),
      body: profiles.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(s.t('noServers'), textAlign: TextAlign.center),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.only(bottom: 96, top: 8),
              itemCount: profiles.length,
              itemBuilder: (_, i) => _ProfileTile(profile: profiles[i]),
            ),
    );
  }
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile({required this.profile});
  final FtpProfile profile;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: scheme.primaryContainer,
          child: Icon(
            profile.protocol == FtpProtocol.ftp ? Icons.dns_outlined : Icons.lock_outline,
            color: scheme.onPrimaryContainer,
          ),
        ),
        title: Text(profile.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text('${profile.protocol.name.toUpperCase()} · ${profile.user}@${profile.host}:${profile.port}'),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => RemoteBrowserScreen(profile: profile)),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (v) async {
            if (v == 'edit') {
              Navigator.push(context, MaterialPageRoute(builder: (_) => ProfileEditScreen(profile: profile)));
            } else if (v == 'delete') {
              final ok = await confirm(context, s.f('deleteConfirm', [profile.name]), okLabel: s.t('delete'));
              if (ok && context.mounted) context.read<ProfilesState>().remove(profile.id);
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'edit', child: Text(s.t('edit'))),
            PopupMenuItem(value: 'delete', child: Text(s.t('delete'))),
          ],
        ),
      ),
    );
  }
}
