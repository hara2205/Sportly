import 'dart:convert';
import 'package:provider/provider.dart';
import 'package:sportly_desktop/providers/dashboard_provider.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sportly_desktop/main.dart';
import 'package:sportly_desktop/models/models.dart';
import 'package:sportly_desktop/screens/booking_details.dart';

void main() {
  final row = <String, dynamic>{
    'id': 8,
    'courtId': 2,
    'client': 'Hana',
    'court': 'Tenis',
    'center': 'Park',
    'startUtc': '2027-01-01T08:00:00Z',
    'quotedAmount': 30,
    'statusId': 2,
    'methodId': 2,
    'allowedActions': ['RecordCash', 'Cancel'],
  };
  test(
    'Ponovni PayPal povrat samo za neuspjelu stvarnu Sandbox transakciju',
    () {
      for (final state in [1, 2, 3]) {
        final b = Booking({
          ...row,
          'statusId': 4,
          'isPaid': true,
          'methodId': 1,
          'refundStatusId': state,
        });
        for (final tx in ['DEMO-123', 'sandbox']) {
          final receipt = Settlement({
            'amount': 30,
            'transactionId': tx,
            'paymentStatusId': 2,
            'refundStatusId': state,
          });
          expect(
            receipt.refundAction(b),
            state == 3 && tx == 'sandbox' ? BookingCommand.retry : null,
          );
        }
      }
    },
  );
  for (final cancel in [true, false]) {
    testWidgets(
      cancel
          ? 'Gotovinska uplata, otkazivanje i povrat'
          : 'Gotovinska uplata i završetak',
      (t) async {
        t.view.physicalSize = const Size(1440, 960);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.resetPhysicalSize);
        addTearDown(t.view.resetDevicePixelRatio);
        final b = {...row};
        final writes = <String>[];
        Map<String, String> filters = {};
        final client = MockClient((r) async {
          http.Response ok(Object data) =>
              http.Response.bytes(utf8.encode(jsonEncode(data)), 200);
          http.Response page(List<Object> a) =>
              ok({'items': a, 'totalCount': a.length});
          final path = r.url.path;
          if (path == '/api/auth/login') {
            return ok({
              'role': 'Admin',
              'profile': {'firstName': 'Hara'},
              'token': 'test',
            });
          }
          if (const [
            '/api/PaymentStatuses',
            '/api/PaymentMethods',
            '/api/RefundStatuses',
          ].contains(path)) {
            return ok({'items': [], 'totalCount': 0});
          }
          if (path == '/api/Reports/dashboard') {
            return ok({
              'net': 30,
              'bookingCount': 1,
              'reviewCount': 0,
              'offered': 1,
              'occupied': 1,
            });
          }
          if (path == '/api/Centers') return page([]);
          if (path == '/api/BookingStatuses') {
            return page([
              {'id': 2, 'name': 'Potvrđena'},
            ]);
          }
          if (path == '/api/Bookings') {
            filters = r.url.queryParameters;
            return page([b]);
          }
          if (path == '/api/Bookings/8') return ok(b);
          if (path == '/api/Bookings/8/history') {
            return page([
              {
                'atUtc': row['startUtc'],
                'actor': 'Hara',
                'description': 'Potvrđeno',
              },
            ]);
          }
          if (path == '/api/Bookings/8/payment') {
            if (b['isPaid'] != true) return http.Response('', 404);
            return ok({
              'amount': 30,
              'paymentStatusId': 2,
              'refundStatusId': b['refundStatusId'],
            });
          }
          expect(r.method, 'POST');
          writes.add(path);
          if (path.endsWith('/cash')) {
            b['isPaid'] = true;
            b['allowedActions'] = [cancel ? 'Cancel' : 'Complete'];
          } else if (path.endsWith('/cancel')) {
            expect(jsonDecode(r.body)['reason'], 'Kiša');
            b['statusId'] = 4;
            b['allowedActions'] = [];
            b['refundStatusId'] = 1;
          } else if (path.endsWith('/complete')) {
            b['statusId'] = 3;
            b['allowedActions'] = [];
          } else if (path.endsWith('/payment/cash/refund')) {
            b['refundStatusId'] = 2;
          } else {
            throw StateError(path);
          }
          return ok(b);
        });
        await t.pumpWidget(Sportly(client: client));
        await t.pumpAndSettle();
        Future<void> tap(Finder f) async {
          await t.ensureVisible(f);
          await t.tap(f);
          await t.pumpAndSettle();
        }

        await t.enterText(find.byType(TextFormField).first, 'desktop');
        await t.enterText(find.byType(TextFormField).last, 'test');
        await tap(find.text('Prijavi se'));
        await tap(find.text('Rezervacije').first);
        final provider = t
            .element(find.text('Datum termina'))
            .read<DashboardProvider>();
        provider.bookingRange = DateTimeRange(
          start: DateTime(2027, 1, 1),
          end: DateTime(2027, 1, 4),
        );
        provider.filter(BookingStatus.confirmed, text: 'Hana');
        await t.pumpAndSettle();
        expect(filters, containsPair('from', '2027-01-01'));
        expect(filters, containsPair('through', '2027-01-04'));
        expect(filters, containsPair('statusId', '2'));
        await tap(find.byTooltip('Ukloni period'));
        expect(filters.containsKey('from'), isFalse);
        await tap(find.byTooltip('Detalji rezervacije'));
        await tap(find.text('Evidentiraj uplatu'));
        await tap(find.text('Potvrdi'));
        await tap(
          find.text(cancel ? 'Otkaži rezervaciju' : 'Završi rezervaciju'),
        );
        if (cancel) {
          await tap(find.text('Potvrdi'));
          expect(writes.length, 1);
          await t.enterText(find.byType(TextFormField).last, 'Kiša');
        }
        await tap(find.text('Potvrdi'));
        if (cancel) {
          await tap(find.text('Evidentiraj povrat'));
          await tap(find.text('Potvrdi'));
          expect(find.text('Evidentiraj povrat'), findsNothing);
        }
        expect(writes, [
          '/api/Bookings/8/cash',
          if (cancel) ...[
            '/api/Bookings/8/cancel',
            '/api/Bookings/8/payment/cash/refund',
          ] else
            '/api/Bookings/8/complete',
        ]);
        await tap(find.text('Nazad').last);
        await t.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
