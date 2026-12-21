import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportly_desktop/main.dart';
import 'package:sportly_desktop/providers/api.dart';

void main() {
  test('Mobilni račun nema pristup desktopu', () async {
    final auth = AuthProvider(
      MockClient(
        (r) async => http.Response('{"role":"Client","token":"unused"}', 200),
      ),
    );
    await expectLater(auth.signIn('mobile', 'test'), throwsA(isA<ApiError>()));
    expect(auth.active, isFalse);
    auth.dispose();
  });
  test('Istek tokena završava sesiju', () async {
    final auth = AuthProvider(
      MockClient(
        (r) async => r.url.path.endsWith('login')
            ? http.Response(
                '{"role":"Admin","token":"demo","profile":{"firstName":"Dino","lastName":"Demo"}}',
                200,
              )
            : http.Response('', 401),
      ),
    );
    await auth.signIn('desktop', 'test');
    await expectLater(auth.request('Bookings'), throwsA(isA<ApiError>()));
    expect(auth.active, isFalse);
    auth.dispose();
  });
  for (final approve in [true, false]) {
    testWidgets(
      approve
          ? 'Potvrda rezervacije'
          : 'Prijava, pokazatelji, odbijanje s razlogom i odjava',
      (t) async {
        t.view.physicalSize = const Size(1320, 840);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        var processed = false;
        final client = MockClient((r) async {
          http.Response ok(Object o) =>
              http.Response.bytes(utf8.encode(jsonEncode(o)), 200);
          final path = r.url.path;
          if (path == '/api/auth/login') {
            return ok({
              'role': 'Admin',
              'token': 'demo',
              'profile': {'firstName': 'Dino', 'lastName': 'Demo'},
            });
          }
          expect(r.headers['Authorization'], 'Bearer demo');
          if (path == '/api/auth/logout') return http.Response('', 204);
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
              'net': 120,
              'bookingCount': 5,
              'reviewCount': 0,
              'offered': 8,
              'occupied': 4,
              'occupancyPercent': 50,
            });
          }
          if (path == '/api/Centers') return ok({'items': [], 'totalCount': 0});
          if (approve && path == '/api/Bookings/7/confirm') {
            expect(jsonDecode(r.body), isEmpty);
            processed = true;
            return ok({});
          }
          if (!approve && path == '/api/Bookings/7/reject') {
            expect(jsonDecode(r.body)['reason'], 'Održavanje');
            processed = true;
            return ok({});
          }
          expect(path, '/api/Bookings');
          return ok({
            'totalCount': processed ? 0 : 1,
            'items': processed
                ? []
                : [
                    {
                      'id': 7,
                      'courtId': 4,
                      'court': 'Tenis A',
                      'center': 'Arena',
                      'client': 'Ema',
                      'quotedAmount': 15,
                      'startUtc': '2027-01-04T08:00:00Z',
                      'statusId': 1,
                      'allowedActions': ['Confirm', 'Reject'],
                    },
                  ],
          });
        });
        await t.pumpWidget(Sportly(client: client));
        await t.pumpAndSettle();
        await t.tap(find.text('Prijavi se'));
        await t.pumpAndSettle();
        expect(find.text('Unesite lozinku.'), findsOneWidget);
        await t.enterText(find.byType(TextFormField).first, 'desktop');
        await t.enterText(find.byType(TextFormField).last, 'test');
        await t.tap(find.text('Prijavi se'));
        await t.pumpAndSettle();
        expect(find.text('Neto prihod'), findsOneWidget);
        expect(find.text('Tenis A'), findsOneWidget);
        if (approve) {
          await t.tap(find.byTooltip('Potvrdi rezervaciju'));
          await t.pumpAndSettle();
          await t.tap(find.text('Potvrdi'));
          await t.pumpAndSettle();
        } else {
          await t.tap(find.byTooltip('Odbij zahtjev'));
          await t.pumpAndSettle();
          await t.tap(find.text('Odbij zahtjev'));
          await t.pumpAndSettle();
          expect(processed, isFalse);
          await t.enterText(find.byType(TextFormField), 'Održavanje');
          await t.tap(find.text('Odbij zahtjev'));
          await t.pumpAndSettle();
        }
        expect(processed, isTrue);
        expect(find.text('Nema zahtjeva na čekanju.'), findsOneWidget);
        await t.tap(find.text('Odjavi se'));
        await t.pumpAndSettle();
        expect(find.text('Prijavi se'), findsOneWidget);
      },
    );
  }
}
