import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iblog_mobile/shared/http/client.dart';

/// Answers requests from a handler and records them.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);
  final (int, Object?) Function(RequestOptions) handler;
  final calls = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    calls.add(o);
    final (status, json) = handler(o);
    return ResponseBody.fromString(json == null ? '' : jsonEncode(json), status, headers: {
      Headers.contentTypeHeader: ['application/json'],
    });
  }

  @override
  void close({bool force = false}) {}
}

HttpClient client(FakeAdapter a, TokenStore tokens, {void Function()? expired}) =>
    HttpClient(tokens: tokens, locale: () => 'uz', baseUrl: 'http://api/api', dio: Dio()..httpClientAdapter = a, onSessionExpired: expired);

void main() {
  test('sends bearer and Accept-Language, unwraps JSON', () async {
    final a = FakeAdapter((_) => (200, {'data': {'ok': true}}));
    final tokens = TokenStore(MemoryTokenPersistence(), const StoredToken('t1', 'x'));
    final b = await client(a, tokens).call('/me', query: {'page': 1, 'cursor': null});
    expect((b as Map)['data'], {'ok': true});
    expect(a.calls.single.headers['Authorization'], 'Bearer t1');
    expect(a.calls.single.headers['Accept-Language'], 'uz');
    expect(a.calls.single.uri.toString(), 'http://api/api/me?page=1');
  });

  test('401 refreshes once and retries with the rotated token', () async {
    final a = FakeAdapter((o) {
      if (o.path.endsWith('/auth/refresh')) return (200, {'data': {'token': 't2', 'expires_at': 'y'}});
      return o.headers['Authorization'] == 'Bearer t2' ? (200, {'data': 1}) : (401, {'title': 'expired'});
    });
    final tokens = TokenStore(MemoryTokenPersistence(), const StoredToken('t1', 'x'));
    final b = await client(a, tokens).call('/me');
    expect((b as Map)['data'], 1);
    expect(tokens.get()!.token, 't2');
    expect(a.calls.length, 3);
  });

  test('failed refresh signs out and throws the problem', () async {
    var expired = 0;
    final a = FakeAdapter((o) => o.path.endsWith('/auth/refresh') ? (401, null) : (401, {'title': 'nope', 'request_id': 'r1'}));
    final tokens = TokenStore(MemoryTokenPersistence(), const StoredToken('t1', 'x'));
    final c = client(a, tokens, expired: () => expired++);
    await expectLater(c.call('/me'), throwsA(isA<ApiError>().having((e) => e.status, 'status', 401)));
    expect(tokens.get(), isNull);
    expect(expired, 1);
  });

  test('concurrent 401s share one refresh', () async {
    var refreshes = 0;
    final a = FakeAdapter((o) {
      if (o.path.endsWith('/auth/refresh')) {
        refreshes++;
        return (200, {'data': {'token': 't2', 'expires_at': 'y'}});
      }
      return o.headers['Authorization'] == 'Bearer t2' ? (200, {'data': 1}) : (401, null);
    });
    final tokens = TokenStore(MemoryTokenPersistence(), const StoredToken('t1', 'x'));
    final c = client(a, tokens);
    await Future.wait([c.call('/a'), c.call('/b'), c.call('/c')]);
    expect(refreshes, 1);
  });

  test('anonymous 401 does not refresh', () async {
    final a = FakeAdapter((_) => (401, {'detail': 'sign in'}));
    final c = client(a, TokenStore(MemoryTokenPersistence()));
    await expectLater(c.call('/me'), throwsA(isA<ApiError>().having((e) => e.message, 'message', 'sign in')));
    expect(a.calls.length, 1);
  });

  test('contract mismatch becomes ContractError', () async {
    final a = FakeAdapter((_) => (200, {'data': 'not an object'}));
    final c = client(a, TokenStore(MemoryTokenPersistence()));
    await expectLater(c.get('/x', (b) => dataObj(b, (m) => m)), throwsA(isA<ContractError>()));
  });

  test('token store persists and restores', () async {
    final p = MemoryTokenPersistence();
    TokenStore(p).set(const StoredToken('a', 'b'));
    await Future<void>.delayed(Duration.zero);
    final back = await TokenStore.load(p);
    expect(back.get()!.token, 'a');
  });
}
