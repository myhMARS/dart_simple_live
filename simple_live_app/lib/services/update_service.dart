import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:simple_live_app/app/utils.dart';
import 'package:simple_live_app/models/version_model.dart';
import 'package:simple_live_app/requests/http_client.dart';
import 'package:url_launcher/url_launcher_string.dart';

class UpdateService {
  UpdateService._();

  static final UpdateService instance = UpdateService._();

  static const List<String> _manifestUrls = [
    // raw updates immediately; jsDelivr can cache @master for up to 12h.
    'https://raw.githubusercontent.com/myhMARS/dart_simple_live/master/assets/app_version.json',
    'https://cdn.jsdelivr.net/gh/myhMARS/dart_simple_live@master/assets/app_version.json',
    'https://fastly.jsdelivr.net/gh/myhMARS/dart_simple_live@master/assets/app_version.json',
  ];

  /// 未在版本清单里提供 apk_url 时使用的 APK 直链（始终指向最新 release）。
  static const String _defaultApkUrl =
      'https://github.com/myhMARS/dart_simple_live/releases/latest/download/app-release.apk';

  static const String _updateDialogTag = 'app_update_download';

  Future<VersionModel> _fetchLatest() async {
    Object? lastError;
    for (final url in _manifestUrls) {
      try {
        final result = await HttpClient.instance
            .getJson(
              url,
              queryParameters: {
                'ts': DateTime.now().millisecondsSinceEpoch,
              },
            )
            .timeout(const Duration(seconds: 10));
        if (result is Map) {
          return VersionModel.fromJson(Map<String, dynamic>.from(result));
        }
        if (result is String) {
          final decoded = json.decode(result);
          if (decoded is Map) {
            return VersionModel.fromJson(Map<String, dynamic>.from(decoded));
          }
        }
        throw const FormatException('版本信息格式错误');
      } catch (e) {
        lastError = e;
      }
    }
    throw lastError ?? Exception('检查更新失败');
  }

  int get _currentVersionNum {
    final buildNumber = int.tryParse(Utils.packageInfo.buildNumber);
    if (buildNumber != null && buildNumber > 0) {
      return buildNumber;
    }
    return Utils.parseVersion(Utils.packageInfo.version);
  }

  Future<void> checkForUpdates({bool silent = false}) async {
    try {
      final latest = await _fetchLatest();
      if (latest.versionNum <= _currentVersionNum) {
        if (!silent) {
          SmartDialog.showToast('已是最新版本');
        }
        return;
      }

      final canInstallInApp = Platform.isAndroid;
      final go = await Utils.showAlertDialog(
        '${latest.versionDesc}\n\n当前版本：${Utils.packageInfo.version}\n最新版本：${latest.version}',
        title: '发现新版本 ${latest.version}',
        confirm: canInstallInApp ? '下载更新' : '前往下载',
        cancel: '稍后',
      );
      if (!go) {
        return;
      }
      if (canInstallInApp) {
        await _downloadAndInstall(latest);
        return;
      }
      await launchUrlString(
        latest.downloadUrl,
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      if (!silent) {
        SmartDialog.showToast('检查更新失败');
      }
    }
  }

  /// Android 应用内下载 APK，下载完成后拉起系统安装器。
  Future<void> _downloadAndInstall(VersionModel latest) async {
    final downloadUrl =
        latest.apkUrl.isNotEmpty ? latest.apkUrl : _defaultApkUrl;
    final progress = ValueNotifier<double>(0);
    final cancelToken = CancelToken();
    SmartDialog.show(
      tag: _updateDialogTag,
      clickMaskDismiss: false,
      backType: SmartBackType.block,
      builder: (_) => _UpdateProgressDialog(
        progress: progress,
        onCancel: () => cancelToken.cancel(),
      ),
    );

    var filePath = '';
    try {
      final dir = await getTemporaryDirectory();
      filePath = '${dir.path}/simple_live_${latest.versionNum}.apk';
      final file = File(filePath);
      if (await file.exists()) {
        await file.delete();
      }
      await Dio().download(
        downloadUrl,
        filePath,
        cancelToken: cancelToken,
        deleteOnError: true,
        options: Options(
          followRedirects: true,
          receiveTimeout: const Duration(minutes: 15),
          headers: {'User-Agent': 'SimpleLive-Updater'},
        ),
        onReceiveProgress: (received, total) {
          if (total > 0) {
            progress.value = received / total;
          }
        },
      );
    } on DioException catch (e) {
      await SmartDialog.dismiss(tag: _updateDialogTag);
      SmartDialog.showToast(
        CancelToken.isCancel(e) ? '已取消下载' : '下载更新失败，请检查网络后重试',
      );
      return;
    } catch (_) {
      await SmartDialog.dismiss(tag: _updateDialogTag);
      SmartDialog.showToast('下载更新失败，请检查网络后重试');
      return;
    }
    await SmartDialog.dismiss(tag: _updateDialogTag);

    final file = File(filePath);
    if (!await file.exists() || await file.length() < 1024 * 1024) {
      SmartDialog.showToast('更新包下载不完整，请重试');
      return;
    }
    await _installApk(filePath);
  }

  Future<void> _installApk(String filePath) async {
    var status = await Permission.requestInstallPackages.status;
    if (!status.isGranted) {
      status = await Permission.requestInstallPackages.request();
      if (!status.isGranted) {
        SmartDialog.showToast('请允许“安装未知应用”后再试');
        return;
      }
    }
    final result = await OpenFilex.open(
      filePath,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) {
      SmartDialog.showToast('无法启动安装器：${result.message}');
    }
  }
}

class _UpdateProgressDialog extends StatelessWidget {
  const _UpdateProgressDialog({
    required this.progress,
    required this.onCancel,
  });

  final ValueNotifier<double> progress;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          const Expanded(child: Text('正在下载更新')),
          IconButton(
            onPressed: onCancel,
            icon: const Icon(Icons.close),
            tooltip: '取消',
          ),
        ],
      ),
      content: ValueListenableBuilder<double>(
        valueListenable: progress,
        builder: (context, value, _) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(value: value > 0 ? value : null),
              const SizedBox(height: 12),
              Text(
                value > 0 ? '${(value * 100).toStringAsFixed(1)}%' : '连接中...',
                textAlign: TextAlign.center,
              ),
            ],
          );
        },
      ),
    );
  }
}
