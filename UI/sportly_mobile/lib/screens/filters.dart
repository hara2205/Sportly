import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/profile.dart';
import '../providers/court_provider.dart';
import 'court_screen.dart' show heading, retry;

class Filters extends StatefulWidget {
  final Json initial;
  const Filters({required this.initial, super.key});
  @override
  State<Filters> createState() => _Filters();
}

class _Filters extends State<Filters> {
  late final api = context.read<CourtProvider>();
  late final values = {...widget.initial};
  late Future<List<Map<int, String>>> choices = load();
  Future<List<Map<int, String>>> load() =>
      Future.wait([api.options('Cities'), api.options('Sports')]);
  final form = GlobalKey<FormState>();
  Widget select(String key, String label, Map<int, String> items) =>
      DropdownButtonFormField<int>(
        initialValue: items.containsKey(values[key]) ? values[key] : 0,
        isExpanded: true,
        decoration: InputDecoration(labelText: label),
        items: [
          const DropdownMenuItem(value: 0, child: Text('Sve')),
          for (final e in items.entries)
            DropdownMenuItem(value: e.key, child: Text(e.value)),
        ],
        onChanged: (v) {
          if (v == 0) {
            values.remove(key);
          } else {
            values[key] = v;
          }
        },
      );
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      18,
      12,
      18,
      24 + MediaQuery.viewInsetsOf(context).bottom,
    ),
    child: FutureBuilder<List<Map<int, String>>>(
      future: choices,
      builder: (context, s) {
        if (s.hasError) {
          return retry(s.error, () => setState(() => choices = load()));
        }
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        return Form(
          key: form,
          child: Column(
            spacing: 14,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(child: Text('Filteri', style: heading)),
                  const CloseButton(),
                ],
              ),
              select('cityId', 'Grad', s.requireData.first),
              select('sportId', 'Sport', s.requireData.last),
              TextFormField(
                initialValue: values['maxPrice']?.toString(),
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Najviša cijena po satu (€)',
                ),
                validator: (v) {
                  final text = v!.trim().replaceAll(',', '.');
                  if (text.isEmpty) {
                    values.remove('maxPrice');
                    return null;
                  }
                  if (!RegExp(r'^\d{1,8}(\.\d{1,2})?$').hasMatch(text) ||
                      num.parse(text) > 99999999) {
                    return 'Unesi važeću cijenu.';
                  }
                  values['maxPrice'] = num.parse(text);
                  return null;
                },
              ),
              select('minRating', 'Najniža ocjena', {
                for (int i = 1; i <= 5; i++) i: '$i ★',
              }),
              FilledButton(
                onPressed: () {
                  if (form.currentState!.validate()) {
                    Navigator.pop(context, values);
                  }
                },
                child: const Text('Primijeni filtere'),
              ),
            ],
          ),
        );
      },
    ),
  );
}
