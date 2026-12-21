abstract final class UserRoles {
  static const admin = 'Admin', client = 'Client';
  static const supported = {admin, client};
}

typedef Json = Map<String, dynamic>;

class SearchResult<T> {
  final List<T> items;
  final int total;
  SearchResult(Json json, T Function(Json) decode)
    : items = (json['items'] as List).cast<Json>().map(decode).toList(),
      total = json['totalCount'] as int;
}

class CenterOption {
  final int id;
  final String name;
  CenterOption(Json j) : id = j['id'], name = j['name'];
}

class Dashboard {
  final num net, gross, refunded;
  final int bookings, reviews, offered, occupied;
  final num? occupancy, rating;
  Dashboard(Json j)
    : gross = j['gross'] ?? j['net'],
      refunded = j['refunded'] ?? 0,
      net = j['net'],
      bookings = j['bookingCount'],
      reviews = j['reviewCount'],
      offered = j['offered'],
      occupied = j['occupied'],
      occupancy = j['occupancyPercent'],
      rating = j['averageRating'];
}

enum BookingStatus {
  pending(1, 'Na čekanju'),
  confirmed(2, 'Potvrđeno'),
  completed(3, 'Završeno'),
  cancelled(4, 'Otkazano');

  const BookingStatus(this.id, this.label);
  final int id;
  final String label;
}

class Booking {
  final int id, courtId;
  final int? methodId, refundId;
  final bool paid;
  final DateTime? created;
  bool get cash => methodId == 2;
  bool get paypal => methodId == 1;
  String get method => cash
      ? 'Gotovina'
      : paypal
      ? 'PayPal Sandbox'
      : 'Nepoznato';
  String get paymentLabel => switch (refundId) {
    1 => 'Povrat u toku',
    2 => 'Vraćeno',
    3 => 'Povrat neuspješan',
    _ => paid ? 'Plaćeno' : 'Nije plaćeno',
  };
  final int? photoId;
  final String court, center, client;
  final DateTime start;
  final BookingStatus status;
  final List<String> actions;
  final num price;
  Booking(Json j)
    : id = j['id'],
      methodId = j['methodId'],
      refundId = j['refundStatusId'],
      paid = j['isPaid'] ?? false,
      created = DateTime.tryParse(j['createdUtc'] ?? '')?.toLocal(),
      courtId = j['courtId'],
      photoId = j['primaryPhotoId'],
      court = j['court'],
      center = j['center'],
      client = j['client'],
      price = j['quotedAmount'],
      start = DateTime.parse(j['startUtc']).toLocal(),
      status = BookingStatus.values.firstWhere((s) => s.id == j['statusId']),
      actions = List<String>.from(j['allowedActions']);
}
