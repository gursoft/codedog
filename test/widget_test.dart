import 'package:codedog/models/ftp_profile.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('FtpProfile JSON round-trip', () {
    final p = FtpProfile(id: '1', name: 'Test', host: 'ftp.example.com', protocol: FtpProtocol.ftpes);
    final back = FtpProfile.fromJson(p.toJson());
    expect(back.host, 'ftp.example.com');
    expect(back.protocol, FtpProtocol.ftpes);
  });
}
