import 'dart:io';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sportly_mobile/providers/notification_provider.dart';
import 'package:sportly_mobile/providers/booking_provider.dart';
import 'package:sportly_mobile/screens/bookings_screen.dart';
import 'package:sportly_mobile/screens/notifications_screen.dart';
import 'package:sportly_mobile/layouts/court_image.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'account_test.dart' show ok;
import 'bookings_test.dart' show Session;

void main() {
  testWidgets('Demo SVG u galeriji', (t) async {
    final files = Directory('../../Sportly.WebAPI/wwwroot/demo')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.svg'));
    expect(files, isNotEmpty);
    for (final f in files) {
      await t.pumpWidget(
        MaterialApp(
          home: courtImage(
            f.readAsBytesSync(),
            fit: BoxFit.cover,
            semanticLabel: 'Teren',
            errorBuilder: (_, _, _) => const Text('Greška'),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(find.byType(SvgPicture), findsOneWidget);
      expect(find.text('Greška'), findsNothing);
    }
  });
  testWidgets('Recenzija završene rezervacije samo jednom', (t) async {
    var posts = 0;
    final row = <String, dynamic>{
      'id': 5,
      'timeSlotId': 12,
      'statusId': 3,
      'methodId': 1,
      'isPaid': true,
      'court': 'Arena',
      'quotedAmount': 20,
      'allowedActions': ['Review'],
    };
    final api = BookingProvider(
      Session(
        MockClient((r) async {
          if (r.method == 'POST') {
            expect(r.url.path, '/api/Bookings/5/review');
            expect(jsonDecode(utf8.decode(r.bodyBytes)), {
              'rating': 4,
              'body': 'Odlično',
            });
            posts++;
            row['hasReview'] = true;
            row['allowedActions'] = [];
            return ok(row);
          }
          return ok({
            'items': [row],
            'totalCount': 1,
          });
        }),
      ),
    );
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: api,
        child: const MaterialApp(home: BookingsScreen()),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Ocijeni teren'));
    await t.pumpAndSettle();
    expect(
      t
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Objavi recenziju'),
          )
          .onPressed,
      isNull,
    );
    await t.tap(find.byTooltip('Ocjena 4'));
    await t.enterText(find.byType(TextField), ' Odlično ');
    await t.pumpAndSettle();
    await t.tap(find.text('Objavi recenziju'));
    await t.pumpAndSettle();
    expect(posts, 1);
    expect(find.text('Recenzija objavljena'), findsOneWidget);
    expect(find.text('Ocijeni teren'), findsNothing);
  });
  testWidgets('Nepročitane obavijesti i označavanje', (t) async {
    bool read = false;
    final api = NotificationProvider(
      Session(
        MockClient((r) async {
          if (r.method == 'PUT') {
            expect(r.url.path, '/api/Notifications/8/read');
            read = true;
            return ok({});
          }
          final hide = read && r.url.queryParameters['read'] == 'false';
          return ok({
            'items': [
              if (!hide)
                {
                  'id': 8,
                  'title': 'Arena',
                  'body': 'Potvrđeno',
                  'createdUtc': '2026-12-28T14:00:00Z',
                  'readUtc': read ? '2026-12-28T14:30:00Z' : null,
                },
            ],
            'totalCount': hide ? 0 : 1,
          });
        }),
      ),
    );
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: api,
        child: const MaterialApp(home: NotificationsScreen()),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Samo nepročitane'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Označi kao pročitano'));
    await t.pumpAndSettle();
    expect(read, isTrue);
    expect(find.text('Nema nepročitanih obavijesti.'), findsOneWidget);
  });
}
