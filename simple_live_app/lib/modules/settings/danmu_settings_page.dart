import 'package:flutter/material.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:simple_live_app/app/app_style.dart';
import 'package:simple_live_app/app/controller/app_settings_controller.dart';
import 'package:simple_live_app/app/sites.dart';
import 'package:simple_live_app/routes/route_path.dart';
import 'package:simple_live_app/widgets/settings/settings_action.dart';
import 'package:simple_live_app/widgets/settings/settings_card.dart';
import 'package:simple_live_app/widgets/settings/settings_menu.dart';
import 'package:simple_live_app/widgets/settings/settings_number.dart';
import 'package:simple_live_app/widgets/settings/settings_switch.dart';

class DanmuSettingsPage extends StatelessWidget {
  const DanmuSettingsPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("弹幕设置"),
      ),
      body: ListView(
        padding: AppStyle.edgeInsetsA12,
        children: const [
          DanmuSettingsView(),
        ],
      ),
    );
  }
}

class DanmuSettingsView extends GetView<AppSettingsController> {
  final Function()? onTapDanmuShield;
  final DanmakuController? danmakuController;

  /// 当前平台 ID；在直播间设置里传入时显示「平台补偿」
  final String? siteId;
  const DanmuSettingsView({
    this.onTapDanmuShield,
    this.danmakuController,
    this.siteId,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: AppStyle.edgeInsetsA12.copyWith(top: 0),
          child: Text(
            "弹幕屏蔽",
            style: Get.textTheme.titleSmall,
          ),
        ),
        SettingsCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SettingsAction(
                title: "关键词屏蔽",
                onTap: onTapDanmuShield ??
                    () => Get.toNamed(RoutePath.kSettingsDanmuShield),
              ),
            ],
          ),
        ),
        Padding(
          padding: AppStyle.edgeInsetsA12.copyWith(top: 24),
          child: Text(
            "弹幕设置",
            style: Get.textTheme.titleSmall,
          ),
        ),
        SettingsCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Obx(
                () => SettingsSwitch(
                  title: "默认开关",
                  value: controller.danmuEnable.value,
                  onChanged: (e) {
                    controller.setDanmuEnable(e);
                  },
                ),
              ),
              AppStyle.divider,
              Obx(
                () => SettingsSwitch(
                  title: "合并重复弹幕",
                  subtitle:
                      "重复内容聚合到播放器热词条（${controller.danmuMergeWindow.value} 秒）",
                  value: controller.danmuMergeEnable.value,
                  onChanged: (e) {
                    controller.setDanmuMergeEnable(e);
                  },
                ),
              ),
              Obx(
                () {
                  if (!controller.danmuMergeEnable.value) {
                    return const SizedBox.shrink();
                  }
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AppStyle.divider,
                      SettingsMenu<int>(
                        title: "热词条位置",
                        value: controller.danmuMergePosition.value,
                        valueMap: const {
                          0: "左上",
                          1: "右上",
                          2: "左下",
                          3: "右下",
                        },
                        onChanged: controller.setDanmuMergePosition,
                      ),
                      AppStyle.divider,
                      SettingsNumber(
                        title: "聚合时间窗",
                        subtitle: "同一内容在该时间窗内重复才计入热词",
                        value: controller.danmuMergeWindow.value,
                        min: 1,
                        max: 10,
                        unit: " 秒",
                        onChanged: controller.setDanmuMergeWindow,
                      ),
                      AppStyle.divider,
                      SettingsNumber(
                        title: "最少重复条数",
                        subtitle: "达到该条数才进入热词条",
                        value: controller.danmuMergeMinCount.value,
                        min: 2,
                        max: 10,
                        onChanged: controller.setDanmuMergeMinCount,
                      ),
                      AppStyle.divider,
                      SettingsNumber(
                        title: "最大热词数",
                        subtitle: "热词条最多展示的条数",
                        value: controller.danmuMergeMaxWords.value,
                        min: 1,
                        max: 10,
                        onChanged: controller.setDanmuMergeMaxWords,
                      ),
                      AppStyle.divider,
                      SettingsNumber(
                        title: "热词字号",
                        value: controller.danmuMergeFontSize.value,
                        min: 8,
                        max: 24,
                        onChanged: controller.setDanmuMergeFontSize,
                      ),
                      AppStyle.divider,
                      SettingsNumber(
                        title: "热词条最大宽度",
                        value: controller.danmuMergeMaxWidth.value,
                        min: 100,
                        max: 320,
                        step: 20,
                        onChanged: controller.setDanmuMergeMaxWidth,
                      ),
                      AppStyle.divider,
                      SettingsNumber(
                        title: "背景不透明度",
                        value: controller.danmuMergeOpacity.value,
                        min: 20,
                        max: 100,
                        step: 5,
                        unit: "%",
                        onChanged: controller.setDanmuMergeOpacity,
                      ),
                    ],
                  );
                },
              ),
              AppStyle.divider,
              Obx(
                () => SettingsNumber(
                  title: "显示区域",
                  value: (controller.danmuArea.value * 100).toInt(),
                  min: 10,
                  max: 100,
                  step: 10,
                  unit: "%",
                  onChanged: (e) {
                    controller.setDanmuArea(e / 100.0);
                    updateDanmuOption(
                      danmakuController?.option.copyWith(area: e / 100.0),
                    );
                  },
                ),
              ),
              AppStyle.divider,
              Obx(
                () => SettingsNumber(
                  title: "不透明度",
                  value: (controller.danmuOpacity.value * 100).toInt(),
                  min: 10,
                  max: 100,
                  step: 10,
                  unit: "%",
                  onChanged: (e) {
                    controller.setDanmuOpacity(e / 100.0);
                    updateDanmuOption(
                      danmakuController?.option.copyWith(opacity: e / 100.0),
                    );
                  },
                ),
              ),
              AppStyle.divider,
              Obx(
                () => SettingsNumber(
                  title: "字体大小",
                  value: controller.danmuSize.toInt(),
                  min: 8,
                  max: 48,
                  onChanged: (e) {
                    controller.setDanmuSize(e.toDouble());
                    updateDanmuOption(
                      danmakuController?.option
                          .copyWith(fontSize: e.toDouble()),
                    );
                  },
                ),
              ),
              AppStyle.divider,
              Obx(
                () => SettingsNumber(
                  title: "字体粗细",
                  value: controller.danmuFontWeight.value,
                  min: 1,
                  max: 9,
                  step: 1,
                  displayValue: [
                    "极细",
                    "很细",
                    "细",
                    "正常",
                    "小粗",
                    "偏粗",
                    "粗",
                    "很粗",
                    "极粗"
                  ][controller.danmuFontWeight.value - 1]
                      .toString(),
                  onChanged: (e) {
                    controller.setDanmuFontWeight(e);
                    updateDanmuOption(
                      danmakuController?.option.copyWith(
                        fontWeight: e,
                      ),
                    );
                  },
                ),
              ),
              AppStyle.divider,
              Obx(
                () => SettingsNumber(
                  title: "滚动速度",
                  subtitle: "弹幕持续时间(秒)，越小速度越快",
                  value: controller.danmuSpeed.toInt(),
                  min: 4,
                  max: 20,
                  onChanged: (e) {
                    controller.setDanmuSpeed(e.toDouble());
                    updateDanmuOption(
                      danmakuController?.option.copyWith(duration: e.toInt()),
                    );
                  },
                ),
              ),
              // AppStyle.divider,
              // Obx(
              //   () => SettingsNumber(
              //     title: "字体描边",
              //     value: controller.danmuStrokeWidth.toInt(),
              //     min: 0,
              //     max: 10,
              //     onChanged: (e) {
              //       controller.setDanmuStrokeWidth(e.toDouble());
              //       updateDanmuOption(
              //         danmakuController?.option
              //             .copyWith(strokeWidth: e.toDouble()),
              //       );
              //     },
              //   ),
              // ),
              AppStyle.divider,
              Obx(
                () => SettingsNumber(
                  title: "顶部边距",
                  subtitle: "曲面屏显示不全可设置此选项",
                  value: controller.danmuTopMargin.toInt(),
                  min: 0,
                  max: 48,
                  step: 4,
                  onChanged: (e) {
                    controller.setDanmuTopMargin(e.toDouble());
                  },
                ),
              ),
              AppStyle.divider,
              Obx(
                () => SettingsNumber(
                  title: "底部边距",
                  subtitle: "曲面屏显示不全可设置此选项",
                  value: controller.danmuBottomMargin.toInt(),
                  min: 0,
                  max: 48,
                  step: 4,
                  onChanged: (e) {
                    controller.setDanmuBottomMargin(e.toDouble());
                  },
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: AppStyle.edgeInsetsA12.copyWith(top: 24),
          child: Text(
            "过滤与延迟",
            style: Get.textTheme.titleSmall,
          ),
        ),
        SettingsCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Obx(
                () => SettingsSwitch(
                  title: "重复弹幕过滤",
                  subtitle: controller.danmuDedupeStrictMode
                      ? "刷屏严父：不同用户重复发同一句也只显示一次"
                      : "普通：同一用户在最近若干条内重复发同一句只显示一次",
                  value: controller.danmuDedupeEnable.value,
                  onChanged: controller.setDanmuDedupeEnable,
                ),
              ),
              AppStyle.divider,
              Obx(
                () => SettingsMenu<int>(
                  title: "过滤模式",
                  subtitle: "刷屏严父会忽略用户，只按弹幕内容去重",
                  value: controller.danmuDedupeMode.value,
                  valueMap: const {
                    AppSettingsController.kDanmuDedupeModeUser: "普通",
                    AppSettingsController.kDanmuDedupeModeStrict: "刷屏严父",
                  },
                  onChanged: controller.setDanmuDedupeMode,
                ),
              ),
              AppStyle.divider,
              Obx(() {
                final strictMode = controller.danmuDedupeStrictMode;
                return SettingsNumber(
                  title: "过滤窗口",
                  subtitle: strictMode
                      ? "严父默认 10 条；超过 20 条可能会让弹幕明显变少"
                      : "默认 10 条；窗口越大越容易过滤刷屏",
                  value: controller.danmuDedupeWindow.value,
                  min: controller.danmuDedupeWindowMin,
                  max: AppSettingsController.kDanmuDedupeMaxWindow,
                  onChanged: (e) {
                    controller.setDanmuDedupeWindow(e);
                    if (controller.danmuDedupeStrictMode &&
                        controller.danmuDedupeWindow.value >
                            AppSettingsController.kDanmuDedupeStrictWarnWindow) {
                      SmartDialog.showToast("过滤窗口超过 20 条后，弹幕可能会明显变少");
                    }
                  },
                );
              }),
              Obx(() {
                if (controller.danmuDedupeStrictMode) {
                  return const SizedBox.shrink();
                }
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppStyle.divider,
                    SettingsNumber(
                      title: "过滤步长",
                      subtitle: "默认 2；数值越大检查窗口移动越少",
                      value: controller.danmuDedupeStep.value,
                      min: 1,
                      max: 20,
                      onChanged: controller.setDanmuDedupeStep,
                    ),
                  ],
                );
              }),
              AppStyle.divider,
              Obx(
                () => SettingsNumber(
                  title: siteId == null ? "全局弹幕延迟" : "全局延迟兜底",
                  subtitle: "单位毫秒，适合不同平台节奏不同或网络抖动时微调",
                  value: controller.danmuDelayMs.value,
                  min: 0,
                  max: 5000,
                  step: 100,
                  unit: "ms",
                  onChanged: (e) => controller.setDanmuDelayMs(e),
                ),
              ),
              if (siteId != null) ...[
                AppStyle.divider,
                Obx(
                  () => SettingsNumber(
                    title: "${Sites.allSites[siteId]?.name ?? siteId} 平台补偿",
                    subtitle: "只对当前平台生效，会覆盖全局延迟",
                    value: controller.getDanmuDelayMs(siteId),
                    min: 0,
                    max: 5000,
                    step: 100,
                    unit: "ms",
                    onChanged: (e) => controller.setDanmuDelayMs(
                      e,
                      siteId: siteId,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  void updateDanmuOption(DanmakuOption? option) {
    if (danmakuController == null || option == null) return;
    danmakuController!.updateOption(option);
  }
}
