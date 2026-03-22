import 'dart:io';
import 'package:flutter/cupertino.dart';
import 'package:fluwx/fluwx.dart';
import 'package:radish_coach_app/controllers/my_controller.dart';
import 'package:radish_coach_app/config/coze_realtime_voice_config.dart';
import 'package:wechat_assets_picker/wechat_assets_picker.dart';
import 'package:xjj_app_base/xjj_app_base.dart';
import 'package:radish_coach_app/api/radish_api.dart';
import 'package:radish_coach_app/model/req/login_req.dart';
import 'package:radish_coach_app/model/req/login_social_req.dart';
import 'package:radish_coach_app/model/req/send_msg_code_req.dart';
import 'package:radish_coach_app/model/req/update_user_req.dart';
import 'package:radish_coach_app/util/device_permission_util.dart';
import 'package:radish_coach_app/util/device_util.dart';
import 'package:radish_coach_app/widgets/fullDialog.dart';
import 'package:radish_coach_app/pages/login/login_page.dart';
import '../services/cache_service.dart';
import '../services/local_profile_service.dart';

class SettingsController extends GetxController {
  static const List<String> genderOptions = LocalProfileService.genderOptions;
  static const List<String> trainingExperienceOptions =
      LocalProfileService.trainingExperienceOptions;
  static const List<String> trainingIntensityOptions =
      LocalProfileService.trainingIntensityOptions;
  static const List<String> injuryOptions = LocalProfileService.injuryOptions;

  final _nickname = ''.obs;
  final _phoneNumber = ''.obs;
  final _wechat = ''.obs;
  final _avatar = ''.obs;
  final Rxn<File> _localAvatar = Rxn<File>();
  final _isLoading = false.obs;
  final _isUploading = false.obs;
  final _isUpdate = false.obs;
  final _realtimeVoiceId = CozeRealtimeVoiceConfig.defaultVoiceId.obs;
  final _sportGender = genderOptions.first.obs;
  final Rxn<int> _sportHeightCm = Rxn<int>();
  final Rxn<int> _sportAgeY = Rxn<int>();
  final _sportWeightKg = 60.obs;
  final Rxn<int> _sportBodyFatPercent = Rxn<int>();
  final _sportTrainingExperience = ''.obs;
  final _sportTrainingIntensity = trainingIntensityOptions[1].obs;
  final RxList<String> _sportInjuries = <String>[].obs;
  final openId = "".obs;
  int loginType = -1;
  String get nickname => _nickname.value;
  String get phoneNumber => _phoneNumber.value;
  String get wechat => _wechat.value;
  String get avatar => _avatar.value;
  File? get localAvatar => _localAvatar.value;
  bool get isLoading => _isLoading.value;
  bool get isUploading => _isUploading.value;
  bool get isUpdate => _isUpdate.value;
  String get realtimeVoiceId => _realtimeVoiceId.value;
  String get sportGender => _sportGender.value;
  int? get sportHeightCm => _sportHeightCm.value;
  int? get sportAgeY => _sportAgeY.value;
  int get sportWeightKg => _sportWeightKg.value;
  int? get sportBodyFatPercent => _sportBodyFatPercent.value;
  String get sportTrainingExperience => _sportTrainingExperience.value;
  String get sportTrainingIntensity => _sportTrainingIntensity.value;
  List<String> get sportInjuries => _sportInjuries.toList(growable: false);
  String get sportInjuriesDisplay =>
      LocalProfileService.formatInjuries(_sportInjuries);
  String privacyPolicyContent = '';
  String privacyPolicyTitle = '';
  String userAgreementContent = '';
  String userAgreementTitle = '';

  void setNickname(String value) => _nickname.value = value;
  void setPhoneNumber(String value) => _phoneNumber.value = value;
  void setWechat(String value) => _wechat.value = value;
  void setAvatar(String value) => _avatar.value = value;
  void setLocalAvatar(File value) => _localAvatar.value = value;
  void setIsUploading(bool value) => _isUploading.value = value;
  void setIsUpdate(bool value) => _isUpdate.value = value;
  void setRealtimeVoiceId(String value) {
    final String normalized = CozeRealtimeVoiceConfig.normalizeVoiceId(value);
    _realtimeVoiceId.value = normalized;
    _saveRealtimeVoiceId(normalized);
  }

  void setSportGender(String value) {
    _sportGender.value = _normalizeGender(value);
    _saveSportInfo();
  }

  void setSportHeightCm(int value) {
    _sportHeightCm.value = value.clamp(120, 220);
    _saveSportInfo();
  }

  void setSportAgeY(int value) {
    _sportAgeY.value = value.clamp(10, 100);
    _saveSportInfo();
  }

  void setSportWeightKg(int value) {
    _sportWeightKg.value = value.clamp(30, 200);
    _saveSportInfo();
  }

  void setSportBodyFatPercent(int value) {
    _sportBodyFatPercent.value = value.clamp(3, 60);
    _saveSportInfo();
  }

  void setSportTrainingExperience(String value) {
    _sportTrainingExperience.value = _normalizeTrainingExperience(value);
    _saveSportInfo();
  }

  void setSportTrainingIntensity(String value) {
    _sportTrainingIntensity.value = _normalizeTrainingIntensity(value);
    _saveSportInfo();
  }

  void setSportInjuries(List<String> values) {
    _sportInjuries.assignAll(LocalProfileService.normalizeInjuries(values));
    _saveSportInfo();
  }

  Fluwx fluwx = Fluwx();
  final MyController _myController = Get.find<MyController>();
  final nicknameController = TextEditingController();
  final mobileController = TextEditingController();

  @override
  void onInit() async {
    super.onInit();
    print("nickname: $nickname");
    _nickname.value = _myController.user?.nickname ?? '';
    _avatar.value = _myController.user?.avatar ?? '';
    nicknameController.text = _nickname.value;
    print("mobile: ${_myController.user?.mobile}");
    mobileController.text = _myController.user?.mobile ?? '';
    // 监听变化同步到状态
    nicknameController.addListener(() {
      setNickname(nicknameController.text);
    });
    await _loadRealtimeVoiceId();
    await _loadSportInfo();

    final cache = Get.find<CacheService>();
    final cachedPrivacy = cache.get<Map<String, String>>('notice_privacy');
    final cachedAgreement = cache.get<Map<String, String>>('notice_agreement');

    if (cachedPrivacy != null) {
      privacyPolicyContent = cachedPrivacy['content'] ?? '';
      privacyPolicyTitle = cachedPrivacy['title'] ?? '';
    } else if (privacyPolicyContent.isEmpty) {
      await RadishApi.getNotice(1).then((value) {
        privacyPolicyContent = value.content;
        privacyPolicyTitle = value.title;
        cache.set(
            'notice_privacy', {'content': value.content, 'title': value.title},
            ttl: CacheService.noticeTTL);
      });
    }

    if (cachedAgreement != null) {
      userAgreementContent = cachedAgreement['content'] ?? '';
      userAgreementTitle = cachedAgreement['title'] ?? '';
    } else if (userAgreementContent.isEmpty) {
      await RadishApi.getNotice(2).then((value) {
        userAgreementContent = value.content;
        userAgreementTitle = value.title;
        cache.set('notice_agreement',
            {'content': value.content, 'title': value.title},
            ttl: CacheService.noticeTTL);
      });
    }
    openId.value = await MyDeviceUtil.getWxOpenId() ?? "";
    loginType = await getLoginType();
    fluwx.addSubscriber((response) async {
      if (response is WeChatAuthResponse) {
        if (response.isSuccessful &&
            response.errCode == 0 &&
            response.state == "binding_wechat") {
          var uuid = const Uuid();
          final bindSocialResp = await RadishApi.bindSocialReq(LoginSocialReq(
              type: "32", code: "${response.code}", state: uuid.v4()));
          if (bindSocialResp.data.isNotEmpty) {
            openId.value = bindSocialResp.data;
            Get.dialog(const ConfirmationDialog(
              content: '绑定成功！',
              title: "提示",
              isOneButton: true,
              confirmText: "确定",
            ));
          } else {
            Get.dialog(const ConfirmationDialog(
              content: '绑定失败，请重新绑定',
              title: "提示",
              isOneButton: true,
              confirmText: "确定",
            ));
          }
        }
      }
    });
  }

  Future<void> _loadRealtimeVoiceId() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? savedVoiceId =
        prefs.getString(CozeRealtimeVoiceConfig.sharedPreferenceKey);
    _realtimeVoiceId.value =
        CozeRealtimeVoiceConfig.normalizeVoiceId(savedVoiceId);
  }

  Future<void> _saveRealtimeVoiceId(String voiceId) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(CozeRealtimeVoiceConfig.sharedPreferenceKey, voiceId);
  }

  Future<void> _loadSportInfo() async {
    final LocalProfileData profile = await LocalProfileService.load();
    _sportGender.value = profile.gender;
    _sportHeightCm.value = profile.heightCm;
    _sportAgeY.value = profile.ageY;
    _sportWeightKg.value = profile.weightKg;
    _sportBodyFatPercent.value = profile.bodyFatPercent;
    _sportTrainingExperience.value = profile.trainingExperience;
    _sportTrainingIntensity.value = profile.trainingIntensity;
    _sportInjuries.assignAll(profile.injuries);
  }

  Future<void> _saveSportInfo() async {
    await LocalProfileService.save(
      LocalProfileData(
        gender: _sportGender.value,
        heightCm: _sportHeightCm.value,
        ageY: _sportAgeY.value,
        weightKg: _sportWeightKg.value,
        bodyFatPercent: _sportBodyFatPercent.value,
        trainingExperience: _sportTrainingExperience.value,
        trainingIntensity: _sportTrainingIntensity.value,
        injuries: _sportInjuries.toList(growable: false),
      ),
    );
  }

  String _normalizeGender(String raw) {
    return LocalProfileService.normalizeGender(raw);
  }

  String _normalizeTrainingIntensity(String raw) {
    return LocalProfileService.normalizeTrainingIntensity(raw);
  }

  String _normalizeTrainingExperience(String raw) {
    return LocalProfileService.normalizeTrainingExperience(raw);
  }

  @override
  void onClose() {
    nicknameController.dispose();
    mobileController.dispose();
    super.onClose();
  }

  Future<AssetEntity?> chooseSingleImage(BuildContext context) async {
    final List<AssetEntity>? result = await AssetPicker.pickAssets(context,
        pickerConfig: const AssetPickerConfig(
            maxAssets: 1, requestType: RequestType.image));
    if (result != null && result.isNotEmpty) {
      return result.first;
    }
    return null;
  }

  Future<void> photoSelect() async {
    var permission = await DevicePermissionUtil.storagePermissionReq(
        purposeMsg: '我们想访问您的相册用于选择视频数据，允许吗');
    if (!permission) {
      return;
    }
    AssetEntity? entity = await chooseSingleImage(Get.context!);
    File? file = await entity?.file;
    if (file?.path == null || file!.path.isEmpty) return;
    setIsUploading(true);
    setLocalAvatar(file);
    String url = await RadishApi.uploadImage(file.path) as String;
    setAvatar(url);
    setIsUploading(false);
  }

  Future<void> updateUser() async {
    try {
      _isLoading.value = true;
      await _saveSportInfo();
      await _saveRealtimeVoiceId(_realtimeVoiceId.value);
      var respData = await RadishApi.updateUser(
        UpdateUserReq(
          nickname: nickname,
          avatar: avatar,
        ),
      );
      String msg = respData.msg ?? '';
      Get.dialog(
        ConfirmationDialog(
          content: msg.isEmpty ? '修改成功' : msg,
          isOneButton: true,
          confirmText: "确定",
        ),
        barrierDismissible: false,
      );
      _myController.refreshUser();
      setIsUpdate(true);
    } catch (e) {
      Get.snackbar(
        'Error',
        'Failed to update user data',
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      _isLoading.value = false;
    }
  }

  bool isValidPhoneNumber(String phoneNumber) {
    debugPrint("phoneNumber $phoneNumber");
    // 正则表达式匹配中国大陆手机号
    final RegExp phoneRegex = RegExp(r'^1[3-9]\d{9}$');
    return phoneRegex.hasMatch(phoneNumber);
  }

  Future<int> getLoginType() async {
    loginType = await MyDeviceUtil.getLoginType();
    return loginType;
  }

  Future<void> bindWechat() async {
    bool isWechatInstalled = await fluwx.isWeChatInstalled;
    if (isWechatInstalled) {
      fluwx
          .authBy(
              which: NormalAuth(
        scope: 'snsapi_userinfo',
        state: 'binding_wechat',
      ))
          .then((data) {
        debugPrint('is installed2243 $data');
      });
    } else {
      debugPrint("未安装微信");
      Get.dialog(const ConfirmationDialog(
          content: '微信未安装', title: "提示", isOneButton: true));
    }
  }

  Future<void> bindMobile() async {
    final mobileController = TextEditingController();
    final codeController = TextEditingController();

    Get.dialog(
      ConfirmationDialog(
        title: "绑定手机号",
        content: "请输入您的手机号码",
        bindMobile: true,
        inputController: mobileController,
        isOneButton: true,
        confirmText: "确定",
        onConfirm: () async {
          String mobile = mobileController.text;
          print("用户输入的手机号是：$mobile");
          if (isValidPhoneNumber(mobile)) {
            var respData = await RadishApi.sendMsgCodeReq(
                SendMsgCodeReq(mobile: mobile, scene: 2));
            // TODO 暂时不做处理，短信模板不存在，也没有验证验证码是否一致，登录页面也是
            // if (respData.code != 0) {
            //   Get.dialog(
            //     ConfirmationDialog(content: '绑定手机失败！\n${respData.msg}', title: "提示", isOneButton: true, confirmText: "确定",),
            //   );
            //   return;
            // }
            print("发送验证码成功 $respData");
            Get.dialog(
              ConfirmationDialog(
                title: "绑定手机号",
                content: "请输入验证码",
                bindMobile: true,
                inputController: codeController,
                isOneButton: true,
                confirmText: "提交",
                onConfirm: () async {
                  String code = codeController.text;
                  print("用户输入的验证码是：$code");
                  // 调用绑定接口
                  final bindMobileResp = await RadishApi.bindMobileReq(LoginReq(
                      mobile: mobileController.text,
                      code: codeController.text));
                  if (bindMobileResp.code == 0) {
                    Get.dialog(
                      const ConfirmationDialog(
                        content: '绑定手机成功！',
                        title: "提示",
                        isOneButton: true,
                        confirmText: "确定",
                      ),
                    );
                    this.mobileController.text = mobileController.text;
                  } else {
                    String msg = bindMobileResp.msg;
                    Get.dialog(
                      ConfirmationDialog(
                        content: '绑定手机失败！\n$msg',
                        title: "提示",
                        isOneButton: true,
                        confirmText: "确定",
                      ),
                    );
                  }
                  print("绑定手机号成功 $bindMobileResp");
                },
              ),
            );
          }
        },
      ),
    );
  }

  /// 注销账户方法
  Future<void> logoutUser() async {
    try {
      // 调用注销接口
      await RadishApi.logoutUser();

      _myController.clearUserData();
      Get.find<CacheService>().clearAll();

      // 清除本地用户数据
      SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString('accessToken', "");
      await prefs.setString('refreshToken', "");
      await prefs.setInt("loginType", -1);
      await prefs.setString("wxOpenId", "");
      await prefs.remove('has_agreed_privacy_policy');

      // 提示用户注销成功
      Get.dialog(
        const ConfirmationDialog(
          content: '账户注销成功',
          title: "提示",
          isOneButton: true,
          confirmText: "确定",
        ),
        barrierDismissible: false,
      );

      // 延迟一段时间后重新导航到登录页面
      Future.delayed(const Duration(milliseconds: 1500), () {
        Get.offAll(() => LoginPage());
      });
    } catch (e) {
      Get.snackbar(
        '错误',
        '注销账户失败，请稍后重试',
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }
}
