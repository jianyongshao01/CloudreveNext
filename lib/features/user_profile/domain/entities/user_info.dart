/// Detailed user info fetched from GET /api/v4/user/info/{user_id}.
class UserInfo {
  final String id;
  final String nickname;
  final String email;
  final String createdAt;
  final String groupId;
  final String groupName;
  final String avatarUrl;

  const UserInfo({
    required this.id,
    required this.nickname,
    required this.email,
    required this.createdAt,
    required this.groupId,
    required this.groupName,
    required this.avatarUrl,
  });

  factory UserInfo.fromJson(
    Map<String, dynamic> json, {
    String baseUrl = '',
  }) {
    final id = json['id']?.toString() ?? '';
    final group = json['group'] as Map<String, dynamic>?;
    return UserInfo(
      id: id,
      nickname: json['nickname'] as String? ?? '',
      email: json['email'] as String? ?? '',
      createdAt: json['created_at'] as String? ?? '',
      groupId: group?['id']?.toString() ?? '',
      groupName: group?['name'] as String? ?? '',
      avatarUrl: baseUrl.isNotEmpty
          ? '$baseUrl/api/v4/user/avatar/$id'
          : '',
    );
  }
}
