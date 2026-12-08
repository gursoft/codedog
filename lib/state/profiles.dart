import 'package:flutter/foundation.dart';

import '../models/ftp_profile.dart';
import '../services/secure_store.dart';

class ProfilesState extends ChangeNotifier {
  final SecureStore _store = SecureStore();
  List<FtpProfile> profiles = [];

  Future<void> load() async {
    profiles = await _store.loadProfiles();
    notifyListeners();
  }

  Future<void> upsert(FtpProfile p) async {
    final i = profiles.indexWhere((x) => x.id == p.id);
    if (i >= 0) {
      profiles[i] = p;
    } else {
      profiles.add(p);
    }
    await _store.saveProfiles(profiles);
    notifyListeners();
  }

  Future<void> remove(String id) async {
    profiles.removeWhere((x) => x.id == id);
    await _store.saveProfiles(profiles);
    notifyListeners();
  }
}
