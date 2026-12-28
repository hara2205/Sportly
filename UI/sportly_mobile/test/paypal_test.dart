import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:sportly_mobile/main.dart';
import 'package:sportly_mobile/providers/paypal_provider.dart';

import 'account_test.dart' show ok, profile;

void main() {
  for (final scenario in ['return', 'cancel', 'unsafe', 'paid', 'mismatch']) {
    testWidgets('PayPal Sandbox · $scenario', (t) async {
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      final channel = PayPalProvider.channel;
      var captures = 0, opened = 0;
      var event = 'cancel';
      var paid = scenario == 'paid';
      messenger.setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'pending':
            expect(call.arguments['owner'], 'amar');
            return 42;
          case 'open':
            opened++;
            expect(call.arguments['id'], 42);
            return null;
          case 'event':
            return event;
          case 'clear':
            return null;
          default:
            fail(call.method);
        }
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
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
                return ok({'items': []});
              case '/api/Bookings/42':
                return ok({
                  'id': 42,
                  'court': 'Arena',
                  'methodId': 1,
                  'statusId': paid ? 2 : 1,
                  'isPaid': paid,
                  'timeSlotId': 9,
                  'quotedAmount': 20,
                });
              case '/api/Bookings/42/payment/paypal/order':
                expect(r.method, 'POST');
                expect(r.body, isEmpty);
                return ok({
                  'bookingId': 42,
                  'amount': scenario == 'mismatch' ? 19 : 20,
                  'currency': 'EUR',
                  'status': 'CREATED',
                  'approvalUrl': scenario == 'unsafe'
                      ? 'https://sandbox.paypal.com.invalid/'
                      : 'https://www.sandbox.paypal.com/checkoutnow?token=example',
                });
              case '/api/Bookings/42/payment/paypal/capture':
                expect(r.method, 'POST');
                expect(r.body, isEmpty);
                captures++;
                paid = true;
                return ok({'bookingId': 42});
              default:
                fail(r.url.toString());
            }
          }),
        ),
      );
      Future<void> tap(String s) async {
        final f = find.text(s);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      await t.enterText(find.byType(TextFormField).first, 'amar');
      await t.enterText(find.byType(TextFormField).last, 'test');
      await tap('Prijavi se');
      if (paid) {
        expect(find.text('Plaćeno'), findsOneWidget);
        expect(find.text('Dovrši uplatu'), findsNothing);
        return;
      }
      expect(find.textContaining('prekinuto'), findsOneWidget);
      await tap('Otvori PayPal Sandbox');
      if (scenario == 'unsafe' || scenario == 'mismatch') {
        expect(opened, 0);
        expect(captures, 0);
        return;
      }
      expect(opened, 1);
      event = scenario;
      final message = const StandardMethodCodec().encodeMethodCall(
        const MethodCall('changed'),
      );
      await messenger.handlePlatformMessage(channel.name, message, (_) {});
      await t.pumpAndSettle();
      expect(captures, 0);
      if (scenario == 'cancel') {
        expect(find.textContaining('prekinuto'), findsOneWidget);
        return;
      }
      expect(find.textContaining('Vratili ste se'), findsOneWidget);
      await tap('Dovrši uplatu');
      await tap('Odustani');
      expect(captures, 0);
      await tap('Dovrši uplatu');
      await tap('Potvrdi uplatu');
      expect(captures, 1);
      expect(find.text('Plaćeno'), findsOneWidget);
      expect(find.text('Dovrši uplatu'), findsNothing);
      expect(find.text('Otvori PayPal Sandbox'), findsNothing);
    });
  }
}
