import 'package:flutter/material.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

/// 设置项Item
class MovementItem extends StatelessWidget {
  final GestureTapCallback? onTapItem;
  final CrossAxisAlignment? crossAxisAlignment;

  /// 自定义展示
  const MovementItem.custom({
    super.key,
    this.onTapItem,
    this.crossAxisAlignment,
  });

  @override
  Widget build(BuildContext context) {
    var child = Column(
      children: [
        Row(
          crossAxisAlignment: crossAxisAlignment ?? CrossAxisAlignment.center,
          children: const [
            ScreenSpacer.hSpacingLarge(),
          ],
        ),
      ],
    );
    return Material(
      color: MyThemeManage.isDarkMode()
          ? BaseColorConfig.darkCardBackground
          : Colors.transparent.withOpacity(0),
      child: onTapItem != null
          ? InkWell(
        highlightColor: Colors.transparent, // 取消高亮颜色
        splashColor: Colors.transparent,
        onTap: () {
          MyBaseUtil.hideKeyboard();
          onTapItem!();
        },
        child: SizedBox(
           child: child,
        ),
      )
          : child,
    );
  }
}