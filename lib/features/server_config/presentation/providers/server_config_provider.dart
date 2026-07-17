import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:cloudreve_flutter/core/network/cookie_interceptor.dart';
import 'package:cloudreve_flutter/core/services/device_service.dart';
import 'package:cloudreve_flutter/features/server_config/data/datasources/server_config_local_datasource.dart';
import 'package:cloudreve_flutter/features/server_config/data/repositories/server_config_repository_impl.dart';
import 'package:cloudreve_flutter/features/server_config/domain/entities/server_config.dart';
import 'package:cloudreve_flutter/features/server_config/domain/repositories/server_config_repository.dart';
import 'package:cloudreve_flutter/services/cookie_service.dart';

// --- Dependencies ---

final cookieServiceProvider = Provider<CookieService>((ref) {
  return CookieService();
});

final deviceServiceProvider = Provider<DeviceService>((ref) {
  return DeviceService();
});

/// Global token expiry notifier.
/// When the server returns 401, this notifier is triggered so the UI
/// can show a dialog and redirect to login.
final tokenExpiredProvider = StateNotifierProvider<TokenExpiredNotifier, bool>((ref) {
  return TokenExpiredNotifier();
});

class TokenExpiredNotifier extends StateNotifier<bool> {
  TokenExpiredNotifier() : super(false);

  void notifyExpired() {
    state = true;
  }

  void reset() {
    state = false;
  }
}

final dioProvider = Provider<Dio>((ref) {
  final cookieService = ref.watch(cookieServiceProvider);
  final deviceService = ref.watch(deviceServiceProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  final tokenNotifier = ref.watch(tokenExpiredProvider.notifier);

  final dio = Dio(BaseOptions(
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 15),
    headers: {'Content-Type': 'application/json'},
  ));
  dio.interceptors.add(CookieInterceptor(
    cookieService,
    prefs,
    deviceService,
    onTokenExpired: () {
      tokenNotifier.notifyExpired();
    },
  ));
  return dio;
});

final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('SharedPreferences must be overridden in main');
});

final serverConfigLocalDatasourceProvider =
    Provider<ServerConfigLocalDatasource>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  return ServerConfigLocalDatasource(prefs);
});

final serverConfigRepositoryProvider =
    Provider<ServerConfigRepository>((ref) {
  return ServerConfigRepositoryImpl(
    localDatasource: ref.watch(serverConfigLocalDatasourceProvider),
    cookieService: ref.watch(cookieServiceProvider),
    dio: ref.watch(dioProvider),
  );
});

// --- State ---

enum ServerConfigStatus { initial, loading, loaded, error, testing, tested }

class ServerConfigState {
  final ServerConfigStatus status;
  final ServerConfig? config;
  final String? errorMessage;
  final bool connectionTested;

  const ServerConfigState({
    this.status = ServerConfigStatus.initial,
    this.config,
    this.errorMessage,
    this.connectionTested = false,
  });

  ServerConfigState copyWith({
    ServerConfigStatus? status,
    ServerConfig? config,
    String? errorMessage,
    bool? connectionTested,
  }) {
    return ServerConfigState(
      status: status ?? this.status,
      config: config ?? this.config,
      errorMessage: errorMessage,
      connectionTested: connectionTested ?? this.connectionTested,
    );
  }
}

// --- StateNotifier ---

class ServerConfigNotifier extends StateNotifier<ServerConfigState> {
  final ServerConfigRepository _repository;

  ServerConfigNotifier(this._repository) : super(const ServerConfigState());

  Future<void> loadConfig() async {
    state = state.copyWith(status: ServerConfigStatus.loading);
    try {
      final config = await _repository.getConfig();
      if (config != null) {
        state = state.copyWith(
          status: ServerConfigStatus.loaded,
          config: config,
        );
      } else {
        state = state.copyWith(status: ServerConfigStatus.initial);
      }
    } catch (e) {
      state = state.copyWith(
        status: ServerConfigStatus.error,
        errorMessage: e.toString(),
      );
    }
  }

  Future<bool> testConnection(String url, String port) async {
    state = state.copyWith(
      status: ServerConfigStatus.testing,
      connectionTested: false,
    );
    try {
      final result = await _repository.testConnection(url, port);
      if (result) {
        state = state.copyWith(
          status: ServerConfigStatus.tested,
          connectionTested: true,
          config: ServerConfig(url: url, port: port),
        );
      } else {
        state = state.copyWith(
          status: ServerConfigStatus.error,
          errorMessage: '连接失败，请检查服务器地址和端口',
          connectionTested: false,
        );
      }
      return result;
    } catch (e) {
      state = state.copyWith(
        status: ServerConfigStatus.error,
        errorMessage: '连接失败: $e',
        connectionTested: false,
      );
      return false;
    }
  }

  Future<void> saveConfig(String url, String port) async {
    try {
      await _repository.saveConfig(url, port);
      state = state.copyWith(
        status: ServerConfigStatus.loaded,
        config: ServerConfig(url: url, port: port),
      );
    } catch (e) {
      state = state.copyWith(
        status: ServerConfigStatus.error,
        errorMessage: '保存配置失败: $e',
      );
    }
  }

  void resetTestState() {
    state = state.copyWith(
      connectionTested: false,
      status: ServerConfigStatus.initial,
    );
  }
}

// --- Providers ---

final serverConfigProvider =
    StateNotifierProvider<ServerConfigNotifier, ServerConfigState>((ref) {
  return ServerConfigNotifier(ref.watch(serverConfigRepositoryProvider));
});

final testConnectionProvider = FutureProvider.family<bool, ServerConfig>(
    (ref, config) async {
  final repository = ref.watch(serverConfigRepositoryProvider);
  return await repository.testConnection(config.url, config.port);
});
