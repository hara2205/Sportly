import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/dashboard_provider.dart';
import '../style.dart';
import 'booking_details.dart';

class ReservationPanel extends StatefulWidget {
  const ReservationPanel({super.key});
  @override
  State<ReservationPanel> createState() => _ReservationPanelState();
}

class _ReservationPanelState extends State<ReservationPanel> {
  final search = TextEditingController();
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> decide(Booking booking, bool accept) async {
    final p = context.read<DashboardProvider>();
    final answer = await showDialog<String>(
      context: context,
      builder: (_) => _Decision(booking, accept),
    );
    if (answer == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await p.decide(booking, accept ? null : answer);
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              accept ? 'Rezervacija potvrđena.' : 'Zahtjev odbijen.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<DashboardProvider>();
    final result = p.results;
    return Container(
      decoration: panel(),
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!p.all)
                const Text('Najnoviji zahtjevi', style: section)
              else
                SizedBox(
                  width: 290,
                  child: TextField(
                    controller: search,
                    maxLength: 100,
                    onSubmitted: (s) => p.filter(p.status, text: s),
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: 'Klijent, teren ili centar',
                      isDense: true,
                      suffixIcon: IconButton(
                        tooltip: 'Pretraži',
                        onPressed: () => p.filter(p.status, text: search.text),
                        icon: const Icon(Icons.search),
                      ),
                    ),
                  ),
                ),
              if (p.all)
                SizedBox(
                  width: 210,
                  child: DropdownButtonFormField<int>(
                    decoration: const InputDecoration(isDense: true),
                    isExpanded: true,
                    key: ValueKey(p.status),
                    initialValue: p.status?.id ?? 0,
                    items: [
                      const DropdownMenuItem(
                        value: 0,
                        child: Text('Svi statusi'),
                      ),
                      for (final s in BookingStatus.values)
                        DropdownMenuItem(value: s.id, child: Text(p.label(s))),
                    ],
                    onChanged: (v) => p.filter(
                      v == 0
                          ? null
                          : BookingStatus.values.firstWhere((s) => s.id == v),
                      text: search.text,
                    ),
                  ),
                )
              else
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: true,
                      label: Text(p.label(BookingStatus.pending)),
                    ),
                    ButtonSegment(value: false, label: Text('Sve')),
                  ],
                  selected: {p.status != null},
                  showSelectedIcon: false,
                  onSelectionChanged: (v) =>
                      p.filter(v.first ? BookingStatus.pending : null),
                ),
            ],
          ),
          if (p.all)
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                OutlinedButton.icon(
                  icon: const Icon(Icons.date_range),
                  label: Text(
                    p.bookingRange == null
                        ? 'Datum termina'
                        : '${DateFormat("dd.MM.yyyy.").format(p.bookingRange!.start)} – ${DateFormat("dd.MM.yyyy.").format(p.bookingRange!.end)}',
                  ),
                  onPressed: () async {
                    final range = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                      initialDateRange: p.bookingRange,
                      helpText: 'Datum termina',
                      saveText: 'Primijeni',
                    );
                    if (mounted && range != null) {
                      p.bookingRange = range;
                      p.filter(p.status, text: search.text);
                    }
                  },
                ),
                if (p.bookingRange != null)
                  IconButton(
                    tooltip: 'Ukloni period',
                    onPressed: () {
                      p.bookingRange = null;
                      p.filter(p.status, text: search.text);
                    },
                    icon: const Icon(Icons.clear),
                  ),
              ],
            ),
          const SizedBox(height: 18),
          if (result == null)
            Padding(
              padding: const EdgeInsets.all(18),
              child: Text(
                p.busy ? 'Učitavanje…' : 'Podaci nisu dostupni.',
                style: sub,
              ),
            )
          else if (result.items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 34),
              child: Column(
                children: [
                  const Icon(
                    Icons.event_available_rounded,
                    size: 36,
                    color: teal,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    p.status == BookingStatus.pending && p.search.isEmpty
                        ? 'Nema zahtjeva na čekanju.'
                        : 'Nema rezervacija za odabrane filtere.',
                    style: sub,
                  ),
                  if (!p.all && p.status != null)
                    TextButton(
                      onPressed: () => p.filter(null),
                      child: const Text('Prikaži sve rezervacije'),
                    ),
                ],
              ),
            )
          else ...[
            LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: box.maxWidth),
                  child: DataTable(
                    horizontalMargin: 10,
                    columnSpacing: 22,
                    headingRowHeight: 40,
                    dataRowMinHeight: 60,
                    dataRowMaxHeight: 74,
                    headingRowColor: const WidgetStatePropertyAll(canvas),
                    headingTextStyle: sub.copyWith(fontWeight: FontWeight.w600),
                    columns: [
                      for (final title in [
                        'Klijent',
                        'Teren',
                        'Termin',
                        'Cijena',
                        'Status',
                        'Radnje',
                      ])
                        DataColumn(label: Text(title)),
                    ],
                    rows: [
                      for (final b in result.items)
                        DataRow(
                          cells: [
                            DataCell(Text(b.client)),
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (b.photoId != null) ...[
                                    _Photo(p.photo(b)),
                                    const SizedBox(width: 10),
                                  ],
                                  SizedBox(
                                    width: 172,
                                    child: Text(
                                      b.court,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            DataCell(
                              Text(
                                DateFormat(
                                  'dd.MM.yyyy.\nHH:mm',
                                ).format(b.start),
                              ),
                            ),
                            DataCell(
                              Text(
                                '${NumberFormat("0.00", "bs").format(b.price)} €',
                              ),
                            ),
                            DataCell(
                              Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _Status(b.status),
                                  Text(p.paymentLabel(b), style: sub),
                                ],
                              ),
                            ),
                            DataCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    tooltip: 'Detalji rezervacije',
                                    icon: const Icon(
                                      Icons.receipt_long_outlined,
                                    ),
                                    onPressed: p.saving
                                        ? null
                                        : () => showDialog<void>(
                                            context: context,
                                            barrierDismissible: false,
                                            builder: (_) =>
                                                BookingDetails(p, b.id),
                                          ),
                                  ),
                                  if (b.actions.contains('Confirm'))
                                    IconButton(
                                      tooltip: 'Potvrdi rezervaciju',
                                      onPressed: p.saving
                                          ? null
                                          : () => decide(b, true),
                                      icon: const Icon(
                                        Icons.check_circle_outline,
                                        color: teal,
                                      ),
                                    ),
                                  if (b.actions.contains('Reject'))
                                    IconButton(
                                      tooltip: 'Odbij zahtjev',
                                      onPressed: p.saving
                                          ? null
                                          : () => decide(b, false),
                                      icon: const Icon(
                                        Icons.cancel_outlined,
                                        color: red,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const Divider(color: line),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${(p.page - 1) * p.size + 1}–${(p.page - 1) * p.size + result.items.length} od ${result.total}',
                    style: sub,
                  ),
                ),
                IconButton(
                  tooltip: 'Prethodna stranica',
                  onPressed: p.page > 1 && !p.busy
                      ? () {
                          p.page--;
                          p.refresh(reset: true);
                        }
                      : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                IconButton(
                  tooltip: 'Sljedeća stranica',
                  onPressed: p.page * p.size < result.total && !p.busy
                      ? () {
                          p.page++;
                          p.refresh(reset: true);
                        }
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Status extends StatelessWidget {
  const _Status(this.status);
  final BookingStatus status;
  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      BookingStatus.pending => const Color(0xff905b04),
      BookingStatus.cancelled => red,
      BookingStatus.completed => const Color(0xff315c9e),
      BookingStatus.confirmed => teal,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(30),
      ),
      child: Text(
        context.read<DashboardProvider>().label(status),
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 13,
        ),
      ),
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo(this.image);
  final Future<Uint8List> image;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: 48,
    height: 35,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: FutureBuilder(
        future: image,
        builder: (context, s) {
          final bytes = s.data;
          if (bytes == null || bytes.isEmpty) {
            return const Icon(Icons.sports_tennis, color: muted);
          }
          if (bytes.first == 60) {
            return SvgPicture.string(utf8.decode(bytes), fit: BoxFit.cover);
          }
          return Image.memory(bytes, fit: BoxFit.cover);
        },
      ),
    ),
  );
}

class _Decision extends StatefulWidget {
  const _Decision(this.booking, this.accept);
  final Booking booking;
  final bool accept;
  @override
  State<_Decision> createState() => _DecisionState();
}

class _DecisionState extends State<_Decision> {
  final form = GlobalKey<FormState>();
  String reason = '';
  @override
  Widget build(BuildContext context) {
    final b = widget.booking;
    return AlertDialog(
      scrollable: true,
      title: Row(
        children: [
          Expanded(
            child: Text(
              widget.accept ? 'Potvrditi rezervaciju?' : 'Odbiti zahtjev?',
              style: section,
            ),
          ),
          CloseButton(onPressed: () => Navigator.pop(context)),
        ],
      ),
      content: SizedBox(
        width: 380,
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${b.client} • ${b.court}\n${DateFormat("dd.MM.yyyy. HH:mm").format(b.start)}',
              ),
              if (!widget.accept) ...[
                const SizedBox(height: 18),
                TextFormField(
                  autofocus: true,
                  maxLength: 500,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Razlog odbijanja',
                  ),
                  onChanged: (s) => reason = s.trim(),
                  validator: (_) => reason.isEmpty
                      ? 'Unesite razlog koji će klijent primiti.'
                      : null,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Odustani'),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) Navigator.pop(context, reason);
          },
          style: FilledButton.styleFrom(
            backgroundColor: widget.accept ? teal : red,
          ),
          child: Text(widget.accept ? 'Potvrdi' : 'Odbij zahtjev'),
        ),
      ],
    );
  }
}
