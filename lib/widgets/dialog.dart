import 'package:flutter/material.dart';

///显示带有取消、确认的弹窗
Future<bool> showConfirm(
  BuildContext context,
  String title, {
  Widget? content,
  bool showCloseButton = false,
  bool showFalseButton = true,
  bool outsideDismiss = true, //点击弹窗外部，关闭弹窗，默认为true，true：可以关闭  false：不可以关闭
  String? trueLabel,
  String? falseLabel,
  Function()? trueFunction,
  Function()? falseFunction,
  Widget? falseChild,
  Widget? trueChild,
  TextStyle trueLabelStyle = const TextStyle(
      fontSize: 16, color: Color(0xFF0052D9), fontWeight: FontWeight.bold),
  TextStyle falseLabelStyle = const TextStyle(
      fontSize: 16, color: Color(0xff231815), fontWeight: FontWeight.bold),
  Widget Function(BuildContext context, Widget child)? builder,
}) {
  trueLabel ??= '确定';
  falseLabel ??= '取消';
  List<Widget> actions = <Widget>[];
  if (showFalseButton) {
    actions.add(
      Flexible(
        flex: 1,
        child: InkWell(
          onTap: falseFunction ??
              () {
                Navigator.of(context).pop(false);
              },
          child: SizedBox(
            height: 46,
            child: Center(
              child: falseChild ??
                  Text(
                    falseLabel,
                    style: falseLabelStyle,
                  ),
            ),
          ),
        ),
      ),
    );
  }
  actions.add(
    Container(
      width: 1,
      height: 46,
      color: const Color(0xFFEFEFEF),
    ),
  );
  actions.add(
    Flexible(
      flex: 1,
      child: InkWell(
        onTap: trueFunction ??
            () {
              Navigator.of(context).pop(true);
            },
        child: SizedBox(
          height: 46,
          child: Center(
            child: trueChild ??
                Text(
                  trueLabel,
                  style: trueLabelStyle,
                ),
          ),
        ),
      ),
    ),
  );
  return showDialog(
    context: context,
    barrierDismissible: outsideDismiss,
    builder: (ctx) {
      Widget child = Stack(
        children: <Widget>[
          Material(
            type: MaterialType.transparency,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Colors.white,
              ),
              width: 200,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const SizedBox(height: 20),
                  title == ''
                      ? const SizedBox()
                      : Container(
                          margin: const EdgeInsets.symmetric(horizontal: 20),
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF3C424D),
                            ),
                          ),
                        ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    margin: const EdgeInsets.only(top: 7),
                    child: content ?? const SizedBox(),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    height: 1,
                    color: const Color(0xFFEFEFEF),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.max,
                    children: actions,
                  )
                ],
              ),
            ),
          ),
        ],
      );
      if (builder != null) {
        child = builder(context, child);
      } else {
        child = Center(child: child);
      }

      return WillPopScope(
        onWillPop: () async {
          return outsideDismiss;
        },
        child: child,
      );
    },
  ).then((value) => value ?? false);
}
