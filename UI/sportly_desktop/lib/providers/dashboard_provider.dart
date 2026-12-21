import 'dart:async';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import 'api.dart';

enum Area {
  overview,
  bookings,
  centers,
  courts,
  slots,
  users,
  references,
  reports,
}

class DashboardProvider extends BaseProvider<Booking> {
  DashboardProvider(AuthProvider session)
    : super(session, 'Bookings', Booking.new) {
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!busy && !saving && (area == Area.overview || all)) refresh();
    });
    refresh();
  }
  late final Timer _timer;
  List<CenterOption> centers = [];
  int? centerId;
  DateTimeRange? bookingRange;
  Map<int, String> statuses = {};
  String label(BookingStatus s) => statuses[s.id] ?? s.label;
  Map<int, String> methods = {}, payments = {}, refunds = {};
  String paymentLabel(Booking b) => b.refundId == null
      ? b.paymentLabel
      : 'Povrat · ${refunds[b.refundId] ?? b.paymentLabel}';
  Future<List<Map<int, String>>> _statuses() async {
    if (statuses.isNotEmpty) return [statuses, methods, payments, refunds];
    return Future.wait(
      [
        'BookingStatuses',
        'PaymentMethods',
        'PaymentStatuses',
        'RefundStatuses',
      ].map(_names),
    );
  }

  Future<Map<int, String>> _names(String path) async {
    final names = <int, String>{};
    for (int i = 1; ; i++) {
      final data = await auth.request(
        path,
        query: {'pageSize': '100', 'page': '$i', 'includeTotalCount': 'true'},
      );
      final rows = (data['items'] as List).cast<Json>();
      for (final row in rows) {
        names[row['id']] = row['name'];
      }
      if (rows.isEmpty || names.length >= data['totalCount']) return names;
    }
  }

  Dashboard? stats;
  SearchResult<Booking>? results;
  Area area = Area.overview;
  int? target;
  bool get all => area == Area.bookings;
  bool busy = false, saving = false;
  BookingStatus? status = BookingStatus.pending;
  int page = 1;
  String search = '';
  String? error;
  DateTime? updated;
  int _revision = 0;
  bool _closed = false;
  final _photos = <int, Future<Uint8List>>{};
  Future<Uint8List> photo(Booking b) =>
      _photos.putIfAbsent(b.photoId!, () => auth.photo(b));
  DateTimeRange range = DateTimeRange(
    start: DateUtils.dateOnly(
      DateTime.now(),
    ).subtract(const Duration(days: 29)),
    end: DateUtils.dateOnly(DateTime.now()),
  );
  Map<String, String> get reportFilters {
    final fmt = DateFormat('yyyy-MM-dd');
    return {
      'from': fmt.format(range.start),
      'through': fmt.format(range.end),
      if (centerId != null) 'centerId': '$centerId',
    };
  }

  int get size => all ? 10 : 6;

  Future<List<CenterOption>> _centers() async {
    final values = <CenterOption>[];
    for (int i = 1; ; i++) {
      final p = SearchResult(
        await auth.request(
          'Centers',
          query: {'page': '$i', 'pageSize': '100', 'includeTotalCount': 'true'},
        ),
        CenterOption.new,
      );
      values.addAll(p.items);
      if (p.items.isEmpty || values.length >= p.total) return values;
    }
  }

  Future<void> refresh({bool reset = false}) async {
    if (_closed) return;
    final current = ++_revision;
    if (reset) {
      results = null;
      stats = null;
    }

    final filters = {if (centerId != null) 'centerId': '$centerId'};
    busy = true;
    error = null;
    notifyListeners();
    try {
      if (area == Area.reports) {
        final locations = centers.isEmpty ? await _centers() : centers;
        if (_closed || current != _revision) return;
        centers = locations;
        if (!centers.any((c) => c.id == centerId)) centerId = null;
        final data = await auth.request(
          'Reports/dashboard',
          query: reportFilters,
        );
        if (!_closed && current == _revision) {
          stats = Dashboard(data);
          updated = DateTime.now();
        }
        return;
      }
      final dates = bookingRange;
      final fmt = DateFormat("yyyy-MM-dd");
      final (summary, bookings, locations, labels) = await (
        auth.request('Reports/dashboard', query: reportFilters),
        get({
          ...filters,
          if (all && dates != null) ...{
            'from': fmt.format(dates.start),
            'through': fmt.format(dates.end),
          },
          'page': '$page',
          'pageSize': '$size',
          if (status != null) 'statusId': '${status!.id}',
          if (search.isNotEmpty) 'query': search,
        }),
        centers.isEmpty ? _centers() : Future.value(centers),
        _statuses(),
      ).wait;
      if (_closed || current != _revision) return;
      if (bookings.items.isEmpty && page > 1) {
        page = 1;
        return await refresh(reset: true);
      }
      statuses = labels[0];
      methods = labels[1];
      payments = labels[2];
      refunds = labels[3];
      stats = Dashboard(summary);
      results = bookings;
      centers = locations;
      _photos.removeWhere(
        (id, _) => !bookings.items.any((b) => b.photoId == id),
      );
      updated = DateTime.now();
    } catch (e) {
      Object? cause = e;
      if (e is ParallelWaitError) {
        final (a, b, c, d) =
            e.errors as (AsyncError?, AsyncError?, AsyncError?, AsyncError?);
        cause = (a ?? b ?? c ?? d)?.error;
      }
      if (current == _revision) {
        error = cause is ApiError
            ? cause.message
            : 'Podatke nije moguće učitati. Provjerite vezu sa serverom.';
      }
    } finally {
      if (!_closed && current == _revision) {
        busy = false;
        notifyListeners();
      }
    }
  }

  void filter(BookingStatus? value, {String text = ''}) {
    status = value;
    search = text.trim();
    page = 1;
    refresh(reset: true);
  }

  final _history = <(Area, int?)>[];
  bool get canGoBack => _history.isNotEmpty;
  void back() {
    if (!canGoBack) return;
    final (previous, id) = _history.removeLast();
    navigate(previous, id: id, returning: true);
  }

  void navigate(Area next, {int? id, bool returning = false}) {
    if (!returning) {
      if (next == Area.overview) {
        _history.clear();
      } else if ((next, id) != (area, target)) {
        _history.add((area, target));
      }
    }
    final returningFromReports = area == Area.reports;
    if (next != area) {
      bookingRange = null;
      statuses = {};
    }
    area = next;
    target = id;
    if (next == Area.reports) {
      centers = [];
      refresh(reset: true);
      return;
    }
    if (next != Area.overview && !all) {
      notifyListeners();
      return;
    }
    centers = [];
    if (next != Area.overview || !returningFromReports) centerId = null;
    final bookings = all;
    filter(bookings ? null : BookingStatus.pending);
  }

  Future<void> decide(Booking b, String? reason) async {
    await perform(b, reason == null ? 'confirm' : 'reject', reason);
  }

  Future<Json> perform(Booking b, String action, [String? reason]) async {
    if (saving || _closed) throw const ApiError('Radnja nije dostupna.');
    saving = true;
    notifyListeners();
    try {
      return await auth.request(
        'Bookings/${b.id}/$action',
        body: {'reason': ?reason},
      );
    } finally {
      saving = false;
      await refresh();
    }
  }

  @override
  void dispose() {
    _closed = true;
    _timer.cancel();
    super.dispose();
  }
}
