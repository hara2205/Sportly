import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../providers/api.dart';
import '../providers/venues.dart';
import '../style.dart';
import 'venue_widgets.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key, this.initialCourt});
  final int? initialCourt;
  @override
  State<ScheduleScreen> createState() => _ScheduleState();
}

class _ScheduleState extends State<ScheduleScreen> {
  late final VenueProvider api;
  int? id;
  List<CenterOption> courts = [];
  List<Slot> slots = [];
  DateTime day = DateUtils.dateOnly(DateTime.now());
  bool busy = false;
  String? error;
  int revision = 0;
  @override
  void initState() {
    super.initState();
    api = VenueProvider(context.read<AuthProvider>(), true);
    id = widget.initialCourt;
    load();
  }

  @override
  void dispose() {
    api.dispose();
    super.dispose();
  }

  Future<void> load({DateTime? date, int? court}) async {
    if (!mounted) return;
    final n = ++revision;
    setState(() {
      day = date ?? day;
      id = court ?? id;
      busy = true;
      error = null;
    });
    try {
      if (courts.isEmpty) {
        final rows = await api.list('Courts');
        if (!mounted || n != revision) return;
        courts = rows
            .map(
              (j) => CenterOption({
                'id': j['id'],
                'name': '${j["name"]} • ${j["center"]}',
              }),
            )
            .toList();
        id ??= courts.firstOrNull?.id;
      }
      final data = id == null ? <Slot>[] : await api.slots(id!, day);
      if (mounted && n == revision) setState(() => slots = data);
    } catch (e) {
      if (mounted && n == revision) setState(() => error = problem(e));
    } finally {
      if (mounted && n == revision) setState(() => busy = false);
    }
  }

  Future<void> change(Slot s) async {
    final action = s.enabled ? 'Isključi' : 'Uključi';
    if (!await confirm(
          context,
          '$action termin',
          '${s.start} • ${DateFormat("dd.MM.yyyy.").format(day)}\n${courts.firstWhere((x) => x.id == id).name}',
          action,
        ) ||
        !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      await api.change(
        'Courts/$id/slots/${s.id}',
        body: {'enabled': !s.enabled},
      );
      if (mounted) inform(context, 'Termin je ažuriran.');
    } catch (e) {
      if (mounted) inform(context, problem(e));
    }
    await load();
  }

  Future<void> generate() async {
    final now = DateUtils.dateOnly(DateTime.now());
    final end = DateTime(now.year + 1, now.month, now.day);
    final range = await showDateRangePicker(
      context: context,
      firstDate: now,
      lastDate: end,
      helpText: 'Generiši termine za najviše 90 dana',
    );
    if (!mounted || range == null) return;
    final length =
        DateTime.utc(range.end.year, range.end.month, range.end.day)
            .difference(
              DateTime.utc(
                range.start.year,
                range.start.month,
                range.start.day,
              ),
            )
            .inDays +
        1;
    if (length > 90) {
      inform(context, 'Odaberite najviše 90 dana.');
      return;
    }
    if (!await confirm(
          context,
          'Generisati termine?',
          'Prema cjenovniku za ${courts.firstWhere((o) => o.id == id).name} • $length dana. Postojeći termini se preskaču.',
          'Generiši',
        ) ||
        !mounted) {
      return;
    }
    setState(() => busy = true);
    try {
      final result = await api.generate(id!, range.start, range.end);
      if (mounted) {
        inform(
          context,
          'Kreirano: ${result["created"]} • Postojeći termini: ${result["existing"]}',
        );
      }
      await load(date: range.start);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          inform(context, problem(e));
        });
      }
    }
  }

  Future<void> editRates() async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => RateEditor(api, id!, day.weekday),
    );
    if (saved == true) await load();
  }

  @override
  Widget build(BuildContext context) {
    final available = slots.where((s) => s.status == 'Available').length;
    final taken = slots.where((s) => s.status == 'Occupied').length;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const Text('Termini', style: headline),
        if (!busy && id == null)
          const Text(
            'Za uređivanje satnice i generisanje termina prvo odaberite teren.',
            style: sub,
          ),
        const SizedBox(height: 18),
        Container(
          decoration: panel(),
          padding: const EdgeInsets.all(16),
          child: Wrap(
            spacing: 12,
            runSpacing: 14,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 300,
                child: Choice('Teren', courts, id, (v) => load(court: v)),
              ),
              OutlinedButton.icon(
                onPressed: busy || id == null ? null : editRates,
                icon: const Icon(Icons.schedule),
                label: const Text('Radno vrijeme i cijene'),
              ),
              FilledButton.icon(
                onPressed: busy || id == null ? null : generate,
                icon: const Icon(Icons.add),
                label: const Text('Generiši termine'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Prethodni dan',
                  onPressed: busy
                      ? null
                      : () => load(date: DateUtils.addDaysToDate(day, -1)),
                  icon: const Icon(Icons.chevron_left),
                ),
                TextButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          final d = await showDatePicker(
                            context: context,
                            firstDate: DateTime(1900),
                            lastDate: DateTime(9998, 12, 31),
                            initialDate: day,
                          );
                          if (d != null) await load(date: d);
                        },
                  icon: const Icon(Icons.calendar_month),
                  label: Text(
                    DateFormat('EEEE, dd.MM.yyyy.', 'bs').format(day),
                  ),
                ),
                IconButton(
                  tooltip: 'Sljedeći dan',
                  onPressed: busy
                      ? null
                      : () => load(date: DateUtils.addDaysToDate(day, 1)),
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
            TextButton.icon(
              onPressed: busy ? null : () => load(),
              icon: const Icon(Icons.refresh),
              label: const Text('Osvježi'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (busy)
          const LinearProgressIndicator()
        else if (error != null)
          Text(error!, style: const TextStyle(color: red))
        else if (courts.isEmpty)
          const Text('Prvo dodajte teren.')
        else if (slots.isEmpty)
          const Text(
            'Nema termina za odabrani dan. Provjerite radno vrijeme pa generišite termine.',
            style: sub,
          )
        else ...[
          Text(
            'Slobodni: $available     Zauzeti: $taken     Nedostupni: ${slots.length - available - taken}     •     Vrijeme u Sarajevu',
            style: sub,
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, box) {
              final cols = (box.maxWidth / 220).floor().clamp(1, 5);
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final slot in slots)
                    SizedBox(
                      width: (box.maxWidth - 12 * (cols - 1)) / cols,
                      child: slotCard(slot),
                    ),
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  Widget slotCard(Slot slot) {
    final color = switch (slot.status) {
      'Available' => teal,
      'Occupied' => red,
      _ => muted,
    };
    final text = switch (slot.status) {
      'Available' => 'Slobodan',
      'Occupied' => 'Zauzet',
      _ => slot.enabled ? 'Nedostupan' : 'Isključen',
    };
    return Container(
      decoration: panel(),
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(slot.start, style: headline.copyWith(fontSize: 23)),
              ),
              Tooltip(
                message: slot.locked
                    ? 'Prošli i rezervisani termini su zaključani.'
                    : slot.enabled
                    ? 'Isključi termin'
                    : 'Uključi termin',
                child: Switch(
                  value: slot.enabled,
                  onChanged: slot.locked ? null : (_) => change(slot),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 14,
            children: [
              Text(
                text,
                style: TextStyle(color: color, fontWeight: FontWeight.bold),
              ),
              Text('${slot.price.toStringAsFixed(2)} €', style: sub),
            ],
          ),
        ],
      ),
    );
  }
}

class RateEditor extends StatefulWidget {
  const RateEditor(this.api, this.id, this.weekday, {super.key});
  final VenueProvider api;
  final int id, weekday;
  @override
  State<RateEditor> createState() => _RateState();
}

class _Band {
  int start, end;
  String price;
  _Band(this.start, this.end, this.price);
}

class _RateState extends State<RateEditor> {
  final form = GlobalKey<FormState>();
  late int weekday = widget.weekday;
  List<_Band> bands = [];
  bool busy = false, loaded = false, dirty = false;
  String? error;
  static const days = [
    'Ponedjeljak',
    'Utorak',
    'Srijeda',
    'Četvrtak',
    'Petak',
    'Subota',
    'Nedjelja',
  ];
  @override
  void initState() {
    super.initState();
    load(weekday);
  }

  Future<void> load(int d) async {
    if (dirty &&
        !await confirm(
          context,
          'Promijeniti dan?',
          'Nesačuvane izmjene će se izgubiti.',
          'Promijeni',
        )) {
      if (mounted) setState(() {});
      return;
    }
    if (!mounted) return;
    setState(() {
      busy = true;
      error = null;
      loaded = false;
      weekday = d;
      dirty = false;
    });
    try {
      final data = await widget.api.list('Courts/${widget.id}/rates', {
        'isoDay': '$d',
        'on': dayKey(DateUtils.addDaysToDate(DateTime.now(), 1)),
      });
      bands = data
          .map(
            (r) => _Band(
              r['fromHour'],
              r['toHour'],
              (r['hourlyPrice'] as num).toStringAsFixed(2),
            ),
          )
          .toList();
      loaded = true;
    } catch (e) {
      error = problem(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    final sorted = [...bands]..sort((a, b) => a.start.compareTo(b.start));
    int last = 0;
    for (final b in sorted) {
      if (b.end <= b.start || b.start < last) {
        setState(
          () => error =
              'Kraj mora biti poslije početka. Satnice se ne smiju preklapati.',
        );
        return;
      }
      last = b.end;
    }
    if (!await confirm(
          context,
          '${days[weekday - 1]} • izmjena rasporeda',
          bands.isEmpty
              ? 'Zatvoriti ovaj dan u sedmici?'
              : 'Zamijeniti cjenovnik za ovaj dan u sedmici? Termini izvan novog rasporeda mogu biti isključeni.',
          'Sačuvaj',
        ) ||
        !mounted) {
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.plan(widget.id, weekday, [
        for (final b in sorted)
          {
            'fromHour': b.start,
            'toHour': b.end,
            'hourlyPrice': num.parse(b.price.replaceAll(',', '.')),
          },
      ]);
      if (mounted) {
        final date = DateFormat(
          'dd.MM.yyyy.',
        ).format(DateTime.parse(result['effectiveFrom']));
        inform(
          context,
          'Primjena od $date • Isključeno termina: ${result["disabledSlots"]}',
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          error = problem(e);
          busy = false;
        });
      }
    }
  }

  Widget picker(_Band b, bool start) => Expanded(
    child: DropdownButtonFormField<int>(
      initialValue: start ? b.start : b.end,
      decoration: InputDecoration(
        labelText: start ? 'Od' : 'Do',
        isDense: true,
      ),
      isExpanded: true,
      items: [
        for (int i = start ? 0 : 1; i <= (start ? 23 : 24); i++)
          DropdownMenuItem(value: i, child: Text(hour(i))),
      ],
      onChanged: (v) {
        dirty = true;
        if (start) {
          b.start = v!;
        } else {
          b.end = v!;
        }
      },
    ),
  );
  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: FormHeading('Radno vrijeme i cijene', busy: busy),
    content: SizedBox(
      width: 530,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 14,
        children: [
          Wrap(
            spacing: 5,
            children: [
              for (int i = 1; i <= 7; i++)
                ChoiceChip(
                  label: Text(days[i - 1]),
                  selected: weekday == i,
                  onSelected: busy || weekday == i ? null : (_) => load(i),
                ),
            ],
          ),
          const Text(
            'Sedmični plan koji važi od sutra. Prazan dan znači da teren ne radi. Nakon dodavanja satnica generišite nove termine.',
            style: sub,
          ),
          if (busy) const LinearProgressIndicator(),
          if (error != null) Text(error!, style: const TextStyle(color: red)),
          if (!loaded && !busy)
            TextButton(
              onPressed: () => load(weekday),
              child: const Text('Pokušaj ponovo'),
            ),
          if (loaded)
            Form(
              key: form,
              child: Column(
                spacing: 14,
                children: [
                  for (final b in bands)
                    Row(
                      key: ObjectKey(b),
                      spacing: 8,
                      children: [
                        picker(b, true),
                        picker(b, false),
                        Expanded(
                          child: TextFormField(
                            initialValue: b.price,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'EUR / h',
                              isDense: true,
                            ),
                            onChanged: (s) {
                              dirty = true;
                              b.price = s.trim();
                            },
                            validator: (_) =>
                                RegExp(
                                      r'^\d{1,8}([.,]\d{1,2})?$',
                                    ).hasMatch(b.price) &&
                                    num.parse(b.price.replaceAll(',', '.')) > 0
                                ? null
                                : 'Pozitivna cijena, do 2 decimale.',
                          ),
                        ),
                        IconButton(
                          tooltip: 'Ukloni satnicu',
                          onPressed: busy
                              ? null
                              : () => setState(() {
                                  bands.remove(b);
                                  dirty = true;
                                }),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                      ],
                    ),
                  TextButton.icon(
                    onPressed: busy || bands.length >= 24
                        ? null
                        : () => setState(() {
                            final start = bands.isEmpty
                                ? 8
                                : bands.last.end % 24;
                            bands.add(_Band(start, start + 1, ''));
                            dirty = true;
                          }),
                    icon: const Icon(Icons.add),
                    label: const Text('Dodaj satnicu'),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Odustani'),
      ),
      FilledButton(
        onPressed: busy || !loaded ? null : save,
        child: const Text('Sačuvaj plan'),
      ),
    ],
  );
}
