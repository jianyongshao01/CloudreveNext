import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/user_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final quotaAsync = ref.watch(storageQuotaProvider);
    final userInfoAsync = ref.watch(userInfoProvider);
    final authState = ref.watch(currentUserProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('我的'),
      ),
      body: ListView(
        children: [
          // User info card
          _buildUserCard(context, theme, userInfoAsync, authState),

          const SizedBox(height: 16),

          // Storage quota section
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '存储空间',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    quotaAsync.when(
                      data: (quota) => Column(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: LinearProgressIndicator(
                              value: quota.percentage,
                              minHeight: 12,
                              backgroundColor: Colors.grey[200],
                              valueColor: AlwaysStoppedAnimation<Color>(
                                quota.percentage > 0.9
                                    ? Colors.red
                                    : quota.percentage > 0.7
                                        ? Colors.orange
                                        : theme.colorScheme.primary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                '已用 ${quota.formattedUsed}',
                                style: theme.textTheme.bodyMedium,
                              ),
                              Text(
                                '共 ${quota.formattedTotal}',
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      loading: () => const LinearProgressIndicator(),
                      error: (error, _) => Text(
                        '加载失败: $error',
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Settings list
          _buildSettingsSection(context),
        ],
      ),
    );
  }

  Widget _buildUserCard(
    BuildContext context,
    ThemeData theme,
    AsyncValue userInfoAsync,
    authState,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.colorScheme.primaryContainer,
            theme.colorScheme.secondaryContainer,
          ],
        ),
      ),
      child: Row(
        children: [
          _buildAvatar(theme, userInfoAsync),
          const SizedBox(width: 16),
          Expanded(
            child: _buildUserInfo(theme, userInfoAsync, authState),
          ),
          const Icon(Icons.chevron_right),
        ],
      ),
    );
  }

  Widget _buildAvatar(ThemeData theme, AsyncValue userInfoAsync) {
    return userInfoAsync.when(
      data: (userInfo) {
        if (userInfo.avatarUrl.isNotEmpty) {
          return CircleAvatar(
            radius: 36,
            backgroundColor: theme.colorScheme.primary,
            child: ClipOval(
              child: Image.network(
                userInfo.avatarUrl,
                width: 72,
                height: 72,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) {
                  return const Icon(Icons.person,
                      size: 36, color: Colors.white);
                },
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) return child;
                  return const SizedBox(
                    width: 72,
                    height: 72,
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  );
                },
              ),
            ),
          );
        }
        return CircleAvatar(
          radius: 36,
          backgroundColor: theme.colorScheme.primary,
          child: const Icon(Icons.person, size: 36, color: Colors.white),
        );
      },
      loading: () => CircleAvatar(
        radius: 36,
        backgroundColor: theme.colorScheme.primary,
        child: const SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: Colors.white,
          ),
        ),
      ),
      error: (error, _) => CircleAvatar(
        radius: 36,
        backgroundColor: theme.colorScheme.primary,
        child: const Icon(Icons.person, size: 36, color: Colors.white),
      ),
    );
  }

  Widget _buildUserInfo(
    ThemeData theme,
    AsyncValue userInfoAsync,
    authState,
  ) {
    // When data is loaded, show detailed info
    return userInfoAsync.when(
      data: (userInfo) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              userInfo.nickname.isNotEmpty ? userInfo.nickname : '用户',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            if (userInfo.email.isNotEmpty)
              Text(
                userInfo.email,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 2),
            Text(
              userInfo.groupName.isNotEmpty ? userInfo.groupName : '默认用户组',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        );
      },
      loading: () {
        // Show basic info from auth state while loading
        final user = authState.user;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              user?.nickname ?? '用户',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            if (user?.email != null && user!.email!.isNotEmpty)
              Text(
                user.email!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 2),
            Text(
              user?.groupName ?? '默认用户组',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        );
      },
      error: (error, _) {
        // Fallback to auth state user info on error
        final user = authState.user;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              user?.nickname ?? '用户',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            if (user?.email != null && user!.email!.isNotEmpty)
              Text(
                user.email!,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 2),
            Text(
              user?.groupName ?? '默认用户组',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSettingsSection(BuildContext context) {
    return Column(
      children: [
        _buildSettingsItem(
          context,
          icon: Icons.download,
          label: '下载管理',
          onTap: () => context.push('/downloads'),
        ),
        _buildSettingsItem(
          context,
          icon: Icons.share,
          label: '我的分享',
          onTap: () => context.push('/my-shares'),
        ),
        _buildSettingsItem(
          context,
          icon: Icons.cloud_sync,
          label: '自动同步',
          onTap: () => context.push('/sync-settings'),
        ),
        _buildSettingsItem(
          context,
          icon: Icons.cloud_download,
          label: '离线缓存',
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('离线缓存功能开发中')),
            );
          },
        ),
        _buildSettingsItem(
          context,
          icon: Icons.dark_mode,
          label: '暗色模式',
          trailing: const Text('跟随系统'),
          onTap: () {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('暗色模式设置开发中')),
            );
          },
        ),
        _buildSettingsItem(
          context,
          icon: Icons.info_outline,
          label: '关于',
          onTap: () {
            showAboutDialog(
              context: context,
              applicationName: 'CloudreveNext',
              applicationVersion: '1.1.0',
              applicationLegalese: 'Cloudreve Flutter Client',
            );
          },
        ),
        const Divider(height: 32),
        _buildSettingsItem(
          context,
          icon: Icons.logout,
          label: '退出登录',
          labelColor: Colors.red,
          onTap: () => _showLogoutDialog(context),
        ),
      ],
    );
  }

  Widget _buildSettingsItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    Widget? trailing,
    Color? labelColor,
  }) {
    final theme = Theme.of(context);

    return ListTile(
      leading: Icon(icon, color: labelColor ?? theme.colorScheme.onSurface),
      title: Text(
        label,
        style: TextStyle(
          color: labelColor ?? theme.colorScheme.onSurface,
        ),
      ),
      trailing: trailing ?? const Icon(Icons.chevron_right),
      onTap: onTap,
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('退出登录'),
        content: const Text('确定要退出登录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              // TODO: Clear auth state and navigate to login
              context.go('/login');
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('退出'),
          ),
        ],
      ),
    );
  }
}
