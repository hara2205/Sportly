import 'package:material_ui/material_ui.dart';

import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'providers/api.dart';
import 'providers/dashboard_provider.dart';
import 'screens/login.dart';
import 'screens/dashboard.dart';
import 'style.dart';

void main() => runApp(Sportly(client: http.Client()));

class Sportly extends StatelessWidget {
  const Sportly({super.key, required this.client});
  final http.Client client;
  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (_) => AuthProvider(client),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sportly',
      locale: const Locale('bs'),
      supportedLocales: const [Locale('bs')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        fontFamily: 'Segoe UI',
        snackBarTheme: const SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          width: 400,
        ),
        scaffoldBackgroundColor: canvas,
        colorScheme: ColorScheme.fromSeed(
          seedColor: teal,
          primary: teal,
          surface: Colors.white,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: line),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(64, 44),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ),
      home: Consumer<AuthProvider>(
        builder: (context, session, _) => session.active
            ? ChangeNotifierProvider(
                create: (_) => DashboardProvider(session),
                child: const DashboardScreen(),
              )
            : const LoginScreen(),
      ),
    ),
  );
}
