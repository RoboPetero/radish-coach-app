import 'package:flutter/material.dart';

class ConfirmationDialog extends StatelessWidget {
  final String content;
  final String? title;
  final bool isOneButton;
  final VoidCallback? onConfirm;
  final String? confirmText;
  final String? cancelText;
  final bool needLoading;
  final bool noButton;
  final bool bindMobile;
  final TextEditingController? inputController; // 输入控制器

  const ConfirmationDialog({super.key,
    required this.content,
    this.title,
    required this.isOneButton,
    this.onConfirm,
    this.confirmText,
    this.cancelText,
    this.needLoading = false,
    this.noButton = false,
    this.bindMobile = false,
    this.inputController,});

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24.0),
      ),
      elevation: 4,
      child: Container(
        constraints: const BoxConstraints(minWidth: 315),
        padding: const EdgeInsets.fromLTRB(10, 20, 10, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 标题部分
            _buildHeader(context, title),
            const SizedBox(height: 16),
            // 内容区域
            Center(
              child: Text(content,
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: Color(0xFF6F4DFC)),
              ),
            ),
            // 新增 Loading 指示器
            if (needLoading) const Padding(
              padding: EdgeInsets.only(top: 12),
              child: CircularProgressIndicator(
                color: Color(0xFF6F4DFC), // 和按钮颜色一致
                strokeWidth: 2.0,
              ),
            ),
            if (bindMobile)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: TextField(
                  controller: inputController ?? TextEditingController(),
                  decoration: InputDecoration(
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: Colors.grey[200],
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                  textAlign: TextAlign.left,
                ),
              ),
            const SizedBox(height: 24),
            // 按钮区域
            if (noButton) const SizedBox(height: 5) else isOneButton ? _buildOneButtonRow(context) : _buildButtonRow(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, String? title) {
    return Center(
      child: Text(
        title ?? '操作确认',
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w600,
          color: Color(0xFF1A1A1A),
        ),
      ),
    );
  }

  Widget _buildButtonRow(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [

        const SizedBox(width: 12),
        ElevatedButton(
          onPressed: () {
            print("222222");
            onConfirm?.call();
            Navigator.of(context).pop(context);
          },
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(120, 40),
            backgroundColor: const Color(0xFF6F4DFC),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(27)),
          ),
          child: Text(confirmText ?? '返回'),
        ),
      ],
    );
  }
  Widget _buildOneButtonRow(BuildContext context) {
    return Center(
      child: ElevatedButton(
        onPressed: () {
          onConfirm?.call();
          Navigator.of(context).pop(context);
        },
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(134, 40),
          backgroundColor: const Color(0xFF6F4DFC),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(27)),
        ),
        child: Text(confirmText ?? '返回'),
      ),
    );
  }
}