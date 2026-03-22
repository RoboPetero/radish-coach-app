import 'package:flutter/material.dart';
import 'package:lpinyin/lpinyin.dart';
import 'package:radish_coach_app/api/radish_api.dart';
import 'package:radish_coach_app/config/asset_config.dart';
import 'package:radish_coach_app/controllers/my_controller.dart';
import 'package:radish_coach_app/model/resp/movement_resp.dart';
import 'package:radish_coach_app/pages/member_ship_page.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

import '../../util/device_util.dart';
import 'movement_select/movement_item.dart';
import 'movement_select/movement_select_by_step.dart';

// 哑铃
const List<String> movementTypeList1 = [
  "站姿哑铃划船",
  "哑铃划船",
  "俯卧哑铃划船",
  "哑铃划船（手扶）",
  "哑铃深蹲",
  "罗马尼亚硬拉",
  "哑铃前蹲",
  "哑铃酒杯深蹲",
  "哑铃箭步蹲",
  "哑铃直腿硬拉",
  "哑铃相扑蹲",
  "哑铃保加利亚蹲",
  "哑铃推肩",
  "站姿哑铃推举",
  "阿诺德推肩",
  "平板上斜侧平举",
  "侧平举",
  "前平举",
  "半俯身侧平举",
  "平板哑铃提拉",
  "俯身飞鸟",
  "哑铃直立划船",
  "锤式弯举",
  "哑铃弯举",
  "上斜锤式弯举",
  "集中弯举",
  "平板哑铃臂屈伸",
  "窄距哑铃卧推",
  "哑铃过头臂屈伸",
  "哑铃臀冲",
  "单腿哑铃硬拉",
  "上斜哑铃卧推",
  "哑铃飞鸟",
  "哑铃卧推（锤式）",
];
// 杠铃
const List<String> movementTypeList2 = [
  "杠铃划船",
  "潘德雷划船",
  "俯卧杠铃划船",
  "T杆划船（窄）",
  "地雷杆单手划船",
  "前蹲",
  "深蹲",
  "杠铃罗马尼亚硬拉",
  "硬拉",
  "早安",
  "杠铃箭步蹲（2种蹲法）",
  "杠铃直腿硬拉",
  "坐姿杠铃推举",
  "站姿杠铃推举",
  "杠铃俯身提拉",
  "杠铃弯举",
  "窄距卧推",
  "地雷杆硬拉",
  "杠铃臀冲",
  "地雷杆罗马尼亚硬拉",
  "上斜杠铃卧推",
  "杠铃片夹胸",
  "反手杠铃划船",
  "抬腿杠铃卧推",
  "杠铃卧推",
  "暂停卧推",
];
// 器械
const List<String> movementTypeList3 = [
  "宽距下拉",
  "绳索直臂下压",
  "窄距下拉",
  "V-bar下拉",
  "坐姿划船",
  "铁杆直臂下压",
  "绳索坐姿划船-单手",
  "竖直器械坐姿划船",
  "单手下拉",
/*
  "史密斯辅助引体",
*/
  "坐姿器械双边下拉",
  "引体向上",
  "引体向上（辅助）",
  "卷腹",
  "山羊挺身",
  "反手引体向上",
  "腿弯举",
  "史密斯机深蹲",
  "腿举",
  "坐姿腿屈伸",
/*
  "坐姿髋外展",
  "坐姿髋内收",
*/
  "俯身器械飞鸟",
  "面拉",
  "器械侧平举（单边）",
  /*"蝴蝶机反向飞鸟",*/
  "绳索弯举",
  "直杆器械弯举",
  "绳索过头臂屈伸",
  "绳索臂屈伸",
  "器械臂屈伸（单边）",
  "器械直腿硬拉",
  "站姿驴踢",
  "俯身驴踢",
  "器械内收",
  "器械侧踢",
  "器械跪姿卷腹",
  "平板支撑",
  "悬挂抬腿",
  "下斜器械夹胸",
  "悍马机推胸",
  /*"器械飞鸟",*/
  "器械夹胸",
/*
  "下斜悍马机推胸",
*/
  "双杠臂屈伸",
  "史密斯机卧推",
/*
  "器械十字夹胸",
*/
  "背后二头单边弯举",
];

const Map<String, dynamic> movementMap = {
  "背部": AssetConfig.backStepOne,
  "腿部": AssetConfig.legStepOne,
  "肩部": AssetConfig.shoulderStepOne,
  "手臂": AssetConfig.armStepOne,
  "臀部": AssetConfig.hipsStepOne,
  "腹部": AssetConfig.abdomenStepOne,
  "胸部": AssetConfig.chestStepOne,
  "上背": AssetConfig.upBack,
  "下背": AssetConfig.downBack,
  "股四": AssetConfig.leg1,
  "腘绳": AssetConfig.leg2,
  "下臀": AssetConfig.hips2,
  "前束": AssetConfig.shoulder1,
  "中束": AssetConfig.shoulder2,
  "后束": AssetConfig.shoulder3,
  "二头内测": AssetConfig.arm1,
  "二头外侧": AssetConfig.arm2,
  "三头": AssetConfig.arm3,
  "上臀": AssetConfig.hips1,
  "上腹": AssetConfig.abdomen1,
  "下腹": AssetConfig.abdomen2,
  "上胸": AssetConfig.chest1,
  "中下胸": AssetConfig.chest2,
};

class MovementSelector extends StatefulWidget {
  final int level;
  final int parentId;
  final bool showPlannerEntry;
  final bool enableMultiSelectAtLeaf;
  final void Function(List<MovementResp> selectedItems)? onMultiSelectedHandle;

  final void Function(Map<int, MovementResp>? paths) onSelectedHandle;

  const MovementSelector({
    super.key,
    required this.onSelectedHandle,
    required this.level,
    required this.parentId,
    this.showPlannerEntry = true,
    this.enableMultiSelectAtLeaf = false,
    this.onMultiSelectedHandle,
  });

  @override
  State<MovementSelector> createState() => _MovementSelectorState();
}

class _MovementSelectorState extends MyBaseState<MovementSelector> {
  static const int _plannerEntryId = -10001;
  static const String _plannerEntryName = '运动规划师';
  late final TextEditingController _searchController;
  String _searchKeyword = '';
  final Map<String, _MovementSearchIndex> _searchIndexCache = <String, _MovementSearchIndex>{};
  final Map<int, _MovementLeafPath> _leafSearchPathsById = <int, _MovementLeafPath>{};
  bool _hasPreparedLeafSearchPaths = false;
  bool _isLeafSearchLoading = false;

  @override
  PreferredSizeWidget buildAppBar() {
    return AppBar(
      title: const Text('选择动作'),
      titleTextStyle: const TextStyle(
        fontSize: 17,
        color: Color(0xFF333333),
        fontWeight: FontWeight.bold,
      ),
      centerTitle: true,
      backgroundColor: const Color(0xFFDFF1FF),
    );
  }

  @override
  Color? get backgroundColor => const Color(0xFFDFF1FF);

  @override
  MovementSelectorController putController() => Get.put(MovementSelectorController(), tag: 'MovementSelectorController${widget.level}');

  @override
  MovementSelectorController findController() => Get.find<MovementSelectorController>(tag: 'MovementSelectorController${widget.level}');

  late MovementSelectorController _controller;

  bool get _isLeafMultiSelectMode =>
      widget.level == 3 && widget.enableMultiSelectAtLeaf;

  bool get _isDirectLeafSearchMode =>
      widget.level == 1 &&
      !widget.enableMultiSelectAtLeaf &&
      _searchKeyword.trim().isNotEmpty;

  @override
  void initState() {
    super.initState();
    _controller = findController();
    _searchController = TextEditingController();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GetBuilder<MovementSelectorController>(tag: 'MovementSelectorController${widget.level}', builder: (c) => super.build(context));
  }

  @override
  Widget buildBody() {
    return Container(
      width: double.infinity,
      height: double.infinity,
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
      child: _controller.isLoading
          ? const Center(child: CircularProgressIndicator()) // 显示加载指示器
          : _refreshWidget(),
    );
  }

  @override
  Future<bool> Function() get onWillPop {
    return () async {
      _controller.selectItem = null;
      widget.onSelectedHandle(null);
      return true;
    };
  }

  Widget buildCategorizedGrid(List<MovementResp> sourceList) {
    List<MovementResp> firstList = []; // 哑铃类动作
    List<MovementResp> secondList = []; // 杠铃类动作
    List<MovementResp> thirdList = []; // 器械类动作

    // 分类逻辑
    for (var item in sourceList) {
      if (movementTypeList1.contains(item.name)) {
        firstList.add(item);
      }
      if (movementTypeList2.contains(item.name)) {
        secondList.add(item);
      }
      if (movementTypeList3.contains(item.name)) {
        thirdList.add(item);
      }
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 第一类 - 哑铃
          if (firstList.isNotEmpty) ...[
            _buildCategoryHeader("哑铃", AssetConfig.dumbbell),
            const ScreenSpacer.vSpacingStandard(),
            _buildCategoryGrid(firstList),
            const ScreenSpacer.vSpacingLarge(),
          ],

          // 第二类 - 杠铃
          if (secondList.isNotEmpty) ...[
            _buildCategoryHeader("杠铃", AssetConfig.barbell),
            const ScreenSpacer.vSpacingStandard(),
            _buildCategoryGrid(secondList),
            const ScreenSpacer.vSpacingLarge(),
          ],

          // 第三类 - 器械
          if (thirdList.isNotEmpty) ...[
            _buildCategoryHeader("器械", AssetConfig.equipment),
            const ScreenSpacer.vSpacingStandard(),
            _buildCategoryGrid(thirdList),
            const ScreenSpacer.vSpacingLarge(),
          ],
        ],
      ),
    );
  }

// 构建分类标题
  Widget _buildCategoryHeader(String title, String url) {
    return Row(
      children: [
        Image.asset(url, width: 22, height: 20),
        const ScreenSpacer.hSpacingStandard(),
        Text(
          title,
          style: context.textStyle.custom(color: '#FF6F4DFC'.toColor, fontSize: 35),
        ),
      ],
    );
  }

// 构建每个分类的网格
  Widget _buildCategoryGrid(List<MovementResp> items) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 24.0.w,
        mainAxisSpacing: 32.w,
        childAspectRatio: 0.85,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        return GestureDetector(
          onTap: () {
            _onTapMovementItem(item);
          },
          child: GridTile(
            header: Padding(
              padding: ScreenEdgeInsets.all(12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [_isItemSelected(item) ? isSelected(true) : isSelected(false)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Stack(
                    children: [
                      ScreenContainer.round(
                        radius: 16,
                        isEnforceRadius: true,
                        child: item.icon.isEmptyOrNull
                            ? ScreenNormalImage(assetName: AssetConfig.defaultMovementIcon)
                            : CachedNetworkImage(
                                imageUrl: RadishApi.baseUrl + (item.icon ?? ''),
                                fit: BoxFit.fill,
                                width: double.infinity,
                                placeholder: (_, __) => const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                                errorWidget: (_, __, ___) => ScreenNormalImage(assetName: AssetConfig.defaultMovementIcon),
                              ),
                      ),
                      Positioned(
                        left: 12,
                        bottom: 0,
                        child: Image.asset(
                          item.member == 0 ? AssetConfig.freeAction : AssetConfig.vipAction,
                          width: 40,
                          height: 40,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ],
                  ),
                ),
                const ScreenSpacer.vSpacingStandard(),
                ScreenText.subTitle(
                  item.name ?? '',
                  color: '#333333'.toColor,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  bool _isItemSelected(MovementResp item) {
    if (_isLeafMultiSelectMode) {
      return _controller.isItemMultiSelected(item);
    }
    return _controller.selectItem?.id == item.id;
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
      child: Container(
        height: 44,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFE8E0FF)),
        ),
        child: TextField(
          controller: _searchController,
          textAlignVertical: TextAlignVertical.center,
          onChanged: (value) {
            if (value.trim().isNotEmpty && !widget.enableMultiSelectAtLeaf) {
              _prepareLeafSearchPathsIfNeeded();
            }
            setState(() {
              _searchKeyword = value;
            });
          },
          decoration: const InputDecoration(
            hintText: '搜索动作（支持拼音首字母）...',
            hintStyle: TextStyle(fontSize: 14, color: Color(0xFF9CA3AF)),
            prefixIcon: Icon(Icons.search, size: 20, color: Color(0xFF9CA3AF)),
            prefixIconConstraints: BoxConstraints(minWidth: 40, minHeight: 40),
            isDense: true,
            border: InputBorder.none,
            contentPadding: EdgeInsets.symmetric(vertical: 0),
          ),
        ),
      ),
    );
  }

  List<MovementResp> _filterMovementList(List<MovementResp> source) {
    final tokens = _resolveSearchTokens(_searchKeyword);
    if (tokens.isEmpty) {
      return source;
    }
    if (_isDirectLeafSearchMode) {
      if (!_hasPreparedLeafSearchPaths) {
        return <MovementResp>[];
      }
      return _filterLeafMovements(tokens);
    }
    return source.where((item) {
      final itemName = item.name ?? '';
      if (itemName.isEmpty) {
        return false;
      }
      final searchIndex = _resolveSearchIndex(itemName);
      return tokens.every((token) => searchIndex.contains(token));
    }).toList();
  }

  List<MovementResp> _filterLeafMovements(List<String> tokens) {
    final List<MovementResp> result = <MovementResp>[];
    final Iterable<MovementResp> leafItems = _leafSearchPathsById.values
        .map((path) => path.level3);
    for (final item in leafItems) {
      final itemName = item.name ?? '';
      if (itemName.isEmpty) {
        continue;
      }
      final searchIndex = _resolveSearchIndex(itemName);
      final bool matched = tokens.every((token) => searchIndex.contains(token));
      if (matched) {
        result.add(item);
      }
    }
    return result;
  }

  List<String> _resolveSearchTokens(String keyword) {
    return keyword
        .toLowerCase()
        .trim()
        .split(RegExp(r'\s+'))
        .map(_normalizeSearchText)
        .where((token) => token.isNotEmpty)
        .toList();
  }

  _MovementSearchIndex _resolveSearchIndex(String itemName) {
    return _searchIndexCache.putIfAbsent(itemName, () {
      return _MovementSearchIndex(
        normalizedName: _normalizeSearchText(itemName),
        fullPinyin: _normalizeSearchText(
          PinyinHelper.getPinyinE(itemName, separator: '', defPinyin: ''),
        ),
        shortPinyin: _normalizeSearchText(PinyinHelper.getShortPinyin(itemName)),
      );
    });
  }

  String _normalizeSearchText(String text) {
    if (text.isEmpty) {
      return '';
    }
    final lower = text.toLowerCase();
    final StringBuffer sb = StringBuffer();
    for (final rune in lower.runes) {
      final bool isAsciiDigit = rune >= 0x30 && rune <= 0x39;
      final bool isAsciiLower = rune >= 0x61 && rune <= 0x7a;
      final bool isChinese = rune >= 0x4e00 && rune <= 0x9fff;
      if (isAsciiDigit || isAsciiLower || isChinese) {
        sb.writeCharCode(rune);
      }
    }
    return sb.toString();
  }

  Future<void> _prepareLeafSearchPathsIfNeeded() async {
    if (widget.level != 1 ||
        widget.enableMultiSelectAtLeaf ||
        _hasPreparedLeafSearchPaths ||
        _isLeafSearchLoading) {
      return;
    }
    _isLeafSearchLoading = true;
    if (mounted) {
      setState(() {});
    }
    try {
      final Map<int, _MovementLeafPath> tempMap = <int, _MovementLeafPath>{};
      final List<MovementResp> level1List =
          List<MovementResp>.from(_controller.movementList);
      for (final level1 in level1List) {
        final int level1Id = level1.id ?? 0;
        if (level1Id <= 0) {
          continue;
        }
        final List<MovementResp> level2List =
            await RadishApi.movementReq(level: 2, parentId: level1Id);
        for (final level2 in level2List) {
          final int level2Id = level2.id ?? 0;
          if (level2Id <= 0) {
            continue;
          }
          final List<MovementResp> level3List =
              await RadishApi.movementReq(level: 3, parentId: level2Id);
          for (final level3 in level3List) {
            final int leafId = level3.id ?? 0;
            if (leafId <= 0) {
              continue;
            }
            tempMap[leafId] = _MovementLeafPath(
              level1: level1,
              level2: level2,
              level3: level3,
            );
          }
        }
      }
      _leafSearchPathsById
        ..clear()
        ..addAll(tempMap);
      _hasPreparedLeafSearchPaths = true;
    } catch (e) {
      debugPrint('预加载动作叶子节点失败: $e');
    } finally {
      _isLeafSearchLoading = false;
      if (mounted) {
        setState(() {});
      }
    }
  }

  Widget _refreshWidget() {
    final List<MovementResp> displayList = _buildDisplayMovementList();
    final List<MovementResp> filteredList = _filterMovementList(displayList);
    final bool useGridStyle =
        widget.level == 3 || _isDirectLeafSearchMode;
    return Column(
      children: [
        _buildSearchBar(),
        Expanded(
          child: _isDirectLeafSearchMode &&
                  !_hasPreparedLeafSearchPaths &&
                  _isLeafSearchLoading
              ? const Center(child: CircularProgressIndicator())
              : filteredList.isEmptyOrNull
              ? Center(
                  child: ScreenNormalImage(
                    fit: BoxFit.fitWidth,
                    assetName: AssetConfig.empty,
                  ),
                )
              : useGridStyle
                  ? Padding(
                      padding: ScreenEdgeInsets.all(24.0),
                      child: buildCategorizedGrid(filteredList),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
                      itemCount: filteredList.length,
                      shrinkWrap: true,
                      itemBuilder: (BuildContext context, int index) {
                        return _itemWidget(
                          context,
                          filteredList[index],
                          index: index,
                          length: filteredList.length,
                        );
                      },
                      separatorBuilder: (BuildContext context, int index) {
                        return const SizedBox.shrink();
                      },
                    ),
        ),
      ],
    );
  }

  List<MovementResp> _buildDisplayMovementList() {
    final List<MovementResp> display =
        List<MovementResp>.from(_controller.movementList);
    if (widget.level == 1 && widget.showPlannerEntry) {
      display.insert(0, _buildPlannerEntryItem());
    }
    return display;
  }

  MovementResp _buildPlannerEntryItem() {
    return MovementResp(
      id: _plannerEntryId,
      name: _plannerEntryName,
      parentId: 0,
      member: 0,
      captureAngle: '',
    );
  }

  bool _isPlannerEntry(MovementResp item) => item.id == _plannerEntryId;

  String _resolveMovementPreviewImage(MovementResp itemData) {
    if (_isPlannerEntry(itemData)) {
      return '';
    }
    final dynamic mapped = movementMap[itemData.name];
    if (mapped is String && mapped.trim().isNotEmpty) {
      return mapped;
    }
    return AssetConfig.defaultMovementIcon;
  }

  Future<void> _onTapMovementItem(MovementResp itemData) async {
    if (_isPlannerEntry(itemData)) {
      _controller.selectItem = null;
      Get.back();
      widget.onSelectedHandle(<int, MovementResp>{});
      return;
    }
    if (_isDirectLeafSearchMode) {
      final int leafId = itemData.id ?? 0;
      final _MovementLeafPath? leafPath = _leafSearchPathsById[leafId];
      if (leafPath != null) {
        await _submitLeafSearchSelection(leafPath);
        return;
      }
    }
    if (widget.level != 3) {
      //有子级别，就进入
      _controller.selectItem = itemData;
      await Get.to(
        () => MovementSelector(
          level: widget.level + 1,
          parentId: itemData.id ?? 0,
          showPlannerEntry: widget.showPlannerEntry,
          enableMultiSelectAtLeaf: widget.enableMultiSelectAtLeaf,
          onMultiSelectedHandle: widget.onMultiSelectedHandle,
          onSelectedHandle: (paths) {
            if (paths != null) {
              Get.back();
              Map<int, MovementResp> tempPaths = paths;
              if (_controller.selectItem != null) {
                tempPaths[widget.level] = _controller.selectItem!;
              }
              widget.onSelectedHandle(tempPaths);
            }
          },
        ),
        preventDuplicates: false,
      );
      return;
    }
    if (_isLeafMultiSelectMode) {
      _controller.toggleMultiSelectItem(itemData);
      return;
    }
    _controller.onTapItem(itemData);
  }

  Future<void> _submitLeafSearchSelection(_MovementLeafPath leafPath) async {
    final MovementResp selectedLeaf = leafPath.level3;
    final myController = Get.find<MyController>();
    final isValid = MyDeviceUtil.isVipEnd(myController.expiredTime ?? "");
    if ((selectedLeaf.member ?? 0) == 1 && isValid) {
      Get.to(() => MembershipPage());
      return;
    }
    Get.back();
    widget.onSelectedHandle(<int, MovementResp>{
      1: leafPath.level1,
      2: leafPath.level2,
      3: selectedLeaf,
    });
  }

  ///选择列表item视图
  Widget _itemWidget(
    BuildContext context,
    MovementResp itemData, {
    required int index,
    required int length,
  }) {
    if (_isPlannerEntry(itemData)) {
      return _plannerItemWidget(itemData);
    }
    return Container(
      margin: const EdgeInsets.only(left: 14.0, right: 14.0, top: 15.0),
      width: double.infinity,
      child: GestureDetector(
        onTap: () async {
          await _onTapMovementItem(itemData);
        },
        child: MovementSelectByStep(
          index: index,
          level: widget.level,
          length: length,
          image: _resolveMovementPreviewImage(itemData),
          title: itemData.name ?? '',
          height: widget.level == 2 ? 400.h : 168.h,
          margin: EdgeInsets.zero,
          // 避免重复 margin
          child: MovementItem.custom(
            onTapItem: () async {
              await _onTapMovementItem(itemData);
            },
          ),
        ),
      ),
    );
  }

  Widget _plannerItemWidget(MovementResp itemData) {
    return Container(
      margin: const EdgeInsets.only(left: 14.0, right: 14.0, top: 15.0),
      width: double.infinity,
      child: GestureDetector(
        onTap: () async {
          await _onTapMovementItem(itemData);
        },
        child: Container(
          height: 168.h,
          padding: const EdgeInsets.symmetric(horizontal: 24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  itemData.name ?? '',
                  style: TextStyle(
                    color: '#FF333333'.toColor,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                ),
                clipBehavior: Clip.antiAlias,
                child: ScreenNormalImage.square(
                  assetName: AssetConfig.robotChatAvatar,
                  size: 56,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget isSelected(bool isSelect) {
    return AnimatedContainer(
      duration: kThemeAnimationDuration,
      width: 28.0,
      decoration: BoxDecoration(
        border: !isSelect ? Border.all(color: Colors.grey) : null,
        shape: BoxShape.circle,
      ),
      child: isSelect
          ? SizedBox.square(
              dimension: 20,
              child: Image.asset(AssetConfig.selected),
            )
          : const SizedBox.square(
              dimension: 20,
            ),
    );
  }

  @override
  Widget? buildBottomNavBar() {
    return widget.level == 3
        ? ScreenBottomContainer(
            backgroundColor: '#FFFFFFFF'.toColor,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 14.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _isLeafMultiSelectMode
                              ? (_controller.multiSelectedItems.isEmpty
                                  ? '未选择动作'
                                  : '已选择${_controller.multiSelectedItems.length}个动作')
                              : (_controller.selectItem?.name ?? ''),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.textStyle.custom(color: '#FFEA5334'.toColor, fontSize: 30),
                        ),
                        Text(
                          _isLeafMultiSelectMode ? '支持多选' : '已选择',
                          style: context.textStyle.custom(color: "#FF8C8C8C".toColor, fontSize: 30),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 300.w,
                    height: 100.h,
                    child: Container(
                      margin: const EdgeInsets.only(right: 11.0),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        gradient: const LinearGradient(
                          colors: [
                            Color(0xFF4C66FD),
                            Color(0xFF724AFB),
                          ],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                      ),
                      child: Center(
                        child: ScreenBottomButton(
                          "确定",
                          backgroundColor: Colors.transparent,
                          textColor: Colors.white,
                          textSize: context.sizeStyle.textContent,
                          onTap: () {
                            if (_isLeafMultiSelectMode) {
                              final List<MovementResp> selectedItems =
                                  _controller.multiSelectedItems;
                              if (selectedItems.isEmpty) {
                                MyToastUtil.showToast('请选择动作');
                                return;
                              }
                              final myController = Get.find<MyController>();
                              final isValid = MyDeviceUtil.isVipEnd(
                                  myController.expiredTime ?? "");
                              final bool containsVipAction = selectedItems.any(
                                (item) => (item.member ?? 0) == 1,
                              );
                              if (containsVipAction && isValid) {
                                Get.to(() => MembershipPage());
                                return;
                              }
                              final MovementResp primarySelected =
                                  _controller.selectItem ?? selectedItems.first;
                              widget.onMultiSelectedHandle
                                  ?.call(List<MovementResp>.from(selectedItems));
                              Get.back();
                              widget.onSelectedHandle({widget.level: primarySelected});
                              return;
                            }
                            if (_controller.selectItem == null) {
                              MyToastUtil.showToast('请选择动作');
                              return;
                            }
                            final myController = Get.find<MyController>();
                            final isValid = MyDeviceUtil.isVipEnd(myController.expiredTime ?? "");
                            if (_controller.selectItem?.member == 1 && isValid) {
                              Get.to(() => MembershipPage());
                              return;
                            }
                            Get.back();
                            widget.onSelectedHandle({widget.level: _controller.selectItem!});
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              )
            ],
          )
        : null;
  }
}

class _MovementSearchIndex {
  final String normalizedName;
  final String fullPinyin;
  final String shortPinyin;

  const _MovementSearchIndex({
    required this.normalizedName,
    required this.fullPinyin,
    required this.shortPinyin,
  });

  bool contains(String keyword) {
    return normalizedName.contains(keyword) ||
        fullPinyin.contains(keyword) ||
        shortPinyin.contains(keyword);
  }
}

class _MovementLeafPath {
  final MovementResp level1;
  final MovementResp level2;
  final MovementResp level3;

  const _MovementLeafPath({
    required this.level1,
    required this.level2,
    required this.level3,
  });
}

class MovementSelectorController extends MyBaseController<_MovementSelectorState> {
  List<MovementResp> movementList = [];
  MovementResp? selectItem;
  bool isLoading = true;
  final List<MovementResp> _multiSelectedItems = <MovementResp>[];

  List<MovementResp> get multiSelectedItems =>
      List<MovementResp>.unmodifiable(_multiSelectedItems);

  @override
  Future<void> loadData() async {
    isLoading = true;
    movementList = await RadishApi.movementReq(level: state.widget.level, parentId: state.widget.parentId);

    // 如果是二级页面，需要判断父级是否为腿部
    if (state.widget.level == 2) {
      // 获取父级信息来判断是否为腿部
      List<MovementResp> parentList = await RadishApi.movementReq(level: 1, parentId: 0);
      MovementResp? parent = parentList.firstWhereOrNull((item) => item.id == state.widget.parentId);

      // 如果父级是腿部，则过滤掉"下臀"选项
      if (parent?.name == "腿部") {
        movementList = movementList.where((item) => item.name != "下臀").toList();
      }
    }

    _multiSelectedItems.clear();
    if (movementList.isNotEmpty) {
      final bool isLeafMultiSelectMode =
          state.widget.level == 3 && state.widget.enableMultiSelectAtLeaf;
      selectItem = isLeafMultiSelectMode ? null : movementList.first;
    } else {
      selectItem = null;
    }
    isLoading = false;
    update();
  }


  onTapItem(var item) {
    selectItem = item;
    update();
  }

  bool isItemMultiSelected(MovementResp item) {
    return _indexOfMultiSelectedItem(item) >= 0;
  }

  void toggleMultiSelectItem(MovementResp item) {
    final int selectedIndex = _indexOfMultiSelectedItem(item);
    if (selectedIndex >= 0) {
      final MovementResp removed = _multiSelectedItems.removeAt(selectedIndex);
      if (_isSameMovement(selectItem, removed)) {
        selectItem = _multiSelectedItems.isNotEmpty
            ? _multiSelectedItems.last
            : null;
      }
    } else {
      _multiSelectedItems.add(item);
      selectItem = item;
    }
    update();
  }

  int _indexOfMultiSelectedItem(MovementResp item) {
    return _multiSelectedItems.indexWhere((e) => _isSameMovement(e, item));
  }

  bool _isSameMovement(MovementResp? a, MovementResp? b) {
    if (a == null || b == null) return false;
    if (a.id != null && b.id != null) {
      return a.id == b.id;
    }
    return (a.name ?? '').trim() == (b.name ?? '').trim();
  }
}

class TopLeftRoundedTriangleClipper extends CustomClipper<Path> {
  final double radius;

  TopLeftRoundedTriangleClipper({this.radius = 11.0});

  @override
  Path getClip(Size size) {
    final path = Path();

    // 起点：左下直角点
    path.moveTo(0, size.height);

    // 直接连接到右上直角点（不处理该角）
    path.lineTo(size.width, 0);

    // 左上圆角处理
    path.lineTo(radius, 0);
    path.quadraticBezierTo(0, 0, 0, radius);

    path.close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => true;
}
