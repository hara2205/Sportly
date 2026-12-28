import 'review_dialog.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../layouts/brand.dart';
import '../models/booking.dart';
import '../models/court.dart';
import '../models/profile.dart';
import '../providers/booking_provider.dart';
import 'paypal_screen.dart';

class BookingsScreen extends StatefulWidget {
  const BookingsScreen({super.key});
  @override
  State<BookingsScreen> createState() => _BookingsState();
}

class _BookingsState extends State<BookingsScreen> {
  late final api = context.read<BookingProvider>();
  static const filters = [
    'Sve',
    'Na čekanju',
    'Potvrđene',
    'Završene',
    'Otkazane',
  ];
  int filter = 0, page = 1;
  bool busy = false;
  late Future<({List<Booking> items, int total})> data = api.list(page, filter);
  Future<void> load({int? status, int? number}) async {
    setState(() {
      filter = status ?? filter;
      page = number ?? page;
      data = api.list(page, filter);
    });
    try {
      final request = data;
      final result = await request;
      if (mounted &&
          identical(request, data) &&
          result.items.isEmpty &&
          page > 1) {
        await load(number: 1);
      }
    } catch (_) {
      /* FutureBuilder displays the error. */
    }
  }

  Future<void> cancel(Booking b) async {
    if (busy) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Otkazati rezervaciju?'),
        content: Text(
          '${b.court}\n${when(b)}\n\n${b.paid ? "Otkazivanjem se pokreće zahtjev za povrat ${euros(b.amount)}." : "Termin će ponovo biti slobodan."}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Odustani'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Potvrdi otkazivanje'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => busy = true);
    String message;
    try {
      final updated = await api.cancel(b.id);
      message = 'Rezervacija je otkazana. ${updated.refundLabel ?? ""}';
    } on ApiError catch (e) {
      message = e.message;
    } catch (_) {
      message = 'Provjerite status rezervacije prije novog pokušaja.';
    }
    if (!mounted) return;
    setState(() => busy = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
    await load();
  }

  String when(Booking b) {
    final d = b.start;
    if (d == null) return 'Termin nije dostupan';
    String time(DateTime v) =>
        '${v.hour.toString().padLeft(2, "0")}:${v.minute.toString().padLeft(2, "0")}';
    return '${d.day}. ${d.month}. ${d.year}. · ${time(d)} – ${time(d.add(const Duration(hours: 1)))}';
  }

  Widget entry(Booking b) {
    final active = b.status == 1 || b.status == 2;
    final color = switch (b.status) {
      1 => Colors.brown,
      2 => teal,
      3 => navy,
      _ => Colors.red.shade800,
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.event_outlined, color: navy, size: 20),
                const Spacer(),
                Text(
                  b.label,
                  style: TextStyle(color: color, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              b.court,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),
            Text(when(b)),
            const Divider(height: 22),
            Text(
              '${euros(b.amount)} · ${b.method.label}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            Text(
              b.refundLabel ?? (b.paid ? 'Plaćeno' : 'Nije plaćeno'),
              style: TextStyle(
                color: b.refund == 3 ? Colors.red.shade800 : teal,
              ),
            ),
            if (b.hasReview)
              const Text('Recenzija objavljena')
            else if (b.canReview)
              TextButton.icon(
                icon: const Icon(Icons.star_outline),
                label: const Text('Ocijeni teren'),
                onPressed: busy
                    ? null
                    : () async {
                        final saved = await showDialog<bool>(
                          context: context,
                          barrierDismissible: false,
                          builder: (_) => ReviewDialog(b),
                        );
                        if (saved == true && mounted) {
                          await load();
                        }
                      },
              ),
            if (active && !b.canCancel)
              const Padding(
                padding: EdgeInsets.only(top: 8),
                child: Text(
                  'Otkazivanje je moguće najkasnije 24 sata prije početka termina.',
                ),
              ),
            if (active)
              Wrap(
                children: [
                  if (b.payable)
                    TextButton(
                      onPressed: busy
                          ? null
                          : () async {
                              await Navigator.push<void>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => PayPalScreen(id: b.id),
                                ),
                              );
                              if (mounted) await load();
                            },
                      child: const Text('Nastavi plaćanje'),
                    ),
                  TextButton(
                    onPressed: busy || !b.canCancel ? null : () => cancel(b),
                    child: const Text('Otkaži rezervaciju'),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const FittedBox(child: Text('Moje rezervacije')),
      actions: [
        IconButton(
          tooltip: 'Osvježi',
          onPressed: busy ? null : () => load(),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (int i = 0; i < filters.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(filters[i]),
                    selected: filter == i,
                    selectedColor: mint,
                    onSelected: busy ? null : (_) => load(status: i, number: 1),
                  ),
                ),
            ],
          ),
        ),
        if (busy) const LinearProgressIndicator(),
        Expanded(
          child: FutureBuilder(
            future: data,
            builder: (context, s) {
              if (s.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (s.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        s.error is ApiError
                            ? s.error.toString()
                            : 'Rezervacije nisu dostupne.',
                      ),
                      TextButton(
                        onPressed: () => load(),
                        child: const Text('Pokušaj ponovo'),
                      ),
                    ],
                  ),
                );
              }
              final result = s.requireData;
              final pages = (result.total / BookingProvider.pageSize).ceil();
              return RefreshIndicator(
                onRefresh: () => load(),
                child: ListView(
                  key: ValueKey((filter, page)),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (result.items.isEmpty)
                      const Center(
                        child: Text('Nema rezervacija za odabrani prikaz.'),
                      ),
                    for (final b in result.items) entry(b),
                    if (pages > 1)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Prethodna stranica',
                            onPressed: page == 1 || busy
                                ? null
                                : () => load(number: page - 1),
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Text('$page / $pages'),
                          IconButton(
                            tooltip: 'Sljedeća stranica',
                            onPressed: page >= pages || busy
                                ? null
                                : () => load(number: page + 1),
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}
