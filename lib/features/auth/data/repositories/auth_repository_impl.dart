import 'package:cloudreve_flutter/core/exceptions.dart';
import 'package:cloudreve_flutter/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:cloudreve_flutter/features/auth/domain/entities/captcha.dart';
import 'package:cloudreve_flutter/features/auth/domain/entities/site_config.dart';
import 'package:cloudreve_flutter/features/auth/domain/entities/user.dart';
import 'package:cloudreve_flutter/features/auth/domain/repositories/auth_repository.dart';
import 'package:cloudreve_flutter/services/cookie_service.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDatasource _remoteDatasource;
  final CookieService _cookieService;

  AuthRepositoryImpl({
    required AuthRemoteDatasource remoteDatasource,
    required CookieService cookieService,
  })  : _remoteDatasource = remoteDatasource,
        _cookieService = cookieService;

  @override
  Future<SiteConfig> getSiteConfig() async {
    try {
      return await _remoteDatasource.getSiteConfig();
    } on ServerException {
      rethrow;
    } catch (e) {
      throw ServerException(message: '获取站点配置失败: $e');
    }
  }

  @override
  Future<Captcha> getCaptcha() async {
    try {
      return await _remoteDatasource.getCaptcha();
    } on ServerException {
      rethrow;
    } catch (e) {
      throw ServerException(message: '获取验证码失败: $e');
    }
  }

  @override
  Future<User> login(
    String email,
    String password, {
    String? captchaCode,
    String? captchaTicket,
  }) async {
    try {
      return await _remoteDatasource.login(
        email,
        password,
        captchaCode: captchaCode,
        captchaTicket: captchaTicket,
      );
    } on ServerException {
      rethrow;
    } catch (e) {
      throw ServerException(message: '登录失败: $e');
    }
  }

  @override
  Future<void> register(
    String email,
    String password, {
    String? captchaCode,
  }) async {
    try {
      await _remoteDatasource.register(
        email,
        password,
        captchaCode: captchaCode,
      );
    } on ServerException {
      rethrow;
    } catch (e) {
      throw ServerException(message: '注册失败: $e');
    }
  }

  @override
  Future<void> resetPassword(String email, {String? captchaCode}) async {
    try {
      await _remoteDatasource.resetPassword(email, captchaCode: captchaCode);
    } on ServerException {
      rethrow;
    } catch (e) {
      throw ServerException(message: '重置密码失败: $e');
    }
  }

  @override
  Future<void> logout() async {
    await _cookieService.clearAll();
  }

  @override
  Future<User?> getCurrentUser() async {
    try {
      return await _remoteDatasource.getCurrentUser();
    } on ServerException {
      rethrow;
    } catch (e) {
      throw ServerException(message: '获取用户信息失败: $e');
    }
  }
}
