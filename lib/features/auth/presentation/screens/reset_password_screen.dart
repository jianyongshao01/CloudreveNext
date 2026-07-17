import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:cloudreve_flutter/core/exceptions.dart';
import 'package:cloudreve_flutter/features/auth/presentation/providers/auth_provider.dart';

class ResetPasswordScreen extends ConsumerStatefulWidget {
  const ResetPasswordScreen({super.key});

  @override
  ConsumerState<ResetPasswordScreen> createState() =>
      _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends ConsumerState<ResetPasswordScreen> {
  final _emailController = TextEditingController();
  final _captchaController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;
  bool _showSuccess = false;

  @override
  void dispose() {
    _emailController.dispose();
    _captchaController.dispose();
    super.dispose();
  }

  Future<void> _resetPassword() async {
    if (!_formKey.currentState!.validate()) return;

    final email = _emailController.text.trim();

    final siteConfigAsync = ref.read(siteConfigProvider);
    final siteConfig = siteConfigAsync.valueOrNull;
    final needsCaptcha = siteConfig?.forgetCaptcha ?? false;
    final captchaCode =
        needsCaptcha ? _captchaController.text.trim() : null;

    if (needsCaptcha && (captchaCode == null || captchaCode.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('请输入验证码'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final repository = ref.read(authRepositoryProvider);
      await repository.resetPassword(
        email,
        captchaCode: needsCaptcha ? captchaCode : null,
      );

      if (!mounted) return;

      setState(() {
        _showSuccess = true;
        _isLoading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('重置邮件已发送，请查收邮箱'),
          backgroundColor: Colors.green,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } on ServerException catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.message),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      ref.invalidate(captchaProvider);
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('重置密码失败: $e'),
          backgroundColor: Colors.red,
          behavior: SnackBarBehavior.floating,
        ),
      );
      ref.invalidate(captchaProvider);
    }
  }

  void _refreshCaptcha() {
    ref.invalidate(captchaProvider);
    _captchaController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final siteConfigAsync = ref.watch(siteConfigProvider);
    final captchaAsync = ref.watch(captchaProvider);
    final colorScheme = Theme.of(context).colorScheme;

    final siteConfig = siteConfigAsync.valueOrNull;
    final needsCaptcha = siteConfig?.forgetCaptcha ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('重置密码'),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: colorScheme.outlineVariant),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24.0),
                  child: _showSuccess
                      ? _buildSuccessView(colorScheme)
                      : _buildFormView(
                          colorScheme, needsCaptcha, captchaAsync),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSuccessView(ColorScheme colorScheme) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Icon(
          Icons.check_circle_outline,
          size: 64,
          color: colorScheme.primary,
        ),
        const SizedBox(height: 16),
        Text(
          '邮件已发送',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 12),
        Text(
          '重置密码的邮件已发送到 ${_emailController.text.trim()}',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 8),
        Text(
          '请查收邮箱并按照邮件中的指引重置密码',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: colorScheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 32),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('返回登录'),
        ),
      ],
    );
  }

  Widget _buildFormView(
    ColorScheme colorScheme,
    bool needsCaptcha,
    AsyncValue captchaAsync,
  ) {
    return Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.lock_reset,
            size: 64,
            color: colorScheme.primary,
          ),
          const SizedBox(height: 16),
          Text(
            '重置密码',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          Text(
            '输入您的注册邮箱，我们将发送重置链接',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 32),
          TextFormField(
            controller: _emailController,
            decoration: InputDecoration(
              labelText: '邮箱',
              hintText: '请输入注册邮箱',
              prefixIcon: const Icon(Icons.email_outlined),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            keyboardType: TextInputType.emailAddress,
            textInputAction: needsCaptcha
                ? TextInputAction.next
                : TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            validator: (value) {
              if (value == null || value.trim().isEmpty) {
                return '请输入邮箱';
              }
              if (!value.contains('@')) {
                return '请输入有效的邮箱地址';
              }
              return null;
            },
            onFieldSubmitted: needsCaptcha ? null : (_) => _resetPassword(),
          ),
          if (needsCaptcha) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: GestureDetector(
                    onTap: _refreshCaptcha,
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: colorScheme.outline,
                        ),
                      ),
                      child: captchaAsync.when(
                        data: (captcha) {
                          try {
                            final base64Str =
                                captcha.imageBase64.contains(',')
                                    ? captcha.imageBase64.split(',').last
                                    : captcha.imageBase64;
                            final bytes = base64Decode(base64Str);
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.memory(
                                bytes,
                                fit: BoxFit.cover,
                              ),
                            );
                          } catch (_) {
                            return Center(
                              child: Text(
                                '点击刷新',
                                style: TextStyle(
                                  color: colorScheme.primary,
                                ),
                              ),
                            );
                          }
                        },
                        loading: () => const Center(
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child:
                                CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                        error: (_, __) => Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.refresh,
                                color: colorScheme.primary,
                                size: 20,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '点击重试',
                                style: TextStyle(
                                  color: colorScheme.error,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _refreshCaptcha,
                  icon: const Icon(Icons.refresh),
                  tooltip: '刷新验证码',
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _captchaController,
              decoration: InputDecoration(
                labelText: '验证码',
                hintText: '请输入验证码',
                prefixIcon: const Icon(Icons.security),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _resetPassword(),
            ),
          ],
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _isLoading ? null : _resetPassword,
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                    ),
                  )
                : const Text('发送重置邮件'),
          ),
          const SizedBox(height: 16),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('返回登录'),
          ),
        ],
      ),
    );
  }
}
