import 'booking_screen.dart';
import '../models/details.dart';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/court.dart';
import '../providers/court_provider.dart';
import 'court_screen.dart' show retry;
import '../layouts/brand.dart';

class Availability extends StatefulWidget {
  final Court court;
  const Availability({required this.court, super.key});
  @override
  State<Availability> createState() => _Availability();
}

class _Availability extends State<Availability> {
  DateTime day = DateUtils.dateOnly(DateTime.now());
  late final api = context.read<CourtProvider>();
  late Future<List<Slot>> slots = load();
  late Future<List<Rate>> rates = api.rates(widget.court.id, day);
  final scroll = ScrollController();
  @override
  void dispose() {
    scroll.dispose();
    super.dispose();
  }

  Slot? selected;
  Future<List<Slot>> load() =>
      api.slots(widget.court.id, day.toIso8601String().split('T').first);
  void refresh(DateTime date) => setState(() {
    day = date;
    selected = null;
    slots = load();
    rates = api.rates(widget.court.id, day);
  });
  String get date => '${day.day}. ${day.month}. ${day.year}.';
  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final last = DateTime(today.year + 1, today.month, today.day);
    return FractionallySizedBox(
      heightFactor: 1,
      child: SafeArea(
        child: ListView(
          controller: scroll,
          padding: const EdgeInsets.all(16),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'Prethodni dan',
                  onPressed: day.isAfter(today)
                      ? () => refresh(DateUtils.addDaysToDate(day, -1))
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Flexible(
                  child: TextButton.icon(
                    icon: const Icon(Icons.calendar_month),
                    label: Text(date),
                    onPressed: () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: day.isBefore(today) ? today : day,
                        firstDate: today,
                        lastDate: last,
                      );
                      if (mounted && picked != null) refresh(picked);
                    },
                  ),
                ),
                IconButton(
                  tooltip: 'Sljedeći dan',
                  onPressed: day.isBefore(last)
                      ? () => refresh(DateUtils.addDaysToDate(day, 1))
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            Row(
              children: [
                const Expanded(
                  child: Text('Termini po lokalnom vremenu terena'),
                ),
                IconButton(
                  tooltip: 'Osvježi termine',
                  onPressed: () => refresh(day),
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
            if (selected != null)
              Card(
                color: mint,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    'Odabrani termin · $date\n${selected!.time} · 1 sat · Ukupno ${euros(selected!.price)}',
                    style: const TextStyle(
                      color: navy,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            if (selected != null)
              FilledButton(
                onPressed: () async {
                  await Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => BookingScreen(
                        court: widget.court,
                        day: day,
                        slot: selected!,
                      ),
                    ),
                  );
                  if (mounted) {
                    refresh(day);
                  }
                },
                child: const Text('Nastavi na rezervaciju'),
              ),
            FutureBuilder<List<Rate>>(
              future: rates,
              builder: (_, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const LinearProgressIndicator();
                }
                if (s.hasError) {
                  return retry(
                    s.error,
                    () =>
                        setState(() => rates = api.rates(widget.court.id, day)),
                  );
                }
                return ExpansionTile(
                  title: const Text('Cjenovnik za dan'),
                  children: [
                    if (s.requireData.isEmpty)
                      const Text('Nema cijena za odabrani dan.'),
                    for (final r in s.requireData)
                      ListTile(
                        title: Text('${r.from}:00 – ${r.to}:00'),
                        trailing: Text('${euros(r.price)} / h'),
                      ),
                  ],
                );
              },
            ),
            FutureBuilder<List<Slot>>(
              future: slots,
              builder: (_, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (s.hasError) return retry(s.error, () => refresh(day));
                if (s.requireData.isEmpty) {
                  return const Text('Za ovaj datum nema termina.');
                }
                return Column(
                  children: [
                    for (final slot in s.requireData)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Material(
                          borderRadius: BorderRadius.circular(12),
                          color: slot.free
                              ? const Color(0xffdcf7e8)
                              : slot.status == 'Occupied'
                              ? const Color(0xffffe1e1)
                              : const Color(0xffeceff1),
                          child: ListTile(
                            enabled: slot.free,
                            onTap: slot.free
                                ? () {
                                    setState(() => selected = slot);
                                    scroll.animateTo(
                                      0,
                                      duration: const Duration(
                                        milliseconds: 250,
                                      ),
                                      curve: Curves.easeOut,
                                    );
                                  }
                                : null,
                            title: Text(
                              '${slot.time} · ${slot.label}',
                              style: TextStyle(
                                color: slot.free
                                    ? teal
                                    : slot.status == 'Occupied'
                                    ? const Color(0xff912525)
                                    : navy,
                              ),
                            ),
                            subtitle: Text(euros(slot.price)),
                            trailing: selected == slot
                                ? const Icon(Icons.check_circle, color: teal)
                                : null,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
