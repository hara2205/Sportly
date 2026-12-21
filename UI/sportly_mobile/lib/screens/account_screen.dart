import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../models/profile.dart';
import '../layouts/brand.dart';

enum StepView {
  login('Prijava', 'Prijavi se'),
  register('Novi račun', 'Registruj se'),
  email('Zaboravljena lozinka', 'Pošalji kod'),
  reset('Postavi lozinku', 'Sačuvaj lozinku'),
  profile('Moj profil', 'Sačuvaj izmjene'),
  password('Promjena lozinke', 'Promijeni lozinku');

  const StepView(this.title, this.submit);
  final String title, submit;
}

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, this.onHome});
  final VoidCallback? onHome;
  @override
  State<AccountScreen> createState() => _AccountState();
}

class _AccountState extends State<AccountScreen> {
  late final auth = context.read<AuthProvider>();
  late StepView step = auth.profile == null ? StepView.login : StepView.profile;
  final form = GlobalKey<FormState>();
  final fields = <String, String>{};
  final visible = <String>{};
  bool busy = false;
  String? error, note;
  void go(StepView next, [String? success]) {
    FocusScope.of(context).unfocus();
    setState(() {
      step = next;
      fields.clear();
      visible.clear();
      error = null;
      note = success;
      auth.notice = null;
    });
  }

  void back() =>
      go(step == StepView.password ? StepView.profile : StepView.login);
  Future<void> guard(Future<void> Function() action) async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = note = null;
      auth.notice = null;
    });
    try {
      await action();
    } on ApiError catch (e) {
      if (mounted) setState(() => error = e.message);
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() => error = e.message ?? 'Slika se ne može otvoriti.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Podaci nisu obrađeni. Pokušajte ponovo.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    await guard(() async {
      switch (step) {
        case StepView.login:
          await auth.login(fields['username']!, fields['password']!);
        case StepView.register:
          await auth.register(fields);
          if (mounted) go(StepView.login, 'Račun je kreiran. Prijavite se.');
        case StepView.email:
          await auth.requestCode(fields['email']!);
          if (mounted) {
            go(
              StepView.reset,
              'Ako račun postoji, kod je poslan na e-mail. Vrijedi 15 minuta.',
            );
          }
        case StepView.reset:
          await auth.reset(
            fields['code']!,
            fields['password']!,
            fields['confirm']!,
          );
          if (mounted) {
            go(StepView.login, 'Lozinka je promijenjena. Prijavite se.');
          }
        case StepView.password:
          await auth.change(
            fields['old']!,
            fields['password']!,
            fields['confirm']!,
          );
        case StepView.profile:
          await auth.edit({
            'firstName': fields['firstName'],
            'lastName': fields['lastName'],
            'minPrice': price('min'),
            'maxPrice': price('max'),
          });
          if (mounted) setState(() => note = 'Profil je ažuriran.');
      }
    });
  }

  num? price(String key) =>
      num.tryParse((fields[key] ?? '').replaceAll(',', '.'));
  String? validate(String key, String raw) {
    final s = const ['password', 'confirm', 'old'].contains(key)
        ? raw
        : raw.trim();
    fields[key] = s;
    if (key == 'min' || key == 'max') {
      if (s.isEmpty) return null;
      if (!RegExp(r'^\d{1,8}([.,]\d{1,2})?$').hasMatch(s) ||
          price(key)! > 99999999) {
        return 'Unesite iznos od 0 do 99 999 999 sa najviše dvije decimale.';
      }
      if (key == 'max' && price('min') != null && price('min')! > price(key)!) {
        return 'Iznos mora biti barem jednak minimalnoj cijeni.';
      }
      return null;
    }
    if (s.isEmpty) return 'Ovo polje je obavezno.';
    switch (key) {
      case 'username':
        if (!RegExp(r'^[a-zA-Z0-9_.-]{3,60}$').hasMatch(s)) {
          return 'Unesite 3–60 znakova (A–Z, a–z, 0–9, tačka, crtica ili _).';
        }
      case 'email':
        if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(s) ||
            s.length > 254) {
          return 'Unesite adresu poput ime@domena.ba, do 254 znaka.';
        }
      case 'firstName':
      case 'lastName':
        if (s.length < 2 || s.length > 80) {
          return 'Unesite između 2 i 80 znakova.';
        }
      case 'code':
        if (!RegExp(r'^[A-Fa-f0-9]{48}$').hasMatch(s)) {
          return 'Kopirajte svih 48 znakova koda iz e-maila.';
        }
        fields[key] = s.toUpperCase();
      case 'password':
      case 'old':
        if (utf8.encode(s).length > 72) {
          return 'Lozinka može imati do 72 UTF-8 bajta.';
        }
        if (key == 'password' &&
            step != StepView.login &&
            s.trim().length < 8) {
          return 'Unesite najmanje 8 znakova.';
        }
      case 'confirm':
        if (s != fields['password']) return 'Lozinke se ne podudaraju.';
    }
    return null;
  }

  Widget field(
    String key,
    String label, {
    String? initial,
    bool secret = false,
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: TextFormField(
      key: ValueKey((step, key)),
      initialValue: initial,
      obscureText: secret && !visible.contains(key),
      keyboardType: keyboard,
      enableSuggestions: !secret,
      autocorrect: false,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: secret
            ? IconButton(
                tooltip: visible.contains(key)
                    ? 'Sakrij lozinku'
                    : 'Prikaži lozinku',
                icon: Icon(
                  visible.contains(key)
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                onPressed: () => setState(() {
                  if (!visible.add(key)) visible.remove(key);
                }),
              )
            : null,
      ),
      validator: (s) => validate(key, s ?? ''),
    ),
  );
  Future<void> photo(bool remove) async {
    if (remove) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Ukloniti fotografiju?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c),
              child: const Text('Odustani'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Ukloni'),
            ),
          ],
        ),
      );
      if (!mounted || yes != true) return;
    }
    await guard(() async {
      final bytes = remove
          ? null
          : await const MethodChannel('sportly/profile')
                .invokeMethod<Uint8List>('pick');
      if (!remove && bytes == null) return;
      await auth.updatePhoto(bytes);
      if (mounted) {
        setState(
          () => note = remove
              ? 'Fotografija je uklonjena.'
              : 'Fotografija je sačuvana.',
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = auth.profile;
    final profile = step == StepView.profile;
    final login = step == StepView.login;
    final register = step == StepView.register;
    final secondary = !profile && !login;
    final info = error ?? note ?? auth.notice;
    return PopScope(
      canPop: !secondary && !busy,
      onPopInvokedWithResult: (ok, _) {
        if (!ok && secondary && !busy) {
          back();
        } else if (!ok && profile && !busy) {
          widget.onHome?.call();
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: AbsorbPointer(
            absorbing: busy,
            child: ListView(
              children: [
                if (profile)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: BackButton(onPressed: widget.onHome),
                  ),
                const SportlyHeader(),
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Form(
                        key: form,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (secondary)
                              Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: back,
                                  icon: const Icon(Icons.arrow_back),
                                  label: const Text('Nazad'),
                                ),
                              ),
                            Text(
                              step.title,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 27,
                                color: navy,
                              ),
                            ),
                            const SizedBox(height: 18),
                            if (profile && user != null) ...[
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 32,
                                    backgroundColor: navy,
                                    backgroundImage: auth.photo == null
                                        ? null
                                        : MemoryImage(auth.photo!),
                                    child: auth.photo == null
                                        ? Text(
                                            user.first.characters.first
                                                .toUpperCase(),
                                            style: const TextStyle(
                                              color: mint,
                                              fontSize: 24,
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '@${user.username}',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(user.email),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              Wrap(
                                children: [
                                  TextButton(
                                    onPressed: () => photo(false),
                                    child: const Text('Odaberi fotografiju'),
                                  ),
                                  if (user.hasPhoto)
                                    TextButton(
                                      onPressed: () => photo(true),
                                      child: const Text('Ukloni sliku'),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 14),
                            ],
                            if (register || profile) ...[
                              field('firstName', 'Ime', initial: user?.first),
                              field('lastName', 'Prezime', initial: user?.last),
                            ],
                            if (register || step == StepView.email)
                              field(
                                'email',
                                'E-mail',
                                keyboard: TextInputType.emailAddress,
                              ),
                            if (login || register)
                              field('username', 'Korisničko ime'),
                            if (step == StepView.reset)
                              field('code', 'Kod iz e-maila'),
                            if (step == StepView.password)
                              field('old', 'Trenutna lozinka', secret: true),
                            if (!profile && step != StepView.email) ...[
                              field(
                                'password',
                                login || register ? 'Lozinka' : 'Nova lozinka',
                                secret: true,
                              ),
                              if (!login)
                                field(
                                  'confirm',
                                  'Potvrda lozinke',
                                  secret: true,
                                ),
                            ],
                            if (profile) ...[
                              const Text(
                                'Cijena po satu za preporuke',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const Padding(
                                padding: EdgeInsets.only(bottom: 16),
                                child: Text('Oba iznosa su opcionalna.'),
                              ),
                              field(
                                'min',
                                'Najniža cijena (€)',
                                initial: user?.min?.toString(),
                                keyboard: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                              ),
                              field(
                                'max',
                                'Najviša cijena (€)',
                                initial: user?.max?.toString(),
                                keyboard: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                              ),
                            ],
                            if (login)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: () => go(StepView.email),
                                  child: const Text('Zaboravili ste lozinku?'),
                                ),
                              ),
                            if (info != null)
                              Semantics(
                                liveRegion: true,
                                child: Padding(
                                  padding: const EdgeInsets.only(bottom: 14),
                                  child: Text(
                                    info,
                                    style: TextStyle(
                                      color: error == null
                                          ? teal
                                          : Theme.of(context).colorScheme.error,
                                    ),
                                  ),
                                ),
                              ),
                            FilledButton(
                              onPressed: busy ? null : submit,
                              child: busy
                                  ? const SizedBox.square(
                                      dimension: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Text(step.submit),
                            ),
                            if (login)
                              TextButton(
                                onPressed: () => go(StepView.register),
                                child: const Text('Kreiraj račun'),
                              ),
                            if (step == StepView.email)
                              TextButton(
                                onPressed: () => go(StepView.reset),
                                child: const Text('Već imam kod'),
                              ),
                            if (profile) ...[
                              TextButton(
                                onPressed: () => go(StepView.password),
                                child: const Text('Promijeni lozinku'),
                              ),
                              OutlinedButton(
                                onPressed: () => guard(auth.logout),
                                child: const Text('Odjavi se'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
