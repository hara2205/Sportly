import 'package:flutter/services.dart';

import '../models/booking.dart';
import '../models/profile.dart';
import 'booking_provider.dart';

class PayPalProvider {
  PayPalProvider(this.api);
  final BookingProvider api;
  Future<void> Function()? onReturn;
  static const channel = MethodChannel('sportly/paypal');
  String get owner => api.auth.profile!.username;
  Future<int> pending() async {
    try {
      return await channel.invokeMethod<int>('pending', {'owner': owner}) ?? 0;
    } on PlatformException {
      return 0;
    } on MissingPluginException {
      return 0;
    }
  }

  Future<String?> event() => channel.invokeMethod<String>('event');
  Future<void> clear(int id) =>
      channel.invokeMethod<void>('clear', {'owner': owner, 'id': id});

  Future<String> open(Booking booking) async {
    if (!booking.payable) {
      throw const ApiError('Rezervacija nije otvorena za uplatu.');
    }
    final order = api.read(
      await api.send(
        'Bookings/${booking.id}/payment/paypal/order',
        method: 'POST',
      ),
    );
    if (order['bookingId'] != booking.id ||
        order['currency'] != 'EUR' ||
        order['amount'] != booking.amount) {
      throw const ApiError('Iznos ili rezervacija ne odgovaraju narudžbi.');
    }
    final status = order['status'];
    if (status == 'APPROVED' || status == 'COMPLETED') {
      return 'Odobrenje postoji. Provjerite i dovršite uplatu.';
    }
    final uri = Uri.tryParse(order['approvalUrl'] ?? '');
    if (uri == null ||
        uri.scheme != 'https' ||
        !const {
          'www.sandbox.paypal.com',
          'sandbox.paypal.com',
        }.contains(uri.authority)) {
      throw const ApiError('PayPal nije vratio ispravnu adresu za odobrenje.');
    }
    await channel.invokeMethod<void>('open', {
      'owner': owner,
      'id': booking.id,
      'url': uri.toString(),
    });
    return 'Nakon odobrenja na PayPalu odaberite „Dovrši uplatu“.';
  }

  Future<Booking> capture(Booking booking) async {
    if (!booking.payable) {
      return api.status(booking.id);
    }
    await api.send(
      'Bookings/${booking.id}/payment/paypal/capture',
      method: 'POST',
    );
    return api.status(booking.id);
  }
}
