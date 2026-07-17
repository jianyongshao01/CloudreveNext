import 'package:cloudreve_flutter/features/auth/domain/entities/user.dart';

class UserModel extends User {
  const UserModel({
    required super.id,
    required super.nickname,
    super.email,
    required super.anonymous,
    super.groupName,
    super.createdAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id']?.toString() ?? '',
      nickname: json['nickname'] as String? ?? '',
      email: json['email'] as String?,
      anonymous: json['anonymous'] as bool? ?? true,
      groupName: json['group'] != null
          ? (json['group'] as Map<String, dynamic>)['name'] as String?
          : null,
      createdAt: json['created_at'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nickname': nickname,
      if (email != null) 'email': email,
      'anonymous': anonymous,
      if (groupName != null)
        'group': {'name': groupName},
      if (createdAt != null) 'created_at': createdAt,
    };
  }
}
