import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import 'app.dart';
import 'core/services/background_sync.dart';
import 'features/server_config/presentation/providers/server_config_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Enable photo_manager native logs for debugging permission issues
  PhotoManager.setLog(true);

  // Initialize SharedPreferences
  final sharedPreferences = await SharedPreferences.getInstance();

  // Initialize Workmanager for background sync (non-fatal if it fails)
  try {
    await Workmanager().initialize(
      callbackDispatcher,
      isInDebugMode: false,
    );

    // If sync was enabled, re-schedule background task
    final syncEnabled = sharedPreferences.getBool('sync_enabled') ?? false;
    if (syncEnabled) {
      await scheduleBackgroundSync();
    }
  } catch (e) {
    print('[MAIN] Workmanager init failed (non-fatal): $e');
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(sharedPreferences),
      ],
      child: const App(),
    ),
  );
}
