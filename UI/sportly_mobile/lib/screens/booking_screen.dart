import 'paypal_screen.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../layouts/brand.dart';
import '../models/booking.dart';
import '../models/court.dart';
import '../models/profile.dart';
import '../providers/booking_provider.dart';
import '../providers/court_provider.dart';
import 'court_screen.dart' show heading;

class BookingScreen extends StatefulWidget {
  const BookingScreen({
    super.key,
    required this.court,
    required this.day,
    required this.slot,
  });
  final Court court;
  final DateTime day;
  final Slot slot;
  @override
  State<BookingScreen> createState() => _BookingScreen();
}

class _BookingScreen extends State<BookingScreen> {
  PaymentMethod method = PaymentMethod.cash;
  late final api = context.read<BookingProvider>();
  late final courts = context.read<CourtProvider>();
  bool busy = false, stale = false, uncertain = false;
  Booking? result;
  String? error;
  String get date => widget.day.toIso8601String().split('T').first;
  String get summary =>
      '${widget.day.day}. ${widget.day.month}. ${widget.day.year}. · ${widget.slot.time} · 1 sat';
  Future<void> submit() async {
    if (busy || result != null || stale || uncertain) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Kreirati rezervaciju?'),
        scrollable: true,
        content: Text(
          '${widget.court.name}\n$summary\n${method.label}\nUkupno ${euros(widget.slot.price)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Odustani'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Potvrdi rezervaciju'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true || busy) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final latest = await courts.slots(widget.court.id, date);
      if (!mounted) {
        return;
      }
      final current = latest
          .where((s) => s.id == widget.slot.id && s.free)
          .firstOrNull;
      if (current == null || current.price != widget.slot.price) {
        stale = true;
        error = current == null
            ? 'Termin više nije slobodan. Odaberite drugi termin.'
            : 'Cijena se promijenila. Ponovo odaberite termin.';
        return;
      }
      uncertain = true;
      result = await api.create(current, method);
      uncertain = false;
    } on ApiError catch (e) {
      error = e.message;
      if (uncertain && mounted) {
        await reconcile();
      }
    } catch (_) {
      error = 'Odgovor servera nije moguće pročitati.';
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> reconcile() async {
    try {
      final found = await api.existing(widget.court.id, date, widget.slot.id);
      if (found != null) {
        result = found;
        error = null;
      } else {
        stale = true;
      }
      uncertain = false;
    } catch (_) {
      error = 'Rezervaciju nije moguće provjeriti. Prije ponovnog slanja provjerite status.';
    }
  }

  Future<void> check() async {
    setState(() => busy = true);
    try {
      if (uncertain) {
        await reconcile();
      } else {
        result = await api.status(result!.id);
        error = null;
      }
    } on ApiError catch (e) {
      error = e.message;
    } catch (_) {
      error = 'Status rezervacije nije moguće pročitati.';
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final booking = result;
    final limit = booking?.deadline;
    final paypal = (booking?.method ?? method) == PaymentMethod.paypal;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            booking == null
                ? 'Pregled rezervacije'
                : 'Rezervacija #${booking.id}',
          ),
          automaticallyImplyLeading: !busy,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              Card(
                color: navy,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.court.name,
                        style: heading.copyWith(color: Colors.white),
                      ),
                      Text(
                        '${widget.court.center} · ${widget.court.city}',
                        style: const TextStyle(color: Colors.white),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        summary,
                        style: const TextStyle(color: Colors.white),
                      ),
                      Text(
                        'Ukupno ${euros(booking?.amount ?? widget.slot.price)}',
                        style: heading.copyWith(color: mint),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              if (booking == null && !uncertain && !stale) ...[
                const Text('Način plaćanja', style: heading),
                for (final m in PaymentMethod.values)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    enabled: !busy,
                    selected: method == m,
                    leading: Icon(
                      method == m
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                    ),
                    title: Text(m.label),
                    onTap: () => setState(() => method = m),
                  ),
                Text(
                  paypal
                      ? 'Termin se čuva do 15 minuta, najkasnije do početka termina. Nakon kreiranja rezervacije nastavite na PayPal Sandbox.'
                      : 'Zahtjev čeka potvrdu administratora. Plaćanje je u centru.',
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: busy ? null : submit,
                  child: const Text('Rezerviši'),
                ),
              ],
              if (booking != null) ...[
                Text('Status · ${booking.label}', style: heading),
                Text(booking.method.label),
                if (booking.paid)
                  const Text(
                    'Plaćeno',
                    style: TextStyle(color: teal, fontWeight: FontWeight.bold),
                  )
                else if (booking.status == 1)
                  Text(
                    paypal
                        ? 'Zahtjev je zaprimljen. Rezervacija čeka PayPal uplatu.'
                        : 'Zahtjev je zaprimljen. Čeka se potvrda administratora.',
                  ),
                if (booking.payable)
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () async {
                            await Navigator.push<void>(
                              context,
                              MaterialPageRoute(
                                builder: (_) => PayPalScreen(id: booking.id),
                              ),
                            );
                            if (mounted && api.token != null) {
                              await check();
                            }
                          },
                    child: const Text('Nastavi na PayPal'),
                  ),
                if (limit != null && paypal && !booking.paid)
                  Text(
                    'Rok za uplatu po vremenu uređaja: ${limit.day}. ${limit.month}. u ${limit.toString().substring(11, 19)}',
                  ),
              ],
              if (error != null)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (busy) const LinearProgressIndicator(),
              if (uncertain || booking != null)
                OutlinedButton(
                  onPressed: busy ? null : check,
                  child: const Text('Provjeri status'),
                ),
              if (stale || booking != null)
                FilledButton(
                  onPressed: busy ? null : () => Navigator.pop(context),
                  child: const Text('Povratak na termine'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
