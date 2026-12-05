import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kototinder/cat_api.dart';

const _baseUrl = 'https://fixture.example/v1/';
const _photoUrl = 'https://images.example/cat.png';
const _breed = {'name': 'Siberian', 'origin': 'Russia'};

Matcher _error(String message) => isA<CatApiException>().having(
  (error) => error.message,
  'message',
  contains(message),
);

void main() {
  test(
    'uses the configured HTTPS API and keeps its key out of photo requests',
    () async {
      final api = CatApi(
        baseUrl: _baseUrl,
        apiKey: 'fixture-key',
        client: MockClient((request) async {
          if (request.url == Uri.parse(_photoUrl)) {
            expect(request.headers, isNot(contains('x-api-key')));
            return http.Response.bytes([1, 2, 3], 200);
          }
          expect(request.headers['x-api-key'], 'fixture-key');
          if (request.url.path == '/v1/breeds') {
            return http.Response(jsonEncode([_breed]), 200);
          }
          expect(request.url.path, '/v1/images/search');
          expect(request.url.queryParameters, {'has_breeds': '1'});
          return http.Response(
            jsonEncode([
              {
                'url': _photoUrl,
                'breeds': [_breed],
              },
            ]),
            200,
          );
        }),
      );
      addTearDown(api.close);

      final cat = await api.nextCat();
      expect(cat.breed.name, 'Siberian');
      expect(cat.photo, [1, 2, 3]);
      final breeds = await api.fetchBreeds();
      expect(breeds.single.traits['Происхождение'], 'Russia');
    },
  );

  test('reports missing and rejected API keys', () async {
    final missing = CatApi(
      baseUrl: 'https://api.thecatapi.com/v1',
      apiKey: '',
      client: MockClient((_) async => fail('Unexpected HTTP request')),
    );
    addTearDown(missing.close);
    await expectLater(missing.fetchBreeds(), throwsA(_error('укажите ключ')));

    final rejected = CatApi(
      baseUrl: _baseUrl,
      apiKey: 'invalid-fixture-key',
      client: MockClient((_) async => http.Response('', 403)),
    );
    addTearDown(rejected.close);
    await expectLater(rejected.nextCat(), throwsA(_error('Проверьте ключ')));
    await expectLater(
      rejected.fetchBreeds(),
      throwsA(_error('Проверьте ключ')),
    );
  });

  test(
    'reports offline and TLS failures without bypassing certificate checks',
    () async {
      for (final (error, message) in [
        (http.ClientException('offline'), 'Проверьте интернет'),
        (HandshakeException('invalid certificate'), 'защищённое соединение'),
      ]) {
        final api = CatApi(
          baseUrl: _baseUrl,
          client: MockClient((_) async => throw error),
        );
        addTearDown(api.close);
        await expectLater(api.nextCat(), throwsA(_error(message)));
      }
      final insecure = CatApi(
        baseUrl: 'http://fixture.example/v1',
        client: MockClient((_) async => fail('Unexpected HTTP request')),
      );
      addTearDown(insecure.close);
      await expectLater(insecure.nextCat(), throwsA(_error('HTTPS-адрес')));
    },
  );

  test('limits waiting on slow API and photo requests', () async {
    for (final waitOnPhoto in [false, true]) {
      final pending = Completer<http.Response>();
      final api = CatApi(
        baseUrl: _baseUrl,
        timeout: const Duration(milliseconds: 25),
        client: MockClient((request) async {
          if (!waitOnPhoto || request.url.toString() == _photoUrl) {
            return pending.future;
          }
          return http.Response(
            jsonEncode([
              {
                'url': _photoUrl,
                'breeds': [_breed],
              },
            ]),
            200,
          );
        }),
      );
      addTearDown(api.close);
      await expectLater(api.nextCat(), throwsA(_error('долго не отвечает')));
      pending.complete(http.Response('', 200));
    }
  });

  for (final (body, status, message) in [
    ('', 503, 'ошибку (503)'),
    ('[]', 200, 'не вернул карточку'),
    ('{', 200, 'некорректный ответ'),
    ('[{"url":"https://images.example/cat.png"}]', 200, 'кота без породы'),
  ]) {
    test('reports $message', () async {
      final api = CatApi(
        baseUrl: _baseUrl,
        client: MockClient((_) async => http.Response(body, status)),
      );
      addTearDown(api.close);
      await expectLater(api.nextCat(), throwsA(_error(message)));
    });
  }

  test('reports a missing photo and an empty catalog', () async {
    final api = CatApi(
      baseUrl: _baseUrl,
      client: MockClient((request) async {
        if (request.url.path == '/v1/breeds') return http.Response('[]', 200);
        if (request.url.toString() == _photoUrl) return http.Response('', 404);
        return http.Response(
          jsonEncode([
            {
              'url': _photoUrl,
              'breeds': [_breed],
            },
          ]),
          200,
        );
      }),
    );
    addTearDown(api.close);
    await expectLater(api.nextCat(), throwsA(_error('загрузить фотографию')));
    await expectLater(
      api.fetchBreeds(),
      throwsA(_error('не вернул список пород')),
    );
  });
}
