import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/api/dio_provider.dart';
import '../../../../core/widgets/top_toast.dart';
import '../../domain/entities/share_link.dart';
import '../providers/share_provider.dart';

class MySharesScreen extends ConsumerStatefulWidget {
  const MySharesScreen({super.key});

  @override
  ConsumerState<MySharesScreen> createState() => _MySharesScreenState();
}

class _MySharesScreenState extends ConsumerState<MySharesScreen> {
  @override
  void initState() {
    super.initState();
    // Force refresh when screen opens
    Future.microtask(() => ref.invalidate(mySharesProvider));
  }

  @override
  Widget build(BuildContext context) {
    final sharesAsync = ref.watch(mySharesProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('我的分享'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: '刷新',
            onPressed: () => ref.invalidate(mySharesProvider),
          ),
        ],
      ),
      body: sharesAsync.when(
        data: (shares) {
          if (shares.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.share_outlined, size: 64, color: Colors.grey[300]),
                  const SizedBox(height: 16),
                  Text(
                    '暂无分享',
                    style: TextStyle(
                      fontSize: 16,
                      color: Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '在文件、照片或视频页面中分享文件',
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey[400],
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(mySharesProvider);
            },
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: shares.length,
              itemBuilder: (context, index) {
                final share = shares[index];
                return _ShareListItem(
                  share: share,
                  onEdit: () => _showEditDialog(context, share),
                  onDelete: () => _deleteShare(context, share),
                  onCopyLink: () => _copyShareLink(context, share),
                );
              },
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 64, color: Colors.red),
              const SizedBox(height: 16),
              Text('加载失败: $error'),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.invalidate(mySharesProvider),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditDialog(BuildContext context, ShareLink share) {
    showDialog(
      context: context,
      builder: (ctx) => _EditShareDialog(share: share),
    );
  }

  Future<void> _deleteShare(BuildContext context, ShareLink share) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除 "${share.name}" 的分享吗？删除后链接将失效。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    if (!mounted) return;
    TopToast.show(context, '正在删除分享...', type: ToastType.loading);

    try {
      final datasource = ref.read(shareRemoteDatasourceProvider);
      await datasource.deleteShare(share.id);
      ref.invalidate(mySharesProvider);
      if (mounted) {
        TopToast.show(context, '分享已删除', type: ToastType.success);
      }
    } catch (e) {
      if (mounted) {
        TopToast.show(context, '删除失败: $e', type: ToastType.error);
      }
    }
  }

  void _copyShareLink(BuildContext context, ShareLink share) {
    final content = share.url;
    Clipboard.setData(ClipboardData(text: content));
    TopToast.show(context, '分享链接已复制', type: ToastType.success);
  }
}

class _ShareListItem extends StatelessWidget {
  final ShareLink share;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onCopyLink;

  const _ShareListItem({
    required this.share,
    required this.onEdit,
    required this.onDelete,
    required this.onCopyLink,
  });

  String _formatExpireInfo() {
    if (share.expired) return '已过期';
    if (share.expireAt == null || share.expireAt!.isEmpty || share.expireAt == '0') {
      return '永久有效';
    }
    try {
      // expireAt might be a timestamp or date string
      final expireTimestamp = int.tryParse(share.expireAt!);
      if (expireTimestamp != null && expireTimestamp > 0) {
        final expireDate = DateTime.fromMillisecondsSinceEpoch(expireTimestamp * 1000);
        final now = DateTime.now();
        final diff = expireDate.difference(now);
        if (diff.inDays > 0) {
          return '剩余 ${diff.inDays} 天';
        } else if (diff.inHours > 0) {
          return '剩余 ${diff.inHours} 小时';
        } else {
          return '即将过期';
        }
      }
      return share.expireAt!;
    } catch (_) {
      return share.expireAt ?? '永久有效';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: InkWell(
        onTap: onCopyLink,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: share.isFolder
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.secondaryContainer,
                    child: Icon(
                      share.isFolder ? Icons.folder : Icons.insert_drive_file,
                      color: share.isFolder
                          ? theme.colorScheme.primary
                          : theme.colorScheme.secondary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          share.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 15,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(Icons.visibility, size: 13, color: Colors.grey[500]),
                            const SizedBox(width: 3),
                            Text('${share.visited}', style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                            const SizedBox(width: 10),
                            Icon(Icons.download, size: 13, color: Colors.grey[500]),
                            const SizedBox(width: 3),
                            Text('${share.downloaded}', style: TextStyle(fontSize: 12, color: Colors.grey[500])),
                          ],
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (value) {
                      switch (value) {
                        case 'copy':
                          onCopyLink();
                          break;
                        case 'edit':
                          onEdit();
                          break;
                        case 'delete':
                          onDelete();
                          break;
                      }
                    },
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'copy',
                        child: Row(
                          children: [
                            Icon(Icons.copy, size: 18),
                            SizedBox(width: 8),
                            Text('复制链接'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit, size: 18),
                            SizedBox(width: 8),
                            Text('编辑'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline, size: 18, color: Colors.red),
                            SizedBox(width: 8),
                            Text('删除', style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Share link
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    Icon(Icons.link, size: 14, color: theme.colorScheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        share.url,
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.primary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              // Status row
              Row(
                children: [
                  if (share.isPrivate) ...[
                    Icon(Icons.lock, size: 13, color: Colors.orange[700]),
                    const SizedBox(width: 3),
                    Text('密码保护', style: TextStyle(fontSize: 11, color: Colors.orange[700])),
                    const SizedBox(width: 12),
                  ],
                  Icon(
                    share.expired ? Icons.warning_amber : Icons.access_time,
                    size: 13,
                    color: share.expired ? Colors.red : Colors.grey[500],
                  ),
                  const SizedBox(width: 3),
                  Text(
                    _formatExpireInfo(),
                    style: TextStyle(
                      fontSize: 11,
                      color: share.expired ? Colors.red : Colors.grey[500],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    '创建于 ${share.formattedDate}',
                    style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditShareDialog extends ConsumerStatefulWidget {
  final ShareLink share;

  const _EditShareDialog({required this.share});

  @override
  ConsumerState<_EditShareDialog> createState() => _EditShareDialogState();
}

class _EditShareDialogState extends ConsumerState<_EditShareDialog> {
  late bool _usePassword;
  late TextEditingController _passwordController;
  late bool _useExpire;
  late TextEditingController _expireController;

  @override
  void initState() {
    super.initState();
    _usePassword = widget.share.isPrivate;
    _passwordController = TextEditingController(text: widget.share.password ?? '');
    // Try to parse remaining expire time
    _useExpire = false;
    _expireController = TextEditingController(text: '');

    if (widget.share.expireAt != null && widget.share.expireAt!.isNotEmpty && widget.share.expireAt != '0') {
      final expireTimestamp = int.tryParse(widget.share.expireAt!);
      if (expireTimestamp != null && expireTimestamp > 0) {
        try {
          final expireDate = DateTime.fromMillisecondsSinceEpoch(expireTimestamp * 1000);
          final createdDate = DateTime.tryParse(widget.share.createdAt);
          if (createdDate != null) {
            final diffDays = expireDate.difference(createdDate).inDays;
            if (diffDays > 0 && diffDays <= 30) {
              _useExpire = true;
              _expireController.text = diffDays.toString();
            }
          }
        } catch (_) {}
      }
    }
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _expireController.dispose();
    super.dispose();
  }

  String _generatePassword() {
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final random = Random.secure();
    return List.generate(8, (_) => chars[random.nextInt(chars.length)]).join();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('编辑分享'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.share.name,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            const SizedBox(height: 16),
            // Password protection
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
                    _passwordController.text = _generatePassword();
                  }
                });
              },
            ),
            if (_usePassword) ...[
              const SizedBox(height: 4),
              TextField(
                controller: _passwordController,
                decoration: InputDecoration(
                  labelText: '访问密码',
                  hintText: '字母和数字，最多32位',
                  border: const OutlineInputBorder(),
                  isDense: true,
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.refresh, size: 18),
                    tooltip: '重新生成',
                    onPressed: () {
                      setState(() {
                        _passwordController.text = _generatePassword();
                      });
                    },
                  ),
                ),
                inputFormatters: [
                  LengthLimitingTextInputFormatter(32),
                  FilteringTextInputFormatter.allow(RegExp(r'[a-zA-Z0-9]')),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '密码只能包含字母和数字，最多32个字符',
                style: TextStyle(fontSize: 11, color: Colors.grey[500]),
              ),
            ],
            const SizedBox(height: 16),
            // Expire setting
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
                  if (value && _expireController.text.isEmpty) {
                    _expireController.text = '7';
                  }
                });
              },
            ),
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
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        ElevatedButton(
          onPressed: _save,
          child: const Text('保存'),
        ),
      ],
    );
  }

  Future<void> _save() async {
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

    try {
      TopToast.show(context, '正在更新分享...', type: ToastType.loading);

      final datasource = ref.read(shareRemoteDatasourceProvider);
      int? expire;
      if (_useExpire) {
        final days = int.tryParse(_expireController.text.trim());
        if (days != null) {
          expire = days * 86400; // Convert days to seconds
        }
      }

      await datasource.editShare(
        widget.share.id,
        uri: widget.share.sourceUri,
        isPrivate: _usePassword,
        password: _usePassword ? _passwordController.text.trim() : null,
        expire: expire,
      );

      ref.invalidate(mySharesProvider);
      if (mounted) {
        Navigator.of(context).pop();
        TopToast.show(context, '分享已更新', type: ToastType.success);
      }
    } catch (e) {
      if (mounted) {
        TopToast.show(context, '更新失败: $e', type: ToastType.error);
      }
    }
  }
}
