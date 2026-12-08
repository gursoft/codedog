enum FtpProtocol { ftp, ftps, ftpes }

class FtpProfile {
  FtpProfile({
    required this.id,
    required this.name,
    required this.host,
    this.port = 21,
    this.user = '',
    this.password = '',
    this.protocol = FtpProtocol.ftp,
    this.startDir = '/',
  });

  final String id;
  String name;
  String host;
  int port;
  String user;
  String password;
  FtpProtocol protocol;
  String startDir;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'host': host,
        'port': port,
        'user': user,
        'password': password,
        'protocol': protocol.name,
        'startDir': startDir,
      };

  factory FtpProfile.fromJson(Map<String, dynamic> j) => FtpProfile(
        id: j['id'] as String,
        name: j['name'] as String? ?? '',
        host: j['host'] as String? ?? '',
        port: (j['port'] as num?)?.toInt() ?? 21,
        user: j['user'] as String? ?? '',
        password: j['password'] as String? ?? '',
        protocol: FtpProtocol.values.firstWhere(
          (p) => p.name == j['protocol'],
          orElse: () => FtpProtocol.ftp,
        ),
        startDir: j['startDir'] as String? ?? '/',
      );
}
