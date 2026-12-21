import 'dart:typed_data';

import '../models/court.dart';
import '../models/profile.dart';
import 'auth_provider.dart';
import 'base_provider.dart';

class CourtProvider extends BaseProvider<CourtPage> {
  final AuthProvider auth;
  CourtProvider(this.auth) : super(auth.client, '', CourtPage.fromJson);
  @override
  String? get token => auth.token;
  @override
  void expired() => auth.expired();
  static const size = 6;
  Future<CourtPage> list(int page, Json filters, {required bool home}) async {
    final paging = {'page': page, 'pageSize': size, 'includeTotalCount': true};
    final path = home ? 'Recommendations' : 'Courts';
    if (home || filters.isEmpty) {
      return getByPath(
        '$path?page=$page&pageSize=$size&includeTotalCount=true',
      );
    }
    return decode(
      read(
        await send(
          'Courts/search',
          method: 'POST',
          body: {...paging, ...filters},
        ),
      ),
    );
  }

  Future<Uint8List> photo(Court c) async =>
      (await send('Courts/${c.id}/photos/${c.photo}?thumbnail=true')).bodyBytes;
  Future<List<Slot>> slots(int id, String day) async {
    final data = read(await send('Courts/$id/slots?date=$day&pageSize=100'));
    return [for (final j in data['items']) Slot.fromJson(j)];
  }

  Future<Map<int, String>> options(String path) async {
    final result = <int, String>{};
    for (int page = 1; ; page++) {
      final j = read(
        await send('$path?page=$page&pageSize=100&includeTotalCount=true'),
      );
      for (final row in j['items']) {
        result[row['id']] = row['name'];
      }
      if (j['items'].length < 100 || page * 100 >= j['totalCount']) {
        return result;
      }
    }
  }
}
