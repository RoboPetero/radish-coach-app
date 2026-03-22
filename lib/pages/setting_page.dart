import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:radish_coach_app/config/coze_realtime_voice_config.dart';
import 'package:xjj_app_base/xjj_app_base.dart';
import '../controllers/settings_controller.dart';
import '../widgets/ReadonlyWebview.dart';

class SettingsFormPage extends GetView<SettingsController> {
  final _formKey = GlobalKey<FormState>();
  static const Color _primaryColor = Color(0xFF4C66FD);

  SettingsFormPage({super.key});

  Widget _buildPickerField({
    required BuildContext context,
    required String label,
    required String value,
    bool isPlaceholder = false,
    required VoidCallback onTap,
  }) {
    final TextStyle valueTextStyle = (Theme.of(context).textTheme.bodyLarge ??
            const TextStyle(fontSize: 16, color: Color(0xFF333333)))
        .copyWith(
      color: isPlaceholder ? const Color(0xFF9CA3AF) : const Color(0xFF333333),
      decoration: TextDecoration.none,
      decorationColor: Colors.transparent,
    );
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(15),
        ),
        child: Row(
          children: [
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  style: const TextStyle(
                    color: Colors.black87,
                    fontSize: 16,
                    decoration: TextDecoration.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.right,
                  style: valueTextStyle,
                ),
              ),
            ),
            const SizedBox(width: 8),
            const Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: Color(0xFF999999),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showWheelPicker({
    required BuildContext context,
    required String title,
    required List<String> options,
    required int initialIndex,
    required ValueChanged<int> onConfirmed,
  }) async {
    if (options.isEmpty) {
      return;
    }

    final int safeInitialIndex = initialIndex < 0
        ? 0
        : (initialIndex >= options.length ? options.length - 1 : initialIndex);
    final FixedExtentScrollController scrollController =
        FixedExtentScrollController(initialItem: safeInitialIndex);
    int selectedIndex = safeInitialIndex;

    await showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext popupContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return Container(
              height: 340,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  Container(
                    height: 52,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(popupContext).pop(),
                          child: const Text(
                            '取消',
                            style: TextStyle(
                              color: Color(0xFF666666),
                              fontSize: 16,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF333333),
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            onConfirmed(selectedIndex);
                            Navigator.of(popupContext).pop();
                          },
                          child: const Text(
                            '确定',
                            style: TextStyle(
                              color: _primaryColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFEDEDED)),
                  Expanded(
                    child: CupertinoPicker(
                      itemExtent: 44,
                      useMagnifier: true,
                      magnification: 1.08,
                      squeeze: 1.1,
                      scrollController: scrollController,
                      selectionOverlay: Container(
                        decoration: const BoxDecoration(
                          border: Border(
                            top: BorderSide(color: Color(0xFFD8DEE8), width: 1),
                            bottom:
                                BorderSide(color: Color(0xFFD8DEE8), width: 1),
                          ),
                        ),
                      ),
                      onSelectedItemChanged: (int index) {
                        setState(() {
                          selectedIndex = index;
                        });
                      },
                      children: options
                          .map(
                            (String text) => Center(
                              child: Text(
                                text,
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: text == options[selectedIndex]
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: text == options[selectedIndex]
                                      ? _primaryColor
                                      : const Color(0xFF333333),
                                  decoration: TextDecoration.none,
                                  decorationColor: Colors.transparent,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _showInjuryPicker({
    required BuildContext context,
    required SettingsController controller,
  }) async {
    final Set<String> draftSelection = controller.sportInjuries.toSet();

    await showCupertinoModalPopup<void>(
      context: context,
      builder: (BuildContext popupContext) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return Container(
              height: 420,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Column(
                children: [
                  Container(
                    height: 52,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(popupContext).pop(),
                          child: const Text(
                            '取消',
                            style: TextStyle(
                              color: Color(0xFF666666),
                              fontSize: 16,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                        const Expanded(
                          child: Text(
                            '选择伤病情况',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF333333),
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            controller
                                .setSportInjuries(draftSelection.toList());
                            Navigator.of(popupContext).pop();
                          },
                          child: const Text(
                            '确定',
                            style: TextStyle(
                              color: _primaryColor,
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              decoration: TextDecoration.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: Color(0xFFEDEDED)),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      itemCount: SettingsController.injuryOptions.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (BuildContext context, int index) {
                        final String injury =
                            SettingsController.injuryOptions[index];
                        final bool isSelected = draftSelection.contains(injury);
                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              if (isSelected) {
                                draftSelection.remove(injury);
                              } else {
                                draftSelection.add(injury);
                              }
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? const Color(0xFFF2F6FF)
                                  : const Color(0xFFF8F9FC),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: isSelected
                                    ? _primaryColor
                                    : const Color(0xFFE5E7EB),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    injury,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: const Color(0xFF333333),
                                    ),
                                  ),
                                ),
                                Icon(
                                  isSelected
                                      ? CupertinoIcons.check_mark_circled_solid
                                      : CupertinoIcons.circle,
                                  color: isSelected
                                      ? _primaryColor
                                      : const Color(0xFFB8C0CC),
                                  size: 22,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final SettingsController controller = Get.put(SettingsController());
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        iconTheme: const IconThemeData(
          color: Color(0xFF333333),
        ),
        backgroundColor: const Color(0xFFDFF1FF),
        title: const Text(
          '设置',
          style: TextStyle(
            fontSize: 17,
            color: Color(0xFF333333),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Obx(() {
        final wc = TextEditingController();
        wc.text =
            controller.openId.value.isEmpty ? '未绑定' : controller.openId.value;
        final TextStyle formValueTextStyle =
            Theme.of(context).textTheme.bodyLarge ??
                const TextStyle(fontSize: 16, color: Color(0xFF333333));
        final CozeRealtimeVoiceOption selectedVoice =
            CozeRealtimeVoiceConfig.voiceOptions.firstWhere(
          (CozeRealtimeVoiceOption option) =>
              option.voiceId == controller.realtimeVoiceId,
          orElse: () => CozeRealtimeVoiceConfig.voiceOptions.first,
        );
        final int selectedVoiceIndex = CozeRealtimeVoiceConfig.voiceOptions
            .indexWhere((CozeRealtimeVoiceOption option) {
          return option.voiceId == controller.realtimeVoiceId;
        });
        final List<String> heightOptions = List<String>.generate(
          101,
          (int index) => '${index + 120} cm',
        );
        final List<String> ageOptions = List<String>.generate(
          91,
          (int index) => '${index + 10} 岁',
        );
        final List<String> weightOptions = List<String>.generate(
          171,
          (int index) => '${index + 30} kg',
        );
        final List<String> bodyFatOptions = List<String>.generate(
          58,
          (int index) => '${index + 3} %',
        );
        return Container(
          padding: const EdgeInsets.all(14.0),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xFFDFF1FF),
                Color(0xFFF7F1FF),
              ],
            ),
          ),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Column(
                          children: [
                            GestureDetector(
                              onTap: controller.isUploading
                                  ? null
                                  : controller.photoSelect,
                              child: Stack(
                                children: [
                                  (controller.avatar.isNotEmpty)
                                      ? CachedNetworkImage(
                                          width: 106,
                                          height: 106,
                                          imageUrl: controller.avatar,
                                          imageBuilder:
                                              (context, imageProvider) =>
                                                  CircleAvatar(
                                            radius: 50,
                                            backgroundImage: imageProvider,
                                            backgroundColor: Colors.white,
                                          ),
                                        )
                                      : const CircleAvatar(
                                          radius: 50,
                                          backgroundColor: Colors.white,
                                          child: Icon(
                                            Icons.person,
                                            size: 50,
                                          )),
                                  Positioned(
                                    right: 0,
                                    bottom: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF4C66FD),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.camera_alt,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                  if (controller.isUploading)
                                    const Positioned(
                                      top: 0,
                                      left: 0,
                                      right: 0,
                                      bottom: 0,
                                      child: CircularProgressIndicator(),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              '更换头像',
                              style: TextStyle(
                                fontSize: 14,
                                color: Color(0xFF333333),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          textAlign: TextAlign.right,
                          style: formValueTextStyle,
                          controller: controller.nicknameController,
                          decoration: InputDecoration(
                            prefixText: '昵称',
                            prefixStyle: const TextStyle(color: Colors.black87),
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                            // 固定显示 label
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(15),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                          ),
                          onChanged: controller.setNickname,
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          onTap: () async {
                            if (controller.loginType == 2 &&
                                controller.mobileController.text.isEmpty) {
                              controller.bindMobile();
                            }
                          },
                          readOnly: true,
                          controller: controller.mobileController,
                          textAlign: TextAlign.right,
                          decoration: InputDecoration(
                            prefixText: '手机号码',
                            prefixStyle: const TextStyle(color: Colors.black87),
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                            // 固定显示 label
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(15),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                          ),
                          onChanged: controller.setPhoneNumber,
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return '请输入手机号码';
                            }
                            if (!controller.isValidPhoneNumber(value)) {
                              return "请输入正确的手机号";
                            }

                            return null;
                          },
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          onTap: () async {
                            if (controller.loginType == 1 && wc.text.isEmpty) {
                              controller.bindWechat();
                            }
                          },
                          readOnly: true,
                          style: const TextStyle(fontSize: 12),
                          controller: wc,
                          textAlign: TextAlign.right,
                          decoration: InputDecoration(
                            floatingLabelBehavior: FloatingLabelBehavior.always,
                            // 固定显示 label
                            prefixText: '微信',
                            prefixStyle: const TextStyle(color: Colors.black87),
                            filled: true,
                            fillColor: Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(15),
                              borderSide: BorderSide.none,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 12),
                          ),
                        ),
                        const SizedBox(height: 20),
                        _buildPickerField(
                          context: context,
                          label: '实时语音音色',
                          value: selectedVoice.name,
                          onTap: () {
                            _showWheelPicker(
                              context: context,
                              title: '选择实时语音音色',
                              options: CozeRealtimeVoiceConfig.voiceOptions
                                  .map((CozeRealtimeVoiceOption option) =>
                                      option.name)
                                  .toList(),
                              initialIndex: selectedVoiceIndex < 0
                                  ? 0
                                  : selectedVoiceIndex,
                              onConfirmed: (int index) {
                                final String voiceId = CozeRealtimeVoiceConfig
                                    .voiceOptions[index].voiceId;
                                controller.setRealtimeVoiceId(voiceId);
                              },
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.55),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Padding(
                                padding: EdgeInsets.only(left: 8, bottom: 10),
                                child: Text(
                                  '运动信息设置',
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF586472),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              _buildPickerField(
                                context: context,
                                label: '性别',
                                value: controller.sportGender,
                                onTap: () {
                                  _showWheelPicker(
                                    context: context,
                                    title: '选择性别',
                                    options: SettingsController.genderOptions,
                                    initialIndex: SettingsController
                                        .genderOptions
                                        .indexOf(controller.sportGender),
                                    onConfirmed: (int index) {
                                      controller.setSportGender(
                                        SettingsController.genderOptions[index],
                                      );
                                    },
                                  );
                                },
                              ),
                              const SizedBox(height: 10),
                              _buildPickerField(
                                context: context,
                                label: '身高',
                                value: controller.sportHeightCm == null
                                    ? '未设置'
                                    : '${controller.sportHeightCm} cm',
                                isPlaceholder: controller.sportHeightCm == null,
                                onTap: () {
                                  _showWheelPicker(
                                    context: context,
                                    title: '选择身高',
                                    options: heightOptions,
                                    initialIndex:
                                        (controller.sportHeightCm ?? 170) - 120,
                                    onConfirmed: (int index) {
                                      controller.setSportHeightCm(index + 120);
                                    },
                                  );
                                },
                              ),
                              const SizedBox(height: 10),
                              _buildPickerField(
                                context: context,
                                label: '年龄',
                                value: controller.sportAgeY == null
                                    ? '未设置'
                                    : '${controller.sportAgeY} 岁',
                                isPlaceholder: controller.sportAgeY == null,
                                onTap: () {
                                  _showWheelPicker(
                                    context: context,
                                    title: '选择年龄',
                                    options: ageOptions,
                                    initialIndex:
                                        (controller.sportAgeY ?? 25) - 10,
                                    onConfirmed: (int index) {
                                      controller.setSportAgeY(index + 10);
                                    },
                                  );
                                },
                              ),
                              const SizedBox(height: 10),
                              _buildPickerField(
                                context: context,
                                label: '体重',
                                value: '${controller.sportWeightKg} kg',
                                onTap: () {
                                  _showWheelPicker(
                                    context: context,
                                    title: '选择体重',
                                    options: weightOptions,
                                    initialIndex: controller.sportWeightKg - 30,
                                    onConfirmed: (int index) {
                                      controller.setSportWeightKg(index + 30);
                                    },
                                  );
                                },
                              ),
                              const SizedBox(height: 10),
                              _buildPickerField(
                                context: context,
                                label: '体脂率',
                                value: controller.sportBodyFatPercent == null
                                    ? '未设置'
                                    : '${controller.sportBodyFatPercent} %',
                                isPlaceholder:
                                    controller.sportBodyFatPercent == null,
                                onTap: () {
                                  _showWheelPicker(
                                    context: context,
                                    title: '选择体脂率',
                                    options: bodyFatOptions,
                                    initialIndex:
                                        (controller.sportBodyFatPercent ?? 20) -
                                            3,
                                    onConfirmed: (int index) {
                                      controller
                                          .setSportBodyFatPercent(index + 3);
                                    },
                                  );
                                },
                              ),
                              const SizedBox(height: 10),
                              _buildPickerField(
                                context: context,
                                label: '训练经验',
                                value:
                                    controller.sportTrainingExperience.isEmpty
                                        ? '未设置'
                                        : controller.sportTrainingExperience,
                                isPlaceholder:
                                    controller.sportTrainingExperience.isEmpty,
                                onTap: () {
                                  final int trainingExperienceIndex =
                                      SettingsController
                                          .trainingExperienceOptions
                                          .indexOf(
                                    controller.sportTrainingExperience,
                                  );
                                  _showWheelPicker(
                                    context: context,
                                    title: '选择训练经验',
                                    options: SettingsController
                                        .trainingExperienceOptions,
                                    initialIndex: trainingExperienceIndex < 0
                                        ? 0
                                        : trainingExperienceIndex,
                                    onConfirmed: (int index) {
                                      controller.setSportTrainingExperience(
                                        SettingsController
                                            .trainingExperienceOptions[index],
                                      );
                                    },
                                  );
                                },
                              ),
                              const SizedBox(height: 10),
                              _buildPickerField(
                                context: context,
                                label: '伤病情况',
                                value: controller.sportInjuriesDisplay,
                                onTap: () {
                                  _showInjuryPicker(
                                    context: context,
                                    controller: controller,
                                  );
                                },
                              ),
                              const SizedBox(height: 10),
                              _buildPickerField(
                                context: context,
                                label: '训练强度',
                                value: controller.sportTrainingIntensity,
                                onTap: () {
                                  _showWheelPicker(
                                    context: context,
                                    title: '选择训练强度',
                                    options: SettingsController
                                        .trainingIntensityOptions,
                                    initialIndex: SettingsController
                                        .trainingIntensityOptions
                                        .indexOf(
                                            controller.sportTrainingIntensity),
                                    onConfirmed: (int index) {
                                      controller.setSportTrainingIntensity(
                                        SettingsController
                                            .trainingIntensityOptions[index],
                                      );
                                    },
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Padding(
                              padding: EdgeInsets.only(left: 16.0, bottom: 8.0),
                            ),
                            Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                children: [
                                  ListTile(
                                    title: const Text(
                                      '隐私政策',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFF586472),
                                      ),
                                    ),
                                    trailing: const Icon(
                                        Icons.arrow_forward_ios,
                                        size: 12),
                                    onTap: () {
                                      Get.to(() => ReadonlyWebview(
                                            htmlStr:
                                                controller.privacyPolicyContent,
                                            title:
                                                controller.privacyPolicyTitle,
                                          ));
                                    },
                                  ),
                                  const Divider(
                                    height: 1,
                                    thickness: 1,
                                    indent: 16,
                                    endIndent: 16,
                                    color: Color(0xFFEEEEEE),
                                  ),
                                  ListTile(
                                    title: const Text(
                                      '用户协议',
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFF586472),
                                      ),
                                    ),
                                    trailing: const Icon(
                                        Icons.arrow_forward_ios,
                                        size: 12),
                                    onTap: () {
                                      Get.to(() => ReadonlyWebview(
                                            htmlStr:
                                                controller.userAgreementContent,
                                            title:
                                                controller.userAgreementTitle,
                                          ));
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),

                        // 替换原来"保存"和"退出登录"按钮部分的代码
                        const SizedBox(height: 64),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Obx(() => GestureDetector(
                                  onTap: (controller.isLoading ||
                                          controller.isUploading)
                                      ? null
                                      : () {
                                          if (_formKey.currentState!
                                              .validate()) {
                                            MyBaseUtil.hideKeyboard();
                                            FocusScope.of(context).unfocus();
                                            controller.updateUser();
                                          }
                                        },
                                  child: Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(15),
                                      gradient: const LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Color(0xFF4C66FD),
                                          Color(0xFF724AFB),
                                        ],
                                      ),
                                    ),
                                    width: 140,
                                    height: 50,
                                    child: Center(
                                      child: controller.isLoading
                                          ? const CircularProgressIndicator(
                                              color: Colors.white)
                                          : const Text(
                                              '保存',
                                              style: TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.white,
                                              ),
                                            ),
                                    ),
                                  ),
                                )),

                            const SizedBox(width: 20),

                            // 添加注销账户按钮
                            GestureDetector(
                              onTap: () {
                                Get.dialog(
                                  AlertDialog(
                                    title: const Text('注销账户'),
                                    content: const Text('您确定要注销此账户吗？'),
                                    actions: [
                                      TextButton(
                                        onPressed: () {
                                          Get.back();
                                        },
                                        child: const Text('取消'),
                                      ),
                                      TextButton(
                                        onPressed: () {
                                          Get.back();
                                          // 注销
                                          controller.logoutUser();
                                        },
                                        child: const Text('确认',
                                            style:
                                                TextStyle(color: Colors.red)),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              child: Container(
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(15),
                                  color: Colors.white,
                                  border:
                                      Border.all(color: Colors.red, width: 1),
                                ),
                                width: 140,
                                height: 50,
                                child: const Center(
                                  child: Text(
                                    '注销账户',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.red,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }
}
