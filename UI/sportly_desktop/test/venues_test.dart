import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportly_desktop/main.dart';
import 'package:sportly_desktop/providers/venues.dart';
import 'package:sportly_desktop/providers/api.dart';

void main() {
  testWidgets('Centar, teren, galerija i uređivanje termina', (t) async {
    t.view.physicalSize = const Size(1280, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    var enabled = true;
    var deleted = false;
    var renamed = false;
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
          'profile': {'firstName': 'Hara', 'lastName': 'Demo'},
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
      final center = {
        'id': 1,
        'name': renamed ? 'Arena Plus' : 'Arena',
        'cityId': 1,
        'city': 'Mostar',
        'address': 'Ulica 1',
        'active': true,
      };
      if (path == '/api/Centers') {
        return page([center]);
      }
      if (path == '/api/Centers/1') {
        expect(r.method, 'PUT');
        renamed = jsonDecode(r.body)['name'] == 'Arena Plus';
        return ok(center);
      }
      if (path == '/api/Cities') {
        return page([
          {'id': 1, 'name': 'Mostar'},
        ]);
      }
      if (path == '/api/Sports') {
        return page([
          {'id': 1, 'name': 'Tenis'},
        ]);
      }
      if (path == '/api/Courts/7/permanent') {
        expect(r.method, 'DELETE');
        deleted = true;
        return http.Response('', 204);
      }
      if (path == '/api/Courts') {
        if (deleted) return page([]);
        return page([
          {
            'id': 7,
            'name': 'Tenis A',
            'city': 'Mostar',
            'cityId': 1,
            'center': 'Arena Plus',
            'centerId': 1,
            'sport': 'Tenis',
            'sportId': 1,
            'description': 'Šljaka',
            'active': false,
          },
        ]);
      }
      if (path == '/api/Courts/7/slots/2') {
        expect(r.method, 'PUT');
        enabled = jsonDecode(r.body)['enabled'];
        return http.Response('', 204);
      }
      if (path == '/api/Courts/7/slots') {
        return page([
          {
            'id': 2,
            'localStart': '2030-01-01T12:00:00+01:00',
            'startUtc': '2099-01-01T11:00:00Z',
            'hourlyPrice': 20,
            'enabled': enabled,
            'status': enabled ? 'Available' : 'Disabled',
          },
        ]);
      }
      if (path == '/api/Courts/7/rates') {
        return page([
          {'fromHour': 8, 'toHour': 18, 'hourlyPrice': 15},
        ]);
      }
      if (path.endsWith('/photos') ||
          path.endsWith('/amenities') ||
          path.endsWith('/Amenities')) {
        return page([]);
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
    expect(find.text('Hara'), findsOneWidget);
    await tap(find.text('Centri'));
    await tap(find.byTooltip('Uredi'));
    await t.enterText(find.byType(TextFormField).first, 'Arena Plus');
    await tap(find.text('Sačuvaj'));
    expect(renamed, isTrue);
    await tap(find.byTooltip('Otvori terene'));
    expect(find.text('Tenis A'), findsOneWidget);
    await tap(find.byTooltip('Slike i sadržaji'));
    expect(find.text('Dodaj sliku'), findsOneWidget);
    await tap(find.text('Zatvori'));
    await tap(find.byTooltip('Otvori termine'));
    await tap(find.byType(Switch));
    await tap(find.text('Isključi'));
    expect(enabled, isFalse);
    await tap(find.text('Radno vrijeme i cijene'));
    expect(find.text('15.00'), findsOneWidget);
    await tap(find.text('Odustani'));
    await tap(find.text('Nazad'));
    await tap(find.byTooltip('Trajno obriši teren'));
    await tap(find.text('Odustani'));
    expect(deleted, isFalse);
    await tap(find.byTooltip('Trajno obriši teren'));
    await tap(find.text('Trajno obriši'));
    expect(deleted, isTrue);
    expect(find.text('Tenis A'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  test('Slanje slike, satnice i raspona za generisanje', () async {
    final auth = AuthProvider(
      MockClient((r) async {
        if (r.url.path.endsWith('login')) {
          return http.Response(
            '{"token":"test","role":"Admin","profile":{"firstName":"Hara"}}',
            200,
          );
        }
        expect(r.headers['Authorization'], 'Bearer test');
        if (r.url.path.endsWith('photos')) {
          expect(r.headers['Content-Type'], contains('multipart/form-data'));
        } else if (r.url.path.endsWith('schedule/1')) {
          expect(r.method, 'PUT');
          expect(jsonDecode(r.body)['bands'][0]['hourlyPrice'], 15.5);
        } else {
          expect(jsonDecode(r.body)['through'], '2027-01-03');
        }
        return http.Response('{}', 200);
      }),
    );
    await auth.signIn('desktop', 'test');
    final api = VenueProvider(auth, true);
    await api.upload(7, base64Decode('AQID'), 'jpeg');
    await api.plan(7, 1, [
      {'fromHour': 8, 'toHour': 10, 'hourlyPrice': 15.5},
    ]);
    await api.generate(7, DateTime(2027, 1, 1), DateTime(2027, 1, 3));
    api.dispose();
    auth.dispose();
  });
}
