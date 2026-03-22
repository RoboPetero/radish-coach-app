import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluwx/fluwx.dart';
import 'package:radish_coach_app/pages/login/login_page.dart';
import 'package:radish_coach_app/pages/member_ship_page.dart';
import 'package:radish_coach_app/util/device_util.dart';
import 'package:xjj_app_base/xjj_app_base.dart';
import 'config/app_test_mode.dart';
import 'controllers/membership_controller.dart';
import 'controllers/my_controller.dart';
import 'services/cache_service.dart';
import 'pages/home_page.dart';
import 'package:provider/provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Get.put(CacheService.instance, permanent: true);
  Get.put(MyController(), permanent: true);

  runApp(
    ChangeNotifierProvider<AuthModel>(
      create: (_) => AuthModel()..init(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  @override
  void initState() {
    print("initState");
    WidgetsBinding.instance.addPostFrameCallback((_) {
      initData(); // 页面首帧渲染完成后执行
    });
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    if (Platform.isAndroid) {
      SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle.light);
    }
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent, // 状态栏背景色
        statusBarIconBrightness: Brightness.light, // 状态栏图标颜色，亮色或暗色
      ),
    );
    return ScreenUtilInit(
      designSize: const Size(750, 1624),
      builder: (context, child) => GetMaterialApp(
        getPages: [
          GetPage(
            name: '/membership',
            page: () => MembershipPage(),
            binding: BindingsBuilder(() {
              Get.lazyPut(() => MembershipController());
            }),
          ),
        ],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [
          Locale('zh'),
          Locale('en'),
        ],
        navigatorObservers: [
          BotToastNavigatorObserver(),
        ],
        title: '练呐',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          appBarTheme: const AppBarTheme(
            elevation: 0, // 全局关闭阴影
            color: Color(0xFFDFF1FF), // 全局背景色
          ),
        ),
        // theme: MyThemeManage.init(
        //     themType: ThemeType.xjjChainLight,
        //     themeColor: MyThemeManage.currentThemeColor),
        // theme: MyThemeManage.init(),
        darkTheme: MyThemeManage.init(),
        themeMode: MyThemeManage.getThemeModel(),
        defaultTransition: Transition.cupertino,
        builder: BotToastInit(),
        // home: MyDeviceUtil.accessToken.isEmpty ? LoginPage() : const HomePage(),

        home: Consumer<AuthModel>(
          builder: (_, model, __) {
            return model.isLoggedIn ? const HomePage() : LoginPage();
            // return LoginPage();
          },
        ),
        // home: LoginPage(),
        locale: const Locale('zh'),
      ),
    );
  }

  Future<void> initData() async {
    Fluwx fluwx = Fluwx();
    await fluwx.registerApi(
      appId: 'wx9a784e41b4fc6e4d',
      universalLink: "https://help.wechat.com/app",
    );
  }
}

class AuthModel with ChangeNotifier {
  bool? _isLoggedIn;

  bool get isLoggedIn => _isLoggedIn ?? false;

  Future<void> init() async {
    if (AppTestMode.enabled) {
      await AppTestMode.applySession();
      _isLoggedIn = true;
      notifyListeners();
      return;
    }

    // 移除这里的 MyDeviceUtil.init() 调用
    // 只在用户同意隐私政策后才初始化设备信息

    // 检查用户是否已经同意隐私政策
    SharedPreferences prefs = await SharedPreferences.getInstance();
    bool hasAgreed = prefs.getBool('has_agreed_privacy_policy') ?? false;

    if (hasAgreed) {
      // 只有在用户已同意隐私政策时才初始化设备信息
      await MyDeviceUtil.init();
      _isLoggedIn = MyDeviceUtil.accessToken.isNotEmpty;
    } else {
      _isLoggedIn = false;
    }

    notifyListeners();
  }
}
