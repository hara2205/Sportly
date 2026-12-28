import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:sportly_mobile/main.dart';

import 'account_test.dart' show profile, ok;

const court = {
  'id': 3,
  'name': 'Arena',
  'city': 'Mostar',
  'center': 'Centar',
  'sport': 'Tenis',
  'priceFrom': 12.5,
  'averageRating': 4.5,
};
void main() {
  testWidgets('Preporuke, kalendar i pretraga na uskom ekranu', (t) async {
    t.view.physicalSize = const Size(340, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    var searched = false;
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
                'hasProfile': true,
                'items': [
                  {
                    'court': court,
                    'reasons': [
                      {'explanation': 'Omiljeni sport'},
                    ],
                  },
                ],
              });
            case '/api/Courts/3/photos':
            case '/api/Courts/3/amenities':
            case '/api/Courts/3/rates':
              return ok({'items': []});
            case '/api/Courts/3/slots':
              return ok({
                'items': [
                  for (final status in ['Occupied', 'Available'])
                    {
                      'id': status == 'Available' ? 55 : 54,
                      'status': status,
                      'localStart': '2026-12-22T16:00:00+01:00',
                      'hourlyPrice': 15,
                    },
                ],
              });
            case '/api/Courts':
              return ok({
                'items': [court],
              });
            case '/api/Cities':
            case '/api/Sports':
              return ok({'items': []});
            case '/api/Courts/search':
              expect(jsonDecode(r.body)['query'], 'Arena');
              expect(jsonDecode(r.body)['maxPrice'], 20.5);
              searched = true;
              return ok({'items': []});
            default:
              fail(r.url.toString());
          }
        }),
      ),
    );
    Future<void> tap(Finder f) async {
      await t.ensureVisible(f);
      await t.pumpAndSettle();
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await t.enterText(find.byType(TextFormField).first, 'amar');
    await t.enterText(find.byType(TextFormField).last, 'test');
    await tap(find.text('Prijavi se'));
    expect(find.text('Omiljeni sport'), findsOneWidget);
    await tap(find.text('Arena'));
    await tap(find.text('Termini'));
    await tap(find.textContaining('Zauzeto'));
    expect(find.textContaining('Ukupno'), findsNothing);
    await tap(find.textContaining('Slobodno'));
    expect(find.textContaining('Ukupno 15,00 €'), findsOneWidget);
    await tap(find.byType(BackButton));
    await tap(find.text('Tereni'));
    await t.enterText(find.byType(TextField), 'Arena');
    await tap(find.byTooltip('Filteri'));
    await t.enterText(find.byType(TextFormField).last, '20,5');
    await tap(find.text('Primijeni filtere'));
    expect(searched, true);
    expect(find.text('Nema terena za prikaz.'), findsOneWidget);
    await tap(find.text('Početna'));
    expect(find.text('Za tebe'), findsOneWidget);
  });
  testWidgets('Novi klijent, ponovni pokušaj i druga stranica', (t) async {
    var attempts = 0;
    await t.pumpWidget(
      SportlyMobile(
        client: MockClient((r) async {
          if (r.url.path == '/api/Notifications/unread-count') return ok(0);
          if (r.url.path.endsWith('/login')) {
            return ok({'token': 'abc', 'role': 'Client', 'profile': profile});
          }
          expect(r.url.path, '/api/Recommendations');
          expect(r.url.queryParameters['pageSize'], '6');
          if (++attempts == 1) return http.Response('', 503);
          final page = r.url.queryParameters['page'];
          return ok({
            'hasProfile': false,
            'guidance': 'Odaberi sport',
            'totalCount': 7,
            'items': [
              {
                'court': {...court, 'name': 'Teren $page'},
                'reasons': [],
              },
            ],
          });
        }),
      ),
    );
    await t.enterText(find.byType(TextFormField).first, 'amar');
    await t.enterText(find.byType(TextFormField).last, 'test');
    await t.tap(find.text('Prijavi se'));
    await t.pumpAndSettle();
    await t.tap(find.text('Pokušaj ponovo'));
    await t.pumpAndSettle();
    expect(find.text('Izdvojeni tereni'), findsOneWidget);
    expect(find.text('Odaberi sport'), findsOneWidget);
    expect(find.text('Teren 1'), findsOneWidget);
    final next = find.byTooltip('Sljedeća stranica');
    await t.ensureVisible(next);
    await t.pumpAndSettle();
    await t.tap(next);
    await t.pumpAndSettle();
    expect(find.text('Teren 2'), findsOneWidget);
  });
}
