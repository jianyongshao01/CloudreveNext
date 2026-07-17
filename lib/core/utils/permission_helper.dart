import 'dart:io';
import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:photo_manager/photo_manager.dart';

/// Helper class for requesting Android/iOS permissions with user-friendly dialogs.
class PermissionHelper {
  /// Check if the device is running Android 13 (API 33) or above.
  static Future<bool> _isAndroid13OrAbove() async {
    if (!Platform.isAndroid) return false;
    try {
      final info = DeviceInfoPlugin();
      final android = await info.androidInfo;
      return android.version.sdkInt >= 33;
    } catch (_) {
      return false;
    }
  }

  /// Request storage/media permission appropriate for the current platform and OS version.
  /// Returns true if permission was granted, false otherwise.
  /// If permission is permanently denied, shows a dialog guiding the user to app settings.
  static Future<bool> requestStoragePermission(BuildContext context) async {
    Permission permission;

    if (Platform.isAndroid) {
      if (await _isAndroid13OrAbove()) {
        // Android 13+: request granular media permissions
        // Request images permission as the primary one
        final status = await Permission.photos.request();
        if (status.isGranted) return true;

        // Also request videos if needed
        final videoStatus = await Permission.videos.request();
        if (videoStatus.isGranted) return true;

        // If both denied, show settings dialog
        if (status.isPermanentlyDenied || videoStatus.isPermanentlyDenied) {
          _showSettingsDialog(context, '需要媒体文件访问权限', '请在系统设置中允许访问照片和视频，以便保存下载的文件。');
        }
        return false;
      } else {
        // Android 12 and below: request legacy storage permission
        permission = Permission.storage;
      }
    } else {
      // iOS: Use photo_manager's permission system directly
      // This uses PHPhotoLibrary which properly triggers the native iOS dialog
      final pmPermission = await PhotoManager.requestPermissionExtend();
      if (pmPermission.isAuth) return true;
      
      // Permission denied - show iOS-specific instructions
      _showiOSSettingsDialog(context, '需要相册权限', '保存文件到设备需要访问相册权限。');
      return false;
    }

    final status = await permission.request();
    if (status.isGranted) return true;

    if (status.isPermanentlyDenied) {
      _showSettingsDialog(context, '需要存储权限', '请在系统设置中允许存储访问权限，以便保存下载的文件。');
    } else if (status.isDenied && context.mounted) {
      // Show a dialog explaining why the permission is needed
      _showPermissionExplanation(context, '需要存储权限', '保存文件到设备需要存储访问权限。请允许权限请求以继续。');
    }

    return false;
  }

  /// Request permission specifically for saving images/videos to gallery.
  /// On Android 10+, saving to gallery via MediaStore doesn't need explicit permission,
  /// but on some devices/ROMs it may still be required.
  static Future<bool> requestSaveToGalleryPermission(BuildContext context) async {
    if (Platform.isAndroid) {
      // On Android 10+ with scoped storage, Gal package handles this
      // But on some custom ROMs, we may still need to request
      if (await _isAndroid13OrAbove()) {
        final status = await Permission.photos.request();
        if (status.isGranted) return true;
        if (status.isPermanentlyDenied) {
          _showSettingsDialog(context, '需要保存权限', '请在系统设置中允许保存媒体文件到相册。');
        }
        return false;
      } else {
        final status = await Permission.storage.request();
        if (status.isGranted) return true;
        if (status.isPermanentlyDenied) {
          _showSettingsDialog(context, '需要存储权限', '请在系统设置中允许存储访问权限，以便保存文件到相册。');
        }
        return false;
      }
    }

    // iOS: Use photo_manager's permission system
    final pmPermission = await PhotoManager.requestPermissionExtend();
    if (pmPermission.isAuth) return true;
    
    // Permission denied - show iOS-specific instructions
    _showiOSSettingsDialog(context, '需要相册权限', '保存到相册需要访问相册权限。');
    return false;
  }

  /// Show a dialog explaining why the permission is needed, with a button to retry.
  static void _showPermissionExplanation(
      BuildContext context, String title, String message) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              // Re-request is handled by the caller
            },
            child: const Text('重试'),
          ),
        ],
      ),
    );
  }

  /// Show a dialog guiding the user to app settings when permission is permanently denied.
  static void _showSettingsDialog(
      BuildContext context, String title, String message) {
    if (!context.mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              openAppSettings();
            },
            child: const Text('去设置'),
          ),
        ],
      ),
    );
  }

  /// Show iOS-specific settings dialog with clear path to Photos permission.
  static void _showiOSSettingsDialog(
      BuildContext context, String title, String message) {
    if (!context.mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(
          '$message\n\n'
          '请在 iPhone 设置中允许访问照片：\n\n'
          '设置 → 隐私与安全性 → 照片 → Cloudreve\n\n'
          '选择"所有照片"或"完全访问"。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              openAppSettings();
            },
            child: const Text('去设置'),
          ),
        ],
      ),
    );
  }
}
