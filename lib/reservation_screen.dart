import 'package:flutter/material.dart';
import 'api.dart';
import 'auth_screen.dart';
import 'common.dart';

Future<bool?> openLogin(BuildContext c, {bool notice = false}) => Navigator.push<bool>(c, MaterialPageRoute(builder: (_) => LoginScreen(notice: notice)));

void openMy(BuildContext c) => Navigator.push(c, MaterialPageRoute(builder: (_) => const MyReservationsScreen()));

/// 앱바 오른쪽: 로그인 전 "로그인", 로그인 후 "내 예약"
class AuthAction extends StatelessWidget {
  const AuthAction({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Api.i,
        builder: (ctx, _) => TextButton(
          onPressed: () => Api.i.loggedIn ? openMy(ctx) : openLogin(ctx),
          style: TextButton.styleFrom(foregroundColor: kSub, padding: const EdgeInsets.symmetric(horizontal: 16), textStyle: const TextStyle(fontSize: 12.5)),
          child: Text(Api.i.loggedIn ? '내 예약' : '로그인'),
        ),
      );
}

// ───────── 예약 완료 ─────────
class ReservedScreen extends StatelessWidget {
  final Map<String, dynamic> r;

  const ReservedScreen(this.r, {super.key});

  Widget _row(String k, String v) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 72, child: Text(k, style: const TextStyle(fontSize: 12, color: kSub))),
          Expanded(child: Text(v, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final t = r['ticket'] as Map<String, dynamic>;
    final s = r['show'] as Map<String, dynamic>;
    final no = (r['id'] as String).replaceFirst('rsv_', '').toUpperCase();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: const Text('예약 완료'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MyReservationsScreen())),
            style: TextButton.styleFrom(foregroundColor: kSub, padding: const EdgeInsets.symmetric(horizontal: 16), textStyle: const TextStyle(fontSize: 12.5)),
            child: const Text('내 예약'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 40, 20, 24), children: [
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: Color(0xFFDCFCE7), shape: BoxShape.circle),
              child: const Icon(Icons.check, color: kGreen, size: 30),
            ),
          ),
          const SizedBox(height: 20),
          const Center(child: Text('예약이 완료되었습니다', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800))),
          const SizedBox(height: 8),
          const Center(child: Text('예약 내역은 내 예약에서 다시 볼 수 있습니다.', style: TextStyle(fontSize: 12.5, color: kSub))),
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: const Color(0xFFF9FAFB), border: Border.all(color: kLine), borderRadius: BorderRadius.circular(8)),
            child: Column(children: [
              _row('예약 번호', no.length > 10 ? no.substring(0, 10) : no),
              _row('티켓', t['title']),
              _row('일시', kst(s['startsAt'])),
              _row('장소', t['venue']),
              _row('매수', '${r['quantity']}매'),
              _row('결제 금액', won(r['totalPrice'] as num)),
            ]),
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(child: OutlineBtn('홈으로', onPressed: () => Navigator.popUntil(context, (route) => route.isFirst))),
            const SizedBox(width: 10),
            Expanded(child: PrimaryButton('내 예약 보기', onPressed: () => Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const MyReservationsScreen())))),
          ]),
        ]),
      ),
    );
  }
}

// ───────── 내 예약 ─────────
class MyReservationsScreen extends StatefulWidget {
  const MyReservationsScreen({super.key});

  @override
  State<MyReservationsScreen> createState() => _MyState();
}

class _MyState extends State<MyReservationsScreen> {
  List<Map<String, dynamic>>? _items;
  Object? _err;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!Api.i.loggedIn) return;
    setState(() => _err = null);
    try {
      final r = await Api.i.myReservations();
      if (mounted) setState(() => _items = r);
    } catch (e) {
      if (mounted) setState(() => _err = e);
    }
  }

  Future<void> _logout() async {
    await Api.i.logout();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('내 예약')),
        body: ListenableBuilder(
          listenable: Api.i,
          builder: (_, __) {
            if (!Api.i.loggedIn) {
              return Center(
                child: SizedBox(
                  width: 220,
                  child: PrimaryButton('로그인하고 예약 확인하기', onPressed: () async {
                    final ok = await openLogin(context);
                    if (ok == true) _load();
                  }),
                ),
              );
            }
            final name = (Api.i.user?['name'] ?? '') as String;
            return RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Row(children: [
                    Expanded(child: Text('$name 님의 예약 내역입니다.', style: const TextStyle(fontSize: 12.5, color: kSub))),
                    GestureDetector(
                      onTap: _logout,
                      behavior: HitTestBehavior.opaque,
                      child: const Padding(
                        padding: EdgeInsets.all(4),
                        child: Text('로그아웃', style: TextStyle(fontSize: 12.5, color: kSub, decoration: TextDecoration.underline)),
                      ),
                    ),
                  ]),
                  const SizedBox(height: 12),
                  if (_err != null)
                    SizedBox(height: 240, child: ErrorRetry(_err!, _load))
                  else if (_items == null)
                    const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: CircularProgressIndicator()))
                  else if (_items!.isEmpty)
                    const Padding(padding: EdgeInsets.only(top: 80), child: Center(child: Text('아직 예약한 티켓이 없어요.', style: TextStyle(color: kSub))))
                  else
                    for (final r in _items!) ReservationCard(r),
                ],
              ),
            );
          },
        ),
      );
}

class ReservationCard extends StatelessWidget {
  final Map<String, dynamic> r;

  const ReservationCard(this.r, {super.key});

  @override
  Widget build(BuildContext context) {
    final t = r['ticket'] as Map<String, dynamic>;
    final s = r['show'] as Map<String, dynamic>;
    final ok = r['status'] == 'CONFIRMED';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: kLine), borderRadius: BorderRadius.circular(8)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Poster(t['posterUrl'] as String?, w: 56, h: 72),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(ok ? '예약 확정' : '취소됨', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: ok ? kGreen : kSub)),
            const SizedBox(height: 2),
            Text(t['title'], maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 3),
            Text(kst(s['startsAt']), style: const TextStyle(fontSize: 12, color: kSub)),
            Text(t['venue'], style: const TextStyle(fontSize: 12, color: kSub)),
            const SizedBox(height: 4),
            Text('${r['quantity']}매, ${won(r['totalPrice'] as num)}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ]),
        ),
      ]),
    );
  }
}
