import 'package:material_ui/material_ui.dart';

import '../screens/account_screen.dart';
import '../screens/court_screen.dart';
import 'brand.dart';

class MasterScreen extends StatefulWidget {
  const MasterScreen({super.key});
  @override
  State<MasterScreen> createState() => _MasterState();
}

class _MasterState extends State<MasterScreen> {
  int tab = 0;
  void select(int i) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => tab = i);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: tab == 0,
    onPopInvokedWithResult: (ok, _) {
      if (!ok && tab == 1) select(0);
    },
    child: Scaffold(
      body: tab == 2
          ? AccountScreen(onHome: () => select(0))
          : CourtScreen(key: ValueKey(tab), home: tab == 0, switchTab: select),
      bottomNavigationBar: NavigationBar(
        height: 68,
        backgroundColor: Colors.white,
        indicatorColor: mint,
        selectedIndex: tab,
        onDestinationSelected: select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Početna',
          ),
          NavigationDestination(
            icon: Icon(Icons.sports_tennis),
            label: 'Tereni',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    ),
  );
}
