enum AccountType { server, local }

class AccountProfile {
  final String id;
  final String displayName;
  final AccountType type;
  final String serverUrl;
  final String username;
  final String token;
  final String apiKey;
  final int createdAtMs;

  const AccountProfile({
    required this.id,
    required this.displayName,
    required this.type,
    this.serverUrl = '',
    this.username = '',
    this.token = '',
    this.apiKey = '',
    this.createdAtMs = 0,
  });

  bool get isLocal => type == AccountType.local;
  bool get isServer => type == AccountType.server;

  AccountProfile copyWith({
    String? displayName,
    String? serverUrl,
    String? username,
    String? token,
    String? apiKey,
  }) {
    return AccountProfile(
      id: id,
      displayName: displayName ?? this.displayName,
      type: type,
      serverUrl: serverUrl ?? this.serverUrl,
      username: username ?? this.username,
      token: token ?? this.token,
      apiKey: apiKey ?? this.apiKey,
      createdAtMs: createdAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'displayName': displayName,
        'type': type.name,
        'serverUrl': serverUrl,
        'username': username,
        'token': token,
        'apiKey': apiKey,
        'createdAtMs': createdAtMs,
      };

  factory AccountProfile.fromJson(Map<String, dynamic> json) {
    final typeStr = json['type'] as String? ?? 'server';
    return AccountProfile(
      id: json['id'] as String? ?? 'default',
      displayName: json['displayName'] as String? ?? 'Reader',
      type: typeStr == 'local' ? AccountType.local : AccountType.server,
      serverUrl: json['serverUrl'] as String? ?? '',
      username: json['username'] as String? ?? '',
      token: json['token'] as String? ?? '',
      apiKey: json['apiKey'] as String? ?? '',
      createdAtMs: json['createdAtMs'] as int? ?? 0,
    );
  }
}
