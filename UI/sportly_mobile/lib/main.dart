import 'package:material_ui/material_ui.dart';

import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'screens/account_screen.dart';
import 'layouts/brand.dart';

void main() => runApp(SportlyMobile(client: http.Client()));

class SportlyMobile extends StatelessWidget {
  const SportlyMobile({required this.client, super.key});
  final http.Client client;
  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [ChangeNotifierProvider(create: (_) => AuthProvider(client))],
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Sportly',
      locale: const Locale('bs'),
      supportedLocales: const [Locale('bs')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: teal,
          primary: teal,
          onPrimary: Colors.white,
        ),
        scaffoldBackgroundColor: const Color(0xfff3f6f8),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          errorMaxLines: 3,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xffcbd8de)),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(60, 52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
      home: Consumer<AuthProvider>(
        builder: (_, auth, _) =>
            AccountScreen(key: ValueKey(auth.profile?.username)),
      ),
    ),
  );
}
