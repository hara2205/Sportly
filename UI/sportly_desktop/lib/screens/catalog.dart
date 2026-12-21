import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/api.dart';
import '../providers/venues.dart';
import '../providers/dashboard_provider.dart';
import '../models/models.dart';
import '../style.dart';
import 'venue_widgets.dart';
import 'court_media.dart';
import 'directory.dart';
import '../providers/directory.dart';

class CatalogScreen extends StatefulWidget {
  const CatalogScreen({super.key, required this.courts, this.initialCenter});
  final bool courts;
  final int? initialCenter;
  @override
  State<CatalogScreen> createState() => _CatalogState();
}

class _CatalogState extends State<CatalogScreen> {
  late final VenueProvider api;
  final query = TextEditingController();
  final photos = <int, Future<Uint8List>>{};
  List<CenterOption> options = [], centers = [];
  int? category, center;
  int page = 1, revision = 0;
  bool loading = true;
  String? error;
  SearchResult<Venue>? data;
  bool get courts => widget.courts;
  @override
  void initState() {
    super.initState();
    api = VenueProvider(context.read<AuthProvider>(), courts);
    center = widget.initialCenter;
    load();
  }

  @override
  void dispose() {
    query.dispose();
    api.dispose();
    super.dispose();
  }

  Future<void> load([int next = 1]) async {
    if (!mounted) return;
    final n = ++revision;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final result = await Future.wait<Object>([
        api.get({
          'page': '$next',
          'pageSize': '8',
          'query': query.text.trim(),
          if (category != null) (courts ? 'sportId' : 'cityId'): '$category',
          if (center != null) 'centerId': '$center',
        }),
        api.options(courts ? 'Sports' : 'Cities'),
        if (courts) api.options('Centers'),
      ]);
      if (!mounted || revision != n) return;
      final rows = result.first as SearchResult<Venue>;
      if (next > 1 && rows.items.isEmpty) {
        await load(1);
        return;
      }
      setState(() {
        data = rows;
        page = next;
        options = result[1] as List<CenterOption>;
        if (courts) centers = result[2] as List<CenterOption>;
        photos.clear();
        for (final v in rows.items) {
          if (v.photoId != null) photos[v.id] = api.image(v.id, v.photoId!);
        }
      });
    } catch (e) {
      if (mounted && revision == n) setState(() => error = problem(e));
    } finally {
      if (mounted && revision == n) setState(() => loading = false);
    }
  }

  Future<void> edit([Venue? v]) async {
    final saved = await showDialog<Venue>(
      context: context,
      barrierDismissible: false,
      builder: (_) => VenueForm(api, v, courts, options, centers, center),
    );
    if (!mounted || saved == null) return;
    inform(context, 'Podaci su sačuvani.');
    query.clear();
    category = null;
    center = null;
    await load();
    if (mounted && courts && v == null) await media(saved);
  }

  Future<void> permanentlyDelete(Venue v) async {
    if (!await confirm(
          context,
          'Trajno obrisati teren?',
          'Teren „${v.name}“ u centru „${v.center}“ bit će trajno uklonjen. Brisanje se ne može poništiti.',
          'Trajno obriši',
        ) ||
        !mounted) {
      return;
    }
    setState(() => loading = true);
    try {
      await api.change('Courts/${v.id}/permanent', remove: true);
      if (mounted) inform(context, 'Teren je trajno obrisan.');
    } catch (e) {
      if (mounted) inform(context, problem(e));
    } finally {
      if (mounted) await load(page);
    }
  }

  Future<void> media(Venue v) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CourtMedia(api, v),
    );
    if (mounted) await load(page);
  }

  @override
  Widget build(BuildContext context) {
    final nav = context.read<DashboardProvider>();
    final ready = options.isNotEmpty && (!courts || centers.isNotEmpty);
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 10,
          children: [
            Text(
              courts ? 'Sportski tereni' : 'Sportski centri',
              style: headline,
            ),
            FilledButton.icon(
              onPressed: ready && !loading ? () => edit() : null,
              icon: const Icon(Icons.add),
              label: Text(courts ? 'Novi teren' : 'Novi centar'),
            ),
          ],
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
                width: 235,
                child: TextField(
                  controller: query,
                  maxLength: 100,
                  onSubmitted: (_) => load(),
                  decoration: InputDecoration(
                    isDense: true,
                    counterText: '',
                    labelText: 'Naziv',
                    suffixIcon: IconButton(
                      tooltip: 'Pretraži',
                      onPressed: () => load(),
                      icon: const Icon(Icons.search),
                    ),
                  ),
                ),
              ),
              if (courts)
                SizedBox(
                  width: 190,
                  child: Choice('Centar', centers, center, (v) {
                    center = v;
                    load();
                  }, optional: true),
                ),
              SizedBox(
                width: 175,
                child: Choice(courts ? 'Sport' : 'Grad', options, category, (
                  v,
                ) {
                  category = v;
                  load();
                }, optional: true),
              ),
              TextButton(
                onPressed: () {
                  query.clear();
                  center = category = null;
                  load();
                },
                child: const Text('Poništi filtere'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        if (loading)
          const LinearProgressIndicator()
        else if (error != null)
          ListTile(
            title: Text(error!, style: const TextStyle(color: red)),
            trailing: TextButton(
              onPressed: () => load(page),
              child: const Text('Pokušaj ponovo'),
            ),
          )
        else ...[
          if (!ready)
            Text(
              courts
                  ? 'Prije unosa dodajte centar i sport.'
                  : 'Prije unosa potrebno je dodati grad.',
              style: sub,
            ),
          if (data!.items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(28),
              child: Text('Nema rezultata za odabrane filtere.', style: sub),
            ),
          for (final v in data!.items)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: panel(),
              padding: const EdgeInsets.all(15),
              child: Row(
                children: [
                  if (courts)
                    Cover(photos[v.id])
                  else
                    Container(
                      decoration: panel(color: canvas),
                      padding: const EdgeInsets.all(14),
                      child: const Icon(Icons.apartment, color: teal),
                    ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(v.name, style: section),
                        const SizedBox(height: 5),
                        Text(
                          courts
                              ? '${v.center}  •  ${v.sport}  •  ${v.price == null ? "Bez cijene" : "od ${v.price!.toStringAsFixed(2)} €/h"}'
                              : '${v.city}  •  ${v.details}',
                          style: sub,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          v.active ? 'Aktivan' : 'Neaktivan',
                          style: TextStyle(
                            color: v.active ? teal : muted,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (courts)
                    Tooltip(
                      message: v.active
                          ? 'Prvo deaktivirajte teren.'
                          : v.photoId != null
                          ? 'Prvo uklonite fotografije.'
                          : 'Trajno obriši teren',
                      child: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        color: red,
                        onPressed: v.active || v.photoId != null
                            ? null
                            : () => permanentlyDelete(v),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Uredi',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => edit(v),
                  ),
                  if (courts)
                    IconButton(
                      tooltip: 'Slike i sadržaji',
                      icon: const Icon(Icons.collections_outlined),
                      onPressed: () => media(v),
                    ),
                  IconButton(
                    tooltip: courts ? 'Otvori termine' : 'Otvori terene',
                    icon: Icon(
                      courts
                          ? Icons.calendar_month_outlined
                          : Icons.sports_soccer,
                      color: teal,
                    ),
                    onPressed: () => nav.navigate(
                      courts ? Area.slots : Area.courts,
                      id: v.id,
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              Expanded(child: Text('Ukupno: ${data!.total}', style: sub)),
              IconButton(
                tooltip: 'Prethodna stranica',
                onPressed: page > 1 ? () => load(page - 1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              Text('$page'),
              IconButton(
                tooltip: 'Sljedeća stranica',
                onPressed: page * 8 < data!.total ? () => load(page + 1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class VenueForm extends StatefulWidget {
  const VenueForm(
    this.api,
    this.item,
    this.court,
    this.options,
    this.centers,
    this.initialCenter, {
    super.key,
  });
  final VenueProvider api;
  final Venue? item;
  final bool court;
  final List<CenterOption> options, centers;
  final int? initialCenter;
  @override
  State<VenueForm> createState() => _VenueFormState();
}

class _VenueFormState extends State<VenueForm> {
  final form = GlobalKey<FormState>();
  late final choices = [...widget.options];
  Future<void> addCategory() async {
    final added = await addLookup(
      context,
      widget.api.auth,
      widget.court ? DirectoryKind.sports : DirectoryKind.cities,
    );
    if (!mounted || added == null) return;
    setState(() {
      choices.insert(0, CenterOption(added));
      category = choices.first.id;
    });
  }

  late int? category = widget.court
      ? widget.item?.sportId
      : widget.item?.cityId;
  late int? center = widget.item?.centerId ?? widget.initialCenter;
  late bool active = widget.item?.active ?? !widget.court;
  String name = '', details = '';
  bool busy = false;
  String? error;
  Future<void> save() async {
    if (!form.currentState!.validate()) return;
    form.currentState!.save();
    if (widget.item?.active == true && !active) {
      if (!await confirm(
            context,
            'Deaktivirati zapis?',
            'Korisnici više neće moći rezervisati termine za ovaj zapis.',
            'Deaktiviraj',
          ) ||
          !mounted) {
        return;
      }
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.save(widget.item?.id, {
        'name': name,
        'active': active,
        if (widget.court) ...{
          'description': details,
          'centerId': center,
          'sportId': category,
        } else ...{
          'address': details,
          'cityId': category,
        },
      });
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = problem(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final court = widget.court;
    final v = widget.item;
    final canActivate = !court || v?.photoId != null;
    return AlertDialog(
      scrollable: true,
      title: FormHeading(
        v == null
            ? (court ? 'Novi teren' : 'Novi centar')
            : (court ? 'Uredi teren' : 'Uredi centar'),
        busy: busy,
      ),
      content: SizedBox(
        width: 460,
        child: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 14,
            children: [
              TextFormField(
                initialValue: v?.name,
                decoration: const InputDecoration(labelText: 'Naziv'),
                maxLength: court ? 120 : 150,
                onSaved: (s) => name = s!.trim(),
                validator: (s) =>
                    s!.trim().length < 2 ? 'Unesite najmanje dva znaka.' : null,
              ),
              if (court)
                Choice('Centar', widget.centers, center, (id) => center = id),
              Row(
                children: [
                  Expanded(
                    child: Choice(
                      court ? 'Sport' : 'Grad',
                      choices,
                      category,
                      (id) => category = id,
                    ),
                  ),
                  IconButton(
                    tooltip: court ? 'Dodaj sport' : 'Dodaj grad',
                    onPressed: busy ? null : addCategory,
                    icon: const Icon(Icons.add_circle_outline),
                  ),
                ],
              ),
              TextFormField(
                initialValue: v?.details,
                decoration: InputDecoration(
                  labelText: court ? 'Opis' : 'Adresa',
                ),
                maxLength: court ? 2000 : 200,
                maxLines: court ? 3 : 1,
                validator: (s) => s!.trim().length < (court ? 1 : 3)
                    ? (court
                          ? 'Unesite opis.'
                          : 'Unesite adresu od najmanje tri znaka.')
                    : null,
                onSaved: (s) => details = s!.trim(),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Aktivan'),
                value: active,
                onChanged: canActivate
                    ? (b) => setState(() => active = b)
                    : null,
                subtitle: canActivate
                    ? null
                    : const Text(
                        'Prvo sačuvajte teren i dodajte glavnu sliku. Zatim ga aktivirajte kroz Uredi.',
                      ),
              ),
              if (error != null)
                Text(error!, style: const TextStyle(color: red)),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: busy ? null : () => Navigator.pop(context),
          child: const Text('Odustani'),
        ),
        FilledButton(
          onPressed: busy ? null : save,
          child: const Text('Sačuvaj'),
        ),
      ],
    );
  }
}
