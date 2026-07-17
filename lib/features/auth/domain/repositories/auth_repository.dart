import 'package:cloudreve_flutter/features/auth/domain/entities/captcha.dart';
import 'package:cloudreve_flutter/features/auth/domain/entities/site_config.dart';
import 'package:cloudreve_flutter/features/auth/domain/entities/user.dart';

abstract class AuthRepository {
  Future<SiteConfig> getSiteConfig();
  Future<Captcha> getCaptcha();
  Future<User> login(String email, String password, {String? captchaCode, String? captchaTicket});
  Future<void> register(String email, String password, {String? captchaCode});
  Future<void> resetPassword(String email, {String? captchaCode});
  Future<void> logout();
  Future<User?> getCurrentUser();
}
