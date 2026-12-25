import 'profile.dart';

class CourtInfo {
  final List<int> photos;
  final List<String> amenities;
  CourtInfo(List<Json> gallery, List<Json> equipment)
    : photos = [for (final item in gallery) item['id']],
      amenities = [for (final item in equipment) item['name']];
}

class Rate {
  final int from, to;
  final num price;
  Rate.fromJson(Json row)
    : from = row['fromHour'],
      to = row['toHour'],
      price = row['hourlyPrice'];
}

class Review {
  final String name, body;
  final int rating;
  final DateTime created;
  Review.fromJson(Json row)
    : name = row['firstName'],
      body = row['body'] ?? '',
      rating = row['rating'],
      created = DateTime.parse(row['createdUtc']).toLocal();
}

class ReviewPage {
  final List<Review> items;
  final int total;
  ReviewPage.fromJson(Json j)
    : total = j['totalCount'],
      items = [for (final row in j['items']) Review.fromJson(row)];
}
