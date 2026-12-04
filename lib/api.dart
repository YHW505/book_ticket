import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApiException implements Exception {
  final int status; // 0 = 네트워크/타임아웃 (서버 처리 여부 불명)
  final String code;
  final String message;
  final Map<String, dynamic> data;
  ApiException(this.status, this.code, this.message, [this.data = const {}]);

  Map<String, String> get fields =>
      ((data['fields'] as Map?) ?? {}).map((k, v) => MapEntry('$k', '$v'));
  bool get ambiguous => status == 0;
  @override
  String toString() => message;
}

class Api extends ChangeNotifier {
  static final Api i = Api._();
  Api._();

  static const base = 'https://ticket.recruit.kayple.com';
  String? _access, _refresh;
  Map<String, dynamic>? user;
  Future<void>? _refreshing;

  bool get loggedIn => _refresh != null;

  Future<void> init() async {
    final p = await SharedPreferences.getInstance();
    _access = p.getString('at');
    _refresh = p.getString('rt');
    final u = p.getString('user');
    if (u != null) user = jsonDecode(u) as Map<String, dynamic>;
  }

  Future<void> _save(Map<String, dynamic> j) async {
    _access = j['accessToken'] as String;
    _refresh = j['refreshToken'] as String;
    if (j['user'] != null) user = j['user'] as Map<String, dynamic>;
    final p = await SharedPreferences.getInstance();
    await p.setString('at', _access!);
    await p.setString('rt', _refresh!);
    if (user != null) await p.setString('user', jsonEncode(user));
    notifyListeners();
  }

  Future<void> _clear() async {
    _access = null;
    _refresh = null;
    user = null;
    final p = await SharedPreferences.getInstance();
    await p.remove('at');
    await p.remove('rt');
    await p.remove('user');
    notifyListeners();
  }

  Future<void> _wait(int attempt) =>
      Future.delayed(Duration(milliseconds: 400 * (1 << attempt)));

  Future<void> _refreshToken() =>
      _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<void> _doRefresh() async {
    try {
      final j = await _req('POST', '/v1/auth/refresh',
          body: {'refreshToken': _refresh}) as Map<String, dynamic>;
      await _save(j);
    } on ApiException catch (e) {
      if (e.status == 401) await _clear();
      rethrow;
    }
  }

  /// 공통 요청. 429(Retry-After)/503/504는 서버가 처리하지 않은 것이므로 재시도,
  /// 타임아웃/네트워크 오류는 GET이거나 Idempotency-Key가 있을 때만 재시도.
  Future<dynamic> _req(String method, String path,
      {Map<String, dynamic>? body,
        bool auth = false,
        String? idemKey,
        int maxRetry = 3}) async {
    final retryUnknown = method == 'GET' || idemKey != null;
    for (var attempt = 0;; attempt++) {
      try {
        final headers = {
          'Content-Type': 'application/json',
          if (auth && _access != null) 'Authorization': 'Bearer $_access',
          if (idemKey != null) 'Idempotency-Key': idemKey,
        };
        final uri = Uri.parse('$base$path');
        final fut = method == 'GET'
            ? http.get(uri, headers: headers)
            : http.post(uri,
            headers: headers, body: body == null ? null : jsonEncode(body));
        final res = await fut.timeout(const Duration(seconds: 10));
        final text = utf8.decode(res.bodyBytes);
        final json = text.isEmpty ? null : jsonDecode(text);
        if (res.statusCode < 300) return json;

        final map = json is Map<String, dynamic> ? json : <String, dynamic>{};
        final ex = ApiException(res.statusCode, '${map['error'] ?? 'UNKNOWN'}',
            '${map['message'] ?? '오류가 발생했어요. 잠시 후 다시 시도해 주세요.'}', map);

        if (res.statusCode == 401 && auth) {
          if (_refresh != null && attempt < 2) {
            await _refreshToken();
            continue;
          }
          await _clear();
          throw ex;
        }
        if (res.statusCode == 429 &&
            ex.code != 'RESEND_TOO_SOON' &&
            attempt < maxRetry) {
          final s = int.tryParse(res.headers['retry-after'] ?? '') ?? 1;
          await Future.delayed(Duration(seconds: s.clamp(1, 10)));
          continue;
        }
        if ((res.statusCode == 503 || res.statusCode == 504) &&
            attempt < maxRetry) {
          await _wait(attempt);
          continue;
        }
        throw ex;
      } on TimeoutException {
        if (retryUnknown && attempt < maxRetry) {
          await _wait(attempt);
          continue;
        }
        throw ApiException(0, 'TIMEOUT', '응답이 지연되고 있어요. 잠시 후 다시 시도해 주세요.');
      } on SocketException {
        if (retryUnknown && attempt < maxRetry) {
          await _wait(attempt);
          continue;
        }
        throw ApiException(0, 'NETWORK', '네트워크 연결을 확인해 주세요.');
      } on http.ClientException {
        if (retryUnknown && attempt < maxRetry) {
          await _wait(attempt);
          continue;
        }
        throw ApiException(0, 'NETWORK', '네트워크 연결을 확인해 주세요.');
      } on FormatException {
        throw ApiException(0, 'BAD_RESPONSE', '서버 응답을 읽지 못했어요.');
      }
    }
  }

  Map<String, dynamic> _m(dynamic j) => j as Map<String, dynamic>;

  // 티켓
  Future<Map<String, dynamic>> popular() async =>
      _m(await _req('GET', '/v1/tickets/popular'));
  Future<Map<String, dynamic>> tickets({String? cursor, String? category}) async {
    final q = <String>[
      'limit=10',
      if (cursor != null) 'cursor=${Uri.encodeQueryComponent(cursor)}',
      if (category != null) 'category=$category',
    ];
    return _m(await _req('GET', '/v1/tickets?${q.join('&')}'));
  }
  Future<Map<String, dynamic>> ticket(String id) async =>
      _m(await _req('GET', '/v1/tickets/$id'));

  // 인증
  Future<Map<String, dynamic>> requestCode(String phone) async =>
      _m(await _req('POST', '/v1/auth/phone/request', body: {'phone': phone}));
  Future<String> verifyCode(String phone, String code) async {
    final r = _m(await _req('POST', '/v1/auth/phone/verify',
        body: {'phone': phone, 'code': code}));
    return r['verificationToken'] as String;
  }

  Future<bool> usernameAvailable(String username) async {
    final r = _m(await _req('GET',
        '/v1/auth/check-username?username=${Uri.encodeQueryComponent(username)}'));
    return r['available'] == true;
  }

  Future<void> signup(Map<String, dynamic> body) async =>
      _save(_m(await _req('POST', '/v1/auth/signup', body: body)));
  Future<void> login(String username, String password) async => _save(_m(
      await _req('POST', '/v1/auth/login',
          body: {'username': username, 'password': password})));

  Future<void> logout() async {
    final rt = _refresh;
    await _clear();
    if (rt != null) {
      try {
        await _req('POST', '/v1/auth/logout',
            body: {'refreshToken': rt}, maxRetry: 1);
      } catch (_) {}
    }
  }

  // 예약
  Future<Map<String, dynamic>> reserve(
      String ticketId, String showId, int qty, String idemKey) async =>
      _m(await _req('POST', '/v1/reservations',
          body: {'ticketId': ticketId, 'showId': showId, 'quantity': qty},
          auth: true,
          idemKey: idemKey));

  Future<List<Map<String, dynamic>>> myReservations() async {
    final r = _m(await _req('GET', '/v1/me/reservations', auth: true));
    return (r['items'] as List).cast<Map<String, dynamic>>();
  }
}