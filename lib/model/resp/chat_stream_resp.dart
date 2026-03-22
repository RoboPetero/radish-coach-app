import 'dart:convert';
import 'package:radish_coach_app/model/parse_nullable_resp.dart';

class ChatStreamResp {
  ChatStreamResp({
    this.id,
    this.object,
    this.created,
    this.model,
    this.choices,
  });

  factory ChatStreamResp.fromJson(Map<String, dynamic> jsonRes) {
    final List<Choices>? choices =
        jsonRes['choices'] is List ? <Choices>[] : null;
    if (choices != null) {
      for (final dynamic item in jsonRes['choices']!) {
        if (item != null) {
          tryCatch(() {
            choices.add(Choices.fromJson(asT<Map<String, dynamic>>(item)!));
          });
        }
      }
    }
    return ChatStreamResp(
      id: asT<String?>(jsonRes['id']),
      object: asT<String?>(jsonRes['object']),
      created: asT<int?>(jsonRes['created']),
      model: asT<String?>(jsonRes['model']),
      choices: choices,
    );
  }

  String? id;
  String? object;
  int? created;
  String? model;
  List<Choices>? choices;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'object': object,
        'created': created,
        'model': model,
        'choices': choices,
      };

  ChatStreamResp copy() {
    return ChatStreamResp(
      id: id,
      object: object,
      created: created,
      model: model,
      choices: choices?.map((Choices e) => e.copy()).toList(),
    );
  }
}

class Choices {
  Choices({
    this.delta,
    this.index,
    this.finishReason,
  });

  factory Choices.fromJson(Map<String, dynamic> jsonRes) => Choices(
        delta: jsonRes['delta'] == null
            ? null
            : Delta.fromJson(asT<Map<String, dynamic>>(jsonRes['delta'])!),
        index: asT<int?>(jsonRes['index']),
        finishReason: asT<Object?>(jsonRes['finish_reason']),
      );

  Delta? delta;
  int? index;
  Object? finishReason;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'delta': delta,
        'index': index,
        'finish_reason': finishReason,
      };

  Choices copy() {
    return Choices(
      delta: delta?.copy(),
      index: index,
      finishReason: finishReason,
    );
  }
}

class Delta {
  Delta({
    this.role,
    this.content,
  });

  factory Delta.fromJson(Map<String, dynamic> jsonRes) => Delta(
        role: asT<String?>(jsonRes['role']),
        content: asT<String?>(jsonRes['content']),
      );

  String? role;
  String? content;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'role': role,
        'content': content,
      };

  Delta copy() {
    return Delta(
      role: role,
      content: content,
    );
  }
}
