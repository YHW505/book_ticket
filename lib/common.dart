import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'api.dart';

const kBlue = Color(0xFF2456E5);
const kText = Color(0xFF111827);
const kSub = Color(0xFF6B7280);
const kLine = Color(0xFFE5E7EB);
const kBox = Color(0xFFF3F4F6);
const kInfo = Color(0xFFEAF0FF);
const kGreen = Color(0xFF16A34A);
const kRed = Color(0xFFDC2626);

ThemeData buildTheme() {
  OutlineInputBorder b(Color c, [double w = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(6), borderSide: BorderSide(color: c, width: w));
  return ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(seedColor: kBlue).copyWith(primary: kBlue),
    scaffoldBackgroundColor: Colors.white,
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: kText,
      titleSpacing: 0,
      titleTextStyle: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: kText),
    ),
    inputDecorationTheme: InputDecorationTheme(
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: const TextStyle(color: Color(0xFF9CA3AF), fontSize: 14),
      border: b(kLine),
      enabledBorder: b(kLine),
      disabledBorder: b(kLine),
      focusedBorder: b(kBlue, 1.5),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: const Color(0xFF1F2937),
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    ),
    dividerColor: kLine,
  );
}

// ───── 포맷 ─────
String won(num n) {
  if (n == 0) return '무료';
  final s = n.toInt().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
  return '$s원';
}

DateTime _k(String iso) => DateTime.parse(iso).toUtc().add(const Duration(hours: 9));
const _wd = ['월', '화', '수', '목', '금', '토', '일'];
String _two(int n) => n.toString().padLeft(2, '0');

/// UTC -> KST: "12월 4일(금)"
String kstDate(String iso) {
  final d = _k(iso);
  return '${d.month}월 ${d.day}일(${_wd[d.weekday - 1]})';
}

/// UTC -> KST: "12월 4일(금) 19:30"
String kst(String iso) {
  final d = _k(iso);
  return '${kstDate(iso)} ${_two(d.hour)}:${_two(d.minute)}';
}

String mmss(int s) => '${_two(s ~/ 60)}:${_two(s % 60)}';

String friendly(Object e) =>
    e is ApiException ? e.message : '오류가 발생했어요. 잠시 후 다시 시도해 주세요.';

void toast(BuildContext c, String msg) {
  ScaffoldMessenger.of(c)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg, textAlign: TextAlign.center)));
}

class PhoneFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue o, TextEditingValue n) {
    var d = n.text.replaceAll(RegExp(r'\D'), '');
    if (d.length > 11) d = d.substring(0, 11);
    final b = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      if (i == 3 || i == 7) b.write('-');
      b.write(d[i]);
    }
    final s = b.toString();
    return TextEditingValue(text: s, selection: TextSelection.collapsed(offset: s.length));
  }
}

// ───── 공통 위젯 ─────
class Poster extends StatelessWidget {
  final String? url;
  final double w, h;
  final bool soldOut;
  final int? rank;
  const Poster(this.url, {super.key, this.w = 62, this.h = 82, this.soldOut = false, this.rank});

  Widget _ph() => Container(
    color: const Color(0xFFE8ECFA),
    alignment: Alignment.center,
    child: const Icon(Icons.confirmation_number_outlined, color: kBlue, size: 22),
  );

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(6),
    child: SizedBox(
      width: w,
      height: h,
      child: Stack(fit: StackFit.expand, children: [
        url == null
            ? _ph()
            : Image.network(url!,
            fit: BoxFit.cover,
            loadingBuilder: (c, child, p) => p == null ? child : _ph(),
            errorBuilder: (_, __, ___) => _ph()),
        if (soldOut)
          Container(
            color: Colors.black54,
            alignment: Alignment.center,
            child: const Text('매진',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 13)),
          ),
        if (rank != null)
          Positioned(
            left: 6,
            top: 6,
            child: Container(
              width: 20,
              height: 20,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: Color(0xE6000000), shape: BoxShape.circle),
              child: Text('$rank',
                  style: const TextStyle(
                      color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ),
      ]),
    ),
  );
}

class StatusChip extends StatelessWidget {
  final String status;
  const StatusChip(this.status, {super.key});
  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'ON_SALE' => ('판매 중', kGreen),
      'SOLD_OUT' => ('매진', kSub),
      'COMING_SOON' => ('오픈 예정', Colors.orange),
      _ => (status, kSub),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
          color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(10)),
      child: Text(label,
          style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final double height;
  const PrimaryButton(this.label,
      {super.key, this.onPressed, this.loading = false, this.height = 50});
  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: FilledButton(
      onPressed: onPressed == null ? null : (loading ? () {} : onPressed),
      style: FilledButton.styleFrom(
        backgroundColor: kBlue,
        disabledBackgroundColor: const Color(0xFFD1D5DB),
        foregroundColor: Colors.white,
        disabledForegroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      child: loading
          ? const SizedBox(
          width: 18,
          height: 18,
          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : Text(label),
    ),
  );
}

class OutlineBtn extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final double height;
  const OutlineBtn(this.label, {super.key, this.onPressed, this.height = 50});
  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: kText,
        side: const BorderSide(color: kLine),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    ),
  );
}

class Field extends StatelessWidget {
  final String label;
  final Widget child;
  const Field(this.label, this.child, {super.key});
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      child,
    ],
  );
}

class Note extends StatelessWidget {
  final String text;
  final Color color;
  const Note(this.text, this.color, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Text(text, style: TextStyle(fontSize: 11.5, color: color)),
  );
}

class InfoBox extends StatelessWidget {
  final String text;
  const InfoBox(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: kInfo, borderRadius: BorderRadius.circular(6)),
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(Icons.info_outline, size: 14, color: kBlue)),
      const SizedBox(width: 8),
      Expanded(
          child: Text(text,
              style: const TextStyle(
                  fontSize: 12.5, color: kBlue, fontWeight: FontWeight.w600, height: 1.4))),
    ]),
  );
}

class LinkRow extends StatelessWidget {
  final String prefix, link;
  final VoidCallback onTap;
  const LinkRow(this.prefix, this.link, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Row(mainAxisAlignment: MainAxisAlignment.center, children: [
    Text(prefix, style: const TextStyle(fontSize: 12.5, color: kSub)),
    GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(link,
            style: const TextStyle(
                fontSize: 12.5, color: kBlue, fontWeight: FontWeight.w700)),
      ),
    ),
  ]);
}

class ErrorRetry extends StatelessWidget {
  final Object error;
  final VoidCallback onRetry;
  const ErrorRetry(this.error, this.onRetry, {super.key});
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.error_outline, size: 36, color: kSub),
        const SizedBox(height: 10),
        Text(friendly(error), textAlign: TextAlign.center, style: const TextStyle(color: kSub)),
        const SizedBox(height: 12),
        SizedBox(width: 110, child: OutlineBtn('다시 시도', onPressed: onRetry, height: 40)),
      ]),
    ),
  );
}