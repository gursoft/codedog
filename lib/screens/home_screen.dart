import 'package:flutter/material.dart';

import '../l10n/strings.dart';
import '../widgets/transfer_dialog.dart';
import 'local_browser_screen.dart';
import 'servers_screen.dart';
import 'settings_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    // Yarım kalan aktarım varsa açılışta sor.
    WidgetsBinding.instance.addPostFrameCallback((_) => checkPendingTransfer(context));
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final pages = [
      const ServersScreen(),
      const LocalBrowserScreen(),
      const SettingsScreen(),
    ];
    return Scaffold(
      appBar: _tab == 1
          ? null // yerel tarayıcı kendi AppBar'ını kullanır
          : AppBar(
              title: Row(children: [
                ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset('assets/logo/codedog_mark.png', width: 30, height: 30)),
                const SizedBox(width: 10),
                Text(_tab == 0 ? s.t('app') : s.t('settings'),
                    style: const TextStyle(fontWeight: FontWeight.w700)),
              ]),
            ),
      // IndexedStack yerine tek sayfa: gizli sekmelerin geri tuşunu yakalaması önlenir.
      body: pages[_tab],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: [
          NavigationDestination(icon: const Icon(Icons.dns_outlined), selectedIcon: const Icon(Icons.dns), label: s.t('servers')),
          NavigationDestination(
              icon: const Icon(Icons.phone_iphone_outlined), selectedIcon: const Icon(Icons.phone_iphone), label: s.t('local')),
          NavigationDestination(
              icon: const Icon(Icons.settings_outlined), selectedIcon: const Icon(Icons.settings), label: s.t('settings')),
        ],
      ),
    );
  }
}
