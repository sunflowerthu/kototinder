import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

class Breed {
  Breed.fromJson(Map<String, dynamic> json)
    : name = _requiredText(json['name'], 'В ответе нет названия породы.'),
      description = _text(json['description']),
      traits = Map.unmodifiable({
        'Происхождение': _text(json['origin']),
        'Темперамент': _text(json['temperament']),
        'Продолжительность жизни': _text(json['life_span'], ' лет'),
        'Вес': _text(
          (json['weight'] is Map ? json['weight']['metric'] : null),
          ' кг',
        ),
        'Адаптивность': _text(json['adaptability'], '/5'),
        'Ласковость': _text(json['affection_level'], '/5'),
        'Активность': _text(json['energy_level'], '/5'),
        'Уход за шерстью': _text(json['grooming'], '/5'),
        'Интеллект': _text(json['intelligence'], '/5'),
        'Общительность': _text(json['social_needs'], '/5'),
        'Отношение к детям': _text(json['child_friendly'], '/5'),
        'Отношение к собакам': _text(json['dog_friendly'], '/5'),
        'Голосистость': _text(json['vocalisation'], '/5'),
        'Линька': _text(json['shedding_level'], '/5'),
      });

  final String name;
  final String? description;
  final Map<String, String?> traits;
}

class Cat {
  const Cat({required this.breed, required this.photo});

  final Breed breed;
  final Uint8List photo;
}

class CatApiException implements Exception {
  const CatApiException(this.message);

  final String message;
}

class CatApi {
  CatApi({
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
    this.apiKey = const String.fromEnvironment('CAT_API_KEY'),
    this.baseUrl = const String.fromEnvironment(
      'CAT_API_BASE_URL',
      defaultValue: 'https://api.thecatapi.com/v1',
    ),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String apiKey;
  final String baseUrl;
  final Duration timeout;

  Uri? _apiUri(String path) {
    final base = baseUrl.replaceFirst(RegExp(r'/+$'), '');
    return Uri.tryParse('$base/$path');
  }

  Future<List<Breed>> fetchBreeds() async {
    final uri = _apiUri('breeds');
    if (apiKey.isEmpty && uri?.host == 'api.thecatapi.com') {
      throw const CatApiException('Для каталога укажите ключ TheCatAPI.');
    }
    final items = await _apiJson(uri);
    if (items is! List || items.isEmpty) {
      throw const CatApiException('Сервис не вернул список пород.');
    }
    return List.unmodifiable(
      items.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const CatApiException(
            'Сервис вернул некорректный список пород.',
          );
        }
        return Breed.fromJson(item);
      }),
    );
  }

  Future<Object?> _apiJson(Uri? uri) async {
    final response = await _get(uri, api: true);
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const CatApiException('Сервис вернул некорректный ответ.');
    }
  }

  Future<Cat> nextCat() async {
    final items = await _apiJson(_apiUri('images/search?has_breeds=1'));
    if (items is! List ||
        items.isEmpty ||
        items.first is! Map<String, dynamic>) {
      throw const CatApiException('Сервис не вернул карточку кота.');
    }
    final cat = items.first as Map<String, dynamic>;
    final breeds = cat['breeds'];
    if (breeds is! List ||
        breeds.isEmpty ||
        breeds.first is! Map<String, dynamic>) {
      final hint = apiKey.isEmpty
          ? ' Проверьте настройку ключа TheCatAPI.'
          : '';
      throw CatApiException('Сервис вернул кота без породы.$hint');
    }
    final breed = Breed.fromJson(breeds.first as Map<String, dynamic>);
    final url = _requiredText(cat['url'], 'У кота нет фотографии.');
    final photo = await _get(Uri.tryParse(url), api: false);
    return Cat(breed: breed, photo: photo.bodyBytes);
  }

  Future<http.Response> _get(Uri? uri, {required bool api}) async {
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw CatApiException(
        api ? 'Укажите HTTPS-адрес API.' : 'Ссылка на фотографию недоступна.',
      );
    }
    final abort = Completer<void>();
    final request = http.AbortableRequest(
      'GET',
      uri,
      abortTrigger: abort.future,
    )..followRedirects = false;
    if (api && apiKey.isNotEmpty) request.headers['x-api-key'] = apiKey;

    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(
            timeout,
            onTimeout: () {
              abort.complete();
              throw TimeoutException("TheCatAPI request timed out");
            },
          );
    } on TimeoutException {
      throw const CatApiException(
        'Сервис долго не отвечает. Попробуйте снова.',
      );
    } on TlsException {
      throw const CatApiException(
        'Не удалось проверить защищённое соединение.',
      );
    } on http.ClientException {
      throw const CatApiException(
        'Не удалось подключиться. Проверьте интернет.',
      );
    }
    if (api && (response.statusCode == 401 || response.statusCode == 403)) {
      throw const CatApiException('Проверьте ключ TheCatAPI.');
    }
    if (response.statusCode != 200) {
      throw CatApiException(
        api
            ? 'Сервис вернул ошибку (${response.statusCode}).'
            : 'Не удалось загрузить фотографию.',
      );
    }
    return response;
  }

  void close() => _client.close();
}

String? _text(Object? value, [String unit = '']) {
  if (value is String && value.trim().isNotEmpty) return '${value.trim()}$unit';
  if (value is num) return '$value$unit';
  return null;
}

String _requiredText(Object? value, String message) {
  final text = value is String ? _text(value) : null;
  if (text == null) throw CatApiException(message);
  return text;
}
