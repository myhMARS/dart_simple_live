import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:media_kit/media_kit.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:share_plus/share_plus.dart';
import 'package:simple_live_app/app/app_style.dart';
import 'package:simple_live_app/app/constant.dart';
import 'package:simple_live_app/app/controller/app_settings_controller.dart';
import 'package:simple_live_app/app/event_bus.dart';
import 'package:simple_live_app/app/log.dart';
import 'package:simple_live_app/app/sites.dart';
import 'package:simple_live_app/app/utils.dart';
import 'package:simple_live_app/models/db/follow_user.dart';
import 'package:simple_live_app/models/db/history.dart';
import 'package:simple_live_app/modules/live_room/player/player_controller.dart';
import 'package:simple_live_app/modules/settings/danmu_settings_page.dart';
import 'package:simple_live_app/services/bilibili_account_service.dart';
import 'package:simple_live_app/services/db_service.dart';
import 'package:simple_live_app/services/follow_service.dart';
import 'package:simple_live_app/widgets/desktop_refresh_button.dart';
import 'package:simple_live_app/widgets/follow_user_item.dart';
import 'package:simple_live_core/simple_live_core.dart';
import 'package:url_launcher/url_launcher_string.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

class LiveRoomController extends PlayerController with WidgetsBindingObserver {
  final Site pSite;
  final String pRoomId;
  late LiveDanmaku liveDanmaku;
  LiveRoomController({
    required this.pSite,
    required this.pRoomId,
  }) {
    rxSite = pSite.obs;
    rxRoomId = pRoomId.obs;
    liveDanmaku = site.liveSite.getDanmaku();
    // 抖音应该默认是竖屏的
    if (site.id == "douyin") {
      isVertical.value = true;
    }
  }

  late Rx<Site> rxSite;
  Site get site => rxSite.value;
  late Rx<String> rxRoomId;
  String get roomId => rxRoomId.value;

  Rx<LiveRoomDetail?> detail = Rx<LiveRoomDetail?>(null);
  var online = 0.obs;
  var followed = false.obs;
  var liveStatus = false.obs;
  RxList<LiveSuperChatMessage> superChats = RxList<LiveSuperChatMessage>();

  /// 滚动控制
  final ScrollController scrollController = ScrollController();

  /// 聊天信息
  RxList<LiveMessage> messages = RxList<LiveMessage>();

  /// 固定热词条数据（重复弹幕聚合）
  RxList<DanmakuEmission> hotDanmakuWords = RxList<DanmakuEmission>();

  /// 清晰度数据
  RxList<LivePlayQuality> qualites = RxList<LivePlayQuality>();

  /// 当前清晰度
  var currentQuality = -1;
  var currentQualityInfo = "".obs;

  /// 最近一次成功开始播放的清晰度索引，切换失败时用它回滚界面。
  int _playingQualityIndex = -1;

  /// 线路数据
  RxList<String> playUrls = RxList<String>();

  Map<String, String>? playHeaders;

  /// 当前线路
  var currentLineIndex = -1;
  var currentLineInfo = "".obs;

  /// 退出倒计时
  var countdown = 60.obs;

  Timer? autoExitTimer;

  /// 设置的自动关闭时间（分钟）
  var autoExitMinutes = 60.obs;

  ///是否延迟自动关闭
  var delayAutoExit = false.obs;

  /// 是否启用自动关闭
  var autoExitEnable = false.obs;

  /// 是否禁用自动滚动聊天栏
  /// - 当用户向上滚动聊天栏时，不再自动滚动
  var disableAutoScroll = false.obs;

  /// 是否处于后台
  var isBackground = false;

  /// 直播间加载失败
  var loadError = false.obs;
  Error? error;

  // 开播时长状态变量
  var liveDuration = "00:00:00".obs;
  Timer? _liveDurationTimer;

  /// 重复弹幕合并器与补发定时器
  final DanmakuAggregator _danmakuAggregator = DanmakuAggregator();
  Timer? _danmakuFlushTimer;

  /// 重复弹幕过滤：最近消息指纹与计数
  final Queue<String> _recentDanmuFingerprints = Queue<String>();
  final Map<String, int> _recentDanmuCounts = <String, int>{};
  int _recentDanmuEventsSincePrune = 0;

  /// 延迟上屏中的弹幕定时器
  final Set<Timer> _pendingDanmakuTimers = <Timer>{};

  /// 将设置里的聚合参数同步到合并器，设置页改动后无需重进直播间。
  void _syncDanmakuAggregatorConfig() {
    final settings = AppSettingsController.instance;
    _danmakuAggregator.window =
        Duration(seconds: settings.danmuMergeWindow.value);
    _danmakuAggregator.minMergeCount = settings.danmuMergeMinCount.value;
    _danmakuAggregator.maxHotWords = settings.danmuMergeMaxWords.value;
  }

  @override
  void onInit() {
    WidgetsBinding.instance.addObserver(this);
    if (FollowService.instance.followList.isEmpty) {
      FollowService.instance.loadData();
    }
    initAutoExit();
    showDanmakuState.value = AppSettingsController.instance.danmuEnable.value;
    followed.value = DBService.instance.getFollowExist("${site.id}_$roomId");
    loadData();
    _startPlaybackWatchdog();

    scrollController.addListener(scrollListener);

    super.onInit();
  }

  void scrollListener() {
    if (scrollController.position.userScrollDirection ==
        ScrollDirection.forward) {
      disableAutoScroll.value = true;
    }
  }

  /// 初始化自动关闭倒计时
  void initAutoExit() {
    if (AppSettingsController.instance.autoExitEnable.value) {
      autoExitEnable.value = true;
      autoExitMinutes.value =
          AppSettingsController.instance.autoExitDuration.value;
      setAutoExit();
    } else {
      autoExitMinutes.value =
          AppSettingsController.instance.roomAutoExitDuration.value;
    }
  }

  void setAutoExit() {
    if (!autoExitEnable.value) {
      autoExitTimer?.cancel();
      return;
    }
    autoExitTimer?.cancel();
    countdown.value = autoExitMinutes.value * 60;
    autoExitTimer = Timer.periodic(const Duration(seconds: 1), (timer) async {
      countdown.value -= 1;
      if (countdown.value <= 0) {
        timer = Timer(const Duration(seconds: 10), () async {
          await WakelockPlus.disable();
          exit(0);
        });
        autoExitTimer?.cancel();
        var delay = await Utils.showAlertDialog("定时关闭已到时,是否延迟关闭?",
            title: "延迟关闭", confirm: "延迟", cancel: "关闭", selectable: true);
        if (delay) {
          timer.cancel();
          delayAutoExit.value = true;
          showAutoExitSheet();
          setAutoExit();
        } else {
          delayAutoExit.value = false;
          await WakelockPlus.disable();
          exit(0);
        }
      }
    });
  }
  // 弹窗逻辑

  void refreshRoom() {
    //messages.clear();
    superChats.clear();
    liveDanmaku.stop();
    _danmakuAggregator.clear();
    hotDanmakuWords.clear();
    _clearDanmuDedupeState();
    _cancelPendingDanmakuTimers();
    _resetPlaybackRecoveryState();

    loadData();
  }

  /// 聊天栏始终滚动到底部
  void chatScrollToBottom() {
    if (scrollController.hasClients) {
      // 如果手动上拉过，就不自动滚动到底部
      if (disableAutoScroll.value) {
        return;
      }
      scrollController.jumpTo(scrollController.position.maxScrollExtent);
    }
  }

  /// 初始化弹幕接收事件
  void initDanmau() {
    liveDanmaku.onMessage = onWSMessage;
    liveDanmaku.onClose = onWSClose;
    liveDanmaku.onReady = onWSReady;
    _danmakuFlushTimer ??= Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => _updateHotWords(),
    );
  }

  /// 接收到WebSocket信息
  void onWSMessage(LiveMessage msg) {
    if (msg.type == LiveMessageType.chat) {
      if (messages.length > 200 && !disableAutoScroll.value) {
        messages.removeAt(0);
      }

      // 关键词屏蔽检查
      for (var keyword in AppSettingsController.instance.shieldList) {
        Pattern? pattern;
        if (Utils.isRegexFormat(keyword)) {
          String removedSlash = Utils.removeRegexFormat(keyword);
          try {
            pattern = RegExp(removedSlash);
          } catch (e) {
            // should avoid this during add keyword
            Log.d("关键词：$keyword 正则格式错误");
          }
        } else {
          pattern = keyword;
        }
        if (pattern != null && msg.message.contains(pattern)) {
          Log.d("关键词：$keyword\n已屏蔽消息内容：${msg.message}");
          return;
        }
      }

      final canEmit = liveStatus.value && !isBackground;
      // 热词统计先于去重：重复弹幕被过滤时，热词条仍然计数
      final emissions = canEmit ? _recordHotWord(msg) : null;

      if (_isDuplicateDanmu(msg)) {
        return;
      }

      messages.add(msg);

      WidgetsBinding.instance.addPostFrameCallback(
        (_) => chatScrollToBottom(),
      );
      if (!canEmit) {
        return;
      }

      _scheduleDanmakuEmission(msg, emissions);
    } else if (msg.type == LiveMessageType.online) {
      online.value = msg.data;
    } else if (msg.type == LiveMessageType.superChat) {
      superChats.add(msg.data);
    }
  }

  /// 记录热词并返回本次需要上屏的合并弹幕；未开启合并时返回 null。
  List<DanmakuEmission>? _recordHotWord(LiveMessage msg) {
    if (!AppSettingsController.instance.danmuMergeEnable.value) {
      return null;
    }
    _syncDanmakuAggregatorConfig();
    return _danmakuAggregator.add(msg, DateTime.now());
  }

  /// 按设置的延迟上屏弹幕；开启合并时使用聚合器返回的合并结果。
  void _scheduleDanmakuEmission(
    LiveMessage msg,
    List<DanmakuEmission>? emissions,
  ) {
    void emit() {
      if (!liveStatus.value || isBackground) {
        return;
      }
      if (emissions == null) {
        addDanmaku([
          DanmakuContentItem(
            msg.message,
            color: Color.fromARGB(255, msg.color.r, msg.color.g, msg.color.b),
          ),
        ]);
      } else {
        _pushDanmakuEmissions(emissions);
      }
    }

    final delayMs = AppSettingsController.instance.getDanmuDelayMs(site.id);
    if (delayMs <= 0) {
      emit();
      return;
    }
    late Timer timer;
    timer = Timer(Duration(milliseconds: delayMs), () {
      _pendingDanmakuTimers.remove(timer);
      emit();
    });
    _pendingDanmakuTimers.add(timer);
  }

  void _cancelPendingDanmakuTimers() {
    for (final timer in _pendingDanmakuTimers.toList()) {
      timer.cancel();
    }
    _pendingDanmakuTimers.clear();
  }

  /// 重复弹幕过滤：普通模式按「用户+内容」，刷屏严父按「内容」。
  bool _isDuplicateDanmu(LiveMessage msg) {
    if (msg.userName == "LiveSysMessage") {
      return false;
    }
    final settings = AppSettingsController.instance;
    if (!settings.danmuDedupeEnable.value) {
      return false;
    }
    final strictMode = settings.danmuDedupeStrictMode;
    final fingerprint = _buildDanmuFingerprint(
      msg,
      includeUserName: !strictMode,
    );
    if (fingerprint == null) {
      return false;
    }
    final windowSize = settings.effectiveDanmuDedupeWindow;
    final duplicate = _recentDanmuCounts.containsKey(fingerprint);
    _recentDanmuFingerprints.addLast(fingerprint);
    _recentDanmuCounts[fingerprint] =
        (_recentDanmuCounts[fingerprint] ?? 0) + 1;
    if (strictMode) {
      _recentDanmuEventsSincePrune = 0;
      _pruneRecentDanmuFingerprints(windowSize);
      return duplicate;
    }

    final step = settings.danmuDedupeStep.value.clamp(1, 20).toInt();
    _recentDanmuEventsSincePrune += 1;
    final shouldPrune = _recentDanmuEventsSincePrune >= step ||
        _recentDanmuFingerprints.length > windowSize + step - 1;
    if (shouldPrune) {
      _recentDanmuEventsSincePrune = 0;
      _pruneRecentDanmuFingerprints(windowSize);
    }
    return duplicate;
  }

  void _pruneRecentDanmuFingerprints(int windowSize) {
    while (_recentDanmuFingerprints.length > windowSize) {
      final removed = _recentDanmuFingerprints.removeFirst();
      final count = (_recentDanmuCounts[removed] ?? 0) - 1;
      if (count <= 0) {
        _recentDanmuCounts.remove(removed);
      } else {
        _recentDanmuCounts[removed] = count;
      }
    }
  }

  String? _buildDanmuFingerprint(
    LiveMessage msg, {
    required bool includeUserName,
  }) {
    final text = msg.message.trim().replaceAll(RegExp(r"\s+"), " ");
    if (text.isEmpty) {
      return null;
    }
    if (!includeUserName) {
      return "m:$text";
    }
    final userName = msg.userName.trim().replaceAll(RegExp(r"\s+"), " ");
    if (userName.isEmpty) {
      return null;
    }
    return "$userName\u0001m:$text";
  }

  void _clearDanmuDedupeState() {
    _recentDanmuFingerprints.clear();
    _recentDanmuCounts.clear();
    _recentDanmuEventsSincePrune = 0;
  }

  /// 刷新固定热词条；后台/关闭合并时清空，避免回前台后显示过期热词。
  void _updateHotWords() {
    if (!AppSettingsController.instance.danmuMergeEnable.value ||
        !liveStatus.value ||
        isBackground) {
      _danmakuAggregator.clear();
      if (hotDanmakuWords.isNotEmpty) {
        hotDanmakuWords.clear();
      }
      return;
    }
    _syncDanmakuAggregatorConfig();
    hotDanmakuWords.value = _danmakuAggregator.hotWords(DateTime.now());
  }

  void _pushDanmakuEmissions(List<DanmakuEmission> emissions) {
    if (emissions.isEmpty) {
      return;
    }
    addDanmaku(
      emissions
          .map(
            (e) => DanmakuContentItem(
              e.text,
              color: Color.fromARGB(255, e.color.r, e.color.g, e.color.b),
            ),
          )
          .toList(),
    );
  }

  /// 添加一条系统消息
  void addSysMsg(String msg) {
    messages.add(
      LiveMessage(
        type: LiveMessageType.chat,
        userName: "LiveSysMessage",
        message: msg,
        color: LiveMessageColor.white,
      ),
    );
  }

  /// 接收到WebSocket关闭信息
  void onWSClose(String msg) {
    addSysMsg(msg);
  }

  /// WebSocket准备就绪
  void onWSReady() {
    addSysMsg("弹幕服务器连接正常");
  }

  /// 加载直播间信息
  void loadData() async {
    try {
      SmartDialog.showLoading(msg: "");
      loadError.value = false;
      error = null;
      update();
      addSysMsg("正在读取直播间信息");
      detail.value = await site.liveSite.getRoomDetail(roomId: roomId);

      if (site.id == Constant.kDouyin) {
        // 1.6.0之前收藏的WebRid
        // 1.6.0收藏的RoomID
        // 1.6.0之后改回WebRid
        if (detail.value!.roomId != roomId) {
          var oldId = roomId;
          rxRoomId.value = detail.value!.roomId;
          if (followed.value) {
            // 更新关注列表
            DBService.instance.deleteFollow("${site.id}_$oldId");
            DBService.instance.addFollow(
              FollowUser(
                id: "${site.id}_$roomId",
                roomId: roomId,
                siteId: site.id,
                userName: detail.value!.userName,
                face: detail.value!.userAvatar,
                addTime: DateTime.now(),
              ),
            );
          } else {
            followed.value =
                DBService.instance.getFollowExist("${site.id}_$roomId");
          }
        }
      }

      getSuperChatMessage();

      addHistory();
      // 确认房间关注状态
      followed.value = DBService.instance.getFollowExist("${site.id}_$roomId");
      online.value = detail.value!.online;
      liveStatus.value = detail.value!.status || detail.value!.isRecord;
      if (liveStatus.value) {
        getPlayQualites();
      }
      if (detail.value!.isRecord) {
        addSysMsg("当前主播未开播，正在轮播录像");
      }
      addSysMsg("开始连接弹幕服务器");
      initDanmau();
      liveDanmaku.start(detail.value?.danmakuData);
      startLiveDurationTimer(); // 启动开播时长定时器
    } catch (e) {
      Log.logPrint(e);
      //SmartDialog.showToast(e.toString());
      loadError.value = true;
      error = e as Error;
    } finally {
      SmartDialog.dismiss(status: SmartStatus.loading);
    }
  }

  /// 初始化播放器
  Future<void> getPlayQualites() async {
    qualites.clear();
    currentQuality = -1;

    try {
      var playQualites =
          await site.liveSite.getPlayQualites(detail: detail.value!);

      if (playQualites.isEmpty) {
        SmartDialog.showToast("无法读取播放清晰度");
        return;
      }
      qualites.value = playQualites;
      var qualityLevel = await getQualityLevel();
      if (qualityLevel == 2) {
        //最高
        currentQuality = 0;
      } else if (qualityLevel == 0) {
        //最低
        currentQuality = playQualites.length - 1;
      } else if (qualityLevel == 3) {
        //记住上次：名称精确匹配优先，名称不存在时按偏移兜底。
        final memory =
            AppSettingsController.instance.getQualityMemory(site.id);
        if (memory != null) {
          final resolved = QualityMemory.resolveIndex(
            qualities: playQualites,
            savedName: memory.name,
            savedOffset: memory.offset,
          );
          if (resolved >= 0) {
            currentQuality = resolved;
          }
        }
        if (currentQuality < 0) {
          currentQuality = (playQualites.length / 2).floor();
        }
      } else {
        //中间值
        int middle = (playQualites.length / 2).floor();
        currentQuality = middle;
      }

      await getPlayUrl();
    } catch (e) {
      Log.logPrint(e);
      SmartDialog.showToast("无法读取播放清晰度");
    }
  }

  Future<int> getQualityLevel() async {
    var qualityLevel = AppSettingsController.instance.qualityLevel.value;
    try {
      var connectivityResult = await (Connectivity().checkConnectivity());
      if (connectivityResult.first == ConnectivityResult.mobile) {
        qualityLevel =
            AppSettingsController.instance.qualityLevelCellular.value;
      }
    } catch (e) {
      Log.logPrint(e);
    }
    return qualityLevel;
  }

  /// 切换清晰度。取流成功前不改动当前播放状态，失败时回滚，
  /// 所有平台共用这套逻辑；[userInitiated] 用于区分手动切换与自动选档。
  Future<void> getPlayUrl({bool userInitiated = false}) async {
    if (userInitiated) {
      _resetPlaybackRecoveryState();
    }
    final requestedIndex = currentQuality;
    LivePlayUrl playUrl;
    try {
      playUrl = await site.liveSite.getPlayUrls(
        detail: detail.value!,
        quality: qualites[requestedIndex],
      );
    } catch (e) {
      Log.logPrint(e);
      _handlePlayUrlFailure(userInitiated);
      return;
    }
    if (playUrl.urls.isEmpty) {
      _handlePlayUrlFailure(userInitiated);
      return;
    }
    // 服务端可能降级清晰度（B 站未登录/登录过期时会压到 720P），
    // 把界面回退到实际下发的档位，避免标签与实际画面不一致。
    final actualQuality = playUrl.actualQuality;
    int? actualIndex;
    if (actualQuality != null) {
      actualIndex =
          qualites.indexWhere((item) => item.data == actualQuality);
    }
    final appliedIndex = (actualIndex != null && actualIndex >= 0)
        ? actualIndex
        : requestedIndex;
    currentQuality = appliedIndex;
    currentQualityInfo.value = qualites[appliedIndex].quality;
    _playingQualityIndex = appliedIndex;
    playUrls.value = playUrl.urls;
    playHeaders = playUrl.headers;
    currentLineIndex = 0;
    currentLineInfo.value = "线路${currentLineIndex + 1}";
    //重置错误次数
    mediaErrorRetryCount = 0;
    await initPlaylist();
    if (appliedIndex != requestedIndex) {
      await _notifyQualityFallback(
        requestedIndex: requestedIndex,
        actualIndex: appliedIndex,
        userInitiated: userInitiated,
      );
    }
  }

  /// 取流失败时保持当前画面不动，只把界面回滚到正在播放的清晰度。
  void _handlePlayUrlFailure(bool userInitiated) {
    if (_playingQualityIndex >= 0 &&
        _playingQualityIndex < qualites.length) {
      currentQuality = _playingQualityIndex;
      currentQualityInfo.value = qualites[_playingQualityIndex].quality;
      if (userInitiated) {
        SmartDialog.showToast(
          "切换清晰度失败，继续播放“${qualites[_playingQualityIndex].quality}”",
        );
        return;
      }
    } else if (currentQuality >= 0 && currentQuality < qualites.length) {
      currentQualityInfo.value = qualites[currentQuality].quality;
    }
    SmartDialog.showToast("无法读取播放地址");
  }

  /// 清晰度被服务端降级时给出提示；B 站登录过期会在这里确认登录态并提醒。
  Future<void> _notifyQualityFallback({
    required int requestedIndex,
    required int actualIndex,
    required bool userInitiated,
  }) async {
    final requested = qualites[requestedIndex].quality;
    final actual = qualites[actualIndex].quality;
    // 列表按清晰度从高到低排列，索引变大说明被降级。
    final downgraded = requestedIndex < actualIndex;
    if (!downgraded) {
      if (userInitiated) {
        SmartDialog.showToast("已切换为“$actual”");
      }
      return;
    }
    if (site.id == Constant.kBiliBili) {
      final account = BiliBiliAccountService.instance;
      if (account.cookie.isNotEmpty) {
        final valid = await account.checkLoginState();
        if (valid == false) {
          SmartDialog.showToast("哔哩哔哩登录已过期，请重新登录；当前按“$actual”播放");
          return;
        }
        if (!userInitiated) {
          return;
        }
        if (valid == null) {
          SmartDialog.showToast("无法确认哔哩哔哩登录状态；当前按“$actual”播放");
          return;
        }
        SmartDialog.showToast("“$requested”当前不可用，已切换为“$actual”");
        return;
      }
      if (!userInitiated) {
        return;
      }
      SmartDialog.showToast("“$requested”需要登录哔哩哔哩；当前按“$actual”播放");
      return;
    }
    if (userInitiated) {
      SmartDialog.showToast("“$requested”当前不可用，已切换为“$actual”");
    }
  }

  void changePlayLine(int index, {bool userInitiated = false}) {
    currentLineIndex = index;
    //重置错误次数
    mediaErrorRetryCount = 0;
    if (userInitiated) {
      _resetPlaybackRecoveryState();
    }
    setPlayer();
  }

  Future<void> initPlaylist() async {
    currentLineInfo.value = "线路${currentLineIndex + 1}";
    errorMsg.value = "";

    final mediaList = playUrls.map((url) {
      var finalUrl = url;
      if (AppSettingsController.instance.playerForceHttps.value) {
        finalUrl = finalUrl.replaceAll("http://", "https://");
      }
      return Media(finalUrl, httpHeaders: playHeaders);
    }).toList();

    // 初始化播放器并设置 ao 参数
    await initializePlayer();

    await player.open(Playlist(mediaList));
    _armPlaybackWatchdog();
  }

  void setPlayer() async {
    currentLineInfo.value = "线路${currentLineIndex + 1}";
    errorMsg.value = "";

    await player.jump(currentLineIndex);
    _armPlaybackWatchdog();
  }

  /// 直播流被 CDN 断开/签名过期时，重新获取直播间信息和播放地址。
  Future<void> refreshPlayback() async {
    if (_refreshingPlayback) {
      return;
    }
    _refreshingPlayback = true;
    try {
      Log.d("播放流已断开，刷新直播间信息和播放地址");
      final newDetail = await site.liveSite.getRoomDetail(roomId: roomId);
      detail.value = newDetail;
      final isLive = newDetail.status || newDetail.isRecord;
      liveStatus.value = isLive;
      if (!isLive) {
        errorMsg.value = "直播已结束";
        return;
      }
      await getPlayQualites();
    } catch (e) {
      Log.logPrint(e);
      errorMsg.value = "刷新播放地址失败";
    } finally {
      _refreshingPlayback = false;
    }
  }

  bool _shouldRefreshPlayback() {
    if (_refreshingPlayback) {
      return false;
    }
    final now = DateTime.now();
    if (_lastPlaybackRefresh != null &&
        now.difference(_lastPlaybackRefresh!) < const Duration(seconds: 15)) {
      return false;
    }
    _lastPlaybackRefresh = now;
    return true;
  }

  @override
  void mediaEnd() async {
    super.mediaEnd();
    await _handlePlaybackInterrupted(isEnd: true);
  }

  @override
  void mediaError(String error) async {
    super.mediaError(error);
    await _handlePlaybackInterrupted(isEnd: false, error: error);
  }

  int mediaErrorRetryCount = 0;
  bool _refreshingPlayback = false;
  DateTime? _lastPlaybackRefresh;
  int _lastLineRefreshCount = 0;

  /// 断流重试阶梯：刷新地址重新签名 → 重试当前线路 → 切下一条线路 →
  /// 最后一条线路再重新签名两轮 → 判定结束/失败。
  bool _handlingPlaybackInterruption = false;

  Future<void> _handlePlaybackInterrupted({
    required bool isEnd,
    String? error,
  }) async {
    if (_handlingPlaybackInterruption ||
        !liveStatus.value ||
        _autoRecoveryPaused ||
        _watchdogRecovering ||
        _refreshingPlayback) {
      return;
    }
    _handlingPlaybackInterruption = true;
    try {
      _pruneAutoRecoveryTimes();
      if (_autoRecoveryTimes.length >= _maxAutoRecoveriesPerWindow) {
        _pauseAutoRecovery("播放不稳定，已暂停自动恢复，请手动刷新或切换线路");
        return;
      }
      _autoRecoveryTimes.add(DateTime.now());

      if (_shouldRefreshPlayback()) {
        mediaErrorRetryCount = 0;
        _lastLineRefreshCount = 0;
        await refreshPlayback();
        return;
      }

      if (mediaErrorRetryCount < 2) {
        final delay = mediaErrorRetryCount == 1
            ? const Duration(seconds: 1)
            : Duration.zero;
        mediaErrorRetryCount += 1;
        Log.d("播放中断，重试当前线路（$mediaErrorRetryCount/2）");
        if (delay > Duration.zero) {
          await Future.delayed(delay);
        }
        setPlayer();
        return;
      }

      if (currentLineIndex < playUrls.length - 1) {
        mediaErrorRetryCount = 0;
        _lastLineRefreshCount = 0;
        Log.d("当前线路失败，切换下一条线路");
        changePlayLine(currentLineIndex + 1);
        return;
      }

      // 最后一条线路：重新拉取地址并签名再试两轮（斗鱼/虎牙常见兜底）
      if (_lastLineRefreshCount < 2) {
        _lastLineRefreshCount += 1;
        Log.d("最后一条线路失败，重新获取播放地址（$_lastLineRefreshCount/2）");
        await Future.delayed(Duration(seconds: _lastLineRefreshCount));
        await refreshPlayback();
        return;
      }

      if (isEnd) {
        liveStatus.value = false;
      } else {
        errorMsg.value = "播放失败";
        SmartDialog.showToast("播放失败${error == null ? "" : ":$error"}");
      }
    } finally {
      _handlingPlaybackInterruption = false;
    }
  }

  // ---------------------------------------------------------------
  // 播放看门狗：播放器不报错但画面停滞/持续缓冲时自动恢复
  // ---------------------------------------------------------------
  Timer? _playbackWatchdogTimer;
  Duration? _lastWatchdogPosition;
  int _watchdogStuckSamples = 0;
  int _watchdogBufferSamples = 0;
  int _watchdogHealthySamples = 0;
  DateTime? _watchdogArmedAt;
  DateTime? _lastAutoRecoveryAt;
  bool _watchdogRecovering = false;
  bool _autoRecoveryPaused = false;
  final List<DateTime> _autoRecoveryTimes = [];

  static const Duration _autoRecoveryWindow = Duration(minutes: 5);
  static const int _maxAutoRecoveriesPerWindow = 12;
  static const Duration _autoRecoveryMinInterval = Duration(seconds: 8);
  static const int _watchdogHealthyResetSamples = 15; // 2 秒/次，约 30 秒

  void _startPlaybackWatchdog() {
    _playbackWatchdogTimer?.cancel();
    _playbackWatchdogTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _playbackWatchdogTick(),
    );
  }

  void _armPlaybackWatchdog() {
    _lastWatchdogPosition = null;
    _watchdogStuckSamples = 0;
    _watchdogBufferSamples = 0;
    // 刚打开/切线路时给缓冲留出余量，避免误判
    _watchdogArmedAt = DateTime.now().add(const Duration(seconds: 8));
  }

  void _resetWatchdogSamples() {
    _lastWatchdogPosition = null;
    _watchdogStuckSamples = 0;
    _watchdogBufferSamples = 0;
    _watchdogHealthySamples = 0;
  }

  bool _canWatchPlayback() {
    if (!liveStatus.value ||
        loadError.value ||
        detail.value == null ||
        _refreshingPlayback ||
        _watchdogRecovering ||
        _autoRecoveryPaused) {
      return false;
    }
    return true;
  }

  void _playbackWatchdogTick() {
    if (!_canWatchPlayback()) {
      _resetWatchdogSamples();
      return;
    }
    final armedAt = _watchdogArmedAt;
    if (armedAt != null && DateTime.now().isBefore(armedAt)) {
      _resetWatchdogSamples();
      return;
    }
    final state = player.state;
    // 暂停、播放结束、尚未开始播放时不参与判定
    if (!state.playing || state.completed) {
      _resetWatchdogSamples();
      return;
    }

    final position = state.position;
    final foreground = !isBackground;
    final stuckThreshold = foreground ? 2 : 4;
    final bufferThreshold = foreground ? 3 : 5;

    final advanced =
        _lastWatchdogPosition == null || position > _lastWatchdogPosition!;
    if (advanced && position > Duration.zero) {
      _watchdogStuckSamples = 0;
      _watchdogHealthySamples += 1;
      if (_watchdogHealthySamples >= _watchdogHealthyResetSamples) {
        _watchdogHealthySamples = 0;
        _autoRecoveryTimes.clear();
        _autoRecoveryPaused = false;
      }
    } else if (!advanced && position > Duration.zero) {
      _watchdogHealthySamples = 0;
      _watchdogStuckSamples += 1;
    } else {
      _watchdogHealthySamples = 0;
    }
    _lastWatchdogPosition = position;

    if (state.buffering) {
      _watchdogBufferSamples += 1;
    } else {
      _watchdogBufferSamples = 0;
    }

    if (_watchdogStuckSamples >= stuckThreshold) {
      _handlePlaybackStall("播放停滞");
    } else if (_watchdogBufferSamples >= bufferThreshold) {
      _handlePlaybackStall("持续缓冲");
    }
  }

  Future<void> _handlePlaybackStall(String reason) async {
    _resetWatchdogSamples();
    if (!_canWatchPlayback()) {
      return;
    }
    final now = DateTime.now();
    final last = _lastAutoRecoveryAt;
    if (last != null && now.difference(last) < _autoRecoveryMinInterval) {
      return;
    }
    _pruneAutoRecoveryTimes();
    if (_autoRecoveryTimes.length >= _maxAutoRecoveriesPerWindow) {
      _pauseAutoRecovery("播放多次自动恢复失败，已暂停自动恢复，请手动刷新或切换线路");
      return;
    }
    _lastAutoRecoveryAt = now;
    _autoRecoveryTimes.add(now);
    _watchdogRecovering = true;
    Log.d("播放看门狗：$reason，尝试自动恢复");
    try {
      await refreshPlayback();
    } finally {
      _watchdogRecovering = false;
      _resetWatchdogSamples();
    }
  }

  void _pruneAutoRecoveryTimes() {
    final now = DateTime.now();
    _autoRecoveryTimes.removeWhere(
      (time) => now.difference(time) > _autoRecoveryWindow,
    );
  }

  void _pauseAutoRecovery(String message) {
    _autoRecoveryPaused = true;
    _watchdogRecovering = false;
    _resetWatchdogSamples();
    SmartDialog.showToast(message);
  }

  /// 用户手动切换线路/清晰度或刷新时，重置自动恢复的熔断状态
  void _resetPlaybackRecoveryState() {
    _autoRecoveryPaused = false;
    _autoRecoveryTimes.clear();
    mediaErrorRetryCount = 0;
    _lastLineRefreshCount = 0;
    _lastPlaybackRefresh = null;
    _lastAutoRecoveryAt = null;
    _resetWatchdogSamples();
  }

  /// 读取SC
  void getSuperChatMessage() async {
    try {
      var sc =
          await site.liveSite.getSuperChatMessage(roomId: detail.value!.roomId);
      superChats.addAll(sc);
    } catch (e) {
      Log.logPrint(e);
      addSysMsg("SC读取失败");
    }
  }

  /// 移除掉已到期的SC
  void removeSuperChats() async {
    var now = DateTime.now().millisecondsSinceEpoch;
    superChats.value = superChats
        .where((x) => x.endTime.millisecondsSinceEpoch > now)
        .toList();
  }

  /// 添加历史记录
  void addHistory() {
    if (detail.value == null) {
      return;
    }
    var id = "${site.id}_$roomId";
    var history = DBService.instance.getHistory(id);
    if (history != null) {
      history.updateTime = DateTime.now();
    }
    history ??= History(
      id: id,
      roomId: roomId,
      siteId: site.id,
      userName: detail.value?.userName ?? "",
      face: detail.value?.userAvatar ?? "",
      updateTime: DateTime.now(),
    );

    DBService.instance.addOrUpdateHistory(history);
  }

  /// 关注用户
  void followUser() {
    if (detail.value == null) {
      return;
    }
    var id = "${site.id}_$roomId";
    DBService.instance.addFollow(
      FollowUser(
        id: id,
        roomId: roomId,
        siteId: site.id,
        userName: detail.value?.userName ?? "",
        face: detail.value?.userAvatar ?? "",
        addTime: DateTime.now(),
      ),
    );
    followed.value = true;
    EventBus.instance.emit(Constant.kUpdateFollow, id);
  }

  /// 取消关注用户
  void removeFollowUser() async {
    if (detail.value == null) {
      return;
    }
    if (!await Utils.showAlertDialog("确定要取消关注该用户吗？", title: "取消关注")) {
      return;
    }

    var id = "${site.id}_$roomId";
    DBService.instance.deleteFollow(id);
    followed.value = false;
    EventBus.instance.emit(Constant.kUpdateFollow, id);
  }

  void share() {
    if (detail.value == null) {
      return;
    }
    SharePlus.instance.share(ShareParams(uri: Uri.parse(detail.value!.url)));
  }

  void copyUrl() {
    if (detail.value == null) {
      return;
    }
    Utils.copyToClipboard(detail.value!.url);
    SmartDialog.showToast("已复制直播间链接");
  }

  /// 复制新生成的直播流
  void copyPlayUrl() async {
    // 未开播不复制
    if (!liveStatus.value) {
      return;
    }
    var playUrl = await site.liveSite
        .getPlayUrls(detail: detail.value!, quality: qualites[currentQuality]);
    if (playUrl.urls.isEmpty) {
      SmartDialog.showToast("无法读取播放地址");
      return;
    }
    Utils.copyToClipboard(playUrl.urls.first);
    SmartDialog.showToast("已复制播放直链");
  }

  /// 底部打开播放器设置
  void showDanmuSettingsSheet() {
    Utils.showBottomSheet(
      title: "弹幕设置",
      child: ListView(
        padding: AppStyle.edgeInsetsA12,
        children: [
          DanmuSettingsView(
            danmakuController: danmakuController,
            siteId: site.id,
            onTapDanmuShield: () {
              Get.back();
              showDanmuShield();
            },
          ),
        ],
      ),
    );
  }

  void showVolumeSlider(BuildContext targetContext) {
    SmartDialog.showAttach(
      targetContext: targetContext,
      alignment: Alignment.topCenter,
      displayTime: const Duration(seconds: 3),
      maskColor: const Color(0x00000000),
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            borderRadius: AppStyle.radius12,
            color: Theme.of(context).cardColor,
          ),
          padding: AppStyle.edgeInsetsA4,
          child: Obx(
            () => SizedBox(
              width: 200,
              child: Slider(
                min: 0,
                max: 100,
                value: AppSettingsController.instance.playerVolume.value,
                onChanged: (newValue) {
                  player.setVolume(newValue);
                  AppSettingsController.instance.setPlayerVolume(newValue);
                },
              ),
            ),
          ),
        );
      },
    );
  }

  void showQualitySheet() {
    Utils.showBottomSheet(
      title: "切换清晰度",
      child: RadioGroup(
        groupValue: currentQuality,
        onChanged: (e) {
          Get.back();
          currentQuality = e ?? 0;
          if (currentQuality >= 0 && currentQuality < qualites.length) {
            AppSettingsController.instance.saveQualityMemory(
              siteId: site.id,
              qualityName: qualites[currentQuality].quality,
              offsetFromTop: currentQuality,
            );
          }
          getPlayUrl(userInitiated: true);
        },
        child: ListView.builder(
          itemCount: qualites.length,
          itemBuilder: (_, i) {
            var item = qualites[i];
            return RadioListTile(
              value: i,
              title: Text(item.quality),
            );
          },
        ),
      ),
    );
  }

  void showPlayUrlsSheet() {
    Utils.showBottomSheet(
      title: "切换线路",
      child: RadioGroup(
        groupValue: currentLineIndex,
        onChanged: (e) {
          Get.back();
          //currentLineIndex = i;
          //setPlayer();
          changePlayLine(e ?? 0, userInitiated: true);
        },
        child: ListView.builder(
          itemCount: playUrls.length,
          itemBuilder: (_, i) {
            return RadioListTile(
              value: i,
              title: Text("线路${i + 1}"),
              secondary: Text(
                playUrls[i].contains(".flv") ? "FLV" : "HLS",
              ),
            );
          },
        ),
      ),
    );
  }

  void showPlayerSettingsSheet() {
    Utils.showBottomSheet(
      title: "画面尺寸",
      child: Obx(
        () => RadioGroup(
          groupValue: AppSettingsController.instance.scaleMode.value,
          onChanged: (e) {
            AppSettingsController.instance.setScaleMode(e ?? 0);
            updateScaleMode();
          },
          child: ListView(
            padding: AppStyle.edgeInsetsV12,
            children: const [
              RadioListTile(
                value: 0,
                title: Text("适应"),
                visualDensity: VisualDensity.compact,
              ),
              RadioListTile(
                value: 1,
                title: Text("拉伸"),
                visualDensity: VisualDensity.compact,
              ),
              RadioListTile(
                value: 2,
                title: Text("铺满"),
                visualDensity: VisualDensity.compact,
              ),
              RadioListTile(
                value: 3,
                title: Text("16:9"),
                visualDensity: VisualDensity.compact,
              ),
              RadioListTile(
                value: 4,
                title: Text("4:3"),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ),
    );
  }

  void showDanmuShield() {
    TextEditingController keywordController = TextEditingController();

    void addKeyword() {
      if (keywordController.text.isEmpty) {
        SmartDialog.showToast("请输入关键词");
        return;
      }

      AppSettingsController.instance
          .addShieldList(keywordController.text.trim());
      keywordController.text = "";
    }

    Utils.showBottomSheet(
      title: "关键词屏蔽",
      child: ListView(
        padding: AppStyle.edgeInsetsA12,
        children: [
          TextField(
            controller: keywordController,
            decoration: InputDecoration(
              contentPadding: AppStyle.edgeInsetsH12,
              border: const OutlineInputBorder(),
              hintText: "请输入关键词",
              suffixIcon: TextButton.icon(
                onPressed: addKeyword,
                icon: const Icon(Icons.add),
                label: const Text("添加"),
              ),
            ),
            onSubmitted: (e) {
              addKeyword();
            },
          ),
          AppStyle.vGap12,
          Obx(
            () => Text(
              "已添加${AppSettingsController.instance.shieldList.length}个关键词（点击移除）",
              style: Get.textTheme.titleSmall,
            ),
          ),
          AppStyle.vGap12,
          Obx(
            () => Wrap(
              runSpacing: 12,
              spacing: 12,
              children: AppSettingsController.instance.shieldList
                  .map(
                    (item) => InkWell(
                      borderRadius: AppStyle.radius24,
                      onTap: () {
                        AppSettingsController.instance.removeShieldList(item);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey),
                          borderRadius: AppStyle.radius24,
                        ),
                        padding: AppStyle.edgeInsetsH12.copyWith(
                          top: 4,
                          bottom: 4,
                        ),
                        child: Text(
                          item,
                          style: Get.textTheme.bodyMedium,
                        ),
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  void showFollowUserSheet() {
    Utils.showBottomSheet(
      title: "关注列表",
      child: Obx(
        () => Stack(
          children: [
            RefreshIndicator(
              onRefresh: FollowService.instance.loadData,
              child: ListView.builder(
                itemCount: FollowService.instance.liveList.length,
                itemBuilder: (_, i) {
                  var item = FollowService.instance.liveList[i];
                  return Obx(
                    () => FollowUserItem(
                      item: item,
                      playing: rxSite.value.id == item.siteId &&
                          rxRoomId.value == item.roomId,
                      onTap: () {
                        Get.back();
                        resetRoom(
                          Sites.allSites[item.siteId]!,
                          item.roomId,
                        );
                      },
                    ),
                  );
                },
              ),
            ),
            if (Platform.isLinux || Platform.isWindows || Platform.isMacOS)
              Positioned(
                right: 12,
                bottom: 12,
                child: Obx(
                  () => DesktopRefreshButton(
                    refreshing: FollowService.instance.updating.value,
                    onPressed: FollowService.instance.loadData,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  void showAutoExitSheet() {
    if (AppSettingsController.instance.autoExitEnable.value &&
        !delayAutoExit.value) {
      SmartDialog.showToast("已设置了全局定时关闭");
      return;
    }
    Utils.showBottomSheet(
      title: "定时关闭",
      child: ListView(
        children: [
          Obx(
            () => SwitchListTile(
              title: Text(
                "启用定时关闭",
                style: Get.textTheme.titleMedium,
              ),
              value: autoExitEnable.value,
              onChanged: (e) {
                autoExitEnable.value = e;

                setAutoExit();
                //controller.setAutoExitEnable(e);
              },
            ),
          ),
          Obx(
            () => ListTile(
              enabled: autoExitEnable.value,
              title: Text(
                "自动关闭时间：${autoExitMinutes.value ~/ 60}小时${autoExitMinutes.value % 60}分钟",
                style: Get.textTheme.titleMedium,
              ),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                var value = await showTimePicker(
                  context: Get.context!,
                  initialTime: TimeOfDay(
                    hour: autoExitMinutes.value ~/ 60,
                    minute: autoExitMinutes.value % 60,
                  ),
                  initialEntryMode: TimePickerEntryMode.inputOnly,
                  builder: (_, child) {
                    return MediaQuery(
                      data: Get.mediaQuery.copyWith(
                        alwaysUse24HourFormat: true,
                      ),
                      child: child!,
                    );
                  },
                );
                if (value == null || (value.hour == 0 && value.minute == 0)) {
                  return;
                }
                var duration =
                    Duration(hours: value.hour, minutes: value.minute);
                autoExitMinutes.value = duration.inMinutes;
                AppSettingsController.instance
                    .setRoomAutoExitDuration(autoExitMinutes.value);
                //setAutoExitDuration(duration.inMinutes);
                setAutoExit();
              },
            ),
          ),
        ],
      ),
    );
  }

  void openNaviteAPP() async {
    var naviteUrl = "";
    var webUrl = "";
    if (site.id == Constant.kBiliBili) {
      naviteUrl = "bilibili://live/${detail.value?.roomId}";
      webUrl = "https://live.bilibili.com/${detail.value?.roomId}";
    } else if (site.id == Constant.kDouyin) {
      var args = detail.value?.danmakuData as DouyinDanmakuArgs;
      naviteUrl = "snssdk1128://webcast_room?room_id=${args.roomId}";
      webUrl = "https://live.douyin.com/${args.webRid}";
    } else if (site.id == Constant.kHuya) {
      var args = detail.value?.danmakuData as HuyaDanmakuArgs;
      naviteUrl =
          "yykiwi://homepage/index.html?banneraction=https%3A%2F%2Fdiy-front.cdn.huya.com%2Fzt%2Ffrontpage%2Fcc%2Fupdate.html%3Fhyaction%3Dlive%26channelid%3D${args.subSid}%26subid%3D${args.subSid}%26liveuid%3D${args.subSid}%26screentype%3D1%26sourcetype%3D0%26fromapp%3Dhuya_wap%252Fclick%252Fopen_app_guide%26&fromapp=huya_wap/click/open_app_guide";
      webUrl = "https://www.huya.com/${detail.value?.roomId}";
    } else if (site.id == Constant.kDouyu) {
      naviteUrl =
          "douyulink://?type=90001&schemeUrl=douyuapp%3A%2F%2Froom%3FliveType%3D0%26rid%3D${detail.value?.roomId}";
      webUrl = "https://www.douyu.com/${detail.value?.roomId}";
    }
    try {
      await launchUrlString(naviteUrl, mode: LaunchMode.externalApplication);
    } catch (e) {
      Log.logPrint(e);
      SmartDialog.showToast("无法打开APP，将使用浏览器打开");
      await launchUrlString(webUrl, mode: LaunchMode.externalApplication);
    }
  }

  void resetRoom(Site site, String roomId) async {
    if (this.site == site && this.roomId == roomId) {
      return;
    }

    rxSite.value = site;
    rxRoomId.value = roomId;

    // 清除全部消息
    liveDanmaku.stop();
    messages.clear();
    superChats.clear();
    danmakuController?.clear();

    // 重新设置LiveDanmaku
    liveDanmaku = site.liveSite.getDanmaku();

    // 停止播放
    await player.stop();

    // 刷新信息
    loadData();
  }

  void copyErrorDetail() {
    Utils.copyToClipboard('''直播平台：${rxSite.value.name}
房间号：${rxRoomId.value}
错误信息：
${error?.toString()}
----------------
${error?.stackTrace}''');
    SmartDialog.showToast("已复制错误信息");
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.paused) {
      Log.d("进入后台");
      //进入后台，关闭弹幕
      danmakuController?.clear();
      isBackground = true;
    } else
    //返回前台
    if (state == AppLifecycleState.resumed) {
      Log.d("返回前台");
      isBackground = false;
    }
  }

  // 用于启动开播时长计算和更新的函数
  void startLiveDurationTimer() {
    // 如果不是直播状态或者 showTime 为空，则不启动定时器
    if (!(detail.value?.status ?? false) || detail.value?.showTime == null) {
      liveDuration.value = "00:00:00"; // 未开播时显示 00:00:00
      _liveDurationTimer?.cancel();
      return;
    }

    try {
      int startTimeStamp = int.parse(detail.value!.showTime!);
      // 取消之前的定时器
      _liveDurationTimer?.cancel();
      // 创建新的定时器，每秒更新一次
      _liveDurationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        int currentTimeStamp = DateTime.now().millisecondsSinceEpoch ~/ 1000;
        int durationInSeconds = currentTimeStamp - startTimeStamp;

        int hours = durationInSeconds ~/ 3600;
        int minutes = (durationInSeconds % 3600) ~/ 60;
        int seconds = durationInSeconds % 60;

        String formattedDuration =
            '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
        liveDuration.value = formattedDuration;
      });
    } catch (e) {
      liveDuration.value = "--:--:--"; // 错误时显示 --:--:--
    }
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    scrollController.removeListener(scrollListener);
    autoExitTimer?.cancel();

    liveDanmaku.stop();
    danmakuController = null;
    _danmakuFlushTimer?.cancel();
    _danmakuFlushTimer = null;
    _danmakuAggregator.clear();
    hotDanmakuWords.clear();
    _clearDanmuDedupeState();
    _cancelPendingDanmakuTimers();
    _liveDurationTimer?.cancel(); // 页面关闭时取消定时器
    _playbackWatchdogTimer?.cancel();
    _playbackWatchdogTimer = null;
    super.onClose();
  }
}
