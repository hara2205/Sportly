import 'profile.dart';

enum PaymentMethod {
  paypal(1, 'PayPal Sandbox'),
  cash(2, 'Gotovina u centru');

  const PaymentMethod(this.id, this.label);
  final int id;
  final String label;
}

class Booking {
  final String court;
  bool get payable =>
      method == PaymentMethod.paypal &&
      status == 1 &&
      !paid &&
      (deadline == null || deadline!.isAfter(DateTime.now()));
  final int id, slotId, status;
  final PaymentMethod method;
  final num amount;
  final bool paid;
  final DateTime? deadline;
  Booking.fromJson(Json j)
    : court = j['court'] ?? '',
      id = j['id'],
      slotId = j['timeSlotId'],
      status = j['statusId'],
      method = PaymentMethod.values.firstWhere((m) => m.id == j['methodId']),
      amount = j['quotedAmount'],
      paid = j['isPaid'],
      deadline = DateTime.tryParse(j['holdUntilUtc'] ?? '')?.toLocal();
  String get label => switch (status) {
    1 => 'Na čekanju',
    2 => 'Potvrđena',
    3 => 'Završena',
    4 => 'Otkazana',
    _ => 'Nepoznat status',
  };
}
