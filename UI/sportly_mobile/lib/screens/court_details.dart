import '../layouts/court_image.dart';

import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../layouts/brand.dart';
import '../models/court.dart';
import '../models/details.dart';
import '../providers/court_provider.dart';
import '../providers/auth_provider.dart';
import 'court_screen.dart' show retry, heading;
import 'availability.dart';

class CourtDetails extends StatelessWidget {
  const CourtDetails({super.key, required this.court});
  final Court court;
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
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(court.name),
          backgroundColor: navy,
          foregroundColor: Colors.white,
          bottom: const TabBar(
            labelColor: mint,
            unselectedLabelColor: Colors.white,
            indicatorColor: mint,
            labelPadding: EdgeInsets.zero,
            tabs: [
              Tab(text: 'Detalji'),
              Tab(text: 'Termini'),
              Tab(text: 'Recenzije'),
            ],
          ),
        ),
        body: SafeArea(
          child: TabBarView(
            children: [
              Overview(court: court),
              Availability(court: court),
              Reviews(court: court),
            ],
          ),
        ),
      ),
    );
  }
}

class Overview extends StatefulWidget {
  const Overview({super.key, required this.court});
  final Court court;
  @override
  State<Overview> createState() => _Overview();
}

class _Overview extends State<Overview> {
  late final api = context.read<CourtProvider>();
  late Future<CourtInfo> info = api.info(widget.court.id);
  final images = <int, Future<Uint8List>>{};
  int index = 0;
  Widget gallery(List<int> photos) {
    if (photos.isEmpty) {
      return const ColoredBox(
        color: navy,
        child: Center(child: Icon(Icons.sports_tennis, color: mint, size: 52)),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: photos.length,
          onPageChanged: (i) => setState(() => index = i),
          itemBuilder: (context, i) {
            final id = photos[i];
            return FutureBuilder<Uint8List>(
              future: images.putIfAbsent(
                id,
                () => api.galleryPhoto(widget.court.id, id),
              ),
              builder: (_, s) {
                if (s.hasError) {
                  return retry(
                    s.error,
                    () => setState(() => images.remove(id)),
                  );
                }
                if (!s.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                return InteractiveViewer(
                  child: courtImage(
                    s.requireData,
                    fit: BoxFit.contain,
                    semanticLabel: '${widget.court.name}, fotografija ${i + 1}',
                    errorBuilder: (_, _, _) =>
                        const Center(child: Text('Fotografija nije čitljiva.')),
                  ),
                );
              },
            );
          },
        ),
        Positioned(
          right: 12,
          bottom: 10,
          child: Chip(label: Text('${index + 1} / ${photos.length}')),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.court;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          '${c.sport} · ${c.city}',
          style: const TextStyle(color: teal, fontWeight: FontWeight.bold),
        ),
        Text(c.center, style: heading),
        const SizedBox(height: 10),
        FutureBuilder<CourtInfo>(
          future: info,
          builder: (_, s) {
            if (s.hasError) {
              return retry(
                s.error,
                () => setState(() => info = api.info(c.id)),
              );
            }
            if (!s.hasData) {
              return const LinearProgressIndicator();
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    height: MediaQuery.sizeOf(context).height * .26,
                    child: gallery(s.requireData.photos),
                  ),
                ),
                const SizedBox(height: 12),
                if (s.requireData.amenities.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final item in s.requireData.amenities)
                        Chip(label: Text(item)),
                    ],
                  )
                else
                  const Text('Nisu navedeni dodatni sadržaji.'),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        Text(c.description.isEmpty ? 'Opis nije dostupan.' : c.description),
        const Divider(height: 28),
        Wrap(
          spacing: 12,
          children: [
            if (c.price != null)
              Text(
                'Od ${euros(c.price!)} / h',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            Text(
              c.rating == null
                  ? 'Bez ocjena'
                  : 'Ocjena ${c.rating!.toStringAsFixed(1)} / 5',
            ),
          ],
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => DefaultTabController.of(context).animateTo(1),
          icon: const Icon(Icons.calendar_month),
          label: const Text('Termini i cjenovnik'),
        ),
      ],
    );
  }
}

class Reviews extends StatefulWidget {
  const Reviews({super.key, required this.court});
  final Court court;
  @override
  State<Reviews> createState() => _Reviews();
}

class _Reviews extends State<Reviews> {
  int page = 1;
  late final api = context.read<CourtProvider>();
  late Future<ReviewPage> data = api.reviews(widget.court.id, page);
  void load(int p) => setState(() {
    page = p;
    data = api.reviews(widget.court.id, page);
  });
  @override
  Widget build(BuildContext context) => FutureBuilder<ReviewPage>(
    future: data,
    builder: (_, s) {
      if (s.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (s.hasError) {
        return retry(s.error, () => load(page));
      }
      final result = s.requireData;
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Recenzije (${result.total})', style: heading),
          if (result.items.isEmpty)
            const Text('Još nema recenzija za ovaj teren.'),
          for (final r in result.items)
            Card(
              color: Colors.white,
              child: ListTile(
                title: Text(r.name),
                subtitle: Text(
                  '${r.created.day}. ${r.created.month}. ${r.created.year}.${r.body.isEmpty ? '' : '\n${r.body}'}',
                ),
                trailing: Text(
                  '${r.rating} / 5',
                  style: const TextStyle(
                    color: teal,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          if (result.total > 5)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  tooltip: 'Prethodne recenzije',
                  onPressed: page > 1 ? () => load(page - 1) : null,
                  icon: const Icon(Icons.chevron_left),
                ),
                Text('Stranica $page'),
                IconButton(
                  tooltip: 'Sljedeće recenzije',
                  onPressed: page * 5 < result.total
                      ? () => load(page + 1)
                      : null,
                  icon: const Icon(Icons.chevron_right),
                ),
              ],
            ),
        ],
      );
    },
  );
}
