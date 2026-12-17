import 'dart:convert';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../models/models.dart';
import '../providers/api.dart';
import '../style.dart';

String problem(Object e) => e is ApiError
    ? e.message
    : 'Zahtjev nije uspio. Provjerite podatke i vezu sa serverom.';
void inform(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String text,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Odustani'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

class Choice extends StatelessWidget {
  const Choice(
    this.label,
    this.choices,
    this.id,
    this.onChanged, {
    this.optional = false,
    super.key,
  });
  final String label;
  final List<CenterOption> choices;
  final int? id;
  final bool optional;
  final ValueChanged<int?> onChanged;
  @override
  Widget build(BuildContext context) => DropdownButtonFormField<int>(
    key: ValueKey((label, id)),
    isExpanded: true,
    initialValue: choices.any((c) => c.id == id)
        ? id
        : optional
        ? 0
        : null,
    decoration: InputDecoration(labelText: label, isDense: true),
    items: [
      if (optional) const DropdownMenuItem(value: 0, child: Text('Sve')),
      for (final o in choices)
        DropdownMenuItem(
          value: o.id,
          child: Text(o.name, overflow: TextOverflow.ellipsis),
        ),
    ],
    validator: (v) => v == null && !optional ? 'Odaberite vrijednost.' : null,
    onChanged: (v) => onChanged(v == 0 ? null : v),
  );
}

class Cover extends StatelessWidget {
  const Cover(this.future, {super.key, this.width = 110, this.height = 74});
  final Future<Uint8List>? future;
  final double width, height;
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(10),
    child: Container(
      width: width,
      height: height,
      color: canvas,
      child: FutureBuilder(
        future: future,
        builder: (context, s) {
          final bytes = s.data;
          if (bytes == null || bytes.isEmpty) {
            return const Icon(Icons.sports_tennis, color: muted);
          }
          if (bytes.first == 60) {
            return SvgPicture.string(utf8.decode(bytes), fit: BoxFit.cover);
          }
          return Image.memory(
            bytes,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
          );
        },
      ),
    ),
  );
}

class FormHeading extends StatelessWidget {
  const FormHeading(this.title, {super.key, this.busy = false});
  final String title;
  final bool busy;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(title, style: section)),
      if (!busy) const CloseButton(),
    ],
  );
}
