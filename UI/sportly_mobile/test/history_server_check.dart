import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sportly_mobile/providers/auth_provider.dart';
import 'package:sportly_mobile/providers/booking_provider.dart';
import 'package:sportly_mobile/providers/base_provider.dart';

void main() {
  test('Lokalni API: historija klijenta, statusi i stranice', () async {
    expect(BaseProvider.base, 'http://127.0.0.1:5000');
    final client = http.Client();
    addTearDown(client.close);
    final auth = AuthProvider(client);
    await auth.login('mobile', 'test');
    final api = BookingProvider(auth);
    final all = await api.list(1, 0);
    expect(all.items.length, lessThanOrEqualTo(BookingProvider.pageSize));
    for (int status = 1; status <= 4; status++) {
      final page = await api.list(1, status);
      expect(
        page.items.every((b) => b.status == status && b.start != null),
        isTrue,
      );
      if (page.total > BookingProvider.pageSize) {
        final next = await api.list(2, status);
        expect(next.items, isNotEmpty);
        expect(
          next.items.any((b) => page.items.any((first) => first.id == b.id)),
          isFalse,
        );
      }
      for (final b in page.items) {
        if (status >= 3) expect(b.canCancel, isFalse);
        if (b.refund == 2) expect(b.refundLabel, 'Novac vraćen');
      }
    }
  });
}
