import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:canvas_danmaku/canvas_danmaku.dart';
import 'package:simple_live_app/app/app_style.dart';
import 'package:simple_live_app/app/controller/app_settings_controller.dart';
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
  const DanmuSettingsView({
    this.onTapDanmuShield,
    this.danmakuController,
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
      ],
    );
  }

  void updateDanmuOption(DanmakuOption? option) {
    if (danmakuController == null || option == null) return;
    danmakuController!.updateOption(option);
  }
}
