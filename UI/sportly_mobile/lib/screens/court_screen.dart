import 'notifications_screen.dart';
import '../layouts/court_image.dart';

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../layouts/brand.dart';
import '../models/court.dart';
import '../models/profile.dart';
import '../providers/auth_provider.dart';
import '../providers/court_provider.dart';
import 'court_details.dart';
import 'filters.dart';

class CourtScreen extends StatefulWidget {
  final bool home;
  final ValueChanged<int> switchTab;
  const CourtScreen({super.key, required this.home, required this.switchTab});
  @override
  State<CourtScreen> createState() => _Courts();
}

class _Courts extends State<CourtScreen> {
  late final api = context.read<CourtProvider>();
  int page = 1;
  Json filters = {};
  final query = TextEditingController();
  final scroll = ScrollController();
  late Future<CourtPage> data = load();
  Future<CourtPage> load() => api.list(page, filters, home: widget.home);
  Future<void> reload(int next, {bool top = true}) async {
    if (top && scroll.hasClients) scroll.jumpTo(0);
    setState(() {
      page = next;
      data = load();
    });
    try {
      await data;
    } catch (_) {
      /* FutureBuilder displays the error. */
    }
  }

  void search(Json values) {
    final text = query.text.trim();
    filters = {...values}..remove('query');
    if (text.isNotEmpty) filters['query'] = text;
    FocusScope.of(context).unfocus();
    reload(1);
  }

  Future<void> filter() async {
    final values = await showModalBottomSheet<Json>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => Filters(initial: filters),
    );
    if (mounted && values != null) search(values);
  }

  @override
  void dispose() {
    query.dispose();
    scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final home = widget.home;
    final name = context.watch<AuthProvider>().profile?.first ?? '';
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => reload(page, top: false),
        child: ListView(
          controller: scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            if (home)
              Container(
                color: navy,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.sports_tennis, color: mint),
                        SizedBox(width: 6),
                        Text(
                          'Sportly',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Spacer(),
                        NoticeBell(),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Zdravo, $name!',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      child: ListTile(
                        leading: const Icon(Icons.search, color: teal),
                        title: const Text('Pronađi teren'),
                        trailing: const Icon(Icons.arrow_forward, color: teal),
                        onTap: () => widget.switchTab(1),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              Row(
                children: [
                  BackButton(onPressed: () => widget.switchTab(0)),
                  const Text('Svi tereni', style: heading),
                ],
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: query,
                        maxLength: 100,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => search(filters),
                        decoration: InputDecoration(
                          counterText: '',
                          labelText: 'Naziv terena',
                          suffixIcon: IconButton(
                            tooltip: 'Pretraži',
                            icon: const Icon(Icons.search),
                            onPressed: () => search(filters),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: filter,
                      tooltip: 'Filteri',
                      icon: const Icon(Icons.tune, color: teal),
                    ),
                  ],
                ),
              ),
              if (filters.isNotEmpty)
                TextButton(
                  onPressed: () {
                    query.clear();
                    search({});
                  },
                  child: const Text('Ukloni sve filtere'),
                ),
            ],
            FutureBuilder<CourtPage>(
              future: data,
              builder: (context, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(30),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (s.hasError) return retry(s.error, () => reload(page));
                final result = s.requireData;
                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (home)
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                result.personalized
                                    ? 'Za tebe'
                                    : 'Izdvojeni tereni',
                                style: heading,
                              ),
                            ),
                            TextButton(
                              onPressed: () => widget.switchTab(1),
                              child: const Text('Svi tereni'),
                            ),
                          ],
                        )
                      else
                        Text(
                          'Broj terena: ${result.total}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      if (result.guidance != null) Text(result.guidance!),
                      if (result.items.isEmpty && result.guidance == null)
                        const Text('Nema terena za prikaz.'),
                      for (final court in result.items)
                        CourtCard(key: ValueKey(court.id), court: court),
                      if (page > 1 || result.total > CourtProvider.size)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            IconButton(
                              tooltip: 'Prethodna stranica',
                              onPressed: page > 1
                                  ? () => reload(page - 1)
                                  : null,
                              icon: const Icon(Icons.chevron_left),
                            ),
                            Text(
                              'Stranica $page od ${(result.total / CourtProvider.size).ceil()}',
                            ),
                            IconButton(
                              tooltip: 'Sljedeća stranica',
                              onPressed:
                                  page * CourtProvider.size < result.total
                                  ? () => reload(page + 1)
                                  : null,
                              icon: const Icon(Icons.chevron_right),
                            ),
                          ],
                        ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

const heading = TextStyle(
  fontWeight: FontWeight.w800,
  color: navy,
  fontSize: 21,
);
Widget retry(Object? error, VoidCallback action) => Padding(
  padding: const EdgeInsets.all(20),
  child: Column(
    children: [
      Text(error is ApiError ? error.message : 'Podaci se ne mogu učitati.'),
      TextButton(onPressed: action, child: const Text('Pokušaj ponovo')),
    ],
  ),
);

class CourtCard extends StatefulWidget {
  final Court court;
  const CourtCard({required this.court, super.key});
  @override
  State<CourtCard> createState() => _CardState();
}

class _CardState extends State<CourtCard> {
  late final image = context.read<CourtProvider>().photo(widget.court);
  @override
  Widget build(BuildContext context) {
    final c = widget.court;
    const placeholder = ColoredBox(
      color: navy,
      child: Center(child: Icon(Icons.sports, color: mint, size: 46)),
    );
    return Card(
      margin: const EdgeInsets.only(top: 14),
      color: Colors.white,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => CourtDetails(court: c)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 128,
              child: c.photo == null
                  ? placeholder
                  : FutureBuilder<Uint8List>(
                      future: image,
                      builder: (_, s) => s.hasData
                          ? courtImage(
                              s.requireData,
                              fit: BoxFit.cover,
                              semanticLabel: c.name,
                              errorBuilder: (_, _, _) => placeholder,
                            )
                          : placeholder,
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          c.sport,
                          style: const TextStyle(
                            color: teal,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.star_rounded,
                        color: Color(0xffd98c0a),
                        size: 19,
                      ),
                      Text(c.rating?.toStringAsFixed(1) ?? 'Bez ocjena'),
                    ],
                  ),
                  Text(c.name, style: heading),
                  Text('${c.center} · ${c.city}'),
                  if (c.reasons.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xffe4f8ef),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        c.reasons.join('\n'),
                        style: const TextStyle(color: navy),
                      ),
                    ),
                  const Divider(height: 24),
                  Wrap(
                    spacing: 14,
                    runSpacing: 6,
                    children: [
                      Text(
                        c.price == null
                            ? 'Cijena nije dostupna'
                            : 'Od ${euros(c.price!)} / h',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Text(
                        'Detalji i termini',
                        style: TextStyle(
                          color: teal,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
