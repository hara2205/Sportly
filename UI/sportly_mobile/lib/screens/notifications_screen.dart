import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/notification_provider.dart';
import '../layouts/brand.dart';

class NoticeBell extends StatefulWidget {
  const NoticeBell({super.key});
  @override
  State<NoticeBell> createState() => _BellState();
}

class _BellState extends State<NoticeBell> {
  int count = 0;
  late final Timer timer;
  int version = 0;
  @override
  void initState() {
    super.initState();
    refresh();
    timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (ModalRoute.of(context)?.isCurrent == true &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        refresh();
      }
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<void> refresh() async {
    final request = ++version;
    try {
      final value = await context.read<NotificationProvider>().unread();
      if (mounted && request == version) setState(() => count = value);
    } on Exception {
      // Keep the last known count until the next refresh.
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: 'Obavijesti',
    onPressed: () async {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
      );
      if (mounted) await refresh();
    },
    icon: Badge.count(
      count: count,
      isLabelVisible: count > 0,
      child: const Icon(Icons.notifications_outlined, color: Colors.white),
    ),
  );
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});
  @override
  State<NotificationsScreen> createState() => _NotificationsState();
}

class _NotificationsState extends State<NotificationsScreen> {
  late final api = context.read<NotificationProvider>();
  int page = 1;
  bool unread = false, busy = false;
  late Future<({List<Notice> items, int total})> data = api.list(page, unread);
  late final Timer timer;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(seconds: 30), (_) async {
      if (page != 1 ||
          busy ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          ModalRoute.of(context)?.isCurrent != true) {
        return;
      }
      final current = data;
      try {
        final latest = await api.list(1, unread);
        if (mounted && !busy && current == data) {
          setState(() => data = Future.value(latest));
        }
      } on Exception {
        // Keep the current page visible during a temporary interruption.
      }
    });
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  Future<void> reload(int number) async {
    setState(() {
      page = number;
      data = api.list(page, unread);
    });
    final request = data;
    try {
      final result = await request;
      if (mounted && request == data && result.items.isEmpty && number > 1) {
        await reload(number - 1);
      }
    } on Exception {
      // Errors are displayed by FutureBuilder.
    }
  }

  Future<void> mark(Notice n) async {
    if (busy || n.read) return;
    setState(() => busy = true);
    try {
      await api.mark(n.id);
      if (mounted) await reload(page);
    } on Exception {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Obavijest nije označena. Pokušajte ponovo.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget tile(Notice n) {
    final d = n.created;
    final time =
        '${d.day}. ${d.month}. ${d.year}. · ${d.hour.toString().padLeft(2, "0")}:${d.minute.toString().padLeft(2, "0")}';
    return Card(
      color: n.read ? Colors.white : const Color(0xffe2f7ef),
      child: ListTile(
        title: Text(
          n.title,
          style: TextStyle(
            fontWeight: n.read ? FontWeight.normal : FontWeight.bold,
          ),
        ),
        subtitle: Text('${n.body}\n$time'),
        onTap: n.read || busy ? null : () => mark(n),
        trailing: n.read
            ? const Icon(Icons.done_all, color: teal)
            : IconButton(
                tooltip: 'Označi kao pročitano',
                onPressed: busy ? null : () => mark(n),
                icon: const Icon(Icons.mark_email_unread_outlined, color: teal),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Obavijesti'),
      actions: [
        IconButton(
          tooltip: 'Osvježi',
          onPressed: busy ? null : () => reload(1),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: Column(
      children: [
        SwitchListTile(
          title: const Text('Samo nepročitane'),
          value: unread,
          onChanged: busy
              ? null
              : (v) {
                  unread = v;
                  reload(1);
                },
        ),
        Expanded(
          child: FutureBuilder(
            future: data,
            builder: (context, s) {
              if (!s.hasData && s.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (s.hasError) {
                return Center(
                  child: TextButton(
                    onPressed: () => reload(page),
                    child: const Text('Greška pri učitavanju. Pokušaj ponovo'),
                  ),
                );
              }
              final result = s.requireData;
              final pages = (result.total / NotificationProvider.size).ceil();
              return RefreshIndicator(
                onRefresh: () => reload(1),
                child: ListView(
                  key: ValueKey((page, unread)),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (result.items.isEmpty)
                      Center(
                        child: Text(
                          unread
                              ? 'Nema nepročitanih obavijesti.'
                              : 'Nema obavijesti.',
                        ),
                      ),
                    for (final n in result.items) tile(n),
                    if (pages > 1)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          IconButton(
                            tooltip: 'Prethodna stranica',
                            onPressed: page == 1 || busy
                                ? null
                                : () => reload(page - 1),
                            icon: const Icon(Icons.chevron_left),
                          ),
                          Text('$page / $pages'),
                          IconButton(
                            tooltip: 'Sljedeća stranica',
                            onPressed: page >= pages || busy
                                ? null
                                : () => reload(page + 1),
                            icon: const Icon(Icons.chevron_right),
                          ),
                        ],
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    ),
  );
}
