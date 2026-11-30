import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// One request the app sent.
class SentRequest {
  SentRequest(this.method, this.path, this.headers, this.body);
  final String method;
  final String path;                 // e.g. /understand
  final Map<String, dynamic> headers;
  final Map<String, dynamic>? body;
}

/// Replaces Dio's network layer: records every request and answers from [routes]
/// (path -> reply). A reply is a JSON map (HTTP 200), a [FakeReply], or a [SocketException]
/// to simulate "no internet". Paths not in [routes] answer 404.
class FakeBackend implements HttpClientAdapter {
  FakeBackend(this.routes);
  final Map<String, Object> routes;
  final List<SentRequest> sent = [];

  List<String> get paths => sent.map((r) => r.path).toList();
  SentRequest last(String path) => sent.lastWhere((r) => r.path == path);

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    final path = options.uri.path.replaceFirst(RegExp(r'^/api'), '');
    sent.add(SentRequest(options.method, path, Map.of(options.headers),
        options.data is Map ? Map<String, dynamic>.from(options.data as Map) : null));
    final reply = routes[path];
    if (reply is SocketException) throw reply;
    final fake = reply is FakeReply ? reply : (reply == null ? const FakeReply(404, {'error': 'not_found'}) : FakeReply(200, reply as Map<String, dynamic>));
    return ResponseBody.fromString(jsonEncode(fake.body), fake.status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }

  @override
  void close({bool force = false}) {}
}

class FakeReply {
  const FakeReply(this.status, this.body);
  final int status;
  final Map<String, dynamic> body;
}

/// /understand replies shaped exactly like the hosted backend's (all fields present).
Map<String, dynamic> understandReply(String intent, [Map<String, dynamic> fields = const {}]) => {
      'intent': intent,
      'confidence': 0.95,
      'contact_name': null,
      'contact_source': null,
      'message': null,
      'query': null,
      'maps_mode': null,
      'money_kind': null,
      'matched': null,
      'needs': null,
      'setting': null,
      'action': null,
      'open_settings': null,
      'suggest_alert': false,
      'reason': null,
      'source': 'embedding',
      ...fields,
    };

Map<String, dynamic> askReply(String kind, [Map<String, dynamic> fields = const {}]) => {
      'kind': kind,
      'task': null,
      'action': null,
      'title': null,
      'steps': <Object>[],
      'open_settings': null,
      'video': null,
      'money_kind': null,
      'suggest_alert': false,
      'reason': null,
      'cached': false,
      'source': 'none',
      ...fields,
    };
