import 'dart:convert';

import '../models/profile.dart';
import 'auth_provider.dart';
import 'base_provider.dart';

class Notice {
  final int id;
  final String title, body;
  final DateTime created;
  final bool read;
  Notice.fromJson(Json j)
    : id = j['id'],
      title = (j['title'] as String).replaceFirst(RegExp(r' #\d+$'), ''),
      body = j['body'],
      created = DateTime.parse(j['createdUtc']).toLocal(),
      read = j['readUtc'] != null;
}

class NotificationProvider extends BaseProvider<Notice> {
  final AuthProvider auth;
  NotificationProvider(this.auth) : super(auth.client, '', Notice.fromJson);
  @override
  String? get token => auth.token;
  @override
  void expired() => auth.expired();
  Future<int> unread() async =>
      jsonDecode((await send('Notifications/unread-count')).body) as int;
  Future<void> mark(int id) async {
    await send('Notifications/$id/read', method: 'PUT');
  }

  static const size = 15;
  Future<({List<Notice> items, int total})> list(
    int page,
    bool unreadOnly,
  ) async {
    final data = read(
      await send(
        'Notifications?page=$page&pageSize=$size&includeTotalCount=true${unreadOnly ? "&read=false" : ""}',
      ),
    );
    return (
      items: (data['items'] as List).cast<Json>().map(decode).toList(),
      total: data['totalCount'] as int,
    );
  }
}
