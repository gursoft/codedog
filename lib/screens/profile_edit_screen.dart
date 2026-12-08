import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../l10n/strings.dart';
import '../models/ftp_profile.dart';
import '../services/ftp_service.dart';
import '../state/profiles.dart';
import '../widgets/common.dart';

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key, this.profile});
  final FtpProfile? profile;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile?.name ?? '');
  late final _host = TextEditingController(text: widget.profile?.host ?? '');
  late final _port = TextEditingController(text: '${widget.profile?.port ?? 21}');
  late final _user = TextEditingController(text: widget.profile?.user ?? '');
  late final _pass = TextEditingController(text: widget.profile?.password ?? '');
  late final _dir = TextEditingController(text: widget.profile?.startDir ?? '/');
  late FtpProtocol _protocol = widget.profile?.protocol ?? FtpProtocol.ftp;
  bool _showPass = false;
  bool _testing = false;

  FtpProfile _build() => FtpProfile(
        id: widget.profile?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
        name: _name.text.trim().isEmpty ? _host.text.trim() : _name.text.trim(),
        host: _host.text.trim(),
        port: int.tryParse(_port.text) ?? 21,
        user: _user.text.trim(),
        password: _pass.text,
        protocol: _protocol,
        startDir: _dir.text.trim().isEmpty ? '/' : _dir.text.trim(),
      );

  Future<void> _test() async {
    if (!_form.currentState!.validate()) return;
    final s = S.of(context);
    setState(() => _testing = true);
    final ftp = FtpService(_build());
    try {
      await ftp.connect();
      await ftp.list(_build().startDir);
      if (mounted) toast(context, s.t('testOk'));
    } catch (e) {
      if (mounted) toast(context, s.f('connectFail', [e]));
    } finally {
      await ftp.disconnect();
      if (mounted) setState(() => _testing = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    await context.read<ProfilesState>().upsert(_build());
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    String? req(String? v) => (v == null || v.trim().isEmpty) ? s.t('required') : null;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.profile == null ? s.t('addServer') : s.t('editServer')),
        actions: [IconButton(onPressed: _save, icon: const Icon(Icons.check))],
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(controller: _name, decoration: InputDecoration(labelText: s.t('name'))),
            const SizedBox(height: 12),
            SegmentedButton<FtpProtocol>(
              segments: const [
                ButtonSegment(value: FtpProtocol.ftp, label: Text('FTP')),
                ButtonSegment(value: FtpProtocol.ftps, label: Text('FTPS')),
                ButtonSegment(value: FtpProtocol.ftpes, label: Text('FTPES')),
              ],
              selected: {_protocol},
              onSelectionChanged: (v) => setState(() {
                _protocol = v.first;
                if (_port.text == '21' || _port.text == '990') {
                  _port.text = _protocol == FtpProtocol.ftps ? '990' : '21';
                }
              }),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                flex: 3,
                child: TextFormField(
                  controller: _host,
                  validator: req,
                  autocorrect: false,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(labelText: s.t('host'), hintText: 'ftp.example.com'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _port,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(labelText: s.t('port')),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextFormField(
              controller: _user,
              autocorrect: false,
              decoration: InputDecoration(labelText: s.t('user')),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _pass,
              obscureText: !_showPass,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: s.t('password'),
                suffixIcon: IconButton(
                  icon: Icon(_showPass ? Icons.visibility_off : Icons.visibility),
                  onPressed: () => setState(() => _showPass = !_showPass),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _dir,
              autocorrect: false,
              decoration: InputDecoration(labelText: s.t('startDir'), hintText: '/public_html'),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              onPressed: _testing ? null : _test,
              icon: _testing
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.wifi_tethering),
              label: Text(s.t('testConnection')),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: _save, child: Text(s.t('save'))),
            const SizedBox(height: 16),
            Row(children: [
              const Icon(Icons.lock, size: 16),
              const SizedBox(width: 6),
              Expanded(child: Text(s.t('securityDesc'), style: Theme.of(context).textTheme.bodySmall)),
            ]),
          ],
        ),
      ),
    );
  }
}
