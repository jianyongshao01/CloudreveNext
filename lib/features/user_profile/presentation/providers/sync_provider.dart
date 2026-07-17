import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/api/dio_provider.dart';
import '../../../../core/services/background_sync.dart';
import '../../data/sync_service.dart';

final syncStateProvider =
    StateNotifierProvider<SyncStateNotifier, SyncState>((ref) {
  return SyncStateNotifier(ref);
});

final syncedFileNamesProvider = Provider<Set<String>>((ref) {
  // Watch state to create dependency — re-evaluate on every state change
  ref.watch(syncStateProvider);
  return ref.read(syncStateProvider.notifier).getSyncedFileNames();
});

class SyncStateNotifier extends StateNotifier<SyncState> {
  final Ref ref;
  SyncService? _service;
  Future<SyncService>? _initFuture;

  SyncStateNotifier(this.ref) : super(const SyncState()) {
    _initFuture = _init();
  }

  Future<SyncService> _init() async {
    final dio = ref.read(dioProvider);
    final prefs = await SharedPreferences.getInstance();
    _service = SyncService(dio, prefs);
    return _service!;
  }

  Future<SyncService> _ensureService() async {
    if (_service != null) return _service!;
    return await _initFuture ?? await _init();
  }

  Future<void> startSync() async {
    final service = await _ensureService();
    await service.runSync((newState) {
      state = newState;
    });
  }

  void cancelSync() {
    _service?.cancelSync();
    state = const SyncState(status: SyncStatus.idle);
  }

  Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(SyncKeys.enabled, value);

    if (value) {
      // Schedule background periodic sync
      await scheduleBackgroundSync();
      // Also trigger an immediate sync
      startSync();
    } else {
      // Cancel background sync
      await cancelBackgroundSync();
    }
  }

  Future<void> setIncludeVideos(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(SyncKeys.includeVideos, value);
    final dio = ref.read(dioProvider);
    final newPrefs = await SharedPreferences.getInstance();
    _service = SyncService(dio, newPrefs);
  }

  Future<bool> getEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(SyncKeys.enabled) ?? false;
  }

  Future<bool> getIncludeVideos() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(SyncKeys.includeVideos) ?? true;
  }

  Set<String> getSyncedFileNames() {
    return _service?.getSyncedFileNames() ?? {};
  }

  Future<String> getDeviceName() async {
    final service = await _ensureService();
    return service.getDeviceName();
  }

  Future<String> getBaseDir() async {
    final service = await _ensureService();
    return service.getBaseDir();
  }

  /// Called when app resumes from background — trigger sync if enabled.
  Future<void> onAppResume() async {
    final prefs = await SharedPreferences.getInstance();
    final enabled = prefs.getBool(SyncKeys.enabled) ?? false;
    if (!enabled) return;

    // Only resume sync if not already running
    if (state.status == SyncStatus.uploading || state.status == SyncStatus.scanning) return;

    print('[SYNC] App resumed, triggering background sync');
    final service = await _ensureService();
    await service.runSync((newState) {
      state = newState;
    });
  }
}
