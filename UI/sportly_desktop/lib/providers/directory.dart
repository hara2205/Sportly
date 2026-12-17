import '../models/models.dart';
import 'api.dart';

enum DirectoryKind {
  users('Users', 'Korisnici'),
  cities('Cities', 'Gradovi'),
  sports('Sports', 'Sportovi'),
  amenities('Amenities', 'Sadržaji'),
  roles('Roles', 'Uloge'),
  bookings('BookingStatuses', 'Statusi rezervacija', 4),
  payments('PaymentStatuses', 'Statusi plaćanja', 4),
  refunds('RefundStatuses', 'Statusi refundacija', 3),
  methods('PaymentMethods', 'Načini plaćanja', 2);

  const DirectoryKind(this.path, this.label, [this.fixedCount = 0]);
  final String path, label;
  final int fixedCount;
  bool get coded => fixedCount > 0;
  bool protectedRole(Json row) =>
      this == roles && const ['Admin', 'Client'].contains(row['name']);
}

class DirectoryProvider extends BaseProvider<Json> {
  DirectoryProvider(AuthProvider session, this.kind)
    : super(session, kind.path, (j) => j);
  final DirectoryKind kind;
  Future<void> save(int? id, Json fields) async {
    await auth.request(
      id == null ? endpoint : '$endpoint/$id',
      method: id == null ? 'POST' : 'PUT',
      body: fields,
    );
  }

  Future<void> remove(int id) async {
    await auth.request('$endpoint/$id', method: 'DELETE');
  }
}
