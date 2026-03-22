class SpuDetailResponse {
  final int code;
  final SpuDetail? data;
  final String msg;

  SpuDetailResponse({required this.code, this.data, required this.msg});

  factory SpuDetailResponse.fromJson(Map<String, dynamic> json) {
    return SpuDetailResponse(
      code: json['code'],
      data: json['data'] != null ? SpuDetail.fromJson(json['data']) : null,
      msg: json['msg'],
    );
  }
}

class SpuDetail {
  final int id;
  final String name;
  final String introduction;
  final String description;
  final int categoryId;
  final String picUrl;
  final List<String> sliderPicUrls;
  final bool specType;
  final int price;
  final int marketPrice;
  final int stock;
  final int salesCount;
  final List<Spu> skus;

  SpuDetail({
    required this.id,
    required this.name,
    required this.introduction,
    required this.description,
    required this.categoryId,
    required this.picUrl,
    required this.sliderPicUrls,
    required this.specType,
    required this.price,
    required this.marketPrice,
    required this.stock,
    required this.skus,
    required this.salesCount,
  });

  factory SpuDetail.fromJson(Map<String, dynamic> json) {
    var skuList = json['skus'] as List;
    List<Spu> skus = skuList.map((item) => Spu.fromJson(item)).toList();

    return SpuDetail(
      id: json['id'],
      name: json['name'],
      introduction: json['introduction'],
      description: json['description'],
      categoryId: json['categoryId'],
      picUrl: json['picUrl'],
      sliderPicUrls: (json['sliderPicUrls'] as List).map((e) => e.toString()).toList(),
      specType: json['specType'],
      price: json['price'],
      marketPrice: json['marketPrice'],
      stock: json['stock'],
      skus: skus,
      salesCount: json['salesCount'],
    );
  }
}

class Spu {
  final int id;
  final int price;
  final int marketPrice;
  final int vipPrice;
  final String picUrl;
  final int stock;
  final double weight;
  final double volume;
  final List<Property> properties;

  Spu({
    required this.id,
    required this.price,
    required this.marketPrice,
    required this.vipPrice,
    required this.picUrl,
    required this.stock,
    required this.weight,
    required this.volume,
    required this.properties,
  });

  factory Spu.fromJson(Map<String, dynamic> json) {
    var propertyList = json['properties'] as List;
    List<Property> properties =
    propertyList.map((item) => Property.fromJson(item)).toList();

    return Spu(
      id: json['id'],
      price: json['price'],
      marketPrice: json['marketPrice'],
      vipPrice: json['vipPrice'] ?? 0,
      picUrl: json['picUrl'],
      stock: json['stock'],
      weight: json['weight'].toDouble(),
      volume: json['volume'].toDouble(),
      properties: properties,
    );
  }
}

class Property {
  final int propertyId;
  final String propertyName;
  final int valueId;
  final String valueName;

  Property({
    required this.propertyId,
    required this.propertyName,
    required this.valueId,
    required this.valueName,
  });

  factory Property.fromJson(Map<String, dynamic> json) {
    return Property(
      propertyId: json['propertyId'],
      propertyName: json['propertyName'],
      valueId: json['valueId'],
      valueName: json['valueName'],
    );
  }
}
