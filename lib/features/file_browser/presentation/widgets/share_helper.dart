import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'dart:io';
import '../../../../core/api/dio_provider.dart';
import '../../../../core/widgets/top_toast.dart';
import '../../domain/entities/share_link.dart';
import '../providers/share_provider.dart';

/// Shared helper for creating share links.
class ShareHelper {
  /// Generate a random password (letters and numbers, up to 32 chars).
  static String generatePassword({int length = 8}) {
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();
    return List.generate(length, (_) => chars[random.nextInt(chars.length)]).join();
  }

  /// Show the share configuration dialog, then create the share link.
  static Future<void> createShareAndShow(
    BuildContext context,
    WidgetRef ref, {
    required String uri,
    required String fileName,
  }) async {
    // Show configuration dialog first
    final shareConfig = await showDialog<_ShareConfig>(
      context: context,
      builder: (ctx) => _ShareConfigDialog(fileName: fileName),
    );

    if (shareConfig == null) return; // User cancelled

    try {
      TopToast.show(context, '正在创建分享...', type: ToastType.loading);
      final dio = ref.read(dioProvider);

      final requestData = <String, dynamic>{
        'uri': uri,
        'permissions': {
          'anonymous': 'read',
          'everyone': 'read',
          'same_group': 'read',
          'other': 'read',
        },
      };

      if (shareConfig.usePassword) {
        requestData['is_private'] = true;
        requestData['password'] = shareConfig.password;
      }

      if (shareConfig.useExpire) {
        // Convert days to seconds
        requestData['expire'] = shareConfig.expireDays * 86400;
      }

      final response = await dio.put('api/v4/share', data: requestData);
      final data = response.data;
      if (data is Map<String, dynamic> && data['code'] == 0) {
        final shareUrl = data['data']?.toString() ?? '';
        if (context.mounted) {
          TopToast.show(context, '分享链接已创建', type: ToastType.success);
          _showShareLinkDialog(
            context,
            shareUrl,
            fileName,
            shareConfig.usePassword ? shareConfig.password : null,
          );
        }
      } else {
        throw Exception(data is Map ? (data['msg'] ?? '分享失败') : '分享失败');
      }
    } catch (e) {
      if (context.mounted) {
        TopToast.show(context, '分享失败: $e', type: ToastType.error);
      }
    }
  }

  static void _showShareLinkDialog(
    BuildContext context,
    String url,
    String fileName,
    String? password,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('分享链接'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('文件: $fileName', style: const TextStyle(fontWeight: FontWeight.w500)),
            const SizedBox(height: 12),
            SelectableText(
              url,
              style: TextStyle(
                color: Theme.of(ctx).colorScheme.primary,
                fontSize: 14,
              ),
            ),
            if (password != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.lock_outline, size: 16, color: Colors.orange),
                  const SizedBox(width: 4),
                  Text('密码: ', style: TextStyle(fontWeight: FontWeight.w500)),
                  SelectableText(
                    password,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  final content = password != null
                      ? '链接: $url\n密码: $password'
                      : '链接: $url';
                  Clipboard.setData(ClipboardData(text: content));
                  TopToast.show(context, '分享内容已复制', type: ToastType.success);
                },
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('复制分享内容'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('关闭'),
          ),
        ],
      ),
    );
  }
}

/// Internal config class for share dialog result.
class _ShareConfig {
  final bool usePassword;
  final String password;
  final bool useExpire;
  final int expireDays;

  _ShareConfig({
    required this.usePassword,
    required this.password,
    required this.useExpire,
    required this.expireDays,
  });
}

/// Dialog for configuring share options before creating.
class _ShareConfigDialog extends StatefulWidget {
  final String fileName;

  const _ShareConfigDialog({required this.fileName});

  @override
  State<_ShareConfigDialog> createState() => _ShareConfigDialogState();
}

class _ShareConfigDialogState extends State<_ShareConfigDialog> {
  bool _usePassword = false;
  bool _useExpire = false;
  late TextEditingController _passwordController;
  late TextEditingController _expireController;
  bool _autoGenerated = true;

  @override
  void initState() {
    super.initState();
    _passwordController = TextEditingController(text: ShareHelper.generatePassword());
    _expireController = TextEditingController(text: '7');
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _expireController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AlertDialog(
      title: const Text('分享设置'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // File name
            Row(
              children: [
                Icon(Icons.insert_drive_file, size: 18, color: theme.colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.fileName,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const Divider(height: 24),

            // Password protection toggle
            SwitchListTile(
              title: const Text('使用密码保护链接'),
              subtitle: Text(
                _usePassword ? '访问者需要输入密码' : '任何人可直接访问',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
              value: _usePassword,
              contentPadding: EdgeInsets.zero,
              onChanged: (value) {
                setState(() {
                  _usePassword = value;
                  if (value && _passwordController.text.isEmpty) {
                    _passwordController.text = ShareHelper.generatePassword();
                    _autoGenerated = true;
                  }
                });
              },
            ),

            // Password input
            if (_usePassword) ...[
              const SizedBox(height: 4),
              TextField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: '访问密码',
                  hintText: '字母和数字，最多32位',
                  border: const OutlineInputBorder(),
                  isDense: true,
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.refresh, size: 18),
                        tooltip: '重新生成',
                        onPressed: () {
                          setState(() {
                            _passwordController.text = ShareHelper.generatePassword();
                            _autoGenerated = true;
                          });
                        },
                      ),
                    ],
                  ),
                ),
                inputFormatters: [
                  LengthLimitingTextInputFormatter(32),
                  FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                ],
                onChanged: (_) {
                  setState(() {
                    _autoGenerated = false;
                  });
                },
              ),
              const SizedBox(height: 4),
              Text(
                '密码只能包含字母和数字，最多32个字符',
                style: TextStyle(fontSize: 11, color: Colors.grey[500]),
              ),
            ],

            const SizedBox(height: 12),

            // Auto-expire toggle
            SwitchListTile(
              title: const Text('超时自动过期'),
              subtitle: Text(
                _useExpire ? '链接将在指定天数后失效' : '链接永久有效',
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
              value: _useExpire,
              contentPadding: EdgeInsets.zero,
              onChanged: (value) {
                setState(() {
                  _useExpire = value;
                });
              },
            ),

            // Expire days input
            if (_useExpire) ...[
              const SizedBox(height: 4),
              TextField(
                controller: _expireController,
                decoration: const InputDecoration(
                  labelText: '过期天数',
                  hintText: '1-30之间的正整数',
                  border: OutlineInputBorder(),
                  isDense: true,
                  suffixText: '天',
                ),
                keyboardType: TextInputType.number,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(2),
                  FilteringTextInputFormatter.digitsOnly,
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: () {
            // Validate
            if (_usePassword) {
              final pwd = _passwordController.text.trim();
              if (pwd.isEmpty) {
                TopToast.show(context, '请输入密码或关闭密码保护', type: ToastType.error);
                return;
              }
              if (pwd.length > 32) {
                TopToast.show(context, '密码不能超过32个字符', type: ToastType.error);
                return;
              }
              if (!RegExp(r'^[a-zA-Z0-9]+$').hasMatch(pwd)) {
                TopToast.show(context, '密码只能包含字母和数字', type: ToastType.error);
                return;
              }
            }

            if (_useExpire) {
              final days = int.tryParse(_expireController.text.trim());
              if (days == null || days < 1 || days > 30) {
                TopToast.show(context, '过期天数须为1-30之间的正整数', type: ToastType.error);
                return;
              }
            }

            Navigator.of(context).pop(_ShareConfig(
              usePassword: _usePassword,
              password: _passwordController.text.trim(),
              useExpire: _useExpire,
              expireDays: _useExpire
                  ? int.tryParse(_expireController.text.trim()) ?? 7
                  : 0,
            ));
          },
          child: const Text('创建分享'),
        ),
      ],
    );
  }
}

/// Shared helper for downloading files.
class DownloadHelper {
  /// Download a single file by its URI.
  static Future<void> downloadFile(
    BuildContext context,
    WidgetRef ref, {
    required String uri,
    required String fileName,
  }) async {
    try {
      TopToast.show(context, '正在下载...', type: ToastType.loading);
      final dio = ref.read(dioProvider);

      final urlResp = await dio.post('api/v4/file/url', data: {
        'uris': [uri],
        'download': true,
      });
      final urlData = urlResp.data;
      String downloadUrl = '';
      if (urlData is Map<String, dynamic> && urlData['code'] == 0) {
        final urls = urlData['data']?['urls'] as List<dynamic>?;
        if (urls != null && urls.isNotEmpty) {
          downloadUrl = urls[0]['url']?.toString() ?? '';
        }
      }

      if (downloadUrl.isEmpty) {
        throw Exception('无法获取下载链接');
      }

      final tempDir = await getTemporaryDirectory();
      final savePath = p.join(tempDir.path, fileName);
      await Dio().download(downloadUrl, savePath);

      if (context.mounted) {
        TopToast.show(context, '"$fileName" 下载完成', type: ToastType.success);
      }
    } catch (e) {
      if (context.mounted) {
        TopToast.show(context, '下载失败: $e', type: ToastType.error);
      }
    }
  }

  /// Download multiple files by their URIs.
  static Future<void> downloadMultiple(
    BuildContext context,
    WidgetRef ref, {
    required List<MapEntry<String, String>> uriAndNames,
  }) async {
    if (uriAndNames.isEmpty) return;

    TopToast.show(context, '正在下载 ${uriAndNames.length} 个文件...', type: ToastType.loading);

    try {
      final dio = ref.read(dioProvider);
      final tempDir = await getTemporaryDirectory();
      int success = 0;

      for (final entry in uriAndNames) {
        try {
          final urlResp = await dio.post('api/v4/file/url', data: {
            'uris': [entry.key],
            'download': true,
          });
          final urlData = urlResp.data;
          String downloadUrl = '';
          if (urlData is Map<String, dynamic> && urlData['code'] == 0) {
            final urls = urlData['data']?['urls'] as List<dynamic>?;
            if (urls != null && urls.isNotEmpty) {
              downloadUrl = urls[0]['url']?.toString() ?? '';
            }
          }
          if (downloadUrl.isNotEmpty) {
            final savePath = p.join(tempDir.path, entry.value);
            await Dio().download(downloadUrl, savePath);
            success++;
          }
        } catch (e) {
          print('[DOWNLOAD] Error downloading ${entry.value}: $e');
        }
      }

      if (context.mounted) {
        TopToast.show(context, '下载完成: $success/${uriAndNames.length} 个文件', type: ToastType.success);
      }
    } catch (e) {
      if (context.mounted) {
        TopToast.show(context, '下载失败: $e', type: ToastType.error);
      }
    }
  }
}
