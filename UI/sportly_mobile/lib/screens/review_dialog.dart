import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/booking.dart';
import '../models/profile.dart';
import '../providers/booking_provider.dart';

class ReviewDialog extends StatefulWidget {
  const ReviewDialog(this.booking, {super.key});
  final Booking booking;
  @override
  State<ReviewDialog> createState() => _ReviewState();
}

class _ReviewState extends State<ReviewDialog> {
  int rating = 0;
  String body = '';
  bool saving = false;
  String? error;
  Future<void> save() async {
    if (saving || rating == 0) return;
    setState(() {
      saving = true;
      error = null;
    });
    try {
      await context.read<BookingProvider>().review(
        widget.booking.id,
        rating,
        body.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() {
          saving = false;
          error = e is ApiError ? e.message : 'Provjerite status recenzije.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: AlertDialog(
      scrollable: true,
      title: Text(widget.booking.court),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(rating == 0 ? 'Odaberite ocjenu' : 'Ocjena $rating od 5'),
          FittedBox(
            child: Row(
              children: [
                for (int i = 1; i <= 5; i++)
                  IconButton(
                    tooltip: 'Ocjena $i',
                    onPressed: saving ? null : () => setState(() => rating = i),
                    icon: Icon(
                      i <= rating ? Icons.star : Icons.star_border,
                      color: Colors.amber.shade800,
                    ),
                  ),
              ],
            ),
          ),
          TextField(
            decoration: const InputDecoration(
              labelText: 'Komentar (opcionalno)',
            ),
            enabled: !saving,
            maxLines: 3,
            maxLength: 1500,
            onChanged: (v) => body = v,
          ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context),
          child: const Text('Odustani'),
        ),
        FilledButton(
          onPressed: saving || rating == 0 ? null : save,
          child: Text(saving ? 'Slanje…' : 'Objavi recenziju'),
        ),
      ],
    ),
  );
}
