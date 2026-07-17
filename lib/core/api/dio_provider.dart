// This file re-exports the dioProvider from the server_config module
// to provide a centralized import path for API-related providers.
//
// The actual dioProvider is defined in:
// features/server_config/presentation/providers/server_config_provider.dart
//
// Usage:
//   import 'package:cloudreve_flutter/core/api/dio_provider.dart';
//
// This will give you access to:
//   - dioProvider: The configured Dio HTTP client
//   - cookieServiceProvider: Cookie management service
//   - sharedPreferencesProvider: Shared preferences for local storage

export 'package:cloudreve_flutter/features/server_config/presentation/providers/server_config_provider.dart'
    show dioProvider, cookieServiceProvider;
