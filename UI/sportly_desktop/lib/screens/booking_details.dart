import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../providers/api.dart';
import '../providers/dashboard_provider.dart';
import '../style.dart';
import 'venue_widgets.dart';

enum BookingCommand {
  confirm('Confirm', 'confirm', 'Potvrdi rezervaciju'),
  reject('Reject', 'reject', 'Odbij zahtjev'),
  cancel('Cancel', 'cancel', 'Otkaži rezervaciju'),
  cash('RecordCash', 'cash', 'Evidentiraj uplatu'),
  complete('Complete', 'complete', 'Završi rezervaciju'),
  refundCash(null, 'payment/cash/refund', 'Evidentiraj povrat'),
  retry(null, 'payment/paypal/refund', 'Ponovi PayPal povrat');

  const BookingCommand(this.action, this.path, this.label);
  final String? action;
  final String path, label;
  bool get reason => this == cancel || this == reject;
}

class Settlement {
  final num amount;
  final int status;
  final int? refund;
  final bool demo;
  Settlement(Json j)
    : amount = j['amount'],
      status = j['paymentStatusId'],
      refund = j['refundStatusId'],
      demo = (j['transactionId'] as String?)?.startsWith('DEMO-') ?? false;
  String get label => switch (status) {
    1 => 'Čeka uplatu',
    2 => 'Plaćeno',
    3 => 'Uplata nije uspjela',
    4 => 'Stornirano',
    _ => 'Nepoznato',
  };
  BookingCommand? refundAction(Booking b) {
    if (!b.paid ||
        b.status != BookingStatus.cancelled ||
        status != 2 ||
        refund != b.refundId) {
      return null;
    }
    if (b.cash && refund == 1) return BookingCommand.refundCash;
    if (b.paypal && !demo && refund == 3) return BookingCommand.retry;
    return null;
  }
}

class BookingDetails extends StatefulWidget {
  const BookingDetails(this.provider, this.id, {super.key});
  final DashboardProvider provider;
  final int id;
  @override
  State<BookingDetails> createState() => _DetailsState();
}

class _DetailsState extends State<BookingDetails> {
  final date = DateFormat('dd.MM.yyyy. HH:mm');
  final money = NumberFormat('#,##0.00', 'bs');
  DashboardProvider get p => widget.provider;
  String get path => 'Bookings/${widget.id}';
  Booking? booking;
  Settlement? payment;
  List<Json> events = [];
  int page = 1, total = 0;
  bool busy = true;
  String? error, message;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<Settlement?> settlement() async {
    try {
      return Settlement(await p.auth.request('$path/payment'));
    } on ApiError catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  Future<void> load([int target = 1]) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final (row, receipt, history) = await (
        p.auth.request(path),
        settlement(),
        p.auth.request(
          '$path/history',
          query: {
            'page': '$target',
            'pageSize': '5',
            'includeTotalCount': 'true',
          },
        ),
      ).wait;
      if (!mounted) return;
      booking = Booking(row);
      payment = receipt;
      events = (history['items'] as List).cast<Json>();
      page = target;
      total = history['totalCount'];
    } catch (e) {
      if (!mounted) return;
      if (!p.auth.active) {
        Navigator.of(context).popUntil((route) => route.isFirst);
        return;
      }
      booking = null;
      if (e is ParallelWaitError) {
        final (a, b, c) = e.errors as (AsyncError?, AsyncError?, AsyncError?);
        error = problem((a ?? b ?? c)!.error);
      } else {
        error = problem(e);
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> execute(BookingCommand cmd) async {
    if (busy) return;
    final b = booking!;
    final amount = '${money.format(payment?.amount ?? b.price)} €';
    final text = switch (cmd) {
      BookingCommand.cash => 'Potvrđujem da sam primio $amount u gotovini.',
      BookingCommand.refundCash =>
        'Potvrđujem da sam klijentu vratio $amount u gotovini.',
      BookingCommand.retry =>
        'Ponovo zatražiti povrat $amount putem PayPal Sandboxa?',
      BookingCommand.complete =>
        'Završiti plaćeni termin i omogućiti recenziju?',
      BookingCommand.confirm => 'Potvrditi rezervaciju uz plaćanje u objektu?',
      BookingCommand.cancel when b.paid && b.paypal =>
        'Otkazivanje pokreće automatski PayPal povrat od $amount.',
      BookingCommand.cancel when b.paid =>
        'Nakon otkazivanja vratite $amount klijentu i evidentirajte povrat.',
      _ => 'Klijent će primiti poruku s razlogom.',
    };
    final form = GlobalKey<FormState>();
    String reason = '';
    final accepted = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        scrollable: true,
        title: Text(cmd.label),
        content: SizedBox(
          width: 400,
          child: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${b.client} · ${b.court}\n${date.format(b.start)}',
                  style: section,
                ),
                const SizedBox(height: 14),
                Text(text),
                if (cmd.reason) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    autofocus: true,
                    maxLength: 500,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Razlog'),
                    onChanged: (s) => reason = s.trim(),
                    validator: (_) => reason.isEmpty
                        ? 'Unesite razlog do 500 znakova.'
                        : null,
                  ),
                ],
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Odustani'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(c, true);
            },
            child: const Text('Potvrdi'),
          ),
        ],
      ),
    );
    if (!mounted || accepted != true) return;
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final result = await p.perform(b, cmd.path, cmd.reason ? reason : null);
      message = switch (cmd) {
        BookingCommand.retry ||
        BookingCommand.refundCash => switch (result['refundStatusId']) {
          2 => 'Povrat je evidentiran.',
          3 => 'Povrat nije uspio.',
          _ => 'Povrat se obrađuje.',
        },
        BookingCommand.cash => 'Uplata je evidentirana.',
        BookingCommand.cancel => 'Rezervacija je otkazana.',
        BookingCommand.reject => 'Zahtjev je odbijen.',
        BookingCommand.confirm => 'Rezervacija je potvrđena.',
        BookingCommand.complete => 'Rezervacija je završena.',
      };
    } catch (e) {
      message = problem(e);
    }
    if (mounted) await load();
  }

  @override
  Widget build(BuildContext context) {
    final b = booking;
    final pay = payment;
    final refund = b == null ? null : pay?.refundAction(b);
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        scrollable: true,
        title: Row(
          children: [
            const Expanded(child: Text('Detalji rezervacije')),
            IconButton(
              tooltip: 'Osvježi detalje',
              onPressed: busy
                  ? null
                  : () {
                      message = null;
                      load();
                    },
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        content: SizedBox(
          width: 570,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (busy) const LinearProgressIndicator(),
              if (message != null) Text(message!, style: section),
              if (error != null)
                Text(error!, style: const TextStyle(color: red)),
              if (b != null) ...[
                Text('${b.court} · ${b.center}', style: section),
                Text(
                  '${b.client}   •   ${date.format(b.start)}   •   ${p.label(b.status)}',
                ),
                if (b.created != null)
                  Text('Kreirano ${date.format(b.created!)}', style: sub),
                const SizedBox(height: 16),
                Container(
                  decoration: panel(color: canvas),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${p.methods[b.methodId] ?? b.method}${b.paypal && p.methods.containsKey(b.methodId) ? ' (Sandbox)' : ''}   ·   ${money.format(b.price)} €',
                        style: section,
                      ),
                      Text(
                        pay == null
                            ? b.paymentLabel
                            : '${p.payments[pay.status] ?? pay.label}   ·   ${money.format(pay.amount)} €',
                      ),
                      if (b.refundId != null)
                        Text(
                          p.paymentLabel(b),
                          style: TextStyle(color: b.refundId == 3 ? red : teal),
                        ),
                      if (pay?.demo == true)
                        const Text(
                          'Demo uplata se ne šalje PayPalu. Za otkazivanje s povratom koristite novu Sandbox rezervaciju.',
                          style: sub,
                        ),
                      if (b.paypal && b.refundId == 1)
                        const Text(
                          'Automatska obrada povrata. Osvježite detalje za provjeru.',
                          style: sub,
                        ),
                      if (b.cash && b.refundId == 1)
                        const Text(
                          'Evidentirajte povrat tek nakon vraćanja novca.',
                          style: sub,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final cmd in BookingCommand.values)
                      if (cmd == refund ||
                          cmd.action != null && b.actions.contains(cmd.action))
                        OutlinedButton(
                          onPressed:
                              busy ||
                                  (cmd == BookingCommand.cancel &&
                                      pay?.demo == true &&
                                      b.paid)
                              ? null
                              : () => execute(cmd),
                          child: Text(cmd.label),
                        ),
                  ],
                ),
                if (b.status == BookingStatus.confirmed &&
                    !b.actions.contains('Complete'))
                  Text(
                    b.paid
                        ? 'Završavanje je dostupno nakon kraja termina.'
                        : 'Za završavanje su potrebni uplata i završen termin.',
                    style: sub,
                  ),
                const Divider(height: 28),
                const Text('Historija promjena', style: section),
                for (final event in events)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${date.format(DateTime.parse(event['atUtc']).toLocal())}   ·   ${event['actor'] ?? 'Sistem'}',
                          style: sub,
                        ),
                        Text(event['description']),
                        if (event['reason'] != null &&
                            event['reason'] != event['description'])
                          Text('Razlog: ${event['reason']}'),
                      ],
                    ),
                  ),
                if (total > 5)
                  Row(
                    children: [
                      IconButton(
                        onPressed: busy || page == 1
                            ? null
                            : () => load(page - 1),
                        icon: const Icon(Icons.chevron_left),
                      ),
                      Text('$page / ${(total / 5).ceil()}'),
                      IconButton(
                        onPressed: busy || page * 5 >= total
                            ? null
                            : () => load(page + 1),
                        icon: const Icon(Icons.chevron_right),
                      ),
                    ],
                  ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: const Text('Nazad'),
          ),
        ],
      ),
    );
  }
}
