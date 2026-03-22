import 'dart:convert';

import 'package:radish_coach_app/model/parse_nullable_resp.dart';

class ChatReq {
  ChatReq({
    this.chatId,
    this.conversationId,
    this.stream,
    this.detail,
    this.variables,
    this.messages,
  });

  factory ChatReq.fromJson(Map<String, dynamic> jsonRes) {
    final List<Messages>? messages =
        jsonRes['messages'] is List ? <Messages>[] : null;
    if (messages != null) {
      for (final dynamic item in jsonRes['messages']!) {
        if (item != null) {
          tryCatch(() {
            messages.add(Messages.fromJson(asT<Map<String, dynamic>>(item)!));
          });
        }
      }
    }
    return ChatReq(
      chatId: asT<String?>(jsonRes['chatId']),
      conversationId: asT<String?>(jsonRes['conversationId']) ??
          asT<String?>(jsonRes['conversation_id']),
      stream: asT<bool?>(jsonRes['stream']),
      detail: asT<bool?>(jsonRes['detail']),
      variables: jsonRes['variables'] == null
          ? null
          : Variables.fromJson(
              asT<Map<String, dynamic>>(jsonRes['variables'])!),
      messages: messages,
    );
  }

  String? chatId;
  String? conversationId;
  bool? stream;
  bool? detail;
  Variables? variables;
  List<Messages>? messages;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'chatId': chatId,
        'conversationId': conversationId,
        'stream': stream,
        'detail': detail,
        'variables': variables,
        'messages': messages,
      };

  ChatReq copy() {
    return ChatReq(
      chatId: chatId,
      conversationId: conversationId,
      stream: stream,
      detail: detail,
      variables: variables?.copy(),
      messages: messages?.map((Messages e) => e.copy()).toList(),
    );
  }
}

class Variables {
  Variables({
    this.uid,
    this.name,
  });

  factory Variables.fromJson(Map<String, dynamic> jsonRes) => Variables(
        uid: asT<String?>(jsonRes['uid']),
        name: asT<String?>(jsonRes['name']),
      );

  String? uid;
  String? name;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'uid': uid,
        'name': name,
      };

  Variables copy() {
    return Variables(
      uid: uid,
      name: name,
    );
  }
}

class Messages {
  Messages({
    this.content,
    this.role,
  });

  factory Messages.fromJson(Map<String, dynamic> jsonRes) => Messages(
        content: asT<String?>(jsonRes['content']),
        role: asT<String?>(jsonRes['role']),
      );

  String? content;
  String? role;

  @override
  String toString() {
    return jsonEncode(this);
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'content': content,
        'role': role,
      };

  Messages copy() {
    return Messages(
      content: content,
      role: role,
    );
  }
}
