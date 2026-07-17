class ShareLink {
  final String id;
  final String name;
  final String url;
  final String sourceUri;
  final int sourceType; // 0 = file, 1 = folder
  final int visited;
  final int downloaded;
  final int price;
  final bool expired;
  final String createdAt;
  final String? expireAt;
  final bool isPrivate;
  final String? password;
  final Map<String, dynamic>? permissionSetting;

  const ShareLink({
    required this.id,
    this.name = '',
    this.url = '',
    this.sourceUri = '',
    this.sourceType = 0,
    this.visited = 0,
    this.downloaded = 0,
    this.price = 0,
    this.expired = false,
    this.createdAt = '',
    this.expireAt,
    this.isPrivate = false,
    this.password,
    this.permissionSetting,
  });

  factory ShareLink.fromJson(Map<String, dynamic> json) {
    return ShareLink(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      url: json['url']?.toString() ?? '',
      sourceUri: json['source_uri']?.toString() ?? '',
      sourceType: json['source_type'] as int? ?? 0,
      visited: json['visited'] as int? ?? 0,
      downloaded: json['downloaded'] as int? ?? 0,
      price: json['price'] as int? ?? 0,
      expired: json['expired'] as bool? ?? false,
      createdAt: json['created_at']?.toString() ?? '',
      expireAt: json['expire']?.toString(),
      isPrivate: json['is_private'] as bool? ?? false,
      password: json['password']?.toString(),
      permissionSetting: json['permission_setting'] as Map<String, dynamic>?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'url': url,
      'source_uri': sourceUri,
      'source_type': sourceType,
      'visited': visited,
      'downloaded': downloaded,
      'price': price,
      'expired': expired,
      'created_at': createdAt,
      'expire': expireAt,
      'is_private': isPrivate,
      'password': password,
      if (permissionSetting != null) 'permission_setting': permissionSetting,
    };
  }

  ShareLink copyWith({
    String? id,
    String? name,
    String? url,
    String? sourceUri,
    int? sourceType,
    int? visited,
    int? downloaded,
    int? price,
    bool? expired,
    String? createdAt,
    String? expireAt,
    bool? isPrivate,
    String? password,
    Map<String, dynamic>? permissionSetting,
  }) {
    return ShareLink(
      id: id ?? this.id,
      name: name ?? this.name,
      url: url ?? this.url,
      sourceUri: sourceUri ?? this.sourceUri,
      sourceType: sourceType ?? this.sourceType,
      visited: visited ?? this.visited,
      downloaded: downloaded ?? this.downloaded,
      price: price ?? this.price,
      expired: expired ?? this.expired,
      createdAt: createdAt ?? this.createdAt,
      expireAt: expireAt ?? this.expireAt,
      isPrivate: isPrivate ?? this.isPrivate,
      password: password ?? this.password,
      permissionSetting: permissionSetting ?? this.permissionSetting,
    );
  }

  bool get isFolder => sourceType == 1;

  String get formattedDate {
    try {
      final date = DateTime.parse(createdAt);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    } catch (_) {
      return createdAt;
    }
  }
}
