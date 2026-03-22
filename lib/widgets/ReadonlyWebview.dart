import 'package:flutter/material.dart';
import 'package:xjj_app_base/xjj_app_base.dart';

class ReadonlyWebview extends StatelessWidget {
  final String? url;
  final String? htmlStr;
  final String title;
  final WebViewController _controller = WebViewController();
  ReadonlyWebview({super.key, this.url, this.htmlStr, required this.title});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        iconTheme: const IconThemeData(
          color: Color(0xFF333333),
        ),
        backgroundColor: const Color(0xFFDFF1FF),
        title: Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            color: Color(0xFF333333),
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
      body: WebView(
        url: url,
        htmlStr: htmlStr,
        navigationDelegate: (NavigationRequest request) {
          // 防止跳转外部浏览器
          if (request.url.startsWith('http')) {
            return NavigationDecision.navigate;
          }
          return NavigationDecision.prevent;
        },
        webViewController: url == null ? null : (_controller
          ..setJavaScriptMode(JavaScriptMode.unrestricted)
          ..setNavigationDelegate(
            NavigationDelegate(
              onPageFinished: (String url) {
                // 页面加载完成后的操作
              },
            ),
          )
          ..loadRequest(Uri.parse(url!))),
      ),
    );
  }
}
