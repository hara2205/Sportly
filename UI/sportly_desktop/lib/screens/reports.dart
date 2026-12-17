import 'dart:io';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/dashboard_provider.dart';
import '../style.dart';
import 'metrics.dart';
import 'venue_widgets.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});
  @override
  State<ReportsScreen> createState() => _ReportsState();
}

class _ReportsState extends State<ReportsScreen> {
  static const channel = MethodChannel('sportly/reports');
  bool? exporting;
  String? saved;
  Future<void> open(String path) async {
    try {
      await channel.invokeMethod<void>('open', path);
    } on PlatformException {
      if (mounted) {
        inform(
          context,
          'Otvorite sačuvani dokument u PDF čitaču i pritisnite Ctrl+P.',
        );
      }
    }
  }

  Future<void> download(DashboardProvider p, bool finance) async {
    if (exporting != null || p.busy) return;
    final filters = p.reportFilters;
    final type = finance ? 'finansije' : 'popunjenost';
    final name =
        'Sportly-$type-${filters['centerId'] ?? 'svi'}-${filters['from']}-${filters['through']}.pdf';
    setState(() {
      exporting = finance;
      saved = null;
    });
    try {
      final bytes = await p.auth.reportPdf(finance: finance, filters: filters);
      if (!mounted) return;
      final path = await channel.invokeMethod<String>('save', name);
      if (path == null) return;
      if (!path.toLowerCase().endsWith('.pdf')) {
        if (mounted) inform(context, 'Naziv datoteke mora završavati sa .pdf.');
        return;
      }
      await File(path).writeAsBytes(bytes, flush: true);
      if (mounted) setState(() => saved = path);
    } catch (e) {
      if (mounted) {
        inform(
          context,
          e is FileSystemException || e is PlatformException
              ? 'Dokument nije sačuvan. Provjerite dozvole i odaberite drugu lokaciju.'
              : problem(e),
        );
      }
    } finally {
      if (mounted) setState(() => exporting = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<DashboardProvider>();
    final data = p.stats;
    final fmt = DateFormat('dd.MM.yyyy.');
    final money = NumberFormat('#,##0.00', 'bs');
    final locked = p.busy || exporting != null;
    void refresh() {
      saved = null;
      p.refresh(reset: true);
    }

    Widget report(bool finance, String title, String text, String summary) =>
        Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(20),
          decoration: panel(),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: canvas,
                foregroundColor: teal,
                child: Icon(finance ? Icons.payments_outlined : Icons.schedule),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: section),
                    const SizedBox(height: 6),
                    Text(text, style: sub),
                    const SizedBox(height: 10),
                    Text(
                      summary,
                      style: const TextStyle(
                        color: teal,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              FilledButton.icon(
                onPressed: locked || p.error != null
                    ? null
                    : () => download(p, finance),
                icon: const Icon(Icons.download_outlined),
                label: Text(exporting == finance ? 'Priprema…' : 'Preuzmi PDF'),
              ),
            ],
          ),
        );
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Row(
          children: [
            const Expanded(
              child: Text('Izvještaji i statistika', style: headline),
            ),
            IconButton(
              tooltip: 'Osvježi',
              onPressed: locked ? null : refresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 20),
        AbsorbPointer(
          absorbing: locked,
          child: Row(
            children: [
              Expanded(
                child: Choice('Sportski centar', p.centers, p.centerId, (v) {
                  p.centerId = v;
                  refresh();
                }, optional: true),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.date_range),
                label: Text(
                  '${fmt.format(p.range.start)} – ${fmt.format(p.range.end)}',
                ),
                onPressed: () async {
                  final range = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                    initialDateRange: p.range,
                    helpText: 'Odaberite period',
                    saveText: 'Primijeni',
                    cancelText: 'Odustani',
                  );
                  if (range != null && mounted) {
                    p.range = range;
                    refresh();
                  }
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        if (locked) const LinearProgressIndicator(),
        if (p.error != null) Text(p.error!, style: const TextStyle(color: red)),
        if (data != null) ...[
          Metrics(data),
          const SizedBox(height: 26),
          report(
            true,
            'Finansije i refundacije',
            'Promet po terenu i načinu plaćanja, storniranja i izvršeni povrati.',
            'Naplaćeno ${money.format(data.gross)} €   ·   Vraćeno ${money.format(data.refunded)} €',
          ),
          report(
            false,
            'Iskorištenost kapaciteta',
            'Popunjenost po sportu i početku termina. U zauzete termine ulaze potvrđene i završene rezervacije.',
            'Ponuđeno ${data.offered}   ·   Zauzeto ${data.occupied}',
          ),
          if (saved != null)
            Container(
              decoration: panel(),
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Expanded(child: SelectableText('Sačuvano u $saved')),
                  TextButton.icon(
                    icon: const Icon(Icons.print_outlined),
                    onPressed: () => open(saved!),
                    label: const Text('Otvori za ispis'),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          const Text(
            'Za ispis otvorite sačuvani PDF i pritisnite Ctrl+P u PDF čitaču.',
            style: sub,
          ),
        ],
      ],
    );
  }
}
