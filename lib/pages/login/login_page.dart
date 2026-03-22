import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:radish_coach_app/api/radish_api.dart';
import 'package:radish_coach_app/config/app_test_mode.dart';
import 'package:radish_coach_app/config/asset_config.dart';
import 'package:radish_coach_app/controllers/my_controller.dart';
import 'package:radish_coach_app/model/req/login_social_req.dart';
import 'package:radish_coach_app/model/req/send_msg_code_req.dart';
import 'package:radish_coach_app/pages/home_page.dart';
import 'package:radish_coach_app/util/device_util.dart';
import 'package:xjj_app_base/xjj_app_base.dart';
import 'package:fluwx/fluwx.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:flutter_html/src/style/padding.dart';
import '../../model/req/login_req.dart';
import '../../model/resp/common_resp.dart';
import '../../model/resp/login_resp.dart';
import '../../widgets/ReadonlyWebview.dart';
import '../../widgets/fullDialog.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class LoginPage extends StatefulWidget {
  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _formKey = GlobalKey<FormState>();
  final _accountController = TextEditingController();
  final _verificationCodeController = TextEditingController();
  bool _agreeToTerms = false;
  bool _isCountingDown = false;
  int _countdownTime = 60;
  String validateCode = '';
  Fluwx fluwx = Fluwx();
  String privacyPolicyContent = '';
  String privacyPolicyTitle = '';
  String userAgreementContent = '';
  String userAgreementTitle = '';
  bool _showPrivacyDialog = false; // 添加此变量
  void _startCountdown() {
    setState(() {
      _isCountingDown = true;
    });

    Future.delayed(const Duration(seconds: 1), () {
      if (_countdownTime > 0) {
        setState(() {
          _countdownTime--;
        });
        _startCountdown();
      } else {
        setState(() {
          _isCountingDown = false;
          _countdownTime = 60;
        });
      }
    });
  }

// 在 _LoginPageState 类中添加此方法
  void _setAgreedToTerms(bool agreed) {
    setState(() {
      _agreeToTerms = agreed;
    });
  }

  Future<void> _checkAndInitDeviceUtil() async {
    try {
      debugPrint('开始检查隐私政策同意状态');
      SharedPreferences prefs = await SharedPreferences.getInstance();
      bool hasAgreedPrivacyPolicy =
          prefs.getBool('has_agreed_privacy_policy') == true;
      debugPrint('隐私政策同意状态: hasAgreedPrivacyPolicy = $hasAgreedPrivacyPolicy');

      // 只有在用户同意隐私政策后才初始化设备信息
      if (hasAgreedPrivacyPolicy && !MyDeviceUtil.isInitialized) {
        debugPrint('用户同意隐私政策，准备初始化设备信息');
        await MyDeviceUtil.init();
        debugPrint('设备信息初始化完成');
      } else {
        debugPrint(
            '无需初始化设备信息: hasAgreed=$hasAgreedPrivacyPolicy, isInitialized=${MyDeviceUtil.isInitialized}');
      }
      debugPrint('设备工具检查完成');
    } catch (e, stackTrace) {
      debugPrint('设备信息初始化失败: $e');
      debugPrint('错误堆栈: $stackTrace');
    }
  }

  Future<void> loginWithWechat() async {
    debugPrint('开始微信登录流程');

    // 先检查用户是否同意隐私政策
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool hasAgreed = prefs.getBool('has_agreed_privacy_policy') ?? false;

    if (!hasAgreed) {
      debugPrint('用户未同意隐私政策，无法进行微信登录');
      if (mounted) {
        Get.dialog(const ConfirmationDialog(
            content: '请先同意隐私政策', title: "提示", isOneButton: true));
      }
      return;
    }

    await _checkAndInitDeviceUtil();
    debugPrint('设备工具检查完成');

    try {
      bool isWechatInstalled = await fluwx.isWeChatInstalled;
      debugPrint('微信安装状态: $isWechatInstalled');
      if (isWechatInstalled) {
        debugPrint('开始微信授权');
        fluwx
            .authBy(
                which: NormalAuth(
          scope: 'snsapi_userinfo',
          state: 'wechat_sdk_demo_test',
        ))
            .then((data) {
          debugPrint('微信授权结果: $data');
        }).catchError((error) {
          debugPrint('微信授权出错: $error');
        });
      } else {
        debugPrint('微信未安装');
        if (mounted) {
          Get.dialog(const ConfirmationDialog(
              content: '微信未安装', title: "提示", isOneButton: true));
        }
      }
    } catch (e, stackTrace) {
      debugPrint("微信登录出错: $e");
      debugPrint("错误堆栈: $stackTrace");
      if (mounted) {
        Get.dialog(const ConfirmationDialog(
            content: '微信登录失败，请稍后重试', title: "提示", isOneButton: true));
      }
    }
  }

  @override
  void initState() {
    super.initState();
    if (AppTestMode.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        await AppTestMode.applySession();
        if (mounted) {
          Get.offAll(const HomePage());
        }
      });
      return;
    }

    // 先加载内容，再检查是否需要显示弹窗
    _loadInitialContent().then((_) {
      // 添加一个微小延迟确保UI完全加载后再检查显示弹窗
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) {
          _showPrivacyPolicyDialog();

          //_checkAndShowPrivacyPolicy();
        }
      });
    });

    fluwx.addSubscriber((response) async {
      if (response is WeChatAuthResponse) {
        if (response.isSuccessful &&
            response.errCode == 0 &&
            response.state == "wechat_sdk_demo_test") {
          var uuid = const Uuid();
          final loginSocialResp = await RadishApi.loginSocialReq(LoginSocialReq(
              type: "32", code: "${response.code}", state: uuid.v4()));
          if (loginSocialResp.data.accessToken.isNotEmpty) {
            SharedPreferences prefs = await SharedPreferences.getInstance();
            prefs
                .setString('accessToken', loginSocialResp.data.accessToken)
                .then((x) {
              prefs
                  .setString('refreshToken', loginSocialResp.data.refreshToken)
                  .then((x) {
                prefs.setInt("loginType", 2);
                prefs.setString("wxOpenId", loginSocialResp.data.openid);
                debugPrint('登录完成------微信');
                Get.to(const HomePage());
                debugPrint('跳转命令已执行------微信');
              });
            });
          } else {
            Get.dialog(const ConfirmationDialog(
              content: '登录失败，请重新登录',
              title: "提示",
              isOneButton: true,
              confirmText: "确定",
            ));
          }
        }
      }
    });
  }

  Future<void> _loadInitialContent() async {
    try {
      // 并行加载隐私政策和用户协议
      final privacyFuture = RadishApi.getNotice(1);
      final agreementFuture = RadishApi.getNotice(2);

      final privacyResult = await privacyFuture;
      final agreementResult = await agreementFuture;

      setState(() {
        privacyPolicyContent = privacyResult.content;
        privacyPolicyTitle = privacyResult.title;
        userAgreementContent = agreementResult.content;
        userAgreementTitle = agreementResult.title;
      });

      debugPrint(
          '内容加载完成 - 隐私政策长度: ${privacyResult.content.length}, 用户协议长度: ${agreementResult.content.length}');
    } catch (e) {
      debugPrint('加载初始内容失败: $e');
    }
  }

  // 添加检查并显示隐私政策的方法
  Future<void> _checkAndShowPrivacyPolicy() async {
    try {
      SharedPreferences prefs = await SharedPreferences.getInstance();
      bool hasAgreed = prefs.getBool('has_agreed_privacy_policy') ?? false;

      debugPrint(
          '检查隐私政策同意状态: hasAgreed = $hasAgreed, _showPrivacyDialog = $_showPrivacyDialog');

      // 只有在用户尚未同意隐私政策时才显示弹窗
      if (!hasAgreed && !_showPrivacyDialog) {
        debugPrint('准备显示隐私政策弹窗');
        // 确保在下一帧显示弹窗
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _showPrivacyPolicyDialog();
        });
      }
    } catch (e) {
      debugPrint('检查隐私政策时出错: $e');
    }
  }

  Future<void> _showPrivacyPolicyDialog() async {
    debugPrint('尝试显示隐私政策弹窗: _showPrivacyDialog = $_showPrivacyDialog');

    if (_showPrivacyDialog) {
      debugPrint('弹窗已在显示中，避免重复显示');
      return;
    }

    setState(() {
      _showPrivacyDialog = true;
    });

    // 确保隐私政策内容已加载
    if (privacyPolicyContent.isEmpty) {
      try {
        debugPrint('正在加载隐私政策内容...');
        final value = await RadishApi.getNotice(1);
        if (mounted) {
          setState(() {
            privacyPolicyContent = value.content;
            privacyPolicyTitle = value.title;
          });
        }
        debugPrint('隐私政策内容加载完成，长度: ${value.content.length}');
      } catch (e) {
        debugPrint('加载隐私政策失败: $e');
      }
    }

    // 确保用户协议内容已加载
    if (userAgreementContent.isEmpty) {
      try {
        debugPrint('正在加载用户协议内容...');
        final value = await RadishApi.getNotice(2);
        if (mounted) {
          setState(() {
            userAgreementContent = value.content;
            userAgreementTitle = value.title;
          });
        }
        debugPrint('用户协议内容加载完成，长度: ${value.content.length}');
      } catch (e) {
        debugPrint('加载用户协议失败: $e');
      }
    }

    // 检查组件是否仍然挂载
    if (!mounted) return;

    debugPrint('正在显示隐私政策弹窗，内容长度: ${privacyPolicyContent.length}');

    bool? agreed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        debugPrint('构建隐私政策弹窗，传递内容长度: ${privacyPolicyContent.length}');
        return _PrivacyPolicyDialog(
          onAgree: () {
            // 这里不需要调用 Navigator.pop，因为按钮已经处理了
          },
          privacyPolicyContent: privacyPolicyContent,
          privacyPolicyTitle: privacyPolicyTitle,
          userAgreementContent: userAgreementContent,
          userAgreementTitle: userAgreementTitle,
        );
      },
    );
    debugPrint('用户对隐私政策的响应: agreed = $agreed');

    // 检查组件是否仍然挂载
    if (!mounted) return;

    if (agreed == true) {
      try {
        SharedPreferences prefs = await SharedPreferences.getInstance();
        await prefs.setBool('has_agreed_privacy_policy', true);
        debugPrint('用户同意隐私政策，开始初始化设备信息');

        // 只有在用户同意后才初始化设备信息
        await MyDeviceUtil.init();
        debugPrint('设备信息初始化完成');

        if (mounted) {
          setState(() {
            //_agreeToTerms = true; // 自动勾选登录页面的同意框
            _showPrivacyDialog = false;
          });
          debugPrint('状态更新完成');
        }
      } catch (e) {
        debugPrint('同意隐私政策后处理出错: $e');
        if (mounted) {
          setState(() {
            _showPrivacyDialog = false;
          });
        }
      }
    } else {
      // 用户不同意，退出应用
      if (mounted) {
        setState(() {
          _showPrivacyDialog = false;
        });
        // 退出应用
        SystemNavigator.pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        iconTheme: const IconThemeData(
          color: Color(0xFF333333),
        ),
        backgroundColor: const Color(0xFFDFF1FF),
        title: const Text(
          '登录',
          style: TextStyle(
            fontSize: 17,
            color: Color(0xFF333333),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFE1F1FF), Color(0xFFF7F1FF)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SingleChildScrollView(
          child: Padding(
            // padding: const EdgeInsets.symmetric(horizontal: 24.0,vertical:10),
            padding: const EdgeInsets.symmetric(horizontal: 15.0, vertical: 10),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Image.asset(AssetConfig.loginTitleIcon,
                      width: 221, height: 42),
                  const SizedBox(height: 8),
                  const Text(
                    '未注册的手机号验证通过后将自动注册',
                    style: TextStyle(fontSize: 12, color: Color(0xFF333333)),
                  ),
                  const SizedBox(height: 32),
                  TextFormField(
                    controller: _accountController,
                    decoration: InputDecoration(
                      fillColor: Colors.white,
                      filled: true,
                      labelText: '请输入账号',
                      labelStyle:
                          const TextStyle(fontSize: 14, color: Colors.grey),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: const BorderSide(color: Colors.grey),
                      ),
                      prefixIcon: Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 20),
                        child: Image.asset(AssetConfig.loginAccountIcon,
                            width: 24, height: 24),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return '请输入账号';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _verificationCodeController,
                    decoration: InputDecoration(
                      fillColor: Colors.white,
                      filled: true,
                      labelText: '请输入验证码',
                      labelStyle:
                          const TextStyle(fontSize: 14, color: Colors.grey),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                        borderSide: const BorderSide(color: Colors.grey),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(28),
                      ),
                      prefixIcon: Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 16, horizontal: 20),
                        child: Image.asset(AssetConfig.loginCodeIcon,
                            width: 24, height: 24),
                      ),
                      suffixIcon: _isCountingDown
                          ? TextButton(
                              onPressed: null,
                              child: Text(
                                '$_countdownTime秒后重发',
                                style: const TextStyle(color: Colors.grey),
                              ),
                            )
                          : TextButton(
                              onPressed: () {
                                _sendMsgCode(_accountController.text);
                                _startCountdown();
                              },
                              child: Text(
                                '获取验证码',
                                style: TextStyle(color: "#C2B7FF".toColor),
                              ),
                            ),
                    ),
                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return '请输入验证码';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 100),
                  Center(
                    child: SizedBox(
                      width: 279,
                      child: ElevatedButton(
                        onPressed: () {
                          debugPrint('点击登录按钮');
                          debugPrint(
                              '表单验证状态: ${_formKey.currentState?.validate()}');
                          debugPrint('协议同意状态: $_agreeToTerms');

                          if (_formKey.currentState!.validate() &&
                              _agreeToTerms) {
                            debugPrint('开始处理登录逻辑');
                            loginByUser();
                          } else if (!_agreeToTerms) {
                            showDialog(
                                context: context,
                                builder: (context) => const ConfirmationDialog(
                                      content: '请同意用户协议和隐私政策',
                                      isOneButton: false,
                                    ));
                          } else {
                            debugPrint('表单验证失败或未同意协议');
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _accountController.text.isNotEmpty &&
                                  _verificationCodeController.text.isNotEmpty
                              ? "#5560FD".toColor // 深蓝色
                              : "#C2B7FF".toColor, // 原有颜色
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(27),
                          ),
                        ),
                        child: const Text(
                          '验证并登录',
                          style: TextStyle(fontSize: 16, color: Colors.white),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 30),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Transform.scale(
                        scale: 0.7, // 缩放比例
                        child: Checkbox(
                          value: _agreeToTerms, // 确保这个状态变量正确更新
                          onChanged: (value) {
                            setState(() {
                              _agreeToTerms = value ?? false;
                            });
                          },
                        ),
                      ),
                      Transform.translate(
                        offset: const Offset(-8, 0),
                        child: const Text(
                          '阅读并同意',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ),
                      // const Text(
                      //   '阅读并同意',
                      //   style: TextStyle(fontSize: 12, color: Colors.grey),
                      // ),
                      Transform.translate(
                        offset: const Offset(-8, 0),
                        child: TextButton(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero, // 去除内边距
                            minimumSize: Size.zero, // 去除最小尺寸
                            tapTargetSize:
                                MaterialTapTargetSize.shrinkWrap, // 缩小点击区域
                          ),
                          onPressed: () {
                            // 跳转到用户协议页面
                            Get.to(() => ReadonlyWebview(
                                  htmlStr: userAgreementContent,
                                  title: userAgreementTitle,
                                )); // 替换为你的隐私协议链接
                          },
                          child: const Text(
                            '《用户协议》',
                            style: TextStyle(
                                fontSize: 12, color: Color(0xFFC2B7FF)),
                          ),
                        ),
                      ),
                      Transform.translate(
                        offset: const Offset(-8, 0),
                        child: const Text(
                          '和',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ),
                      Transform.translate(
                        offset: const Offset(-8, 0),
                        child: TextButton(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero, // 去除内边距
                            minimumSize: Size.zero, // 去除最小尺寸
                            tapTargetSize:
                                MaterialTapTargetSize.shrinkWrap, // 缩小点击区域
                          ),
                          onPressed: () {
                            // 跳转到隐私政策页面
                            Get.to(() => ReadonlyWebview(
                                  htmlStr: privacyPolicyContent,
                                  title: privacyPolicyTitle,
                                )); // 替换为你的隐私协议链接
                          },
                          child: const Text(
                            '《隐私政策》',
                            style: TextStyle(
                                fontSize: 12, color: Color(0xFFC2B7FF)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Center(
                    child: Text(
                      '更多登录方式',
                      style: TextStyle(fontSize: 14, color: Colors.grey),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      IconButton(
                        icon: Padding(
                          padding: const EdgeInsets.symmetric(
                              vertical: 16, horizontal: 20),
                          child: Image.asset(AssetConfig.loginWechatIcon,
                              width: 50, height: 50),
                        ),
                        onPressed: () {
                          if (_agreeToTerms) {
                            // 处理登录逻辑
                            loginWithWechat();
                          } else if (!_agreeToTerms) {
                            Get.dialog(const ConfirmationDialog(
                              content: '请同意用户协议和隐私政策',
                              title: "提示",
                              isOneButton: true,
                              confirmText: "确定",
                            ));
                          }
                          // 微信登录逻辑
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _accountController.dispose();
    _verificationCodeController.dispose();
    super.dispose();
  }

  bool isValidPhoneNumber(String phoneNumber) {
    debugPrint("phoneNumber $phoneNumber");
    // 正则表达式匹配中国大陆手机号
    final RegExp phoneRegex = RegExp(r'^1[3-9]\d{9}$');
    return phoneRegex.hasMatch(phoneNumber);
  }

  Future<void> _sendMsgCode(String _account) async {
    ///登录模型
    if (isValidPhoneNumber(_account)) {
      CommonResp respData = await RadishApi.sendMsgCodeReq(
          SendMsgCodeReq(mobile: _account, scene: 1));
      debugPrint('sendMsgCodeReq:$respData');
      // validateCode = respData.data;
    } else {
      showDialog(
          context: context,
          builder: (context) =>
              const ConfirmationDialog(content: '手机号不正确', isOneButton: true));
    }
  }

  Future<void> loginByUser() async {
    debugPrint('开始检查和初始化设备工具');
    await _checkAndInitDeviceUtil();
    debugPrint('设备工具检查完成');

    String _account = _accountController.text;
    debugPrint('账号: $_account');
    String _verificationCode = _verificationCodeController.text;
    debugPrint('验证码: $_verificationCode');

    if (!_formKey.currentState!.validate()) {
      debugPrint('表单验证失败');
      return;
    }

    try {
      debugPrint('开始登录请求');
      LoginResp loginRespData = await RadishApi.loginReq(
          LoginReq(mobile: _account, code: _verificationCode));
      debugPrint('登录请求完成，响应: ${loginRespData.toJson()}');

      SharedPreferences prefs = await SharedPreferences.getInstance();
      debugPrint('SharedPreferences初始化完成');
      debugPrint('accessToken长度: ${loginRespData.data.accessToken.length}');

      if (loginRespData.data.accessToken.isNotEmpty) {
        debugPrint('开始保存token');
        await prefs.setString('accessToken', loginRespData.data.accessToken);
        await prefs.setString('refreshToken', loginRespData.data.refreshToken);
        await prefs.setInt("loginType", 1);
        debugPrint('token保存完成');

        // 确保页面仍然挂载后再跳转
        if (mounted) {
          debugPrint('准备跳转到主页');
          // 使用pushAndRemoveUntil确保无法返回到登录页
          Get.offAll(const HomePage());
          debugPrint('跳转命令已执行');
        }
      } else {
        debugPrint('登录失败，错误信息: ${loginRespData.msg}');
        if (mounted) {
          if (mounted) {
            showDialog(
                context: context,
                builder: (context) => ConfirmationDialog(
                    content: loginRespData.msg, isOneButton: true));
          }
        }
      }
    } catch (e, stackTrace) {
      // 添加错误处理
      debugPrint('登录失败: $e');
      debugPrint('错误堆栈: $stackTrace');
      if (mounted) {
        showDialog(
            context: context,
            builder: (context) => const ConfirmationDialog(
                content: '登录失败，请稍后重试', isOneButton: true));
      }
    }
  }
}

class _PrivacyPolicyDialog extends StatefulWidget {
  final VoidCallback? onAgree;
  final String privacyPolicyContent;
  final String privacyPolicyTitle;
  final String userAgreementContent;
  final String userAgreementTitle;

  const _PrivacyPolicyDialog({
    Key? key,
    this.onAgree,
    this.privacyPolicyContent = '',
    this.privacyPolicyTitle = '',
    this.userAgreementContent = '',
    this.userAgreementTitle = '',
  }) : super(key: key);

  @override
  _PrivacyPolicyDialogState createState() => _PrivacyPolicyDialogState();
}

class _PrivacyPolicyDialogState extends State<_PrivacyPolicyDialog> {
  bool _agreeToTerms = false;
  String? _privacyPolicyContent;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    // 直接使用传入的内容，不重新加载
    WidgetsBinding.instance.addPostFrameCallback((_) {
      setState(() {
        _privacyPolicyContent = widget.privacyPolicyContent;
        _isLoading = false;
      });
    });
  }

// 修改 _PrivacyPolicyDialogState 中的 build 方法
// 修改 _PrivacyPolicyDialogState 中的 build 方法
  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        // 防止用户通过返回键关闭对话框
        return false;
      },
      child: AlertDialog(
        backgroundColor: Colors.white, // 设置对话框背景为白色
        title: const Text('隐私政策'),
        content: SizedBox(
          width: double.maxFinite,
          height: MediaQuery.of(context).size.height * 0.6, // 限制内容高度
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '在您使用我们的应用前，请仔细阅读并同意我们的隐私政策：',
                style: TextStyle(
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: widget.privacyPolicyContent != null &&
                        widget.privacyPolicyContent!.isNotEmpty
                    ? Column(
                        children: [
                          Expanded(
                            child: _PrivacyPolicyWebView(
                              htmlStr: widget.privacyPolicyContent!,
                              title: widget.privacyPolicyTitle,
                            ),
                          ),
                        ],
                      )
                    : const Center(
                        child: Text(
                          '暂无内容',
                          style: TextStyle(
                            fontSize: 14,
                          ),
                        ),
                      ),
              )
            ],
          ),
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.0),
          side: BorderSide(
            color: Colors.grey[300]!,
            width: 1.0,
          ),
        ),
        actions: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              ElevatedButton(
                onPressed: () {
                  // 不同意，退出应用
                  Navigator.of(context).pop(false);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey, // 灰色表示不同意
                  foregroundColor: Colors.white,
                ),
                child: const Text('不同意'),
              ),
              ElevatedButton(
                onPressed: () {
                  // 同意，关闭弹窗并保存状态
                  widget.onAgree?.call();
                  Navigator.of(context).pop(true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: "#5560FD".toColor, // 主题色表示同意
                  //字符颜色
                  foregroundColor: Colors.white,
                ),
                child: const Text('同意'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _PrivacyPolicyWebView extends StatelessWidget {
  final String? htmlStr;
  final String title;

  const _PrivacyPolicyWebView({super.key, this.htmlStr, required this.title});

  @override
  Widget build(BuildContext context) {
    if (htmlStr == null || htmlStr!.isEmpty) {
      return const Center(
        child: Text(
          '内容加载中...',
          style: TextStyle(fontSize: 12, color: Colors.grey),
        ),
      );
    }

    return Container(
      color: Colors.white, // 设置背景为白色
      child: SingleChildScrollView(
        child: Html(
          data: htmlStr!,
          style: {
            "body": Style(
              fontSize: FontSize(16.0),
              lineHeight: LineHeight.number(1.1),
              color: Colors.black87,
              margin: Margins.all(0), // 移除默认边距
              //padding: HtmlPaddings.all(16), // 添加内边距，使用正确的类型
            ),
            "p": Style(
              margin: Margins.only(bottom: 8),
            ),
            "h1": Style(
              fontSize: FontSize.large,
              fontWeight: FontWeight.bold,
            ),
            "h2": Style(
              fontSize: FontSize.medium,
              fontWeight: FontWeight.bold,
            ),
          },
        ),
      ),
    );
  }
}
