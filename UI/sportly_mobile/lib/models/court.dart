import 'profile.dart';

String euros(num n) => '${n.toStringAsFixed(2).replaceAll('.', ',')} €';

class Court {
  final int id;
  final int? photo;
  final String name, city, center, sport, description;
  final num? price, rating;
  final List<String> reasons;
  Court.fromJson(Json j)
    : id = j['id'],
      photo = j['primaryPhotoId'],
      name = j['name'],
      city = j['city'],
      center = j['center'],
      sport = j['sport'],
      description = j['description'] ?? '',
      price = j['priceFrom'],
      rating = j['averageRating'],
      reasons = [
        for (final reason in j['reasons'] ?? []) reason['explanation'],
      ];
}

class CourtPage {
  final List<Court> items;
  final int total;
  final String? guidance;
  final bool personalized;
  CourtPage.fromJson(Json j)
    : total = j['totalCount'] ?? j['items'].length,
      guidance = j['guidance'],
      personalized = j['hasProfile'] ?? false,
      items = [
        for (final row in j['items'])
          Court.fromJson(
            row['court'] == null
                ? row
                : {...row['court'], 'reasons': row['reasons']},
          ),
      ];
}

class Slot {
  final int id;
  final String time, status;
  final num price;
  Slot.fromJson(Json j)
    : id = j['id'],
      time = (j['localStart'] as String).substring(11, 16),
      status = j['status'],
      price = j['hourlyPrice'];
  bool get free => status == 'Available';
  String get label => free
      ? 'Slobodno'
      : status == 'Occupied'
      ? 'Zauzeto'
      : 'Nedostupno';
}
