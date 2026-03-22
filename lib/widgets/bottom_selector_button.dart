import 'package:flutter/material.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

class BottomSelectorButton extends StatelessWidget {
  final String? text;
  final Function() onTap;

  ///是否显示全选
  final bool isShowSelectAll;
  final bool isSelectAll;
  final Function()? onTapSelectAll;

  const BottomSelectorButton(
      {super.key,
      required this.onTap,
      required this.text, 
      this.isSelectAll = false,
      this.isShowSelectAll = false,
      this.onTapSelectAll});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        if (isShowSelectAll)
          GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTapSelectAll,
              child: Row(
                children: [
                  ScreenSvgImage(
                    assetName: isSelectAll
                        ? BaseAssetConfig.selected
                        : BaseAssetConfig.unSelected,
                    width: 36,
                    height: 36,
                    color: isSelectAll ? context.colorStyle.theme : null,
                  ),
                  const ScreenSpacer.hSpacingStandard(),
                  Text('全选', style: context.textStyle.subTitle()),
                  const ScreenSpacer.vSpacingLarge(),
                ],
              )),
        Expanded(
          child: ScreenText.subTitle(
            Characters("已选择: ${text ?? ''}").join('\u{200B}'),
            color: context.colorStyle.theme,
            fontStyle: const MyFontStyle.regular(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        SizedBox(
          width: 24.w,
        ),
        InkWellContainer(
          borderRadius: BorderRadius.all(
            Radius.circular(
              Get.context!.sizeStyle.roundMid.r,
            ),
          ),
          border: Border.all(
            color: context.colorStyle.theme,
            width: 2.w,
          ),
          backgroundColor: Get.context!.colorStyle.theme,
          padding: ScreenEdgeInsets.only(
            left: 24,
            right: 24,
            top: 12,
            bottom: 12,
          ),
          onTap: onTap,
          child: Text(
            '确定',
            style: TextStyle(
              fontWeight: const MyFontStyle.regular().fontWeight,
              fontSize: Get.context!.sizeStyle.textContent.sp,
              color: Get.context!.colorStyle.white,
            ),
          ),
        ),
      ],
    );
  }
}
