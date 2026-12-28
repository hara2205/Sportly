import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:sportly_mobile/main.dart';

import 'account_test.dart' show ok, profile;
import 'home_test.dart' show court;

void main() {
  for (final scenario in [
    'gotovina',
    'PayPal',
    'zauzeto',
    'nova cijena',
    'prekid',
    'sukob',
  ]) {
    testWidgets('Detalji i rezervacija · $scenario', (t) async {
      t.view.physicalSize = const Size(345, 720);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      var posts = 0, requests = 0;
      final cash = scenario == 'gotovina';
      final response = {
        'id': 42,
        'timeSlotId': 9,
        'methodId': cash ? 2 : 1,
        'statusId': 1,
        'isPaid': false,
        'quotedAmount': 20,
      };
      await t.pumpWidget(
        SportlyMobile(
          client: MockClient((r) async {
            if (r.url.path == '/api/Notifications/unread-count') return ok(0);
            if (r.url.path.endsWith('/login')) {
              return ok({'token': 'abc', 'role': 'Client', 'profile': profile});
            }
            expect(r.headers['Authorization'], 'Bearer abc');
            switch (r.url.path) {
              case '/api/Recommendations':
                return ok({
                  'items': [
                    {'court': court, 'reasons': []},
                  ],
                });
              case '/api/Courts/3/photos':
                return ok({'items': []});
              case '/api/Courts/3/amenities':
                return ok({
                  'items': [
                    {'name': 'Parking'},
                  ],
                });
              case '/api/Courts/3/reviews':
                return ok({
                  'items': [
                    {
                      'firstName': 'Ema',
                      'body': 'Odlično',
                      'rating': 5,
                      'createdUtc': '2026-12-18T12:00:00Z',
                    },
                  ],
                  'totalCount': 1,
                });
              case '/api/Courts/3/rates':
                return ok({
                  'items': [
                    {'fromHour': 12, 'toHour': 20, 'hourlyPrice': 20},
                  ],
                });
              case '/api/Courts/3/slots':
                requests++;
                return ok({
                  'items': [
                    {
                      'id': 9,
                      'status':
                          (requests > 1 && scenario == 'zauzeto') || posts > 0
                          ? 'Occupied'
                          : 'Available',
                      'localStart':
                          '${r.url.queryParameters['date']}T16:00:00+01:00',
                      'hourlyPrice': scenario == 'nova cijena' && requests > 1
                          ? 22
                          : 20,
                    },
                  ],
                });
              case '/api/Bookings':
                if (r.method == 'GET') {
                  return ok({
                    'items': scenario == 'prekid' ? [response] : [],
                    'totalCount': scenario == 'prekid' ? 1 : 0,
                  });
                }
                expect(r.method, 'POST');
                expect(jsonDecode(r.body), {
                  'timeSlotId': 9,
                  'methodId': cash ? 2 : 1,
                });
                posts++;
                if (scenario == 'prekid') {
                  throw http.ClientException('offline');
                }
                if (scenario == 'sukob') {
                  return http.Response('{"title":"Termin je zauzet."}', 409);
                }
                return http.Response(jsonEncode(response), 201);
              case '/api/Bookings/42':
                return ok({...response, 'statusId': 2, 'isPaid': true});
              default:
                fail(r.url.toString());
            }
          }),
        ),
      );
      Future<void> tap(String label) async {
        final f = find.text(label);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await t.enterText(find.byType(TextFormField).first, 'amar');
      await t.enterText(find.byType(TextFormField).last, 'test');
      await tap('Prijavi se');
      await tap('Arena');
      expect(find.text('Parking'), findsOneWidget);
      await tap('Recenzije');
      expect(find.textContaining('Odlično'), findsOneWidget);
      await tap('Termini');
      await tap('Cjenovnik za dan');
      expect(find.text('12:00 – 20:00'), findsOneWidget);
      await tap('16:00 · Slobodno');
      await tap('Nastavi na rezervaciju');
      await tap(cash ? 'Gotovina u centru' : 'PayPal Sandbox');
      await tap('Rezerviši');
      await tap('Odustani');
      expect(posts, 0);
      await tap('Rezerviši');
      await tap('Potvrdi rezervaciju');
      if (scenario == 'zauzeto' || scenario == 'nova cijena') {
        expect(posts, 0);
        expect(
          find.textContaining(
            scenario == 'zauzeto'
                ? 'više nije slobodan'
                : 'Cijena se promijenila',
          ),
          findsOneWidget,
        );
        return;
      }
      expect(posts, 1);
      expect(find.text('Rezerviši'), findsNothing);
      if (scenario == 'sukob') {
        expect(find.text('Termin je zauzet.'), findsOneWidget);
        return;
      }
      expect(find.text('Detalji rezervacije'), findsOneWidget);
      expect(find.text('Status · Na čekanju'), findsOneWidget);
      await tap('Provjeri status');
      expect(find.text('Plaćeno'), findsOneWidget);
      await tap('Povratak na termine');
      expect(find.text('16:00 · Zauzeto'), findsOneWidget);
      expect(posts, 1);
    });
  }
}
