import 'package:provider/provider.dart';

import '../providers/paypal_provider.dart';
import '../screens/paypal_screen.dart';

import 'package:material_ui/material_ui.dart';

import '../screens/account_screen.dart';
import '../screens/court_screen.dart';
import 'brand.dart';
import '../screens/bookings_screen.dart';

class MasterScreen extends StatefulWidget {
  const MasterScreen({super.key});
  @override
  State<MasterScreen> createState() => _MasterState();
}

class _MasterState extends State<MasterScreen> {
  int tab = 0;
  bool opening = false;
  @override
  void initState() {
    super.initState();
    PayPalProvider.channel.setMethodCallHandler((call) async {
      if (call.method == 'changed' && mounted) {
        await resumePayment();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        resumePayment();
      }
    });
  }

  @override
  void dispose() {
    PayPalProvider.channel.setMethodCallHandler(null);
    super.dispose();
  }

  Future<void> resumePayment() async {
    final provider = context.read<PayPalProvider>();
    final refresh = provider.onReturn;
    if (refresh != null) {
      await refresh();
      return;
    }
    if (opening) {
      return;
    }
    opening = true;
    try {
      final id = await provider.pending();
      if (mounted && id > 0 && provider.onReturn == null) {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(builder: (_) => PayPalScreen(id: id)),
        );
      }
    } finally {
      opening = false;
    }
  }

  void select(int i) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => tab = i);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: tab == 0,
    onPopInvokedWithResult: (ok, _) {
      if (!ok && (tab == 1 || tab == 2)) select(0);
    },
    child: Scaffold(
      body: tab == 2
          ? const BookingsScreen()
          : tab == 3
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
            icon: Icon(Icons.event_note_outlined),
            label: 'Rezervacije',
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
