import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportly_mobile/main.dart';
import 'package:sportly_mobile/providers/auth_provider.dart';
import 'package:sportly_mobile/models/profile.dart';

const profile = {
  'firstName': 'Amar',
  'lastName': 'Test',
  'email': 'amar@example.invalid',
  'username': 'amar',
  'minPrice': 5,
  'maxPrice': 30,
};
http.Response ok(Object j) =>
    http.Response.bytes(utf8.encode(jsonEncode(j)), 200);
void main() {
  testWidgets('Prijava, provjera cijena i odjava na uskom ekranu', (t) async {
    t.view.physicalSize = const Size(340, 660);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final client = MockClient((r) async {
      if (r.url.path == '/api/Notifications/unread-count') return ok(0);
      if (r.url.path.endsWith('/login')) {
        return ok({'token': 'demo', 'role': 'Client', 'profile': profile});
      }
      expect(r.headers['Authorization'], 'Bearer demo');
      if (r.url.path.endsWith('/me')) {
        expect(jsonDecode(r.body)['minPrice'], 10.25);
        return ok(profile);
      }
      if (r.url.path == '/api/Recommendations') return ok({'items': []});
      expect(r.url.path.endsWith('/logout'), true);
      return http.Response('', 204);
    });
    await t.pumpWidget(SportlyMobile(client: client));
    Future<void> tap(String text) async {
      final f = find.text(text);
      await t.pumpAndSettle();
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap('Prijavi se');
    expect(find.text('Ovo polje je obavezno.'), findsNWidgets(2));
    await t.enterText(find.byType(TextFormField).first, 'amar');
    await t.enterText(find.byType(TextFormField).last, 'test');
    await tap('Prijavi se');
    await tap('Profil');
    expect(find.text('@amar'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).at(2), '50');
    await tap('Sačuvaj izmjene');
    expect(find.textContaining('minimalnoj cijeni'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).at(2), '10,25');
    await tap('Sačuvaj izmjene');
    expect(find.text('Profil je ažuriran.'), findsOneWidget);
    await tap('Odjavi se');
    expect(find.text('Prijavi se'), findsOneWidget);
  });
  testWidgets(
    'Registracija provjerava obje lozinke i šalje samo dozvoljena polja',
    (t) async {
      var sent = false;
      await t.pumpWidget(
        SportlyMobile(
          client: MockClient((r) async {
            if (r.url.path == '/api/Notifications/unread-count') return ok(0);
            expect(r.url.path, '/api/auth/register');
            expect(
              (jsonDecode(r.body) as Map).keys,
              unorderedEquals([
                'firstName',
                'lastName',
                'email',
                'username',
                'password',
              ]),
            );
            sent = true;
            return ok(profile);
          }),
        ),
      );
      await t.tap(find.text('Kreiraj račun'));
      await t.pumpAndSettle();
      final values = [
        'Ema',
        'Demo',
        'ema@example.invalid',
        'ema',
        'Sportly!9',
        'Sportly!8',
      ];
      for (int i = 0; i < values.length; i++) {
        await t.enterText(find.byType(TextFormField).at(i), values[i]);
      }
      Future<void> submit() async {
        final f = find.text('Registruj se');
        await t.pumpAndSettle();
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await submit();
      expect(sent, false);
      await t.enterText(find.byType(TextFormField).last, values[4]);
      await submit();
      expect(sent, true);
      expect(find.textContaining('Račun je kreiran'), findsOneWidget);
    },
  );
  test('Admin se ne prijavljuje u klijentsku aplikaciju', () async {
    final auth = AuthProvider(
      MockClient((_) async => ok({'role': 'Admin', 'token': 'x'})),
    );
    addTearDown(auth.dispose);
    await expectLater(auth.login('desktop', 'test'), throwsA(isA<ApiError>()));
    expect(auth.token, isNull);
  });
  test('401 briše sesiju', () async {
    final auth = AuthProvider(
      MockClient(
        (r) async => r.url.path.endsWith('login')
            ? ok({'token': 'test', 'role': 'Client', 'profile': profile})
            : http.Response('', 401),
      ),
    );
    addTearDown(auth.dispose);
    await auth.login('amar', 'test');
    await expectLater(auth.getByPath('me'), throwsA(isA<ApiError>()));
    expect(auth.profile, isNull);
  });
  test('Oporavak koristi jednokratni kod u zaglavlju', () async {
    final code = 'A' * 48;
    final auth = AuthProvider(
      MockClient((r) async {
        if (r.url.path == '/api/Notifications/unread-count') return ok(0);
        expect(r.headers['Authorization'], isNull);
        expect(r.headers['X-Recovery-Code'], code);
        expect(r.url.path, '/api/auth/reset-password');
        return http.Response('', 204);
      }),
    );
    addTearDown(auth.dispose);
    await auth.reset(code, 'TestDemo1', 'TestDemo1');
  });
}
