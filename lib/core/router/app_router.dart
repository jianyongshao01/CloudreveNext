import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/server_config/presentation/screens/server_config_screen.dart';
import '../../features/gallery/presentation/screens/photo_gallery_screen.dart';
import '../../features/gallery/presentation/screens/video_gallery_screen.dart';
import '../../features/gallery/presentation/screens/photo_viewer_screen.dart';
import '../../features/gallery/presentation/screens/video_player_screen.dart';
import '../../features/gallery/domain/entities/gallery_item.dart';
import '../../features/file_browser/presentation/screens/home_screen.dart';
import '../../features/file_browser/presentation/screens/file_list_screen.dart';
import '../../features/file_browser/presentation/screens/category_screen.dart';
import '../../features/file_browser/presentation/screens/file_info_screen.dart';
import '../../features/file_browser/domain/entities/file_item.dart';
import '../../features/file_browser/domain/entities/file_filter.dart';
import '../../features/file_transfer/presentation/screens/download_manager_screen.dart';
import '../../features/file_preview/presentation/screens/document_preview_screen.dart';
import '../../features/user_profile/presentation/screens/profile_screen.dart';
import '../../features/user_profile/presentation/screens/sync_settings_screen.dart';
import '../../features/file_browser/presentation/screens/my_shares_screen.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    debugLogDiagnostics: true,
    routes: [
      // Splash screen
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),

      // Server config
      GoRoute(
        path: '/server-config',
        builder: (context, state) => const ServerConfigScreen(),
      ),

      // Login
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),

      // Register
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),

      // Reset password
      GoRoute(
        path: '/reset-password',
        builder: (context, state) => const ResetPasswordScreen(),
      ),

      // Main shell with bottom navigation
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return MainShell(navigationShell: navigationShell);
        },
        branches: [
          // Files branch
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home',
                builder: (context, state) => const HomeScreen(),
                routes: [
                  GoRoute(
                    path: 'files',
                    builder: (context, state) => const HomeScreen(),
                  ),
                  GoRoute(
                    path: 'files/list',
                    builder: (context, state) {
                      final path =
                          state.uri.queryParameters['path'] ?? '/';
                      return FileListScreen(initialPath: path);
                    },
                  ),
                  GoRoute(
                    path: 'files/category',
                    builder: (context, state) {
                      final typeStr =
                          state.uri.queryParameters['type'] ?? 'image';
                      final filterType = _parseFilterType(typeStr);
                      return CategoryScreen(category: filterType);
                    },
                  ),
                ],
              ),
            ],
          ),

          // Photos branch
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home/photos',
                builder: (context, state) => const PhotoGalleryScreen(),
              ),
            ],
          ),

          // Videos branch
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home/videos',
                builder: (context, state) => const VideoGalleryScreen(),
              ),
            ],
          ),

          // Profile branch
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/home/profile',
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),

      // File info
      GoRoute(
        path: '/file-info/:id',
        builder: (context, state) {
          final extra = state.extra;
          if (extra is FileItem) {
            return FileInfoScreen(file: extra);
          }
          return const _PlaceholderScreen(title: '文件信息');
        },
      ),

      // Photo viewer
      GoRoute(
        path: '/photo-viewer',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final items = extra?['items'] as List<GalleryItem>? ?? [];
          final initialIndex = extra?['initialIndex'] as int? ?? 0;
          return PhotoViewerScreen(
            items: items,
            initialIndex: initialIndex,
          );
        },
      ),

      // Video player
      GoRoute(
        path: '/video-player',
        builder: (context, state) {
          final extra = state.extra as Map<String, dynamic>?;
          final fileId = extra?['fileId'] as String? ?? '';
          return VideoPlayerScreen(fileId: fileId);
        },
      ),

      // Document preview
      GoRoute(
        path: '/document-preview/:id',
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          final extra = state.extra as Map<String, dynamic>?;
          return DocumentPreviewScreen(
            downloadUrl: extra?['downloadUrl'] as String? ?? '',
            fileName: extra?['fileName'] as String? ?? id,
          );
        },
      ),

      // Downloads
      GoRoute(
        path: '/downloads',
        builder: (context, state) => const DownloadManagerScreen(),
      ),

      // Sync settings
      GoRoute(
        path: '/sync-settings',
        builder: (context, state) => const SyncSettingsScreen(),
      ),

      // My shares
      GoRoute(
        path: '/my-shares',
        builder: (context, state) => const MySharesScreen(),
      ),
    ],
  );
});

FileFilterType _parseFilterType(String type) {
  switch (type) {
    case 'image':
      return FileFilterType.image;
    case 'video':
      return FileFilterType.video;
    case 'audio':
      return FileFilterType.audio;
    case 'document':
      return FileFilterType.document;
    default:
      return FileFilterType.image;
  }
}

/// Main shell widget with bottom navigation bar.
class MainShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const MainShell({super.key, required this.navigationShell});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: navigationShell.currentIndex,
        onTap: (index) => _onTabTapped(context, index),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.folder_outlined),
            activeIcon: Icon(Icons.folder),
            label: '文件',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.photo_outlined),
            activeIcon: Icon(Icons.photo),
            label: '照片',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.videocam_outlined),
            activeIcon: Icon(Icons.videocam),
            label: '视频',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: '我的',
          ),
        ],
      ),
    );
  }

  void _onTabTapped(BuildContext context, int index) {
    navigationShell.goBranch(
      index,
      initialLocation: index == navigationShell.currentIndex,
    );
  }
}

/// Placeholder screen for routes not yet fully wired.
class _PlaceholderScreen extends StatelessWidget {
  final String title;

  const _PlaceholderScreen({required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.construction, size: 64, color: Colors.grey[400]),
            const SizedBox(height: 16),
            Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              '功能开发中...',
              style: TextStyle(color: Colors.grey[600]),
            ),
          ],
        ),
      ),
    );
  }
}
