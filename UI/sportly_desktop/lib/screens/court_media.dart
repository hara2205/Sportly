import 'dart:io';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/models.dart';
import '../providers/api.dart';
import '../providers/venues.dart';
import '../style.dart';
import 'venue_widgets.dart';

class CourtMedia extends StatefulWidget {
  const CourtMedia(this.api, this.court, {super.key});
  final VenueProvider api;
  final Venue court;
  @override
  State<CourtMedia> createState() => _CourtMediaState();
}

class _CourtMediaState extends State<CourtMedia> {
  String get root => 'Courts/${widget.court.id}';
  List<Json> photos = [];
  List<CenterOption> amenities = [];
  final selected = <int>{};
  final previews = <int, Future<Uint8List>>{};
  bool busy = true, ready = false, dirty = false;
  String? error;
  @override
  void initState() {
    super.initState();
    run(load);
  }

  Future<void> load() async {
    final (choices, current, _) = await (
      widget.api.options('Amenities'),
      widget.api.options('$root/amenities'),
      reload(),
    ).wait;
    amenities = choices;
    selected.addAll(current.map((a) => a.id));
    ready = true;
  }

  Future<void> reload() async {
    photos = await widget.api.list('$root/photos');
    previews.clear();
    for (final p in photos) {
      previews[p['id']] = widget.api.image(widget.court.id, p['id']);
    }
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => error = problem(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> choose() async {
    final path = await const MethodChannel(
      'sportly/images',
    ).invokeMethod<String>('select');
    if (path == null) return;
    final file = File(path);
    if (await file.length() > 5 * 1024 * 1024) {
      throw const ApiError('Slika može imati najviše 5 MB.');
    }
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty) throw const ApiError('Odaberite JPEG ili PNG sliku.');
    if (!mounted) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const FormHeading('Pregled slike'),
        content: SizedBox(
          width: 340,
          height: 180,
          child: Image.memory(
            bytes,
            fit: BoxFit.contain,
            errorBuilder: (_, _, _) => const Text('Slika nije ispravna.'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('Odustani'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Dodaj sliku'),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await widget.api.upload(
      widget.court.id,
      bytes,
      path.toLowerCase().endsWith('.png') ? 'png' : 'jpeg',
    );
    await reload();
  }

  Future<void> close() async {
    if (dirty &&
        !await confirm(
          context,
          'Odbaciti izmjene?',
          'Odabrani sadržaji neće biti sačuvani.',
          'Odbaci',
        )) {
      return;
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Row(
      children: [
        Expanded(child: Text(widget.court.name, style: section)),
        if (!busy) CloseButton(onPressed: close),
      ],
    ),
    content: SizedBox(
      width: 620,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          if (busy) const LinearProgressIndicator(),
          if (error != null) Text(error!, style: const TextStyle(color: red)),
          if (!ready && !busy)
            TextButton(
              onPressed: () => run(load),
              child: const Text('Pokušaj ponovo'),
            ),
          if (ready) ...[
            Row(
              children: [
                const Expanded(child: Text('Galerija', style: section)),
                OutlinedButton.icon(
                  onPressed: busy ? null : () => run(choose),
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: const Text('Dodaj sliku'),
                ),
              ],
            ),
            const Text(
              'JPEG ili PNG do 5 MB. Izmjene galerije se odmah čuvaju.',
              style: sub,
            ),
            if (photos.isEmpty) const Text('Prva slika postaje glavna.'),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final p in photos)
                  SizedBox(
                    width: 150,
                    child: Column(
                      children: [
                        Cover(previews[p['id']], width: 150, height: 90),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            IconButton(
                              tooltip: p['isPrimary']
                                  ? 'Glavna slika'
                                  : 'Postavi glavnu sliku',
                              icon: Icon(
                                p['isPrimary']
                                    ? Icons.star
                                    : Icons.star_outline,
                                color: teal,
                              ),
                              onPressed: busy || p['isPrimary']
                                  ? null
                                  : () => run(() async {
                                      await widget.api.change(
                                        '$root/photos/${p["id"]}/primary',
                                      );
                                      await reload();
                                    }),
                            ),
                            IconButton(
                              tooltip: 'Obriši sliku',
                              icon: const Icon(Icons.delete_outline),
                              onPressed: busy
                                  ? null
                                  : () => run(() async {
                                      if (await confirm(
                                        context,
                                        'Obrisati sliku?',
                                        'Ova radnja se ne može poništiti.',
                                        'Obriši',
                                      )) {
                                        await widget.api.change(
                                          '$root/photos/${p["id"]}',
                                          remove: true,
                                        );
                                        await reload();
                                      }
                                    }),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const Divider(),
            const Text('Sadržaji terena', style: section),
            Wrap(
              spacing: 8,
              children: [
                for (final a in amenities)
                  FilterChip(
                    label: Text(a.name),
                    selected: selected.contains(a.id),
                    onSelected: busy
                        ? null
                        : (b) => setState(() {
                            dirty = true;
                            if (b) {
                              selected.add(a.id);
                            } else {
                              selected.remove(a.id);
                            }
                          }),
                  ),
              ],
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: busy ? null : close, child: const Text('Zatvori')),
      FilledButton(
        onPressed: !dirty || busy
            ? null
            : () => run(() async {
                await widget.api.change(
                  '$root/amenities',
                  body: {'amenityIds': selected.toList()},
                );
                if (context.mounted) {
                  inform(context, 'Sadržaji su sačuvani.');
                  Navigator.pop(context);
                }
              }),
        child: const Text('Sačuvaj sadržaje'),
      ),
    ],
  );
}
