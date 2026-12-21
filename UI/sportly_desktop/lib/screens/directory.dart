import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../providers/api.dart';
import '../providers/directory.dart';
import '../providers/venues.dart';
import '../style.dart';
import 'venue_widgets.dart';

class DirectoryScreen extends StatefulWidget {
  const DirectoryScreen({required this.users, super.key});
  final bool users;
  @override
  State<DirectoryScreen> createState() => _DirectoryState();
}

class _DirectoryState extends State<DirectoryScreen> {
  late final auth = context.read<AuthProvider>();
  late DirectoryKind kind = widget.users
      ? DirectoryKind.users
      : DirectoryKind.cities;
  late DirectoryProvider api = DirectoryProvider(auth, kind);
  final query = TextEditingController();
  int page = 1, revision = 0;
  int? role, status;
  List<CenterOption> roles = [];
  SearchResult<Json>? result;
  String? error;
  bool busy = false;
  final photos = <int, Future<Uint8List>>{};
  List<CenterOption> get assignable =>
      roles.where((r) => UserRoles.supported.contains(r.name)).toList();
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    api.dispose();
    query.dispose();
    super.dispose();
  }

  Future<void> load([int target = 1]) async {
    final ticket = ++revision;
    setState(() {
      page = target;
      error = null;
      result = null;
    });
    try {
      if (widget.users && roles.isEmpty) {
        final source = VenueProvider(auth, false);
        try {
          roles = await source.options('Roles');
        } finally {
          source.dispose();
        }
        if (!mounted || ticket != revision) return;
      }
      final data = await api.get({
        'page': '$target',
        'pageSize': '10',
        if (query.text.trim().isNotEmpty) 'query': query.text.trim(),
        if (role != null) 'roleId': '$role',
        if (status != null) 'active': '${status == 1}',
      });
      if (!mounted || ticket != revision) return;
      if (target > 1 && data.items.isEmpty) {
        await load((data.total / 10).ceil().clamp(1, target - 1));
        return;
      }
      photos.clear();
      setState(() => result = data);
    } catch (e) {
      if (mounted && ticket == revision) setState(() => error = problem(e));
    }
  }

  Future<void> edit([Json? row]) async {
    final saved = await showDialog<Json>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _Editor(api, assignable, row),
    );
    if (mounted && saved != null) {
      inform(
        context,
        row == null ? 'Novi zapis je dodan.' : 'Promjene su sačuvane.',
      );
      if (row == null) {
        query.clear();
        role = status = null;
      }
      load(row == null ? 1 : page);
    }
  }

  Future<void> remove(Json row) async {
    final action = widget.users ? 'Deaktiviraj' : 'Obriši';
    final selected = kind;
    if (!await confirm(
          context,
          '$action zapis',
          '$action „${row['username'] ?? row['name']}“?',
          action,
        ) ||
        !mounted ||
        kind != selected) {
      return;
    }
    setState(() => busy = true);
    try {
      await api.remove(row['id']);
      if (mounted) {
        inform(
          context,
          widget.users ? 'Račun je deaktiviran.' : 'Zapis je obrisan.',
        );
        load(page);
      }
    } catch (e) {
      if (mounted) inform(context, problem(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget tile(Json row) {
    final user = widget.users;
    final own = user && auth.userId == row['id'];
    final locked = own || kind.protectedRole(row);
    final active = row['active'] == true;
    final fixed = kind.coded && row['id'] <= kind.fixedCount;
    final roleName = roles
        .where((r) => r.id == row['roleId'])
        .firstOrNull
        ?.name;
    return ListTile(
      leading: user && row['hasPhoto'] == true
          ? ClipOval(
              child: Cover(
                photos.putIfAbsent(
                  row['id'],
                  () => auth.imageBytes("Users/${row['id']}/thumbnail"),
                ),
                width: 40,
                height: 40,
              ),
            )
          : CircleAvatar(
              backgroundColor: canvas,
              child: Icon(
                user ? Icons.person_outline : Icons.label_outline,
                color: teal,
              ),
            ),
      title: Text(
        user
            ? '${row['firstName']} ${row['lastName']}  ·  @${row['username']}'
            : row['name'],
        style: const TextStyle(fontWeight: FontWeight.w600),
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: user
          ? Text(
              '${row['email']}  ·  ${roleName ?? '—'}  ·  ${active ? 'Aktivan' : 'Neaktivan'}',
              overflow: TextOverflow.ellipsis,
            )
          : kind == DirectoryKind.roles && !locked
          ? const Text('Dodatna uloga bez prava pristupa')
          : kind.coded
          ? Text(fixed ? row['code'] : "${row['code']} · Izvan poslovnog toka")
          : null,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (locked || fixed)
            Text(own ? 'Vaš račun' : 'Sistemski', style: sub),
          if (!locked)
            IconButton(
              tooltip: 'Uredi',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => edit(row),
            ),
          if (!locked && !fixed && (!user || active))
            IconButton(
              tooltip: user ? 'Deaktiviraj' : 'Obriši',
              icon: Icon(
                user ? Icons.person_off_outlined : Icons.delete_outline,
                color: red,
              ),
              onPressed: () => remove(row),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = result;
    return AbsorbPointer(
      absorbing: busy,
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.users ? 'Korisnici' : 'Šifarnici',
                    style: headline,
                  ),
                ),
                IconButton(
                  tooltip: 'Osvježi',
                  onPressed: () => load(page),
                  icon: const Icon(Icons.refresh),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed:
                      data == null || (widget.users && assignable.isEmpty)
                      ? null
                      : () => edit(),
                  icon: const Icon(Icons.add),
                  label: Text(widget.users ? 'Novi korisnik' : 'Novi zapis'),
                ),
              ],
            ),
            if (widget.users && data != null && assignable.isEmpty)
              const Text(
                'Za unos korisnika potrebna je uloga Admin ili Client.',
                style: sub,
              ),
            if (kind.coded || kind == DirectoryKind.roles)
              const Text(
                'Dodatni zapisi ne mijenjaju prava pristupa, dozvoljene statuse ni načine plaćanja. Sistemski zapisi su zaštićeni od brisanja.',
                style: sub,
              ),
            const SizedBox(height: 20),
            Row(
              children: [
                if (!widget.users) ...[
                  Expanded(
                    child: DropdownButtonFormField<DirectoryKind>(
                      initialValue: kind,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Šifarnik'),
                      items: [
                        for (final k in DirectoryKind.values.skip(1))
                          DropdownMenuItem(
                            value: k,
                            child: Text(
                              k.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        api.dispose();
                        kind = value;
                        api = DirectoryProvider(auth, kind);
                        query.clear();
                        load();
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: query,
                    maxLength: 100,
                    decoration: InputDecoration(
                      counterText: '',
                      labelText: widget.users
                          ? 'Ime, korisničko ime ili e-mail'
                          : 'Naziv',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: IconButton(
                        tooltip: 'Očisti',
                        onPressed: () {
                          query.clear();
                          load();
                        },
                        icon: const Icon(Icons.clear),
                      ),
                    ),
                    onSubmitted: (_) => load(),
                  ),
                ),
                if (widget.users) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: Choice('Uloga', roles, role, (v) {
                      role = v;
                      load();
                    }, optional: true),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Choice(
                      'Status',
                      [
                        CenterOption({'id': 1, 'name': 'Aktivan'}),
                        CenterOption({'id': 2, 'name': 'Neaktivan'}),
                      ],
                      status,
                      (v) {
                        status = v;
                        load();
                      },
                      optional: true,
                    ),
                  ),
                ],
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: () => load(),
                  child: const Text('Traži'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Container(
                decoration: panel(),
                child: error != null
                    ? Center(
                        child: Text(error!, style: const TextStyle(color: red)),
                      )
                    : data == null
                    ? const Center(child: CircularProgressIndicator())
                    : data.items.isEmpty
                    ? const Center(
                        child: Text('Nema zapisa za odabrane kriterije.'),
                      )
                    : ListView.separated(
                        key: ValueKey((kind, page)),
                        itemCount: data.items.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) => tile(data.items[i]),
                      ),
              ),
            ),
            if (data != null)
              Row(
                children: [
                  Text('Ukupno ${data.total}', style: sub),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Prethodna',
                    onPressed: page > 1 ? () => load(page - 1) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text(
                    '$page / ${data.total == 0 ? 1 : (data.total / 10).ceil()}',
                  ),
                  IconButton(
                    tooltip: 'Sljedeća',
                    onPressed: page * 10 < data.total
                        ? () => load(page + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

Future<Json?> addLookup(
  BuildContext context,
  AuthProvider auth,
  DirectoryKind kind,
) async {
  final api = DirectoryProvider(auth, kind);
  try {
    return await showDialog<Json>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _Editor(api, const [], null),
    );
  } finally {
    api.dispose();
  }
}

class _Editor extends StatefulWidget {
  const _Editor(this.api, this.roles, this.row);
  final DirectoryProvider api;
  final List<CenterOption> roles;
  final Json? row;
  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final form = GlobalKey<FormState>();
  final fields = <String, String>{};
  late final kind = widget.api.kind;
  late final row = widget.row;
  late int? role = row?['roleId'];
  late bool active = row?['active'] ?? true;
  bool busy = false;
  String? error;
  bool get user => kind == DirectoryKind.users;
  Widget field(
    String key,
    String label, {
    bool secret = false,
    int limit = 80,
    String? Function(String)? check,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      initialValue: row?[key],
      obscureText: secret,
      autocorrect: false,
      enableSuggestions: !secret,
      decoration: InputDecoration(labelText: label, errorMaxLines: 3),
      validator: (value) {
        final text = secret ? value! : value!.trim();
        fields[key] = text;
        if (check != null) return check(text);
        return text.length < 2 || text.length > limit
            ? 'Unesite između 2 i $limit znakova.'
            : null;
      },
    ),
  );
  Future<void> save() async {
    if (busy || !form.currentState!.validate()) return;
    final pass = fields['password'];
    final Json body = user
        ? {
            for (final k in ['firstName', 'lastName', 'email']) k: fields[k],
            'roleId': role,
            if (row == null) ...{
              'username': fields['username'],
              'password': pass,
            } else ...{
              'active': active,
              'minPrice': row!['minPrice'],
              'maxPrice': row!['maxPrice'],
              if (pass!.isNotEmpty) ...{
                'newPassword': pass,
                'confirmPassword': fields['confirm'],
              },
            },
          }
        : {
            'name': fields['name'],
            if (kind.coded && row == null) 'code': fields['code'],
          };
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.save(row?['id'], body);
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      if (mounted) {
        setState(() {
          error = problem(e);
          busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final limit = switch (kind) {
      DirectoryKind.cities => 100,
      DirectoryKind.roles => 50,
      DirectoryKind.sports || DirectoryKind.amenities => 80,
      _ => 60,
    };
    return PopScope(
      canPop: !busy,
      child: AlertDialog(
        title: Text(
          user
              ? (row == null ? 'Novi korisnik' : 'Uredi @${row!['username']}')
              : '${kind.label} · ${row == null ? 'Novi zapis' : 'Izmjena'}',
        ),
        content: SizedBox(
          width: 470,
          child: Form(
            key: form,
            child: SingleChildScrollView(
              child: AbsorbPointer(
                absorbing: busy,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 8),
                    if (user) ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: field('firstName', 'Ime')),
                          const SizedBox(width: 12),
                          Expanded(child: field('lastName', 'Prezime')),
                        ],
                      ),
                      if (row == null)
                        field(
                          'username',
                          'Korisničko ime',
                          check: (s) =>
                              RegExp(r'^[A-Za-z0-9_.-]{3,60}$').hasMatch(s)
                              ? null
                              : 'Unesite 3–60 znakova (A–Z, a–z, 0–9, _, . ili -).',
                        ),
                      field(
                        'email',
                        'E-mail',
                        check: (s) =>
                            s.length <= 254 &&
                                RegExp(r'^[^@\s]+@[^@\s]+$').hasMatch(s)
                            ? null
                            : 'Unesite e-mail oblika ime@domena.ba do 254 znaka.',
                      ),
                      Choice('Uloga', widget.roles, role, (v) => role = v),
                      const SizedBox(height: 16),
                      field(
                        'password',
                        row == null ? 'Lozinka' : 'Nova lozinka (opcionalno)',
                        secret: true,
                        check: (s) =>
                            row != null && s.isEmpty ||
                                s.trim().length >= 8 &&
                                    utf8.encode(s).length <= 72
                            ? null
                            : 'Najmanje 8 znakova i najviše 72 UTF-8 bajta.',
                      ),
                      field(
                        'confirm',
                        'Potvrda lozinke',
                        secret: true,
                        check: (s) => fields['password'] == s
                            ? null
                            : 'Lozinke se moraju podudarati.',
                      ),
                      if (row != null)
                        SwitchListTile(
                          value: active,
                          onChanged: (v) => setState(() => active = v),
                          title: const Text('Aktivan račun'),
                        ),
                    ] else ...[
                      field('name', 'Naziv', limit: limit),
                      if (kind.coded && row == null)
                        field(
                          'code',
                          'Kod',
                          check: (s) =>
                              RegExp(
                                r'^[A-Za-z][A-Za-z0-9_]{1,23}$',
                              ).hasMatch(s)
                              ? null
                              : 'Unesite 2–24 znaka (A–Z, a–z, 0–9 ili _). Prvi znak mora biti slovo.',
                        ),
                      if (kind.coded && row != null)
                        Text('Trajni kod  ·  ${row!['code']}', style: sub),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        actions: [
          if (error != null)
            SizedBox(
              width: 470,
              child: Text(error!, style: const TextStyle(color: red)),
            ),
          TextButton(
            onPressed: busy ? null : () => Navigator.pop(context),
            child: const Text('Odustani'),
          ),
          FilledButton(
            onPressed: busy ? null : save,
            child: Text(busy ? 'Spremanje…' : 'Sačuvaj'),
          ),
        ],
      ),
    );
  }
}
