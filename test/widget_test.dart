// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:radish_coach_app/api/radish_api.dart';
import 'package:radish_coach_app/model/resp/angle_pic_list.dart';

import 'package:radish_coach_app/model/resp/spu_detail.dart';

void main() {
  testWidgets('Counter increments smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    // await tester.pumpWidget(const MyApp());

    String test = '''
{
  "code": 0,
  "data": {
    "id": 642,
    "name": "测试套餐",
    "introduction": "测试套餐",
    "description": "<p>1</p>",
    "categoryId": 84,
    "picUrl": "http://43.138.8.98:48080/admin-api/infra/file/29/get/20250609/5_1749424267682.jpg",
    "sliderPicUrls": [
      "http://43.138.8.98:48080/admin-api/infra/file/29/get/20250609/banner_2_1749424271197.jpg",
      "http://43.138.8.98:48080/admin-api/infra/file/29/get/20250609/banner_3_1749424273612.jpg"
    ],
    "specType": true,
    "price": 1,
    "marketPrice": 1,
    "stock": 1253,
    "salesCount": 76,
    "skus": [
      {
        "id": 41,
        "properties": [
          {
            "propertyId": 1,
            "propertyName": "有效天数",
            "valueId": 5,
            "valueName": "30"
          }
        ],
        "price": 1,
        "marketPrice": 1,
        "vipPrice": null,
        "picUrl": "",
        "stock": 86,
        "weight": 10.0,
        "volume": 10.0
      },
      {
        "id": 42,
        "properties": [
          {
            "propertyId": 1,
            "propertyName": "有效天数",
            "valueId": 6,
            "valueName": "180"
          }
        ],
        "price": 1,
        "marketPrice": 1,
        "vipPrice": null,
        "picUrl": "",
        "stock": 88,
        "weight": 10.0,
        "volume": 10.0
      },
      {
        "id": 43,
        "properties": [
          {
            "propertyId": 1,
            "propertyName": "有效天数",
            "valueId": 7,
            "valueName": "365"
          }
        ],
        "price": 1,
        "marketPrice": 1,
        "vipPrice": null,
        "picUrl": "",
        "stock": 81,
        "weight": 10.0,
        "volume": 10.0
      },
      {
        "id": 44,
        "properties": [
          {
            "propertyId": 1,
            "propertyName": "有效天数",
            "valueId": 31,
            "valueName": "90"
          }
        ],
        "price": 1,
        "marketPrice": 1,
        "vipPrice": null,
        "picUrl": "",
        "stock": 998,
        "weight": 10.0,
        "volume": 10.0
      }
    ]
  },
  "msg": ""
}
''';

    String test2 = '''
{
  "angle_id": 9,
  "angle_name": "大腿与小腿夹角",
  "descr": ""
}    ''';
    // AnglePicList list = AnglePicList.fromJson(jsonDecode(test2));
    // print(list.angleName);
    // SpuDetailResponse response = SpuDetailResponse.fromJson(jsonDecode(test));
    // print(response);
    // // Verify that our counter starts at 0.
    // expect(find.text('0'), findsOneWidget);
    // expect(find.text('1'), findsNothing);

    String test3 = '''
{
	"code": 0,
	"data": {
		"list": [{
				"id": 7,
				"title": "会员权益4",
				"type": 1,
				"content": "<p>解锁更专业的VIP动作大模型</p>",
				"status": 0,
				"createTime": 1753844550000
			},
			{
				"id": 6,
				"title": "会员权益4",
				"type": 1,
				"content": "<p>解锁更专业的VIP动作大模型</p>",
				"status": 0,
				"createTime": 1753844550000
			},
			{
				"id": 5,
				"title": "会员权益4",
				"type": 1,
				"content": "<p>解锁更专业的VIP动作大模型</p>",
				"status": 0,
				"createTime": 1753844550000
			},
			{
				"id": 4,
				"title": "会员权益4",
				"type": 1,
				"content": "<p>解锁更专业的VIP动作大模型</p>",
				"status": 0,
				"createTime": 1753844550000
			}
		]
	}
}
''';
    print(NoticeAllResp.fromJson(jsonDecode(test3)));
    // Tap the '+' icon and trigger a frame.
    // await tester.tap(find.byIcon(Icons.add));
    // await tester.pump();
    //
    // // Verify that our counter has incremented.
    // expect(find.text('0'), findsNothing);
    // expect(find.text('1'), findsOneWidget);
  });
}
