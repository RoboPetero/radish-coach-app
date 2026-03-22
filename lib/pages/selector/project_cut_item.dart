import 'package:flutter/material.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

class ProjectCutItem extends StatelessWidget {
  final int index;
  final int length;
  final Widget child;

  const ProjectCutItem(
      {super.key,
      required this.index,
      required this.length,
      required this.child});

  @override
  Widget build(BuildContext context) {
    if (index == 0 && length == 1) {
      return ScreenRoundCut(radius: 16, child: child);
    } else if (index == 0) {
      return ScreenRoundCut.top(radius: 16, child: child);
    } else if (index == (length - 1)) {
      return ScreenRoundCut.bottom(radius: 16, child: child);
    } else {
      return child;
    }
  }
}
