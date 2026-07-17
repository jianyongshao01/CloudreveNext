import 'package:cloudreve_flutter/features/auth/data/models/user_model.dart';
import 'package:cloudreve_flutter/features/auth/domain/entities/site_config.dart';

class SiteConfigModel extends SiteConfig {
  const SiteConfigModel({
    required super.loginCaptcha,
    required super.regCaptcha,
    required super.forgetCaptcha,
    required super.registerEnabled,
    super.user,
  });

  factory SiteConfigModel.fromJson(Map<String, dynamic> json) {
    UserModel? user;
    if (json['user'] != null) {
      final userJson = json['user'] as Map<String, dynamic>;
      user = UserModel.fromJson(userJson);
    }

    return SiteConfigModel(
      loginCaptcha: json['login_captcha'] as bool? ?? false,
      regCaptcha: json['reg_captcha'] as bool? ?? false,
      forgetCaptcha: json['forget_captcha'] as bool? ?? false,
      registerEnabled: json['register_enabled'] as bool? ?? false,
      user: user,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'loginCaptcha': loginCaptcha,
      'regCaptcha': regCaptcha,
      'forgetCaptcha': forgetCaptcha,
      'registerEnabled': registerEnabled,
      if (user != null) 'user': (user as UserModel).toJson(),
    };
  }
}
