import 'package:flutter_test/flutter_test.dart';
import 'package:sportly_desktop/providers/directory.dart';
import 'package:http/http.dart' as http;
import 'package:sportly_desktop/providers/api.dart';
import 'package:sportly_desktop/providers/venues.dart';
import 'package:sportly_desktop/providers/dashboard_provider.dart';

void main() {
  test('Lokalni Sportly API i desktop provideri', () async {
    final auth = AuthProvider(http.Client());
    await auth.signIn('desktop', 'test');
    expect(auth.active, true);
    final dash = DashboardProvider(auth);
    try {
      dash.status = null;
      await dash.refresh();
      expect(dash.error, isNull);
      expect(dash.stats!.offered, greaterThan(0));
      expect(dash.centers, isNotEmpty);
      expect(dash.results!.items, isNotEmpty);
      expect(await dash.photo(dash.results!.items.first), isNotEmpty);
      for (final finance in [true, false]) {
        final bytes = await auth.reportPdf(
          finance: finance,
          filters: {
            ...dash.reportFilters,
            'centerId': '${dash.centers.first.id}',
          },
        );
        expect(bytes.length, greaterThan(1000));
        expect(
          String.fromCharCodes(bytes.skip(bytes.length - 64)),
          contains('%%EOF'),
        );
      }
      final courts = VenueProvider(auth, true);
      final locations = VenueProvider(auth, false);
      final centers = await locations.get({'pageSize': '10'});
      expect(centers.items, isNotEmpty);
      final page = await courts.get({'centerId': '${centers.items.first.id}'});
      final court = page.items.firstWhere((v) => v.photoId != null);
      final path = 'Courts/${court.id}';
      final (slots, rates, photos, facilities) = await (
        courts.slots(court.id, DateTime.now()),
        courts.list('$path/rates'),
        courts.list('$path/photos'),
        courts.options('$path/amenities'),
      ).wait;
      expect(slots, isNotEmpty);
      expect(rates, isNotEmpty);
      expect(photos.any((p) => p['isPrimary'] == true), isTrue);
      expect(facilities, isNotEmpty);
      for (final kind in DirectoryKind.values) {
        final api = DirectoryProvider(auth, kind);
        final page = await api.get({
          'page': '1',
          'pageSize': '10',
          if (kind == DirectoryKind.users) 'query': 'desktop',
        });
        expect(page.items, isNotEmpty, reason: kind.path);
        if (kind == DirectoryKind.users) {
          expect(page.items.any((u) => u['id'] == auth.userId), isTrue);
        }
        if (kind.coded) expect(page.items.first['code'], isNotNull);
        api.dispose();
      }
      courts.dispose();
      locations.dispose();
      await auth.logout();
      expect(auth.active, false);
    } finally {
      dash.dispose();
      auth.dispose();
    }
  }, skip: !const bool.fromEnvironment('SPORTLY_TEST_LOCAL'));
}
