class ServerConfig {
  final String url;
  final String port;

  String get baseUrl => '$url:$port';

  const ServerConfig({required this.url, required this.port});

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ServerConfig &&
          runtimeType == other.runtimeType &&
          url == other.url &&
          port == other.port;

  @override
  int get hashCode => url.hashCode ^ port.hashCode;

  @override
  String toString() => 'ServerConfig(url: $url, port: $port)';
}
