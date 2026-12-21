import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportly_desktop/main.dart';

void main() {
  testWidgets('Zaštita računa, izmjena korisnika i unos grada', (t) async {
    t.view.physicalSize = const Size(1280, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    var city = 'Mostar';
    var name = 'Ana';
    final client = MockClient((r) async {
      http.Response ok(Object o) =>
          http.Response.bytes(utf8.encode(jsonEncode(o)), 200);
      http.Response page(List<Object> items) =>
          ok({'items': items, 'totalCount': items.length});
      final path = r.url.path;
      if (path == '/api/auth/login') {
        return ok({
          'role': 'Admin',
          'token': 'test',
          'profile': {'id': 1, 'firstName': 'Hara', 'lastName': 'Demo'},
        });
      }
      if (const [
        '/api/PaymentStatuses',
        '/api/PaymentMethods',
        '/api/RefundStatuses',
        '/api/BookingStatuses',
      ].contains(path)) {
        return ok({'items': [], 'totalCount': 0});
      }
      if (path == '/api/Reports/dashboard') {
        return ok({
          'net': 0,
          'bookingCount': 0,
          'reviewCount': 0,
          'offered': 0,
          'occupied': 0,
        });
      }
      if (path == '/api/Bookings') {
        return page([]);
      }
      if (path == '/api/Roles') {
        return page([
          {'id': 1, 'name': 'Admin'},
        ]);
      }
      if (path == '/api/Users') {
        return page([
          for (int i = 1; i <= 2; i++)
            {
              'id': i,
              'firstName': i == 1 ? 'Hara' : name,
              'lastName': 'Test',
              'username': 'demo$i',
              'email': 'test$i@example.org',
              'roleId': 1,
              'active': true,
              'minPrice': 5,
            },
        ]);
      }
      if (path == '/api/Users/2') {
        expect(r.method, 'PUT');
        final body = jsonDecode(r.body);
        expect(body['minPrice'], 5);
        expect(body.containsKey('newPassword'), false);
        name = body['firstName'];
        return ok({});
      }
      if (path == '/api/Cities') {
        if (r.method == 'POST') {
          city = jsonDecode(r.body)['name'];
          return ok({});
        }
        return page([
          {'id': 1, 'name': city},
        ]);
      }
      throw StateError(path);
    });
    await t.pumpWidget(Sportly(client: client));
    await t.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await t.enterText(find.byType(TextFormField).first, 'desktop');
    await t.enterText(find.byType(TextFormField).last, 'test');
    await tap(find.text('Prijavi se'));
    await tap(find.text('Korisnici'));
    expect(find.text('Vaš račun'), findsOneWidget);
    expect(find.byTooltip('Deaktiviraj'), findsOneWidget);
    await tap(find.byTooltip('Uredi'));
    await t.enterText(find.byType(TextFormField).first, 'Hana');
    await tap(find.text('Sačuvaj'));
    expect(name, 'Hana');
    await tap(find.text('Šifarnici'));
    await tap(find.text('Novi zapis'));
    await tap(find.text('Sačuvaj'));
    expect(find.textContaining('između 2'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).last, 'Tuzla');
    await tap(find.text('Sačuvaj'));
    expect(find.text('Tuzla'), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
