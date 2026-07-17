import 'package:cloudreve_flutter/features/auth/domain/entities/user.dart';

class SiteConfig {
  final bool loginCaptcha;
  final bool regCaptcha;
  final bool forgetCaptcha;
  final bool registerEnabled;
  final User? user;

  const SiteConfig({
    required this.loginCaptcha,
    required this.regCaptcha,
    required this.forgetCaptcha,
    required this.registerEnabled,
    this.user,
  });

  bool get isLoggedIn => user != null && !user!.anonymous;

  @override
  String toString() =>
      'SiteConfig(loginCaptcha: $loginCaptcha, regCaptcha: $regCaptcha, '
      'forgetCaptcha: $forgetCaptcha, registerEnabled: $registerEnabled, '
      'isLoggedIn: $isLoggedIn)';
}
