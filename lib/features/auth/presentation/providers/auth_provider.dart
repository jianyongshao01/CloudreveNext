import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cloudreve_flutter/core/exceptions.dart';
import 'package:cloudreve_flutter/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:cloudreve_flutter/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:cloudreve_flutter/features/auth/domain/entities/captcha.dart';
import 'package:cloudreve_flutter/features/auth/domain/entities/site_config.dart';
import 'package:cloudreve_flutter/features/auth/domain/entities/user.dart';
import 'package:cloudreve_flutter/features/auth/domain/repositories/auth_repository.dart';
import 'package:cloudreve_flutter/features/server_config/presentation/providers/server_config_provider.dart';

// --- Dependencies ---

final authRemoteDatasourceProvider = Provider<AuthRemoteDatasource>((ref) {
  return AuthRemoteDatasource(
    dio: ref.watch(dioProvider),
    cookieService: ref.watch(cookieServiceProvider),
    deviceService: ref.watch(deviceServiceProvider),
  );
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    remoteDatasource: ref.watch(authRemoteDatasourceProvider),
    cookieService: ref.watch(cookieServiceProvider),
  );
});

// --- Providers ---

final siteConfigProvider = FutureProvider<SiteConfig>((ref) async {
  final repository = ref.watch(authRepositoryProvider);
  return await repository.getSiteConfig();
});

final captchaProvider = FutureProvider<Captcha>((ref) async {
  final repository = ref.watch(authRepositoryProvider);
  return await repository.getCaptcha();
});

class LoginParams {
  final String email;
  final String password;
  final String? captchaCode;
  final String? captchaTicket;

  const LoginParams({
    required this.email,
    required this.password,
    this.captchaCode,
    this.captchaTicket,
  });
}

final loginProvider = FutureProvider.family<User, LoginParams>(
    (ref, params) async {
  final repository = ref.watch(authRepositoryProvider);
  return await repository.login(
    params.email,
    params.password,
    captchaCode: params.captchaCode,
    captchaTicket: params.captchaTicket,
  );
});

class RegisterParams {
  final String email;
  final String password;
  final String? captchaCode;

  const RegisterParams({
    required this.email,
    required this.password,
    this.captchaCode,
  });
}

final registerProvider = FutureProvider.family<void, RegisterParams>(
    (ref, params) async {
  final repository = ref.watch(authRepositoryProvider);
  await repository.register(
    params.email,
    params.password,
    captchaCode: params.captchaCode,
  );
});

class ResetPasswordParams {
  final String email;
  final String? captchaCode;

  const ResetPasswordParams({
    required this.email,
    this.captchaCode,
  });
}

final resetPasswordProvider =
    FutureProvider.family<void, ResetPasswordParams>(
        (ref, params) async {
  final repository = ref.watch(authRepositoryProvider);
  await repository.resetPassword(
    params.email,
    captchaCode: params.captchaCode,
  );
});

// --- Current User State ---

enum AuthStatus { unknown, authenticated, unauthenticated }

class CurrentUserState {
  final AuthStatus status;
  final User? user;
  final String? errorMessage;

  const CurrentUserState({
    this.status = AuthStatus.unknown,
    this.user,
    this.errorMessage,
  });

  CurrentUserState copyWith({
    AuthStatus? status,
    User? user,
    String? errorMessage,
  }) {
    return CurrentUserState(
      status: status ?? this.status,
      user: user ?? this.user,
      errorMessage: errorMessage,
    );
  }
}

class CurrentUserNotifier extends StateNotifier<CurrentUserState> {
  final AuthRepository _repository;

  CurrentUserNotifier(this._repository) : super(const CurrentUserState());

  Future<void> checkLoginStatus() async {
    try {
      final user = await _repository.getCurrentUser();
      if (user != null) {
        state = CurrentUserState(
          status: AuthStatus.authenticated,
          user: user,
        );
      } else {
        state = const CurrentUserState(status: AuthStatus.unauthenticated);
      }
    } on ServerException catch (e) {
      state = CurrentUserState(
        status: AuthStatus.unauthenticated,
        errorMessage: e.message,
      );
    } catch (e) {
      state = CurrentUserState(
        status: AuthStatus.unauthenticated,
        errorMessage: e.toString(),
      );
    }
  }

  Future<void> login(String email, String password,
      {String? captchaCode, String? captchaTicket}) async {
    try {
      final user = await _repository.login(
        email,
        password,
        captchaCode: captchaCode,
        captchaTicket: captchaTicket,
      );
      state = CurrentUserState(
        status: AuthStatus.authenticated,
        user: user,
      );
    } on ServerException catch (e) {
      state = CurrentUserState(
        status: AuthStatus.unauthenticated,
        errorMessage: e.message,
      );
      rethrow;
    }
  }

  Future<void> logout() async {
    await _repository.logout();
    state = const CurrentUserState(status: AuthStatus.unauthenticated);
  }

  void clearError() {
    state = state.copyWith(errorMessage: null);
  }
}

final currentUserProvider =
    StateNotifierProvider<CurrentUserNotifier, CurrentUserState>((ref) {
  return CurrentUserNotifier(ref.watch(authRepositoryProvider));
});

final isLoggedInProvider = Provider<bool>((ref) {
  final state = ref.watch(currentUserProvider);
  return state.status == AuthStatus.authenticated;
});
