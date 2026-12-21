import 'package:flutter/services.dart';
import 'dart:convert';
import 'package:material_ui/material_ui.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sportly_desktop/main.dart';

void main() {
  testWidgets('Isti filteri za statistiku i oba izvještaja', (t) async {
    t.view.physicalSize = const Size(1280, 760);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    Map<String, String>? filters;
    final requested = <String>[];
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
        filters = r.url.queryParameters;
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
      if (path == '/api/Centers') {
        return page([
          {'id': 5, 'name': 'Arena'},
        ]);
      }
      if (path.endsWith('.pdf')) {
        expect(r.url.queryParameters, filters);
        expect(filters!['centerId'], '5');
        expect(filters!.keys, containsAll(['from', 'through']));
        requested.add(path);
        return http.Response(
          '%PDF-1.7',
          200,
          headers: {'content-type': 'application/pdf'},
        );
      }
      throw StateError(path);
    });
    const channel = MethodChannel('sportly/reports');
    final messenger = t.binding.defaultBinaryMessenger;
    final files = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      files.add(call.arguments as String);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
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
    await tap(find.text('Izvještaji'));
    await tap(find.text('Sve').first);
    await tap(find.text('Arena').last);
    await tap(find.text('Preuzmi PDF').first);
    await tap(find.text('Preuzmi PDF').last);
    expect(requested, [
      '/api/Reports/finance.pdf',
      '/api/Reports/capacity.pdf',
    ]);
    expect(files.first, startsWith('Sportly-finansije-5-'));
    expect(files.last, startsWith('Sportly-popunjenost-5-'));
    expect(find.text('Otvori za ispis'), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });
}
