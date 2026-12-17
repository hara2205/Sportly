import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/api.dart';
import '../style.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final form = GlobalKey<FormState>();
  final user = TextEditingController(), password = TextEditingController();
  bool busy = false, hidden = true;
  String? error;
  @override
  void dispose() {
    user.dispose();
    password.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await context.read<AuthProvider>().signIn(user.text, password.text);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is ApiError
              ? e.message
              : 'Prijava nije uspjela. Provjerite odgovor servera.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final message = error ?? context.read<AuthProvider>().notice;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      body: Row(
        children: [
          if (wide)
            Expanded(
              flex: 9,
              child: ColoredBox(
                color: navy,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const CustomPaint(painter: _Court()),
                    const Padding(
                      padding: EdgeInsets.all(44),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Brand(dark: true),
                      ),
                    ),
                    const Positioned(
                      left: 44,
                      bottom: 44,
                      child: Text(
                        'SPORTLY   /   ADMINISTRACIJA',
                        style: TextStyle(
                          color: mint,
                          fontSize: 12,
                          letterSpacing: 2,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Expanded(
            flex: 11,
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 390),
                  child: Form(
                    key: form,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!wide)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 30),
                            child: Brand(),
                          ),
                        const Text('Dobro došli', style: headline),
                        const SizedBox(height: 8),
                        const Text(
                          'Prijavite se za upravljanje sportskim centrima.',
                          style: sub,
                        ),
                        const SizedBox(height: 34),
                        TextFormField(
                          controller: user,
                          autofocus: true,
                          enabled: !busy,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Korisničko ime',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          validator: (s) => s!.trim().isEmpty
                              ? 'Unesite korisničko ime.'
                              : null,
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          controller: password,
                          enabled: !busy,
                          obscureText: hidden,
                          onFieldSubmitted: (_) => submit(),
                          decoration: InputDecoration(
                            labelText: 'Lozinka',
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              tooltip: hidden
                                  ? 'Prikaži lozinku'
                                  : 'Sakrij lozinku',
                              onPressed: () => setState(() => hidden = !hidden),
                              icon: Icon(
                                hidden
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (s) =>
                              s!.isEmpty ? 'Unesite lozinku.' : null,
                        ),
                        if (message != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 12),
                            child: Text(
                              message,
                              style: const TextStyle(color: red),
                            ),
                          ),
                        const SizedBox(height: 24),
                        FilledButton.icon(
                          onPressed: busy ? null : submit,
                          icon: busy
                              ? const SizedBox.square(
                                  dimension: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.arrow_forward),
                          label: Text(busy ? 'Prijava u toku…' : 'Prijavi se'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Court extends CustomPainter {
  const _Court();
  @override
  void paint(Canvas canvas, Size size) {
    final unit = (size.width / 370).clamp(.4, size.height / 320 + 0.4);
    canvas.translate(size.width * .5, size.height * .5);
    canvas.rotate(-.38);
    canvas.scale(unit);
    final field = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-240, -108, 480, 216),
      const Radius.circular(18),
    );
    final pen = Paint()
      ..color = const Color(0xff55c6ae)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawRRect(field, Paint()..color = const Color(0xff10504f));
    canvas.drawRRect(field, pen);
    canvas.drawCircle(Offset.zero, 55, pen);
    canvas.drawLine(const Offset(0, -108), const Offset(0, 108), pen);
    for (final x in [-240.0, 240.0]) {
      canvas.drawCircle(Offset(x, 0), 82, pen);
    }
    canvas.drawCircle(const Offset(74, -37), 16, Paint()..color = mint);
  }

  @override
  bool shouldRepaint(_Court oldDelegate) => false;
}
