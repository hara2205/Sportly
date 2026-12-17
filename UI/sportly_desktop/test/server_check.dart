import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:sportly_desktop/providers/api.dart';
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
      await auth.logout();
      expect(auth.active, false);
    } finally {
      dash.dispose();
      auth.dispose();
    }
  }, skip: !const bool.fromEnvironment('SPORTLY_TEST_LOCAL'));
}
