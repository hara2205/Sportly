import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/booking.dart';
import '../models/court.dart';
import '../models/profile.dart';
import '../providers/auth_provider.dart';
import '../providers/paypal_provider.dart';
import 'court_screen.dart' show heading;

class PayPalScreen extends StatefulWidget {
  final int id;
  const PayPalScreen({super.key, required this.id});
  @override
  State<PayPalScreen> createState() => _Payment();
}

class _Payment extends State<PayPalScreen> {
  late final paypal = context.read<PayPalProvider>();
  Booking? booking;
  bool busy = false;
  String? note, error;
  @override
  void initState() {
    super.initState();
    paypal.onReturn = refresh;
    refresh();
  }

  @override
  void dispose() {
    paypal.onReturn = null;
    super.dispose();
  }

  Future<void> run(Future<void> Function() task) async {
    if (busy) {
      return;
    }
    setState(() {
      busy = true;
      note = error = null;
    });
    try {
      await task();
      if (mounted && booking != null && !booking!.payable) {
        await paypal.clear(widget.id);
      }
    } on ApiError catch (e) {
      error = e.message;
    } on PlatformException catch (e) {
      error = e.message ?? 'Preglednik nije dostupan.';
    } catch (_) {
      error = 'Nije moguće provjeriti uplatu. Provjerite status rezervacije.';
    } finally {
      if (mounted) {
        setState(() => busy = false);
      }
    }
  }

  Future<void> refresh() => run(() async {
    booking = await paypal.api.status(widget.id);
    final event = await paypal.event();
    if (booking!.payable) {
      if (event == 'cancel') {
        note = 'Plaćanje je prekinuto. Rezervacija nije otkazana.';
      }
      if (event == 'return') {
        note = 'Vratili ste se s PayPala. Odaberite „Dovrši uplatu“ za serversku provjeru i naplatu.';
      }
    }
  });
  Future<void> finish() async {
    final b = booking!;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Dovršiti uplatu?'),
        content: Text(
          'Rezervacija #${b.id} · ${euros(b.amount)}\nPayPal Sandbox koristi testni novac.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Odustani'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Potvrdi uplatu'),
          ),
        ],
      ),
    );
    if (!mounted || yes != true) {
      return;
    }
    await run(() async {
      booking = await paypal.capture(b);
      if (!booking!.paid) {
        note = 'Naplata još nije potvrđena. Provjerite status.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (context.watch<AuthProvider>().profile == null) {
      final nav = Navigator.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (nav.mounted) {
          nav.popUntil((route) => route.isFirst);
        }
      });
      return const SizedBox.shrink();
    }
    final b = booking;
    return PopScope(
      canPop: !busy,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('PayPal Sandbox'),
          automaticallyImplyLeading: !busy,
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text('Rezervacija #${widget.id}', style: heading),
              if (b != null) ...[
                Text(b.court),
                Text('Ukupno ${euros(b.amount)}', style: heading),
                Text(b.paid ? 'Plaćeno' : b.label),
                if (b.payable) ...[
                  const SizedBox(height: 18),
                  const Text(
                    'Koristite lični Sandbox račun kupca. Nakon odobrenja odaberite „Vrati se u Sportly“ i dovršite uplatu.',
                  ),
                  FilledButton(
                    onPressed: busy
                        ? null
                        : () => run(() async {
                            note = await paypal.open(b);
                          }),
                    child: const Text('Otvori PayPal Sandbox'),
                  ),
                  OutlinedButton(
                    onPressed: busy ? null : finish,
                    child: const Text('Dovrši uplatu'),
                  ),
                ] else if (!b.paid && b.status == 1)
                  const Text(
                    'Provjerite status. Rok za uplatu je možda istekao.',
                  ),
              ],
              if (busy) const LinearProgressIndicator(),
              if (note != null) Text(note!),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              TextButton(
                onPressed: busy ? null : refresh,
                child: const Text('Provjeri status'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
