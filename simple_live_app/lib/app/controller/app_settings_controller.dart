import 'dart:convert';
import 'dart:io';

import 'package:simple_live_app/app/constant.dart';
import 'package:simple_live_app/app/log.dart';
import 'package:simple_live_app/app/sites.dart';
import 'package:simple_live_app/services/local_storage_service.dart';
import 'package:simple_live_core/simple_live_core.dart';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

class AppSettingsController extends GetxController {
  static AppSettingsController get instance =>
      Get.find<AppSettingsController>();

  /// 重复弹幕过滤模式
  static const int kDanmuDedupeModeUser = 0;
  static const int kDanmuDedupeModeStrict = 1;
  static const int kDanmuDedupeDefaultWindow = 10;
  static const int kDanmuDedupeStrictMinWindow = 5;
  static const int kDanmuDedupeMaxWindow = 100;
  static const int kDanmuDedupeStrictWarnWindow = 20;

  /// 缩放模式
  var scaleMode = 0.obs;

  var themeMode = 0.obs;

  var firstRun = false;

  @override
  void onInit() {
    themeMode.value = LocalStorageService.instance
        .getValue(LocalStorageService.kThemeMode, 0);
    firstRun = LocalStorageService.instance
        .getValue(LocalStorageService.kFirstRun, true);
    danmuSize.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuSize, 16.0);
    danmuOpacity.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuOpacity, 1.0);
    danmuArea.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuArea, 0.8);
    danmuSpeed.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuSpeed, 10.0);
    danmuEnable.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuEnable, true);
    danmuMergeEnable.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuMerge, true);
    danmuMergePosition.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuMergePosition, 1);
    danmuMergeWindow.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuMergeWindow, 4);
    danmuMergeMinCount.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuMergeMinCount, 3);
    danmuMergeMaxWords.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuMergeMaxWords, 3);
    danmuMergeFontSize.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuMergeFontSize, 12);
    danmuMergeMaxWidth.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuMergeMaxWidth, 200);
    danmuMergeOpacity.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuMergeOpacity, 45);
    danmuDedupeEnable.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuDedupeEnable, false);
    danmuDedupeMode.value = _normalizeDanmuDedupeMode(
      LocalStorageService.instance
          .getValue(LocalStorageService.kDanmuDedupeMode, kDanmuDedupeModeUser),
    );
    danmuDedupeWindow.value = _normalizeDanmuDedupeWindow(
      LocalStorageService.instance.getValue(
        LocalStorageService.kDanmuDedupeWindow,
        kDanmuDedupeDefaultWindow,
      ),
    );
    danmuDedupeStep.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuDedupeStep, 2)
        .clamp(1, 20)
        .toInt();
    _loadDanmuDelaySettings();
    pipDanmuScale.value = LocalStorageService.instance
        .getValue(LocalStorageService.kPipDanmuScale, 0.75);
    danmuStrokeWidth.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuStrokeWidth, 2.0);
    danmuTopMargin.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuTopMargin, 0.0);
    danmuBottomMargin.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuBottomMargin, 0.0);
    danmuFontWeight.value = LocalStorageService.instance
        .getValue(LocalStorageService.kDanmuFontWeight, 4);

    hardwareDecode.value = LocalStorageService.instance
        .getValue(LocalStorageService.kHardwareDecode, true);
    chatTextSize.value = LocalStorageService.instance
        .getValue(LocalStorageService.kChatTextSize, 14.0);

    chatTextGap.value = LocalStorageService.instance
        .getValue(LocalStorageService.kChatTextGap, 4.0);

    chatBubbleStyle.value = LocalStorageService.instance.getValue(
      LocalStorageService.kChatBubbleStyle,
      false,
    );

    qualityLevel.value = LocalStorageService.instance
        .getValue(LocalStorageService.kQualityLevel, 1);
    qualityLevelCellular.value = LocalStorageService.instance
        .getValue(LocalStorageService.kQualityLevelCellular, 1);

    autoExitEnable.value = LocalStorageService.instance
        .getValue(LocalStorageService.kAutoExitEnable, false);

    autoExitDuration.value = LocalStorageService.instance
        .getValue(LocalStorageService.kAutoExitDuration, 60);

    roomAutoExitDuration.value = LocalStorageService.instance
        .getValue(LocalStorageService.kRoomAutoExitDuration, 60);

    playerCompatMode.value = LocalStorageService.instance
        .getValue(LocalStorageService.kPlayerCompatMode, false);

    playerAutoPause.value = LocalStorageService.instance
        .getValue(LocalStorageService.kPlayerAutoPause, false);

    playerForceHttps.value = LocalStorageService.instance
        .getValue(LocalStorageService.kPlayerForceHttps, false);

    autoFullScreen.value = LocalStorageService.instance
        .getValue(LocalStorageService.kAutoFullScreen, false);

    // ignore: invalid_use_of_protected_member
    shieldList.value = LocalStorageService.instance.shieldBox.values.toSet();

    scaleMode.value = LocalStorageService.instance.getValue(
      LocalStorageService.kPlayerScaleMode,
      0,
    );

    playerVolume.value = LocalStorageService.instance.getValue(
      LocalStorageService.kPlayerVolume,
      100.0,
    );
    pipHideDanmu.value = LocalStorageService.instance
        .getValue(LocalStorageService.kPIPHideDanmu, true);

    styleColor.value = LocalStorageService.instance
        .getValue(LocalStorageService.kStyleColor, 0xff3498db);

    isDynamic.value = LocalStorageService.instance
        .getValue(LocalStorageService.kIsDynamic, false);

    bilibiliLoginTip.value = LocalStorageService.instance
        .getValue(LocalStorageService.kBilibiliLoginTip, true);

    playerBufferSize.value = LocalStorageService.instance
        .getValue(LocalStorageService.kPlayerBufferSize, 32);

    logEnable.value = LocalStorageService.instance
        .getValue(LocalStorageService.kLogEnable, false);
    if (logEnable.value) {
      Log.initWriter();
    }

    customPlayerOutput.value = LocalStorageService.instance
        .getValue(LocalStorageService.kCustomPlayerOutput, false);

    videoOutputDriver.value = LocalStorageService.instance.getValue(
      LocalStorageService.kVideoOutputDriver,
      Platform.isAndroid ? "gpu" : "libmpv",
    );

    audioOutputDriver.value = LocalStorageService.instance.getValue(
      LocalStorageService.kAudioOutputDriver,
      Platform.isAndroid
          ? "audiotrack"
          : Platform.isLinux
              ? "pulse"
              : Platform.isWindows
                  ? "wasapi"
                  : Platform.isIOS
                      ? "audiounit"
                      : Platform.isMacOS
                          ? "coreaudio"
                          : "sdl",
    );

    videoHardwareDecoder.value = LocalStorageService.instance.getValue(
      LocalStorageService.kVideoHardwareDecoder,
      Platform.isAndroid ? "auto-safe" : "auto",
    );

    autoUpdateFollowEnable.value = LocalStorageService.instance
        .getValue(LocalStorageService.kAutoUpdateFollowEnable, true);

    autoUpdateFollowDuration.value = LocalStorageService.instance
        .getValue(LocalStorageService.kUpdateFollowDuration, 10);

    updateFollowThreadCount.value = LocalStorageService.instance
        .getValue(LocalStorageService.kUpdateFollowThreadCount, 0);  // 默认 0 = 自动

    initSiteSort();
    initHomeSort();

    super.onInit();
  }

  void initSiteSort() {
    var sort = LocalStorageService.instance
        .getValue(
          LocalStorageService.kSiteSort,
          Sites.allSites.keys.join(","),
        )
        .split(",");
    //如果数量与allSites的数量不一致，将缺失的添加上
    if (sort.length != Sites.allSites.length) {
      var keys = Sites.allSites.keys.toList();
      for (var i = 0; i < keys.length; i++) {
        if (!sort.contains(keys[i])) {
          sort.add(keys[i]);
        }
      }
    }

    siteSort.value = sort;
  }

  void initHomeSort() {
    var sort = LocalStorageService.instance
        .getValue(
          LocalStorageService.kHomeSort,
          Constant.allHomePages.keys.join(","),
        )
        .split(",");
    //如果数量与allSites的数量不一致，将缺失的添加上
    if (sort.length != Constant.allHomePages.length) {
      var keys = Constant.allHomePages.keys.toList();
      for (var i = 0; i < keys.length; i++) {
        if (!sort.contains(keys[i])) {
          sort.add(keys[i]);
        }
      }
    }

    homeSort.value = sort;
  }

  void setNoFirstRun() {
    LocalStorageService.instance.setValue(LocalStorageService.kFirstRun, false);
  }

  void changeTheme() {
    Get.dialog(
      RadioGroup(
        groupValue: themeMode.value,
        onChanged: (e) {
          Get.back();
          setTheme(e ?? 0);
        },
        child: const SimpleDialog(
          title: Text("设置主题"),
          children: [
            RadioListTile<int>(
              title: Text("跟随系统"),
              value: 0,
            ),
            RadioListTile<int>(
              title: Text("浅色模式"),
              value: 1,
            ),
            RadioListTile<int>(
              title: Text("深色模式"),
              value: 2,
            ),
          ],
        ),
      ),
    );
  }

  void setTheme(int i) {
    themeMode.value = i;
    var mode = ThemeMode.values[i];

    LocalStorageService.instance.setValue(LocalStorageService.kThemeMode, i);
    Get.changeThemeMode(mode);
  }

  var hardwareDecode = true.obs;
  void setHardwareDecode(bool e) {
    hardwareDecode.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kHardwareDecode, e);
  }

  var chatTextSize = 14.0.obs;
  void setChatTextSize(double e) {
    chatTextSize.value = e;
    LocalStorageService.instance.setValue(LocalStorageService.kChatTextSize, e);
  }

  var chatTextGap = 4.0.obs;
  void setChatTextGap(double e) {
    chatTextGap.value = e;
    LocalStorageService.instance.setValue(LocalStorageService.kChatTextGap, e);
  }

  var chatBubbleStyle = false.obs;
  void setChatBubbleStyle(bool e) {
    chatBubbleStyle.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kChatBubbleStyle, e);
  }

  var danmuSize = 16.0.obs;
  void setDanmuSize(double e) {
    danmuSize.value = e;
    LocalStorageService.instance.setValue(LocalStorageService.kDanmuSize, e);
  }

  var danmuSpeed = 10.0.obs;
  void setDanmuSpeed(double e) {
    danmuSpeed.value = e;
    LocalStorageService.instance.setValue(LocalStorageService.kDanmuSpeed, e);
  }

  var danmuArea = 0.8.obs;
  void setDanmuArea(double e) {
    danmuArea.value = e;
    LocalStorageService.instance.setValue(LocalStorageService.kDanmuArea, e);
  }

  var danmuOpacity = 1.0.obs;
  void setDanmuOpacity(double e) {
    danmuOpacity.value = e;
    LocalStorageService.instance.setValue(LocalStorageService.kDanmuOpacity, e);
  }

  var danmuEnable = true.obs;
  void setDanmuEnable(bool e) {
    danmuEnable.value = e;
    LocalStorageService.instance.setValue(LocalStorageService.kDanmuEnable, e);
  }

  var danmuMergeEnable = true.obs;
  void setDanmuMergeEnable(bool e) {
    danmuMergeEnable.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuMerge, e);
  }

  /// 热词条位置：0 左上，1 右上，2 左下，3 右下
  var danmuMergePosition = 1.obs;
  void setDanmuMergePosition(int e) {
    danmuMergePosition.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuMergePosition, e);
  }

  /// 热词聚合时间窗（秒）
  var danmuMergeWindow = 4.obs;
  void setDanmuMergeWindow(int e) {
    danmuMergeWindow.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuMergeWindow, e);
  }

  /// 进入热词条的最低重复条数
  var danmuMergeMinCount = 3.obs;
  void setDanmuMergeMinCount(int e) {
    danmuMergeMinCount.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuMergeMinCount, e);
  }

  /// 热词条最多展示条数
  var danmuMergeMaxWords = 3.obs;
  void setDanmuMergeMaxWords(int e) {
    danmuMergeMaxWords.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuMergeMaxWords, e);
  }

  /// 热词条字体大小
  var danmuMergeFontSize = 12.obs;
  void setDanmuMergeFontSize(int e) {
    danmuMergeFontSize.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuMergeFontSize, e);
  }

  /// 热词条最大宽度
  var danmuMergeMaxWidth = 200.obs;
  void setDanmuMergeMaxWidth(int e) {
    danmuMergeMaxWidth.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuMergeMaxWidth, e);
  }

  /// 热词条背景不透明度（百分比）
  var danmuMergeOpacity = 45.obs;
  void setDanmuMergeOpacity(int e) {
    danmuMergeOpacity.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuMergeOpacity, e);
  }

  /// 重复弹幕过滤开关
  var danmuDedupeEnable = false.obs;
  void setDanmuDedupeEnable(bool e) {
    danmuDedupeEnable.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuDedupeEnable, e);
  }

  /// 重复弹幕过滤模式：0 普通（同用户），1 刷屏严父（只看内容）
  var danmuDedupeMode = kDanmuDedupeModeUser.obs;
  bool get danmuDedupeStrictMode =>
      danmuDedupeMode.value == kDanmuDedupeModeStrict;
  int get danmuDedupeWindowMin =>
      danmuDedupeStrictMode ? kDanmuDedupeStrictMinWindow : 1;
  int get effectiveDanmuDedupeWindow =>
      _normalizeDanmuDedupeWindow(danmuDedupeWindow.value);

  void setDanmuDedupeMode(int e) {
    final value = _normalizeDanmuDedupeMode(e);
    danmuDedupeMode.value = value;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuDedupeMode, value);
    if (value == kDanmuDedupeModeStrict) {
      setDanmuDedupeEnable(true);
      setDanmuDedupeWindow(kDanmuDedupeDefaultWindow);
    }
  }

  int _normalizeDanmuDedupeMode(int value) {
    return value == kDanmuDedupeModeStrict
        ? kDanmuDedupeModeStrict
        : kDanmuDedupeModeUser;
  }

  int _normalizeDanmuDedupeWindow(int value) {
    return value.clamp(danmuDedupeWindowMin, kDanmuDedupeMaxWindow).toInt();
  }

  /// 过滤窗口（最近多少条消息内查重）
  var danmuDedupeWindow = kDanmuDedupeDefaultWindow.obs;
  void setDanmuDedupeWindow(int e) {
    final value = _normalizeDanmuDedupeWindow(e);
    danmuDedupeWindow.value = value;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuDedupeWindow, value);
  }

  /// 过滤步长（越大检查窗口移动越少）
  var danmuDedupeStep = 2.obs;
  void setDanmuDedupeStep(int e) {
    final value = e.clamp(1, 20).toInt();
    danmuDedupeStep.value = value;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuDedupeStep, value);
  }

  /// 全局弹幕延迟（毫秒）
  var danmuDelayMs = 0.obs;

  /// 各平台弹幕补偿（毫秒），优先于全局延迟
  RxMap<String, int> danmuDelayBySite = <String, int>{}.obs;

  void _loadDanmuDelaySettings() {
    final rawValue = LocalStorageService.instance.getValue(
      LocalStorageService.kDanmuDelay,
      "",
    );
    final delayMap = <String, int>{};
    if (rawValue.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawValue);
        if (decoded is Map) {
          for (final entry in decoded.entries) {
            final key = entry.key.toString().trim();
            final value = int.tryParse(entry.value.toString()) ?? 0;
            if (key.isEmpty) {
              continue;
            }
            delayMap[key] = value.clamp(0, 5000).toInt();
          }
        }
      } catch (e) {
        Log.d("加载弹幕延迟设置失败: $e");
      }
    }
    danmuDelayMs.value =
        (delayMap.remove("global") ?? 0).clamp(0, 5000).toInt();
    danmuDelayBySite.assignAll(delayMap);
  }

  Future<void> _saveDanmuDelaySettings() {
    final payload = <String, int>{"global": danmuDelayMs.value};
    for (final entry in danmuDelayBySite.entries) {
      payload[entry.key] = entry.value.clamp(0, 5000).toInt();
    }
    return LocalStorageService.instance.setValue(
      LocalStorageService.kDanmuDelay,
      jsonEncode(payload),
    );
  }

  int getDanmuDelayMs([String? siteId]) {
    final value = siteId == null || siteId.trim().isEmpty
        ? danmuDelayMs.value
        : danmuDelayBySite[siteId.trim()] ?? danmuDelayMs.value;
    return value.clamp(0, 5000).toInt();
  }

  Future<void> setDanmuDelayMs(int value, {String? siteId}) async {
    final safeValue = value.clamp(0, 5000).toInt();
    if (siteId == null || siteId.trim().isEmpty) {
      danmuDelayMs.value = safeValue;
    } else {
      danmuDelayBySite[siteId.trim()] = safeValue;
      danmuDelayBySite.refresh();
    }
    await _saveDanmuDelaySettings();
  }

  var danmuStrokeWidth = 2.0.obs;
  void setDanmuStrokeWidth(double e) {
    danmuStrokeWidth.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuStrokeWidth, e);
  }

  var danmuFontWeight = 4.obs;
  void setDanmuFontWeight(int e) {
    danmuFontWeight.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuFontWeight, e);
  }

  var qualityLevel = 1.obs;
  void setQualityLevel(int level) {
    qualityLevel.value = level;
    LocalStorageService.instance
        .setValue(LocalStorageService.kQualityLevel, level);
  }

  var qualityLevelCellular = 1.obs;
  void setQualityLevelCellular(int level) {
    qualityLevelCellular.value = level;
    LocalStorageService.instance
        .setValue(LocalStorageService.kQualityLevelCellular, level);
  }

  /// 保存某平台的清晰度记忆（名称 + 距最高档偏移）。
  void saveQualityMemory({
    required String siteId,
    required String qualityName,
    required int offsetFromTop,
  }) {
    if (siteId.isEmpty || qualityName.isEmpty || offsetFromTop < 0) {
      return;
    }
    final rawMap = LocalStorageService.instance.getValue(
      LocalStorageService.kQualityMemory,
      <String, dynamic>{},
    );
    final map = rawMap is Map<String, dynamic> ? rawMap : <String, dynamic>{};
    map[siteId] = QualityMemory.encodeEntry(
      qualityName: qualityName,
      offsetFromTop: offsetFromTop,
    );
    LocalStorageService.instance
        .setValue(LocalStorageService.kQualityMemory, map);
  }

  /// 读取某平台的清晰度记忆，不存在返回 null。
  ({String name, int offset})? getQualityMemory(String siteId) {
    if (siteId.isEmpty) {
      return null;
    }
    final rawMap = LocalStorageService.instance.getValue(
      LocalStorageService.kQualityMemory,
      <String, dynamic>{},
    );
    if (rawMap is! Map) {
      return null;
    }
    return QualityMemory.decodeEntry(rawMap[siteId]);
  }

  var autoExitEnable = false.obs;
  void setAutoExitEnable(bool e) {
    autoExitEnable.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kAutoExitEnable, e);
  }

  var autoExitDuration = 60.obs;
  void setAutoExitDuration(int e) {
    autoExitDuration.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kAutoExitDuration, e);
  }

  var roomAutoExitDuration = 60.obs;
  void setRoomAutoExitDuration(int e) {
    roomAutoExitDuration.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kRoomAutoExitDuration, e);
  }

  var playerCompatMode = false.obs;
  void setPlayerCompatMode(bool e) {
    playerCompatMode.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kPlayerCompatMode, e);
  }

  var playerBufferSize = 32.obs;
  void setPlayerBufferSize(int e) {
    playerBufferSize.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kPlayerBufferSize, e);
  }

  var playerAutoPause = false.obs;
  void setPlayerAutoPause(bool e) {
    playerAutoPause.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kPlayerAutoPause, e);
  }

  var autoFullScreen = false.obs;
  void setAutoFullScreen(bool e) {
    autoFullScreen.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kAutoFullScreen, e);
  }

  var playershowSuperChat = true.obs;
  void setPlayerShowSuperChat(bool e) {
    playershowSuperChat.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kPlayerShowSuperChat, e);
  }

  RxSet<String> shieldList = <String>{}.obs;
  void addShieldList(String e) {
    shieldList.add(e);
    LocalStorageService.instance.shieldBox.put(e, e);
  }

  void removeShieldList(String e) {
    shieldList.remove(e);
    LocalStorageService.instance.shieldBox.delete(e);
  }

  Future clearShieldList() async {
    shieldList.clear();
    await LocalStorageService.instance.shieldBox.clear();
  }

  void setScaleMode(int value) {
    scaleMode.value = value;
    LocalStorageService.instance.setValue(
      LocalStorageService.kPlayerScaleMode,
      value,
    );
  }

  RxList<String> siteSort = RxList<String>();
  void setSiteSort(List<String> e) {
    siteSort.value = e;
    LocalStorageService.instance.setValue(
      LocalStorageService.kSiteSort,
      siteSort.join(","),
    );
  }

  RxList<String> homeSort = RxList<String>();
  void setHomeSort(List<String> e) {
    homeSort.value = e;
    LocalStorageService.instance.setValue(
      LocalStorageService.kHomeSort,
      homeSort.join(","),
    );
  }

  Rx<double> playerVolume = 100.0.obs;
  void setPlayerVolume(double value) {
    playerVolume.value = value;
    LocalStorageService.instance.setValue(
      LocalStorageService.kPlayerVolume,
      value,
    );
  }

  var pipHideDanmu = true.obs;
  void setPIPHideDanmu(bool e) {
    pipHideDanmu.value = e;
    LocalStorageService.instance.setValue(LocalStorageService.kPIPHideDanmu, e);
  }

  /// 小窗（PIP）内弹幕缩放，0.5–1.0
  var pipDanmuScale = 0.75.obs;
  void setPipDanmuScale(double e) {
    final value = e.clamp(0.5, 1.0).toDouble();
    pipDanmuScale.value = value;
    LocalStorageService.instance
        .setValue(LocalStorageService.kPipDanmuScale, value);
  }

  var styleColor = 0xff3498db.obs;
  void setStyleColor(int e) {
    styleColor.value = e;
    LocalStorageService.instance.setValue(LocalStorageService.kStyleColor, e);
  }

  var isDynamic = false.obs;
  void setIsDynamic(bool e) {
    isDynamic.value = e;
    LocalStorageService.instance.setValue(LocalStorageService.kIsDynamic, e);
  }

  var danmuTopMargin = 0.0.obs;
  void setDanmuTopMargin(double e) {
    danmuTopMargin.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuTopMargin, e);
  }

  var danmuBottomMargin = 0.0.obs;
  void setDanmuBottomMargin(double e) {
    danmuBottomMargin.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kDanmuBottomMargin, e);
  }

  var bilibiliLoginTip = true.obs;
  void setBiliBiliLoginTip(bool e) {
    bilibiliLoginTip.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kBilibiliLoginTip, e);
  }

  var logEnable = false.obs;
  void setLogEnable(bool e) {
    logEnable.value = e;
    LocalStorageService.instance.setValue(LocalStorageService.kLogEnable, e);
  }

  var customPlayerOutput = false.obs;
  void setCustomPlayerOutput(bool e) {
    customPlayerOutput.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kCustomPlayerOutput, e);
  }

  var videoOutputDriver = "".obs;
  void setVideoOutputDriver(String e) {
    videoOutputDriver.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kVideoOutputDriver, e);
  }

  var audioOutputDriver = "".obs;
  void setAudioOutputDriver(String e) {
    audioOutputDriver.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kAudioOutputDriver, e);
  }

  var videoHardwareDecoder = "".obs;
  void setVideoHardwareDecoder(String e) {
    videoHardwareDecoder.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kVideoHardwareDecoder, e);
  }

  var autoUpdateFollowEnable = false.obs;
  void setAutoUpdateFollowEnable(bool e) {
    autoUpdateFollowEnable.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kAutoUpdateFollowEnable, e);
  }

  var autoUpdateFollowDuration = 10.obs;
  void setAutoUpdateFollowDuration(int e) {
    autoUpdateFollowDuration.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kUpdateFollowDuration, e);
  }

  var updateFollowThreadCount = 4.obs;
  void setUpdateFollowThreadCount(int e) {
    updateFollowThreadCount.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kUpdateFollowThreadCount, e);
  }

  var playerForceHttps = false.obs;
  void setPlayerForceHttps(bool e) {
    playerForceHttps.value = e;
    LocalStorageService.instance
        .setValue(LocalStorageService.kPlayerForceHttps, e);
  }
}
