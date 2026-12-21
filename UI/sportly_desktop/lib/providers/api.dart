import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class ApiError implements Exception {
  final String message;
  final int? statusCode;
  const ApiError(this.message, [this.statusCode]);
  @override
  String toString() => message;
}

class AuthProvider extends ChangeNotifier {
  AuthProvider(this.client);
  final http.Client client;
  static const base = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://127.0.0.1:5000',
  );
  String? _token;
  int? userId;
  String name = '';
  String? notice;
  bool get active => _token != null;
  void _clear(String? reason) {
    _token = null;
    userId = null;
    name = '';
    notice = reason;
    notifyListeners();
  }

  Future<http.Response> _call(
    String path, {
    Json? body,
    Map<String, String>? query,
    bool login = false,
    String? method,
    http.MultipartFile? upload,
  }) async {
    final token = _token;
    if (!login && token == null) throw const ApiError('Potrebna je prijava.');
    final uri = Uri.parse(
      '${base.replaceFirst(RegExp(r"/+$"), "")}/api/$path',
    ).replace(queryParameters: query);
    final headers = {
      'Content-Type': 'application/json',
      if (!login) 'Authorization': 'Bearer $token',
    };
    try {
      final http.BaseRequest req;
      if (upload != null) {
        req = http.MultipartRequest('POST', uri)
          ..headers['Authorization'] = 'Bearer $token'
          ..files.add(upload);
      } else {
        final request = http.Request(
          method ?? (body == null ? 'GET' : 'POST'),
          uri,
        )..headers.addAll(headers);
        if (body != null) request.body = jsonEncode(body);
        req = request;
      }
      final response = await client
          .send(req)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 20));
      if (response.statusCode == 401) {
        if (!login && token == _token) {
          _clear('Sesija je istekla. Prijavite se ponovo.');
        }
        throw ApiError(
          login ? 'Pogrešno korisničko ime ili lozinka.' : 'Sesija je istekla.',
        );
      }
      if (response.statusCode >= 400) {
        Json? problem;
        try {
          problem = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
        } catch (_) {}
        final errors = problem?['errors'];
        if (errors is Map && errors.isNotEmpty) {
          throw ApiError(errors.values.expand((x) => x as List).join('\n'));
        }
        throw ApiError(
          problem?['title'] ?? 'Greška servera (HTTP ${response.statusCode}).',
          response.statusCode,
        );
      }
      return response;
    } on TimeoutException {
      throw const ApiError(
        'Server nije odgovorio na vrijeme. Osvježite prikaz.',
      );
    } on http.ClientException {
      throw const ApiError(
        'Veza sa Sportly API-jem nije uspjela. Provjerite Docker i adresu servera.',
      );
    }
  }

  Future<Json> request(
    String path, {
    Json? body,
    Map<String, String>? query,
    String? method,
    http.MultipartFile? upload,
  }) async {
    final r = await _call(
      path,
      body: body,
      query: query,
      method: method,
      upload: upload,
    );
    if (r.bodyBytes.isEmpty) return {};
    return jsonDecode(utf8.decode(r.bodyBytes)) as Json;
  }

  Future<Uint8List> reportPdf({
    required bool finance,
    required Map<String, String> filters,
  }) async {
    final response = await _call(
      finance ? 'Reports/finance.pdf' : 'Reports/capacity.pdf',
      query: filters,
    );
    final bytes = response.bodyBytes;
    if (response.headers['content-type']?.split(';').first !=
            'application/pdf' ||
        bytes.length < 5 ||
        String.fromCharCodes(bytes.take(5)) != '%PDF-') {
      throw const ApiError('Server nije vratio ispravan PDF dokument.');
    }
    return bytes;
  }

  Future<Uint8List> imageBytes(String path) async =>
      (await _call(path, query: {'thumbnail': 'true'})).bodyBytes;

  Future<void> signIn(String username, String password) async {
    final response = await _call(
      'auth/login',
      login: true,
      body: {'username': username.trim(), 'password': password},
    );
    final j = jsonDecode(utf8.decode(response.bodyBytes)) as Json;
    if (j['role'] != UserRoles.admin) {
      throw const ApiError(
        'Desktop aplikacija je dostupna samo administratorima.',
      );
    }
    _token = j['token'];
    userId = j['profile']['id'];
    name = j['profile']['firstName'];
    notice = null;
    notifyListeners();
  }

  Future<void> logout() async {
    final token = _token;
    await _call('auth/logout', body: {});
    if (_token == token) _clear(null);
  }

  Future<Uint8List> photo(Booking b) async => (await _call(
    'Courts/${b.courtId}/photos/${b.photoId}',
    query: {'thumbnail': 'true'},
  )).bodyBytes;

  @override
  void dispose() {
    client.close();
    super.dispose();
  }
}

abstract class BaseProvider<T> extends ChangeNotifier {
  BaseProvider(this.auth, this.endpoint, this.decode);
  final AuthProvider auth;
  final String endpoint;
  final T Function(Json) decode;
  Future<SearchResult<T>> get(Map<String, String> filter) async => SearchResult(
    await auth.request(
      endpoint,
      query: {...filter, 'includeTotalCount': 'true'},
    ),
    decode,
  );
}
