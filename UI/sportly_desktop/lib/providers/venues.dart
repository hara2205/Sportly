import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'api.dart';
import '../models/models.dart';

String dayKey(DateTime date) => DateFormat('yyyy-MM-dd').format(date);
String hour(int h) => '${h.toString().padLeft(2, '0')}:00';

class Venue {
  final int id, cityId;
  final int? sportId, centerId, photoId;
  final String name, city, details;
  final String? sport, center;
  final bool active;
  final num? price;
  Venue(Json j)
    : id = j['id'],
      cityId = j['cityId'],
      name = j['name'],
      city = j['city'],
      details = j['address'] ?? j['description'],
      sport = j['sport'],
      center = j['center'],
      active = j['active'],
      sportId = j['sportId'],
      centerId = j['centerId'],
      photoId = j['primaryPhotoId'],
      price = j['priceFrom'];
}

class Slot {
  final int id;
  final String start, status;
  final DateTime utc;
  final num price;
  final bool enabled;
  Slot(Json j)
    : id = j['id'],
      start = (j['localStart'] as String).substring(11, 16),
      utc = DateTime.parse(j['startUtc']),
      status = j['status'],
      price = j['hourlyPrice'],
      enabled = j['enabled'];
  bool get locked => status == 'Occupied' || !utc.isAfter(DateTime.now());
}

class VenueProvider extends BaseProvider<Venue> {
  VenueProvider(AuthProvider session, bool courts)
    : super(session, courts ? 'Courts' : 'Centers', Venue.new);

  Future<List<Json>> list(
    String path, [
    Map<String, String> filter = const {},
  ]) async {
    final items = <Json>[];
    for (int page = 1; ; page++) {
      final r = await auth.request(
        path,
        query: {
          ...filter,
          if (page > 1) 'page': '$page',
          'pageSize': '100',
          'includeTotalCount': 'true',
        },
      );
      final data = (r['items'] as List).cast<Json>();
      items.addAll(data);
      if (data.isEmpty || items.length >= r['totalCount']) return items;
    }
  }

  Future<List<CenterOption>> options(String path) async =>
      (await list(path)).map(CenterOption.new).toList();
  Future<Venue> save(int? id, Json fields) async => Venue(
    await auth.request(
      id == null ? endpoint : '$endpoint/$id',
      method: id == null ? 'POST' : 'PUT',
      body: fields,
    ),
  );
  Future<void> change(String path, {Json? body, bool remove = false}) async {
    await auth.request(path, method: remove ? 'DELETE' : 'PUT', body: body);
  }

  Future<Uint8List> image(int court, int photo) =>
      auth.imageBytes('Courts/$court/photos/$photo');
  Future<void> upload(int court, Uint8List bytes, String type) async {
    final part = http.MultipartFile.fromBytes(
      'file',
      bytes,
      filename: 'teren.$type',
      contentType: http.MediaType('image', type),
    );
    await auth.request('Courts/$court/photos', upload: part);
  }

  Future<List<Slot>> slots(int id, DateTime day) async => (await list(
    'Courts/$id/slots',
    {'date': dayKey(day)},
  )).map(Slot.new).toList();
  Future<Json> plan(int id, int weekday, List<Json> bands) => auth.request(
    'Courts/$id/schedule/$weekday',
    method: 'PUT',
    body: {'bands': bands},
  );
  Future<Json> generate(int id, DateTime from, DateTime through) =>
      auth.request(
        'Courts/$id/slots/generate',
        body: {'from': dayKey(from), 'through': dayKey(through)},
      );
}
