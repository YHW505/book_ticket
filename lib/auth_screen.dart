import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'api.dart';
import 'common.dart';

/// 성공하면 pop(true) -> 호출한 화면(티켓 상세 등)으로 그대로 복귀
class LoginScreen extends StatefulWidget {
  final bool notice; // 예약하기를 눌러서 온 경우 안내 문구 표시
  const LoginScreen({super.key, this.notice = false});
  @override
  State<LoginScreen> createState() => _LoginState();
}

class _LoginState extends State<LoginScreen> {
  final _id = TextEditingController();
  final _pw = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _login() async {
    if (_busy) return;
    if (_id.text.trim().isEmpty || _pw.text.isEmpty) {
      setState(() => _error = '아이디와 비밀번호를 입력해 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.i.login(_id.text.trim(), _pw.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _error = friendly(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signup() async {
    final ok = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => const SignupScreen()));
    if (ok == true && mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('로그인')),
    body: SafeArea(
      child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
        const Text('로그인', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        const Text('아이디와 비밀번호를 입력해 주세요.',
            style: TextStyle(fontSize: 13, color: kSub)),
        if (widget.notice) ...[
          const SizedBox(height: 16),
          const InfoBox('예약을 계속하려면 로그인해 주세요. 로그인하면 보던 티켓으로 돌아갑니다.'),
        ],
        const SizedBox(height: 22),
        Field(
            '아이디',
            TextField(
              controller: _id,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(hintText: '아이디'),
            )),
        const SizedBox(height: 16),
        Field(
            '비밀번호',
            TextField(
              controller: _pw,
              obscureText: true,
              onSubmitted: (_) => _login(),
              decoration: const InputDecoration(hintText: '비밀번호'),
            )),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_error!, style: const TextStyle(color: kRed, fontSize: 12.5)),
          ),
        const SizedBox(height: 20),
        PrimaryButton('로그인', loading: _busy, onPressed: _login),
        const SizedBox(height: 12),
        LinkRow('아직 회원이 아니신가요? ', '회원가입', _signup),
      ]),
    ),
  );
}

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});
  @override
  State<SignupScreen> createState() => _SignupState();
}

class _SignupState extends State<SignupScreen> {
  static final _userRe = RegExp(r'^[a-z][a-z0-9]{3,19}$');
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  final _user = TextEditingController();
  final _pw = TextEditingController();

  bool _codeSent = false, _sending = false, _verifying = false, _busy = false;
  String? _token;
  int _cooldown = 0, _expire = 0;
  Timer? _timer, _uTimer;
  bool? _avail;
  bool _checking = false;
  String? _codeMsg;
  Map<String, String> _errs = {};

  String get _digits => _phone.text.replaceAll('-', '');
  bool get _phoneOk => RegExp(r'^010\d{8}$').hasMatch(_digits);
  bool get _verified => _token != null;

  @override
  void dispose() {
    _timer?.cancel();
    _uTimer?.cancel();
    super.dispose();
  }

  void _startTimer(int cool, int exp) {
    _timer?.cancel();
    setState(() {
      _cooldown = cool;
      _expire = exp;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {
        if (_cooldown > 0) _cooldown--;
        if (_expire > 0 && !_verified) _expire--;
      });
      if (_cooldown <= 0 && (_expire <= 0 || _verified)) t.cancel();
    });
  }

  Future<void> _requestCode() async {
    if (!_phoneOk || _sending || _cooldown > 0) return;
    setState(() {
      _sending = true;
      _errs.remove('phone');
    });
    try {
      final r = await Api.i.requestCode(_digits);
      setState(() {
        _codeSent = true;
        _token = null;
        _code.clear();
        _codeMsg = null;
      });
      _startTimer((r['resendAfter'] as int?) ?? 30, (r['expiresIn'] as int?) ?? 180);
    } on ApiException catch (e) {
      if (e.code == 'RESEND_TOO_SOON') {
        _startTimer((e.data['retryAfter'] as int?) ?? 30, _expire);
      }
      if (mounted) setState(() => _errs['phone'] = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _verify() async {
    if (_code.text.length != 6 || _verifying || _verified) return;
    setState(() {
      _verifying = true;
      _codeMsg = null;
    });
    try {
      final t = await Api.i.verifyCode(_digits, _code.text);
      if (mounted) setState(() => _token = t);
    } on ApiException catch (e) {
      var msg = e.message;
      if (e.code == 'CODE_MISMATCH' && e.data['remainingAttempts'] != null) {
        msg = '$msg (남은 횟수 ${e.data['remainingAttempts']}회)';
      }
      if (!mounted) return;
      setState(() {
        _codeMsg = msg;
        if (e.code == 'CODE_EXPIRED' || e.code == 'TOO_MANY_ATTEMPTS') _expire = 0;
        if (e.code == 'CODE_NOT_REQUESTED') _codeSent = false;
      });
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  void _onUserChanged(String v) {
    _uTimer?.cancel();
    setState(() {
      _errs.remove('username');
      _avail = null;
      _checking = false;
    });
    if (!_userRe.hasMatch(v)) return;
    _uTimer = Timer(const Duration(milliseconds: 500), () => _checkUser(v));
  }

  Future<void> _checkUser(String v) async {
    if (!mounted) return;
    setState(() => _checking = true);
    try {
      final ok = await Api.i.usernameAvailable(v);
      if (!mounted || _user.text != v) return;
      setState(() {
        _avail = ok;
        _checking = false;
      });
    } catch (_) {
      if (mounted && _user.text == v) setState(() => _checking = false);
    }
  }

  Future<void> _submit() async {
    if (_busy) return;
    final e = <String, String>{};
    final n = _name.text.trim();
    if (n.length < 2 || n.length > 20) e['name'] = '이름은 2~20자로 입력해 주세요.';
    if (!_phoneOk) {
      e['phone'] = '010으로 시작하는 숫자 11자리를 입력해 주세요.';
    } else if (!_verified) {
      e['phone'] = '연락처 인증을 완료해 주세요.';
    }
    if (!_userRe.hasMatch(_user.text)) {
      e['username'] = '영문 소문자로 시작하는 4~20자(영문 소문자, 숫자)로 입력해 주세요.';
    } else if (_avail == false) {
      e['username'] = '이미 사용 중인 아이디입니다.';
    }
    final pw = _pw.text;
    if (pw.length < 8 ||
        pw.length > 64 ||
        !RegExp(r'[A-Za-z]').hasMatch(pw) ||
        !RegExp(r'\d').hasMatch(pw)) {
      e['password'] = '영문과 숫자를 모두 넣어 8~64자로 입력해 주세요.';
    }
    setState(() => _errs = e);
    if (e.isNotEmpty) return;

    setState(() => _busy = true);
    try {
      await Api.i.signup({
        'name': n,
        'phone': _digits,
        'username': _user.text,
        'password': pw,
        'verificationToken': _token,
      });
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (ex) {
      if (!mounted) return;
      setState(() {
        if (ex.code == 'PHONE_NOT_VERIFIED' || ex.code == 'VERIFICATION_EXPIRED') {
          _token = null;
          _codeSent = false;
          _errs['phone'] = ex.message;
        } else if (ex.code == 'USERNAME_TAKEN') {
          _avail = false; // 같은 verificationToken으로 다시 가입 가능
          _errs['username'] = ex.fields['username'] ?? ex.message;
        } else if (ex.fields.isNotEmpty) {
          _errs = {..._errs, ...ex.fields};
        }
      });
      if (ex.fields.isEmpty && ex.code != 'USERNAME_TAKEN') toast(context, ex.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _userNote() {
    if (_errs['username'] != null) return Note(_errs['username']!, kRed);
    final u = _user.text;
    if (u.isEmpty) return const SizedBox.shrink();
    if (!_userRe.hasMatch(u)) {
      return const Note('영문 소문자로 시작하는 4~20자(영문 소문자, 숫자)로 입력해 주세요.', kRed);
    }
    if (_checking) return const Note('확인 중입니다...', kSub);
    if (_avail == true) return const Note('사용할 수 있는 아이디입니다.', kGreen);
    if (_avail == false) return const Note('이미 사용 중인 아이디입니다.', kRed);
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final phoneBtn = _verified
        ? '인증 완료'
        : (_cooldown > 0 ? '다시 받기 $_cooldown초' : (_codeSent ? '다시 받기' : '인증번호 받기'));
    final phoneBtnOn = !_verified && _phoneOk && !_sending && _cooldown <= 0;

    return Scaffold(
      appBar: AppBar(title: const Text('회원가입')),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 24), children: [
          const Text('회원가입', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          const Text('연락처 인증 뒤 아이디와 비밀번호를 정해 주세요.',
              style: TextStyle(fontSize: 13, color: kSub)),
          const SizedBox(height: 22),
          Field(
              '이름',
              TextField(
                controller: _name,
                maxLength: 20,
                onChanged: (_) => setState(() => _errs.remove('name')),
                decoration: const InputDecoration(hintText: '홍길동', counterText: ''),
              )),
          if (_errs['name'] != null) Note(_errs['name']!, kRed),
          const SizedBox(height: 16),
          Field(
            '연락처',
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: TextField(
                  controller: _phone,
                  enabled: !_verified,
                  keyboardType: TextInputType.number,
                  inputFormatters: [PhoneFormatter()],
                  onChanged: (_) => setState(() {
                    _errs.remove('phone');
                    if (_codeSent) {
                      _codeSent = false;
                      _code.clear();
                      _cooldown = 0;
                      _expire = 0;
                      _timer?.cancel();
                    }
                  }),
                  style: TextStyle(color: _verified ? kSub : kText),
                  decoration: InputDecoration(
                      hintText: '010-1234-5678',
                      filled: _verified,
                      fillColor: kBox),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                  width: 104,
                  child: OutlineBtn(phoneBtn,
                      height: 48, onPressed: phoneBtnOn ? _requestCode : null)),
            ]),
          ),
          if (_errs['phone'] != null) Note(_errs['phone']!, kRed),
          if (_codeSent || _verified) ...[
            const SizedBox(height: 16),
            Field(
              '인증번호',
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: TextField(
                    controller: _code,
                    enabled: !_verified,
                    keyboardType: TextInputType.number,
                    maxLength: 6,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    onChanged: (_) => setState(() => _codeMsg = null),
                    decoration: InputDecoration(
                      hintText: '인증번호 6자리',
                      counterText: '',
                      filled: _verified,
                      fillColor: kBox,
                      suffix: _verified
                          ? null
                          : Text(mmss(_expire),
                          style: const TextStyle(
                              color: kRed, fontSize: 12.5, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 64,
                  child: PrimaryButton('확인',
                      height: 48,
                      loading: _verifying,
                      onPressed: (!_verified && _code.text.length == 6) ? _verify : null),
                ),
              ]),
            ),
            if (_verified)
              const Note('연락처 인증이 완료되었습니다.', kGreen)
            else if (_codeMsg != null)
              Note(_codeMsg!, kRed)
            else if (_expire <= 0)
                const Note('인증번호가 만료되었습니다. 다시 받아 주세요.', kRed)
              else
                const Note('인증번호를 보냈습니다. 3분 안에 입력해 주세요.', kSub),
          ],
          const SizedBox(height: 16),
          Field(
              '아이디',
              TextField(
                controller: _user,
                autocorrect: false,
                maxLength: 20,
                onChanged: _onUserChanged,
                decoration: const InputDecoration(hintText: '영문 소문자, 숫자 4~20자', counterText: ''),
              )),
          _userNote(),
          const SizedBox(height: 16),
          Field(
              '비밀번호',
              TextField(
                controller: _pw,
                obscureText: true,
                maxLength: 64,
                onChanged: (_) => setState(() => _errs.remove('password')),
                decoration:
                const InputDecoration(hintText: '영문, 숫자 포함 8자 이상', counterText: ''),
              )),
          if (_errs['password'] != null) Note(_errs['password']!, kRed),
          const SizedBox(height: 22),
          PrimaryButton('가입하기', loading: _busy, onPressed: _submit),
          const SizedBox(height: 12),
          LinkRow('이미 회원이신가요? ', '로그인', () => Navigator.pop(context)),
        ]),
      ),
    );
  }
}