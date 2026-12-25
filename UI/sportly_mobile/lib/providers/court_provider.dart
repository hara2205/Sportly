import '../models/details.dart';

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

  Future<List<Json>> _all(String path) async {
    final rows = <Json>[];
    for (int page = 1; ; page++) {
      final separator = path.contains('?') ? '&' : '?';
      final j = read(
        await send(
          '$path${separator}page=$page&pageSize=100&includeTotalCount=true',
        ),
      );
      rows.addAll((j['items'] as List).cast<Json>());
      if (j['items'].length < 100 || rows.length >= j['totalCount']) {
        return rows;
      }
    }
  }

  Future<CourtInfo> info(int id) async {
    final lists = await Future.wait([
      _all('Courts/$id/photos'),
      _all('Courts/$id/amenities'),
    ]);
    return CourtInfo(lists.first, lists.last);
  }

  Future<Uint8List> galleryPhoto(int id, int photo) async =>
      (await send('Courts/$id/photos/$photo?thumbnail=false')).bodyBytes;
  Future<List<Rate>> rates(int id, DateTime day) async {
    final date = day.toIso8601String().split('T').first;
    return (await _all('Courts/$id/rates?on=$date&isoDay=${day.weekday}'))
        .map(Rate.fromJson)
        .toList();
  }

  Future<ReviewPage> reviews(int id, int page) async => ReviewPage.fromJson(
    read(
      await send(
        'Courts/$id/reviews?page=$page&pageSize=5&includeTotalCount=true',
      ),
    ),
  );
}
