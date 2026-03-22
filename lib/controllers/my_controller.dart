import 'package:get/get.dart';
import 'package:xjj_app_base/xjj_app_base.dart';
import '../api/radish_api.dart';
import '../config/app_test_mode.dart';
import '../model/resp/user_resp.dart';
import '../services/cache_service.dart';

class MyController extends GetxController {
  final _user = Rxn<UserResp>();
  final _isLoading = true.obs;
  final _error = Rxn<String>();
  final _expiredTime = Rxn<String>();
  final _expiredDay = Rxn<int>();

  UserResp? get user => _user.value;

  bool get isLoading => _isLoading.value;

  String? get error => _error.value;

  String? get expiredTime => _expiredTime.value;

  int get expiredDay => _expiredDay.value ?? 0;

  CacheService get _cache => Get.find<CacheService>();

  void setUser(UserResp user) {
    _user.value = user;
  }

  @override
  void onInit() {
    fetchUser();
    super.onInit();
  }

  Future<void> fetchUser({bool forceRefresh = false}) async {
    try {
      _isLoading.value = true;
      _error.value = null;

      if (AppTestMode.enabled) {
        final mockUser = UserResp(
          id: AppTestMode.mockUserId,
          nickname: AppTestMode.mockNickname,
          avatar: '',
          mobile: AppTestMode.mockMobile,
          sex: 0,
          point: 9999,
          experience: AppTestMode.mockExperience,
          level: Level(
            id: 1,
            name: AppTestMode.mockUserLevelName,
            level: AppTestMode.mockUserLevel,
            icon: '',
          ),
          brokerageEnabled: false,
        );
        _user.value = mockUser;
        _expiredTime.value = AppTestMode.mockVipExpireDate;
        _expiredDay.value = AppTestMode.mockVipExpireDays;
        _cache.set('user_info', mockUser, ttl: CacheService.userTTL);
        _cache.set(
          'user_expiredTime',
          _expiredTime.value,
          ttl: CacheService.userTTL,
        );
        _cache.set(
          'user_expiredDay',
          _expiredDay.value,
          ttl: CacheService.userTTL,
        );
        return;
      }

      if (!forceRefresh) {
        final cachedUser = _cache.get<UserResp>('user_info');
        if (cachedUser != null) {
          _user.value = cachedUser;
          _expiredTime.value = _cache.get<String>('user_expiredTime');
          _expiredDay.value = _cache.get<int>('user_expiredDay');
          _isLoading.value = false;
          return;
        }
      }

      final userData = await RadishApi.getUser();
      _user.value = userData;
      _cache.set('user_info', userData, ttl: CacheService.userTTL);

      if (_user.value?.id != 0 && _user.value?.experience != 0) {
        final userExpiredTime = await RadishApi.getUserExpiredTime();
        _expiredTime.value = userExpiredTime.data?.userEndTime.split("T")[0];
        _expiredDay.value = int.parse(userExpiredTime.data?.userDayNumb ?? "0");
        _cache.set('user_expiredTime', _expiredTime.value,
            ttl: CacheService.userTTL);
        _cache.set('user_expiredDay', _expiredDay.value,
            ttl: CacheService.userTTL);
      }
    } catch (e) {
      print(e);
    } finally {
      _isLoading.value = false;
    }
  }

  /// Force refresh after payment, profile update, etc.
  Future<void> refreshUser() async {
    _cache.invalidateUser();
    await fetchUser(forceRefresh: true);
  }

  void clearUserData() {
    _user.value = null;
    _expiredTime.value = null;
    _expiredDay.value = 0;
    _error.value = null;
    _cache.invalidateUser();
  }
}
