import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sportly_mobile/providers/auth_provider.dart';
import 'package:sportly_mobile/providers/base_provider.dart';

void main() {
  test('Lokalna registracija, profil, slika, lozinke i Mailpit', () async {
    const base = 'http://127.0.0.1:5000';
    expect(BaseProvider.base, base);
    final client = http.Client();
    final auth = AuthProvider(client);
    addTearDown(auth.dispose);
    final suffix = DateTime.now().microsecondsSinceEpoch.toString();
    final name = 'qa_mobile_$suffix';
    final email = '$name@example.invalid';
    final pass = base64Url.encode(
      List.generate(18, (_) => Random.secure().nextInt(256)),
    );
    final admin = await client.post(
      Uri.parse('$base/api/auth/login'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({'username': 'desktop', 'password': 'test'}),
    );
    expect(admin.statusCode, 200);
    final headers = {
      'Authorization': 'Bearer ${jsonDecode(admin.body)['token']}',
    };
    await auth.register({
      'username': name,
      'email': email,
      'password': pass,
      'firstName': 'Test',
      'lastName': 'Sportly',
    });
    try {
      await auth.login(name, pass);
      expect(auth.profile!.email, email);
      await auth.edit({
        'firstName': 'Test',
        'lastName': 'Sportly',
        'minPrice': 10.25,
        'maxPrice': 20,
      });
      expect(auth.profile!.min, 10.25);
      await auth.updatePhoto(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
      );
      expect(auth.profile!.hasPhoto, isTrue);
      await auth.updatePhoto(null);
      expect(auth.profile!.hasPhoto, isFalse);
      await auth.change(pass, '${pass}A', '${pass}A');
      expect(auth.token, isNull);
      await auth.login(name, '${pass}A');
      await auth.logout();
      await auth.requestCode(email);
      String? code;
      for (var i = 0; i < 12 && code == null; i++) {
        const mail = 'http://127.0.0.1:8025/api/v1';
        final inbox = jsonDecode(
          (await client.get(Uri.parse('$mail/messages?limit=25'))).body,
        );
        for (final item in inbox['messages']) {
          if (item['To'].first['Address'] != email) continue;
          final detail = jsonDecode(
            (await client.get(Uri.parse("$mail/message/${item['ID']}"))).body,
          );
          code = RegExp(r'[0-9A-F]{48}').firstMatch(detail['Text'])?.group(0);
        }
        if (code == null) {
          await Future<void>.delayed(const Duration(milliseconds: 500));
        }
      }
      if (code == null) fail('Mailpit nije dostavio kod.');
      await auth.reset(code, pass, pass);
      await auth.login(name, pass);
      expect(auth.profile!.username, name);
      await auth.logout();
    } finally {
      final users = jsonDecode(
        (await client.get(
          Uri.parse('$base/api/Users?query=$name'),
          headers: headers,
        )).body,
      );
      final own = (users['items'] as List).singleWhere(
        (u) => u['username'] == name && u['email'] == email,
      );
      final result = await client.delete(
        Uri.parse("$base/api/Users/${own['id']}"),
        headers: headers,
      );
      expect(result.statusCode, 204);
    }
  }, skip: !const bool.fromEnvironment('SPORTLY_TEST_LOCAL'));
}
