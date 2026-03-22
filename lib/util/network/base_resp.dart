import 'dart:convert';

import 'package:radish_coach_app/model/parse_nullable_resp.dart';


class BaseResp {
  BaseResp({
    this.code,
    this.message,
    this.validErrors,
  });

  factory BaseResp.fromJson(Map<String, dynamic> jsonRes) {
    final List<ValidErrors>? validErrors =
        jsonRes['validErrors'] is List ? <ValidErrors>[] : null;
    if (validErrors != null) {
      for (final dynamic item in jsonRes['validErrors']!) {
        if (item != null) {
          tryCatch(() {
            validErrors
                .add(ValidErrors.fromJson(asT<Map<String, dynamic>>(item)!));
          });
        }
      }
    }
    return BaseResp(
      code: asT<int?>(jsonRes['code']),
      message: asT<String?>(jsonRes['message']),
      validErrors: validErrors,
    );
  }

  int? code;
  String? message;
  List<ValidErrors>? validErrors;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'code': code,
        'message': message,
        'validErrors': validErrors,
      };

  BaseResp copy() {
    return BaseResp(
      code: code,
      message: message,
      validErrors: validErrors?.map((ValidErrors e) => e.copy()).toList(),
    );
  }
}

class ValidErrors {
  ValidErrors({
    this.field,
    this.message,
  });

  factory ValidErrors.fromJson(Map<String, dynamic> jsonRes) => ValidErrors(
        field: asT<String?>(jsonRes['field']),
        message: asT<String?>(jsonRes['message']),
      );

  String? field;
  String? message;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'field': field,
        'message': message,
      };

  ValidErrors copy() {
    return ValidErrors(
      field: field,
      message: message,
    );
  }
}
