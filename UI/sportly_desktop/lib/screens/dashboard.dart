import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../providers/api.dart';
import '../providers/dashboard_provider.dart';
import '../style.dart';
import 'reservations.dart';
import 'catalog.dart';
import 'schedule.dart';
import 'directory.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});
  Future<void> logout(BuildContext context) async {
    try {
      await context.read<AuthProvider>().logout();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.watch<DashboardProvider>();
    final auth = context.read<AuthProvider>();
    final small = MediaQuery.sizeOf(context).width < 960;
    final date = DateFormat('dd.MM.yyyy.');
    final stats = p.stats;
    return Scaffold(
      body: Row(
        children: [
          Container(
            width: small ? 74 : 218,
            color: navy,
            padding: EdgeInsets.symmetric(
              horizontal: small ? 6 : 15,
              vertical: 14,
            ),
            child: Column(
              children: [
                if (!small)
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.only(left: 10),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Brand(dark: true),
                      ),
                    ),
                  )
                else
                  const Icon(Icons.sports_tennis, color: mint, size: 32),
                const SizedBox(height: 18),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.zero,
                    children: [
                      for (final item in [
                        (
                          Area.overview,
                          Icons.space_dashboard_outlined,
                          'Pregled',
                        ),
                        (Area.centers, Icons.apartment_rounded, 'Centri'),
                        (Area.courts, Icons.sports_soccer_outlined, 'Tereni'),
                        (Area.slots, Icons.calendar_month_outlined, 'Termini'),
                        (
                          Area.bookings,
                          Icons.event_note_outlined,
                          'Rezervacije',
                        ),
                        (Area.users, Icons.people_outline, 'Korisnici'),
                        (
                          Area.references,
                          Icons.library_books_outlined,
                          'Šifarnici',
                        ),
                      ])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Tooltip(
                            message: item.$3,
                            child: Material(
                              color: p.area == item.$1
                                  ? mint
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => p.navigate(item.$1),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                    horizontal: 12,
                                  ),
                                  child: Row(
                                    mainAxisAlignment: small
                                        ? MainAxisAlignment.center
                                        : MainAxisAlignment.start,
                                    children: [
                                      Icon(
                                        item.$2,
                                        color: p.area == item.$1
                                            ? navy
                                            : Colors.white,
                                      ),
                                      if (!small) ...[
                                        const SizedBox(width: 12),
                                        Flexible(
                                          child: Text(
                                            item.$3,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: p.area == item.$1
                                                  ? navy
                                                  : Colors.white,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                if (!small) ...[
                  const Divider(color: Colors.white24),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: Color(0xff21495a),
                        child: Icon(Icons.person_outline, color: mint),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              auth.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const Text(
                              'Administrator',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                if (small)
                  IconButton(
                    tooltip: 'Odjavi se',
                    onPressed: p.saving ? null : () => logout(context),
                    icon: const Icon(Icons.logout, color: Colors.white),
                  )
                else
                  TextButton.icon(
                    onPressed: p.saving ? null : () => logout(context),
                    icon: const Icon(Icons.logout, color: Colors.white70),
                    label: small
                        ? const SizedBox.shrink()
                        : const Text(
                            'Odjavi se',
                            style: TextStyle(color: Colors.white),
                          ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: p.area == Area.users || p.area == Area.references
                ? DirectoryScreen(
                    key: ValueKey(p.area),
                    users: p.area == Area.users,
                  )
                : p.area == Area.slots
                ? ScheduleScreen(
                    key: ValueKey(p.target),
                    initialCourt: p.target,
                  )
                : p.area == Area.centers || p.area == Area.courts
                ? CatalogScreen(
                    key: ValueKey((p.area, p.target)),
                    courts: p.area == Area.courts,
                    initialCenter: p.target,
                  )
                : Stack(
                    children: [
                      ListView(
                        padding: EdgeInsets.all(small ? 16 : 30),
                        children: [
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            runSpacing: 14,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    p.all
                                        ? 'Rezervacije'
                                        : 'Pregled poslovanja',
                                    style: headline,
                                  ),
                                  Text(
                                    p.updated == null
                                        ? 'Administracija centara'
                                        : 'Ažurirano u ${DateFormat("HH:mm:ss").format(p.updated!)}',
                                    style: sub,
                                  ),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 215,
                                    child: DropdownButtonFormField<int>(
                                      key: ValueKey(p.centerId),
                                      initialValue: p.centerId ?? 0,
                                      isExpanded: true,
                                      decoration: const InputDecoration(
                                        isDense: true,
                                        prefixIcon: Icon(
                                          Icons.location_on_outlined,
                                          size: 20,
                                        ),
                                      ),
                                      items: [
                                        const DropdownMenuItem(
                                          value: 0,
                                          child: Text('Svi centri'),
                                        ),
                                        for (final c in p.centers)
                                          DropdownMenuItem(
                                            value: c.id,
                                            child: Text(
                                              c.name,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                      ],
                                      onChanged: (v) {
                                        p.centerId = v == 0 ? null : v;
                                        p.page = 1;
                                        p.refresh(reset: true);
                                      },
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Osvježi',
                                    onPressed: p.busy
                                        ? null
                                        : () => p.refresh(),
                                    icon: const Icon(Icons.refresh),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          if (p.error != null)
                            Container(
                              margin: const EdgeInsets.only(top: 16),
                              padding: const EdgeInsets.all(16),
                              decoration: panel(),
                              child: Text(
                                p.error!,
                                style: const TextStyle(color: red),
                              ),
                            ),
                          if (!p.all) ...[
                            const SizedBox(height: 16),
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                const Text('Period pokazatelja', style: sub),
                                if (small)
                                  IconButton(
                                    tooltip: 'Odjavi se',
                                    onPressed: p.saving
                                        ? null
                                        : () => logout(context),
                                    icon: const Icon(
                                      Icons.logout,
                                      color: Colors.white,
                                    ),
                                  )
                                else
                                  TextButton.icon(
                                    icon: const Icon(
                                      Icons.calendar_month_outlined,
                                      size: 19,
                                    ),
                                    label: Text(
                                      '${date.format(p.range.start)} – ${date.format(p.range.end)}',
                                    ),
                                    onPressed: () async {
                                      final selection =
                                          await showDateRangePicker(
                                            context: context,
                                            firstDate: DateTime(2000),
                                            lastDate: DateTime(2100),
                                            initialDateRange: p.range,
                                          );
                                      if (selection != null &&
                                          context.mounted) {
                                        p.range = selection;
                                        p.refresh(reset: true);
                                      }
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (stats != null) _Metrics(stats),
                          ],
                          const SizedBox(height: 24),
                          ReservationPanel(key: ValueKey(p.all)),
                        ],
                      ),
                      if (p.busy) const LinearProgressIndicator(minHeight: 3),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _Metrics extends StatelessWidget {
  const _Metrics(this.data);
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
