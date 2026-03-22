class SpuPageResponse {
  int code;
  SpuList? data;
  String msg;

  SpuPageResponse({required this.code, this.data, required this.msg});

  factory SpuPageResponse.fromJson(Map<String, dynamic> json) {
    return SpuPageResponse(
      code: json['code'],
      data: json['data'] != null ? SpuList.fromJson(json['data']) : null,
      msg: json['msg'],
    );
  }
}

class SpuList {
  List<SpuItem> list;
  int total;

  SpuList({required this.list, required this.total});

  factory SpuList.fromJson(Map<String, dynamic> json) {
    var list = json['list'] as List;
    List<SpuItem> skuList =
    list.map((item) => SpuItem.fromJson(item)).toList();
    skuList.sort((a, b) => b.id.compareTo(a.id));

    return SpuList(
      list: skuList,
      total: json['total'],
    );
  }
}

class SpuItem {
  int id;
  String name;
  String introduction;
  int categoryId;
  String picUrl;
  List<String> sliderPicUrls;
  bool specType;
  int price;
  int marketPrice;
  int stock;
  int salesCount;
  List<int> deliveryTypes;

  SpuItem({
    required this.id,
    required this.name,
    required this.introduction,
    required this.categoryId,
    required this.picUrl,
    required this.sliderPicUrls,
    required this.specType,
    required this.price,
    required this.marketPrice,
    required this.stock,
    required this.salesCount,
    required this.deliveryTypes,
  });

  factory SpuItem.fromJson(Map<String, dynamic> json) {
    return SpuItem(
      id: json['id'],
      name: json['name'],
      introduction: json['introduction'],
      categoryId: json['categoryId'],
      picUrl: json['picUrl'],
      sliderPicUrls: (json['sliderPicUrls'] as List).map((item) => item.toString()).toList(),
      specType: json['specType'],
      price: json['price'],
      marketPrice: json['marketPrice'],
      stock: json['stock'],
      salesCount: json['salesCount'],
      deliveryTypes: (json['deliveryTypes'] as List).map((item) => item as int).toList(),
    );
  }
}

