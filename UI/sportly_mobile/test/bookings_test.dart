import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/testing.dart';
import 'package:provider/provider.dart';
import 'package:sportly_mobile/providers/auth_provider.dart';
import 'package:sportly_mobile/providers/booking_provider.dart';
import 'package:sportly_mobile/screens/bookings_screen.dart';

import 'account_test.dart' show ok;

class Session extends AuthProvider {
  Session(super.client);
  @override
  String get token => 'abc';
}

void main() {
  testWidgets('Filter, potvrda otkazivanja i osvježavanje povrata', (t) async {
    t.view.physicalSize = const Size(340, 720);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    int posts = 0;
    int? refund;
    final row = <String, dynamic>{
      'id': 8,
      'timeSlotId': 21,
      'methodId': 1,
      'statusId': 2,
      'court': 'Arena',
      'startUtc': '2030-12-01T08:00:00Z',
      'quotedAmount': 20,
      'isPaid': true,
      'allowedActions': ['Cancel'],
    };
    final client = MockClient((r) async {
      expect(r.headers['Authorization'], 'Bearer abc');
      if (r.method == 'POST') {
        expect(r.url.path, '/api/Bookings/8/cancel');
        posts++;
        row['statusId'] = 4;
        row['allowedActions'] = [];
        refund = 1;
        return ok({...row, 'refundStatusId': refund});
      }
      expect(r.url.path, '/api/Bookings');
      final status = r.url.queryParameters['statusId'];
      final include = status == null || status == row['statusId'].toString();
      return ok({
        'items': [
          if (include) {...row, 'refundStatusId': refund},
        ],
        'totalCount': include ? 1 : 0,
      });
    });
    await t.pumpWidget(
      ChangeNotifierProvider.value(
        value: BookingProvider(Session(client)),
        child: const MaterialApp(home: BookingsScreen()),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(String label) async {
      await t.tap(find.text(label));
      await t.pumpAndSettle();
    }

    await tap('Na čekanju');
    expect(find.textContaining('Nema rezervacija'), findsOneWidget);
    await tap('Sve');
    await tap('Otkaži rezervaciju');
    await tap('Odustani');
    expect(posts, 0);
    await tap('Otkaži rezervaciju');
    await tap('Potvrdi otkazivanje');
    expect(posts, 1);
    expect(find.text('Povrat na čekanju'), findsOneWidget);
    expect(find.text('Otkaži rezervaciju'), findsNothing);
    refund = 2;
    await t.tap(find.byIcon(Icons.refresh));
    await t.pumpAndSettle();
    expect(find.text('Novac vraćen'), findsOneWidget);
    row['statusId'] = 2;
    refund = null;
    await t.tap(find.byIcon(Icons.refresh));
    await t.pumpAndSettle();
    expect(find.textContaining('24 sata'), findsOneWidget);
    expect(
      t
          .widget<TextButton>(
            find.widgetWithText(TextButton, 'Otkaži rezervaciju'),
          )
          .onPressed,
      isNull,
    );
  });
}
