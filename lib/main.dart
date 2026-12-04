import 'dart:math';
import 'package:flutter/material.dart';
import 'package:ticket_app/reservation_screen.dart';
import 'api.dart';
import 'common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.i.init();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'TICKET.',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(),
    home: const HomeScreen(),
  );
}

// ───────────────────────── 메인 ─────────────────────────
const _cats = <(String, String?)>[
  ('전체', null),
  ('콘서트', 'CONCERT'),
  ('뮤지컬', 'MUSICAL'),
  ('전시', 'EXHIBITION'),
  ('스포츠', 'SPORTS'),
];

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeState();
}

class _HomeState extends State<HomeScreen> {
  final _sc = ScrollController();
  List<Map<String, dynamic>>? _popular;
  Object? _popularErr;
  final _items = <Map<String, dynamic>>[];
  String? _cursor;
  String? _category;
  bool _loading = false, _hasMore = true;
  Object? _err;
  int _gen = 0; // 카테고리 변경/새로고침 시 이전 응답 무시

  @override
  void initState() {
    super.initState();
    _sc.addListener(() {
      if (_sc.position.pixels > _sc.position.maxScrollExtent - 300) _loadMore();
    });
    _refresh();
  }

  @override
  void dispose() {
    _sc.dispose();
    super.dispose();
  }

  Future<void> _loadPopular() async {
    setState(() => _popularErr = null);
    try {
      final r = await Api.i.popular();
      if (mounted) setState(() => _popular = (r['items'] as List).cast<Map<String, dynamic>>());
    } catch (e) {
      if (mounted) setState(() => _popularErr = e);
    }
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    final g = _gen;
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final r = await Api.i.tickets(cursor: _cursor, category: _category);
      if (!mounted || g != _gen) return;
      setState(() {
        _items.addAll((r['items'] as List).cast<Map<String, dynamic>>());
        _cursor = r['nextCursor'] as String?;
        _hasMore = _cursor != null;
      });
    } catch (e) {
      if (mounted && g == _gen) setState(() => _err = e);
    } finally {
      if (mounted && g == _gen) setState(() => _loading = false);
    }
  }

  Future<void> _resetList() {
    _gen++;
    setState(() {
      _items.clear();
      _cursor = null;
      _hasMore = true;
      _loading = false;
      _err = null;
    });
    return _loadMore();
  }

  Future<void> _refresh() => Future.wait([_loadPopular(), _resetList()]);

  void _selectCat(String? c) {
    if (c == _category) return;
    setState(() => _category = c);
    _resetList();
  }

  void _open(String id) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => DetailScreen(id: id)));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      titleSpacing: 16,
      title: const Text('TICKET.',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, letterSpacing: 1.2)),
      actions: const [AuthAction()],
    ),
    body: RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        controller: _sc,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _h('지금 인기 티켓'),
          _popularRow(),
          const SizedBox(height: 8),
          _h('전체 티켓'),
          _chips(),
          const SizedBox(height: 6),
          for (final t in _items) ...[
            _TicketTile(t, onTap: () => _open(t['id'])),
            const Divider(height: 1, indent: 16, endIndent: 16),
          ],
          if (_loading)
            const Padding(
                padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
          if (_err != null) SizedBox(height: 170, child: ErrorRetry(_err!, _loadMore)),
          if (!_loading && _err == null && _items.isEmpty)
            const Padding(
                padding: EdgeInsets.all(40),
                child: Center(child: Text('티켓이 없어요.', style: TextStyle(color: kSub)))),
        ],
      ),
    ),
  );

  Widget _h(String t) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
    child: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
  );

  Widget _chips() => SizedBox(
    height: 34,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: _cats.length,
      separatorBuilder: (_, __) => const SizedBox(width: 8),
      itemBuilder: (_, i) {
        final (label, key) = _cats[i];
        final sel = key == _category;
        return GestureDetector(
          onTap: () => _selectCat(key),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: sel ? kText : Colors.white,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(color: sel ? kText : kLine),
            ),
            child: Text(label,
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: sel ? Colors.white : kText)),
          ),
        );
      },
    ),
  );

  Widget _popularRow() {
    if (_popularErr != null) {
      return SizedBox(height: 170, child: ErrorRetry(_popularErr!, _loadPopular));
    }
    if (_popular == null) {
      return const SizedBox(height: 200, child: Center(child: CircularProgressIndicator()));
    }
    return SizedBox(
      height: 252,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        itemCount: _popular!.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (_, i) {
          final t = _popular![i];
          final price = (t['minPrice'] as num?) ?? 0;
          return InkWell(
            onTap: () => _open(t['id']),
            child: SizedBox(
              width: 114,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Poster(t['posterUrl'] as String?,
                    w: 114, h: 150, rank: t['rank'] as int?, soldOut: t['status'] == 'SOLD_OUT'),
                const SizedBox(height: 8),
                Text(t['title'],
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, height: 1.3)),
                if (t['venue'] != null)
                  Text(t['venue'],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 10.5, color: kSub)),
                const SizedBox(height: 4),
                Text('${won(price)}${price > 0 ? '~' : ''}',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800)),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _TicketTile extends StatelessWidget {
  final Map<String, dynamic> t;
  final VoidCallback onTap;
  const _TicketTile(this.t, {required this.onTap});
  @override
  Widget build(BuildContext context) {
    final status = t['status'] as String;
    final price = (t['minPrice'] as num?) ?? 0;
    final next = t['nextShowAt'] as String?;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Poster(t['posterUrl'] as String?, soldOut: status == 'SOLD_OUT'),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t['categoryName'],
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: kBlue)),
              const SizedBox(height: 2),
              Text(t['title'],
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text('${t['venue']}${next != null ? ', ${kstDate(next)}부터' : ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: kSub)),
              const SizedBox(height: 6),
              Row(children: [
                Text('${won(price)}${price > 0 ? '~' : ''}',
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
                if (status != 'ON_SALE') ...[const SizedBox(width: 8), StatusChip(status)],
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

// ───────────────────────── 상세 ─────────────────────────
class DetailScreen extends StatefulWidget {
  final String id;
  const DetailScreen({super.key, required this.id});
  @override
  State<DetailScreen> createState() => _DetailState();
}

class _DetailState extends State<DetailScreen> {
  Map<String, dynamic>? _t;
  Object? _err;
  bool _busy = false;
  String? _showId;
  int _qty = 1;
  String? _idem; // 같은 선택으로 재시도할 때 중복 예약을 막는 키

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<Map<String, dynamic>> get _shows =>
      ((_t?['shows'] as List?) ?? []).cast<Map<String, dynamic>>();
  Map<String, dynamic>? get _show => _shows.where((s) => s['id'] == _showId).firstOrNull;
  int get _maxQty {
    final s = _show;
    if (s == null) return 1;
    return max(1, min((_t!['maxPerOrder'] as num).toInt(), (s['remaining'] as num).toInt()));
  }

  Future<void> _load() async {
    setState(() => _err = null);
    try {
      final t = await Api.i.ticket(widget.id);
      if (!mounted) return;
      setState(() {
        _t = t;
        if (_show == null) {
          _showId = _shows
              .where((s) => (s['remaining'] as num) > 0)
              .map((s) => s['id'] as String)
              .firstOrNull;
        }
        _qty = _qty.clamp(1, _maxQty).toInt();
      });
    } catch (e) {
      if (!mounted) return;
      if (_t == null) {
        setState(() => _err = e);
      } else {
        toast(context, friendly(e));
      }
    }
  }

  Future<void> _reserve() async {
    if (_busy) return;
    if (!Api.i.loggedIn) {
      final ok = await openLogin(context, notice: true);
      if (ok == true && mounted) {
        toast(context, '로그인되었습니다. 예약을 이어서 진행해 주세요.');
      }
      return; // 이 화면(고른 회차·매수)을 그대로 유지한 채 복귀
    }
    setState(() => _busy = true);
    _idem ??= 'rsv-${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}';
    try {
      final r = await Api.i.reserve(_t!['id'], _showId!, _qty, _idem!);
      _idem = null;
      if (!mounted) return;
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => ReservedScreen(r)));
      return;
    } on ApiException catch (e) {
      if (e.status > 0) _idem = null; // 서버가 명확히 답했으면 새 키 사용
      if (!mounted) return;
      if (e.status == 401 && !Api.i.loggedIn) {
        toast(context, '로그인이 만료되었습니다. 다시 로그인해 주세요.');
      } else if (e.ambiguous) {
        toast(context, '응답을 받지 못했어요. 다시 눌러도 중복 예약되지 않아요. 내 예약에서도 확인해 보세요.');
      } else {
        var msg = e.message;
        if (e.code == 'NOT_ON_SALE_YET' && e.data['saleOpensAt'] != null) {
          msg = '$msg (${kst(e.data['saleOpensAt'])} 오픈)';
        }
        toast(context, msg);
        if (['SOLD_OUT', 'NOT_ENOUGH_SEATS', 'SHOW_NOT_FOUND'].contains(e.code)) _load();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _t;
    return Scaffold(
      appBar: AppBar(title: const Text('티켓 상세'), actions: const [AuthAction()]),
      body: t == null
          ? (_err != null
          ? ErrorRetry(_err!, _load)
          : const Center(child: CircularProgressIndicator()))
          : RefreshIndicator(onRefresh: _load, child: _body(t)),
      bottomNavigationBar: t == null ? null : _bottom(t),
    );
  }

  Widget _h(String s) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: Text(s, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
  );

  Widget _body(Map<String, dynamic> t) {
    final shows = _shows;
    final prices = shows.map((s) => (s['price'] as num).toInt()).toList()..sort();
    final lo = prices.isEmpty ? (t['minPrice'] as num).toInt() : prices.first;
    final hi = prices.isEmpty ? lo : prices.last;
    final priceText = lo == hi ? won(lo) : '${won(lo)} ~ ${won(hi)}';
    final notice = (t['notice'] ?? '').toString();
    final desc = (t['description'] ?? '').toString();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Poster(t['posterUrl'] as String?, w: 110, h: 146, soldOut: t['status'] == 'SOLD_OUT'),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t['categoryName'],
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: kBlue)),
              const SizedBox(height: 4),
              Text(t['title'],
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, height: 1.3)),
              const SizedBox(height: 8),
              Text(t['venue'], style: const TextStyle(fontSize: 12.5, color: kSub)),
              const SizedBox(height: 6),
              Text(priceText, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
              if (t['status'] != 'ON_SALE') ...[
                const SizedBox(height: 8),
                StatusChip(t['status']),
              ],
            ]),
          ),
        ]),
        if (desc.isNotEmpty) ...[
          const SizedBox(height: 16),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: kBox, borderRadius: BorderRadius.circular(8)),
            child: Text(desc, style: const TextStyle(fontSize: 13, color: Color(0xFF374151), height: 1.6)),
          ),
        ],
        if (t['status'] == 'COMING_SOON' && t['saleOpensAt'] != null) ...[
          const SizedBox(height: 16),
          InfoBox('예매 오픈 ${kst(t['saleOpensAt'])}'),
        ],
        _h('회차 선택'),
        if (shows.isEmpty)
          const Text('예매 가능한 회차가 없어요.', style: TextStyle(color: kSub, fontSize: 13)),
        for (final s in shows) _showTile(s, t),
        _h('매수'),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
              border: Border.all(color: kLine), borderRadius: BorderRadius.circular(8)),
          child: Row(children: [
            Expanded(
                child: Text('한 번에 ${t['maxPerOrder']}매까지',
                    style: const TextStyle(fontSize: 13, color: kSub))),
            _step(Icons.remove, _qty > 1 ? () => setState(() { _qty--; _idem = null; }) : null),
            SizedBox(
                width: 38,
                child: Center(
                    child: Text('$_qty',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)))),
            _step(Icons.add, _qty < _maxQty ? () => setState(() { _qty++; _idem = null; }) : null),
          ]),
        ),
        if (notice.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(notice, style: const TextStyle(fontSize: 11.5, color: kSub, height: 1.7)),
        ],
      ],
    );
  }

  Widget _step(IconData i, VoidCallback? f) => InkWell(
    onTap: f,
    borderRadius: BorderRadius.circular(6),
    child: Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
          border: Border.all(color: kLine), borderRadius: BorderRadius.circular(6)),
      child: Icon(i, size: 16, color: f == null ? const Color(0xFFD1D5DB) : kText),
    ),
  );

  Widget _showTile(Map<String, dynamic> s, Map<String, dynamic> t) {
    final rem = (s['remaining'] as num).toInt();
    final selected = s['id'] == _showId;
    final disabled = rem <= 0 || t['status'] != 'ON_SALE';
    return Opacity(
      opacity: disabled ? 0.5 : 1,
      child: GestureDetector(
        onTap: disabled
            ? null
            : () => setState(() {
          _showId = s['id'];
          _qty = _qty.clamp(1, _maxQty).toInt();
          _idem = null;
        }),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: selected ? kInfo : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: selected ? kBlue : kLine, width: selected ? 1.5 : 1),
          ),
          child: Row(children: [
            Icon(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                size: 20, color: selected ? kBlue : const Color(0xFFD1D5DB)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(kst(s['startsAt']),
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(rem <= 0 ? '매진' : '잔여 $rem석',
                    style: TextStyle(
                        fontSize: 12, color: rem > 0 && rem <= 10 ? kRed : kSub)),
              ]),
            ),
            Text(won(s['price'] as num),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800)),
          ]),
        ),
      ),
    );
  }

  Widget _bottom(Map<String, dynamic> t) {
    final s = _show;
    final status = t['status'] as String;
    final canReserve = status == 'ON_SALE' && s != null;
    final total = s == null ? 0 : (s['price'] as num).toInt() * _qty;
    final label = switch (status) {
      'SOLD_OUT' => '매진되었습니다',
      'COMING_SOON' => '오픈 예정',
      _ => s == null ? '회차를 선택해 주세요' : '예약하기',
    };
    return SafeArea(
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        decoration: const BoxDecoration(
            color: Colors.white, border: Border(top: BorderSide(color: kLine))),
        child: Row(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            const Text('총 결제 금액', style: TextStyle(fontSize: 11, color: kSub)),
            const SizedBox(height: 2),
            Text(s == null ? '-' : won(total),
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
          ]),
          const SizedBox(width: 16),
          Expanded(
              child: PrimaryButton(label,
                  loading: _busy, onPressed: canReserve ? _reserve : null)),
        ]),
      ),
    );
  }
}