import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iblog_mobile/shared/http/problem.dart';
import 'package:iblog_mobile/shared/storage/offline_cache.dart';
import 'package:shared_preferences/shared_preferences.dart';

DioException offline() => DioException(requestOptions: RequestOptions(), type: DioExceptionType.connectionError);

void main() {
  late OfflineCache cache;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    cache = OfflineCache(await SharedPreferences.getInstance(), max: 2);
  });

  test('serves the last good body when offline', () async {
    await cache.through('a', () async => {'data': 1});
    expect(await cache.through('a', () => throw offline()), {'data': 1});
  });

  test('offline with nothing cached rethrows', () async {
    await expectLater(cache.through('x', () => throw offline()), throwsA(isA<DioException>()));
  });

  test('server errors are never masked', () async {
    await cache.through('a', () async => {'data': 1});
    await expectLater(cache.through('a', () => throw ApiError(404)), throwsA(isA<ApiError>()));
  });

  test('keeps only the newest entries; clear empties', () async {
    cache.put('1', 1);
    cache.put('2', 2);
    cache.put('3', 3);
    expect(cache.get('1'), isNull);
    expect(cache.get('3'), 3);
    cache.clear();
    expect(cache.get('3'), isNull);
  });
}
