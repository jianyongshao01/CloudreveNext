class User {
  final String id;
  final String nickname;
  final String? email;
  final bool anonymous;
  final String? groupName;
  final String? createdAt;

  const User({
    required this.id,
    required this.nickname,
    this.email,
    required this.anonymous,
    this.groupName,
    this.createdAt,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is User &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() =>
      'User(id: $id, nickname: $nickname, anonymous: $anonymous)';
}
