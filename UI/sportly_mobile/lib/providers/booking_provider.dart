import '../models/booking.dart';
import '../models/court.dart';
import '../models/profile.dart';
import 'auth_provider.dart';
import 'base_provider.dart';

class BookingProvider extends BaseProvider<Booking> {
  final AuthProvider auth;
  BookingProvider(this.auth) : super(auth.client, '', Booking.fromJson);
  @override
  String? get token => auth.token;
  @override
  void expired() => auth.expired();
  Future<Booking> create(Slot slot, PaymentMethod method) async {
    if (!slot.free) throw const ApiError('Odabrani termin nije slobodan.');
    final response = await send(
      'Bookings',
      method: 'POST',
      body: {'timeSlotId': slot.id, 'methodId': method.id},
    );
    return decode(read(response));
  }

  Future<Booking> status(int id) => getByPath('Bookings/$id');
  static const pageSize = 10;
  Future<({List<Booking> items, int total})> list(int page, int status) async {
    final filter = status == 0 ? '' : '&statusId=$status';
    final data = read(
      await send(
        'Bookings?page=$page&pageSize=$pageSize&includeTotalCount=true$filter',
      ),
    );
    return (
      items: (data['items'] as List).cast<Json>().map(decode).toList(),
      total: data['totalCount'] as int,
    );
  }

  Future<Booking> cancel(int id) async =>
      decode(read(await send('Bookings/$id/cancel', method: 'POST', body: {})));

  Future<Booking> review(int id, int rating, String body) async => decode(
    read(
      await send(
        'Bookings/$id/review',
        method: 'POST',
        body: {'rating': rating, 'body': body},
      ),
    ),
  );
  // A lost response must not trigger another POST.
  Future<Booking?> existing(int court, String date, int slot) async {
    for (int page = 1; ; page++) {
      final data = read(
        await send(
          'Bookings?courtId=$court&from=$date&through=$date&page=$page&pageSize=50&includeTotalCount=true',
        ),
      );
      for (final row in data['items']) {
        if (row['timeSlotId'] == slot && row['statusId'] != 4) {
          return decode(row);
        }
      }
      if (page * 50 >= data['totalCount']) {
        return null;
      }
    }
  }
}
