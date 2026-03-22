import 'dart:convert';
import 'package:radish_coach_app/model/parse_nullable_resp.dart';

class ChatResp {
  ChatResp({
    this.id,
    this.model,
    this.usage,
    this.choices,
  });

  factory ChatResp.fromJson(Map<String, dynamic> jsonRes) {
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
    return ChatResp(
      id: asT<String?>(jsonRes['id']),
      model: asT<String?>(jsonRes['model']),
      usage: jsonRes['usage'] == null
          ? null
          : Usage.fromJson(asT<Map<String, dynamic>>(jsonRes['usage'])!),
      choices: choices,
    );
  }

  String? id;
  String? model;
  Usage? usage;
  List<Choices>? choices;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'model': model,
        'usage': usage,
        'choices': choices,
      };

  ChatResp copy() {
    return ChatResp(
      id: id,
      model: model,
      usage: usage?.copy(),
      choices: choices?.map((Choices e) => e.copy()).toList(),
    );
  }
}

class Usage {
  Usage({
    this.promptTokens,
    this.completionTokens,
    this.totalTokens,
  });

  factory Usage.fromJson(Map<String, dynamic> jsonRes) => Usage(
        promptTokens: asT<int?>(jsonRes['prompt_tokens']),
        completionTokens: asT<int?>(jsonRes['completion_tokens']),
        totalTokens: asT<int?>(jsonRes['total_tokens']),
      );

  int? promptTokens;
  int? completionTokens;
  int? totalTokens;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'prompt_tokens': promptTokens,
        'completion_tokens': completionTokens,
        'total_tokens': totalTokens,
      };

  Usage copy() {
    return Usage(
      promptTokens: promptTokens,
      completionTokens: completionTokens,
      totalTokens: totalTokens,
    );
  }
}

class Choices {
  Choices({
    this.message,
    this.finishReason,
    this.index,
  });

  factory Choices.fromJson(Map<String, dynamic> jsonRes) => Choices(
        message: jsonRes['message'] == null
            ? null
            : Message.fromJson(asT<Map<String, dynamic>>(jsonRes['message'])!),
        finishReason: asT<String?>(jsonRes['finish_reason']),
        index: asT<int?>(jsonRes['index']),
      );

  Message? message;
  String? finishReason;
  int? index;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'message': message,
        'finish_reason': finishReason,
        'index': index,
      };

  Choices copy() {
    return Choices(
      message: message?.copy(),
      finishReason: finishReason,
      index: index,
    );
  }
}

class Message {
  Message({
    this.role,
    this.content,
  });

  factory Message.fromJson(Map<String, dynamic> jsonRes) => Message(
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

  Message copy() {
    return Message(
      role: role,
      content: content,
    );
  }
}
