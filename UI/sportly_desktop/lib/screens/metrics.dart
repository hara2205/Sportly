import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../style.dart';

class Metrics extends StatelessWidget {
  const Metrics(this.data, {super.key});
  final Dashboard data;
  @override
  Widget build(BuildContext context) {
    final number = NumberFormat('#,##0.##', 'bs');
    final metrics = [
      (
        'Neto prihod',
        '${number.format(data.net)} €',
        Icons.account_balance_wallet_outlined,
        'Nakon povrata',
      ),
      (
        'Rezervacije',
        '${data.bookings}',
        Icons.event_available_outlined,
        'Svi kreirani zahtjevi',
      ),
      (
        'Popunjenost',
        data.occupancy == null ? '—' : '${number.format(data.occupancy)}%',
        Icons.pie_chart_outline,
        '${data.occupied} od ${data.offered} termina',
      ),
      (
        'Prosječna ocjena',
        data.rating == null ? '—' : '${number.format(data.rating)} / 5',
        Icons.star_outline_rounded,
        'Broj recenzija • ${data.reviews}',
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final cols = box.maxWidth > 870
            ? 4
            : box.maxWidth > 420
            ? 2
            : 1;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final m in metrics)
              Container(
                width: (box.maxWidth - 12 * (cols - 1)) / cols,
                padding: const EdgeInsets.all(16),
                decoration: panel(
                  color: m == metrics.first ? teal : Colors.white,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            m.$1,
                            style: sub.copyWith(
                              color: m == metrics.first ? Colors.white : muted,
                            ),
                          ),
                        ),
                        Icon(
                          m.$3,
                          color: m == metrics.first ? mint : teal,
                          size: 22,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        m.$2,
                        style: headline.copyWith(
                          color: m == metrics.first ? Colors.white : navy,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      m.$4,
                      style: TextStyle(
                        color: m == metrics.first ? Colors.white : muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
