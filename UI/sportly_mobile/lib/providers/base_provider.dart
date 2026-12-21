import 'dart:async';
import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;

import '../models/profile.dart';

abstract class BaseProvider<T> extends ChangeNotifier {
  BaseProvider(this.client, this.endpoint, this.decode);
  final http.Client client;
  final String endpoint;
  final T Function(Json) decode;
  static const base = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:5000',
  );
  String? get token;
  void expired();
  Future<http.Response> send(
    String path, {
    String method = 'GET',
    Json? body,
    bool authenticated = true,
    String? code,
    http.MultipartFile? photo,
  }) async {
    final session = token;
    if (authenticated && session == null) {
      throw const ApiError('Prijavite se ponovo.');
    }
    final route = endpoint.isEmpty ? path : '$endpoint/$path';
    final uri = Uri.parse(
      '${base.replaceFirst(RegExp(r"/+$"), "")}/api/$route',
    );
    final http.BaseRequest req;
    if (photo != null) {
      req = http.MultipartRequest(method, uri)..files.add(photo);
    } else {
      final r = http.Request(method, uri);
      if (body != null) {
        r.headers['Content-Type'] = 'application/json; charset=utf-8';
        r.bodyBytes = utf8.encode(jsonEncode(body));
      }
      req = r;
    }
    if (authenticated) req.headers['Authorization'] = 'Bearer $session';
    if (code != null) req.headers['X-Recovery-Code'] = code;
    try {
      final response = await client
          .send(req)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 20));
      if (authenticated && session != token) {
        throw const ApiError('Sesija je promijenjena.');
      }
      if (response.statusCode == 401) {
        if (authenticated) {
          expired();
          throw const ApiError('Sesija je istekla. Prijavite se ponovo.');
        }
        throw ApiError(
          code == null
              ? 'Pogrešno korisničko ime ili lozinka.'
              : 'Kod je pogrešan ili je istekao.',
        );
      }
      if (response.statusCode == 429) {
        throw const ApiError(
          'Previše pokušaja. Pokušajte ponovo za nekoliko minuta.',
        );
      }
      if (response.statusCode >= 400) {
        Json? problem;
        try {
          problem = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
        } on FormatException {
          problem = null;
        }
        if (response.statusCode >= 500) {
          throw const ApiError(
            'Servis trenutno nije dostupan. Pokušajte kasnije.',
          );
        }
        throw ApiError(
          problem?['title'] ?? 'Zahtjev je odbijen. Provjerite podatke.',
        );
      }
      return response;
    } on TimeoutException {
      throw const ApiError('Server nije odgovorio na vrijeme.');
    } on http.ClientException {
      throw const ApiError(
        'Provjerite mrežnu vezu i dostupnost Sportly servisa.',
      );
    }
  }

  Future<T> getByPath(String path) async => decode(read(await send(path)));
  Json read(http.Response response) =>
      jsonDecode(utf8.decode(response.bodyBytes)) as Json;
}
