import React, { useEffect, useState } from 'react';
import { Link, useLocation, useNavigate } from 'react-router-dom';
import { ApiClientError, ticketApi } from '../api/client';
import { MobileLayout } from '../components/MobileLayout';
import { useAuth } from '../context/AuthContext';

const USERNAME_REGEX = /^[a-z][a-z0-9]{3,19}$/;
const PASSWORD_REGEX = /^(?=.*[A-Za-z])(?=.*\d)[A-Za-z\d\W_]{8,64}$/;

export const SignupPage = () => {
  const navigate = useNavigate();
  const location = useLocation();
  const { setAuthSession } = useAuth();

  const intent = location.state || null;

  const [name, setName] = useState('');
  const [phone, setPhone] = useState('');
  const [code, setCode] = useState('');
  const [codeSent, setCodeSent] = useState(false);
  const [codeSecondsLeft, setCodeSecondsLeft] = useState(0);
  const [resendSecondsLeft, setResendSecondsLeft] = useState(0);
  const [verificationToken, setVerificationToken] = useState(null);
  const [phoneMessage, setPhoneMessage] = useState(null);
  const [phoneError, setPhoneError] = useState(null);

  const [username, setUsername] = useState('');
  const [usernameStatus, setUsernameStatus] = useState('idle');
  const [usernameMessage, setUsernameMessage] = useState(null);

  const [password, setPassword] = useState('');
  const [fieldErrors, setFieldErrors] = useState({});
  const [formError, setFormError] = useState(null);
  const [submitting, setSubmitting] = useState(false);

  useEffect(() => {
    if (codeSecondsLeft <= 0 && resendSecondsLeft <= 0) return;
    const timer = window.setInterval(() => {
      setCodeSecondsLeft((s) => (s > 0 ? s - 1 : 0));
      setResendSecondsLeft((s) => (s > 0 ? s - 1 : 0));
    }, 1000);
    return () => window.clearInterval(timer);
  }, [codeSecondsLeft, resendSecondsLeft]);

  const cleanPhone = phone.replace(/\D/g, '');

  const handleRequestCode = async () => {
    setPhoneError(null);
    setPhoneMessage(null);
    if (!/^010\d{8}$/.test(cleanPhone)) {
      setPhoneError('연락처는 010으로 시작하는 숫자 11자리로 입력해 주세요.');
      return;
    }

    try {
      const res = await ticketApi.requestPhoneCode(cleanPhone);
      setCodeSent(true);
      setVerificationToken(null);
      setCodeSecondsLeft(res.expiresIn || 180);
      setResendSecondsLeft(res.resendAfter || 30);
      setPhoneMessage('인증번호를 보냈습니다. (테스트 인증번호: 000000)');
    } catch (err) {
      if (err instanceof ApiClientError) {
        if (typeof err.body.retryAfter === 'number') {
          setResendSecondsLeft(err.body.retryAfter);
        }
        setPhoneError(err.message);
      } else {
        setPhoneError('인증번호 요청에 실패했습니다.');
      }
    }
  };

  const handleVerifyCode = async () => {
    setPhoneError(null);
    setPhoneMessage(null);
    if (!/^010\d{8}$/.test(cleanPhone)) {
      setPhoneError('연락처 11자리를 먼저 입력해 주세요.');
      return;
    }
    if (!code.trim()) {
      setPhoneError('인증번호를 입력해 주세요.');
      return;
    }

    try {
      const res = await ticketApi.verifyPhoneCode(cleanPhone, code.trim());
      setVerificationToken(res.verificationToken);
      setCodeSecondsLeft(0);
      setPhoneMessage('연락처 인증이 완료되었습니다.');
    } catch (err) {
      if (err instanceof ApiClientError) {
        const rem =
          typeof err.body.remainingAttempts === 'number'
            ? ` (남은 시도 횟수: ${err.body.remainingAttempts}회)`
            : '';
        setPhoneError(`${err.message}${rem}`);
      } else {
        setPhoneError('인증번호 확인에 실패했습니다.');
      }
    }
  };

  const handleCheckUsername = async () => {
    const trimmed = username.trim();
    setUsernameMessage(null);
    if (!USERNAME_REGEX.test(trimmed)) {
      setUsernameStatus('invalid');
      setUsernameMessage('영문 소문자로 시작하는 4~20자(영문 소문자, 숫자)로 입력해 주세요.');
      return;
    }

    try {
      const res = await ticketApi.checkUsername(trimmed);
      if (res.available) {
        setUsernameStatus('ok');
        setUsernameMessage('사용할 수 있는 아이디입니다.');
      } else {
        setUsernameStatus('taken');
        setUsernameMessage('이미 사용 중인 아이디입니다.');
      }
    } catch (err) {
      setUsernameStatus('invalid');
      setUsernameMessage(err instanceof Error ? err.message : '아이디 확인에 실패했습니다.');
    }
  };

  const handleSignup = async (e) => {
    e.preventDefault();
    setFormError(null);
    setFieldErrors({});

    if (!verificationToken) {
      setFormError('연락처 인증을 먼저 완료해 주세요.');
      return;
    }
    if (!PASSWORD_REGEX.test(password)) {
      setFormError('비밀번호는 영문과 숫자를 모두 넣어 8~64자로 입력해 주세요.');
      return;
    }

    setSubmitting(true);
    try {
      const auth = await ticketApi.signup({
        name: name.trim(),
        phone: cleanPhone,
        username: username.trim(),
        password,
        verificationToken,
      });
      setAuthSession(auth);

      if (intent?.returnTo) {
        navigate(intent.returnTo, {
          replace: true,
          state: { restoredDraft: intent.draft },
        });
      } else {
        navigate('/', { replace: true });
      }
    } catch (err) {
      if (err instanceof ApiClientError) {
        if (err.body.fields) {
          setFieldErrors(err.body.fields);
        }
        setFormError(err.message);
      } else {
        setFormError('회원가입 중 오류가 발생했습니다.');
      }
    } finally {
      setSubmitting(false);
    }
  };

  const mm = String(Math.floor(codeSecondsLeft / 60)).padStart(2, '0');
  const ss = String(codeSecondsLeft % 60).padStart(2, '0');

  return (
    <MobileLayout title="회원가입" showBack>
      <div className="p-5 pb-10">
        <h1 className="text-xl font-extrabold text-gray-900">회원가입</h1>
        <p className="text-xs text-gray-500 mt-1">
          연락처 인증 뒤 아이디와 비밀번호를 정해 주세요.
        </p>

        <form onSubmit={handleSignup} className="mt-5 space-y-4">
          <div>
            <label className="block text-xs font-bold text-gray-700 mb-1">이름</label>
            <input
              type="text"
              value={name}
              onChange={(e) => setName(e.target.value)}
              placeholder="홍길동"
              maxLength={20}
              required
              className="w-full px-3.5 py-2.5 rounded-xl border border-gray-300 text-sm focus:outline-none focus:border-blue-600"
            />
            {fieldErrors.name && (
              <p className="text-[11px] text-red-600 mt-1">{fieldErrors.name}</p>
            )}
          </div>

          <div>
            <label className="block text-xs font-bold text-gray-700 mb-1">연락처</label>
            <div className="flex gap-2">
              <input
                type="tel"
                value={phone}
                onChange={(e) => {
                  setPhone(e.target.value);
                  setVerificationToken(null);
                }}
                placeholder="01012345678"
                required
                className="flex-1 px-3.5 py-2.5 rounded-xl border border-gray-300 text-sm focus:outline-none focus:border-blue-600"
              />
              <button
                type="button"
                disabled={resendSecondsLeft > 0}
                onClick={handleRequestCode}
                className="px-3 py-2.5 rounded-xl border border-blue-600 text-blue-600 text-xs font-bold shrink-0 disabled:border-gray-300 disabled:text-gray-400"
              >
                {resendSecondsLeft > 0
                  ? `${resendSecondsLeft}초 후 재발송`
                  : codeSent
                    ? '다시 받기'
                    : '인증 요청'}
              </button>
            </div>
            {fieldErrors.phone && (
              <p className="text-[11px] text-red-600 mt-1">{fieldErrors.phone}</p>
            )}
          </div>

          <div>
            <label className="block text-xs font-bold text-gray-700 mb-1">인증번호</label>
            <div className="flex gap-2">
              <div className="flex-1 flex items-center px-3.5 py-2.5 rounded-xl border border-gray-300 bg-white focus-within:border-blue-600">
                <input
                  type="text"
                  value={code}
                  onChange={(e) => setCode(e.target.value)}
                  placeholder="000000"
                  maxLength={6}
                  className="w-full text-sm focus:outline-none"
                />
                {codeSecondsLeft > 0 && (
                  <span className="text-xs font-semibold text-blue-600 ml-2 shrink-0">
                    {mm}:{ss}
                  </span>
                )}
              </div>
              <button
                type="button"
                disabled={Boolean(verificationToken)}
                onClick={handleVerifyCode}
                className="px-4 py-2.5 rounded-xl bg-gray-900 text-white text-xs font-bold shrink-0 disabled:bg-emerald-600"
              >
                {verificationToken ? '인증 완료' : '확인'}
              </button>
            </div>
            {phoneMessage && (
              <p
                className={`text-[11px] mt-1 font-medium ${
                  verificationToken ? 'text-emerald-600' : 'text-blue-600'
                }`}
              >
                {phoneMessage}
              </p>
            )}
            {phoneError && <p className="text-[11px] text-red-600 mt-1">{phoneError}</p>}
          </div>

          <div>
            <label className="block text-xs font-bold text-gray-700 mb-1">아이디</label>
            <div className="flex gap-2">
              <input
                type="text"
                value={username}
                onChange={(e) => {
                  setUsername(e.target.value);
                  setUsernameStatus('idle');
                  setUsernameMessage(null);
                }}
                placeholder="영문 소문자, 숫자 4~20자"
                required
                className="flex-1 px-3.5 py-2.5 rounded-xl border border-gray-300 text-sm focus:outline-none focus:border-blue-600"
              />
              <button
                type="button"
                onClick={handleCheckUsername}
                className="px-3 py-2.5 rounded-xl border border-gray-300 text-xs font-bold text-gray-700 hover:bg-gray-50 shrink-0"
              >
                중복 확인
              </button>
            </div>
            {usernameMessage && (
              <p
                className={`text-[11px] mt-1 font-medium ${
                  usernameStatus === 'ok' ? 'text-emerald-600' : 'text-red-600'
                }`}
              >
                {usernameMessage}
              </p>
            )}
            {fieldErrors.username && (
              <p className="text-[11px] text-red-600 mt-1">{fieldErrors.username}</p>
            )}
          </div>

          <div>
            <label className="block text-xs font-bold text-gray-700 mb-1">비밀번호</label>
            <input
              type="password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              placeholder="영문, 숫자 포함 8~64자"
              required
              className="w-full px-3.5 py-2.5 rounded-xl border border-gray-300 text-sm focus:outline-none focus:border-blue-600"
            />
            {fieldErrors.password && (
              <p className="text-[11px] text-red-600 mt-1">{fieldErrors.password}</p>
            )}
          </div>

          {formError && (
            <p className="text-xs font-medium text-red-600 bg-red-50 p-2.5 rounded-lg">
              {formError}
            </p>
          )}

          <button
            type="submit"
            disabled={submitting}
            className="w-full py-3 rounded-xl bg-blue-600 text-white text-sm font-bold hover:bg-blue-700 disabled:opacity-50"
          >
            {submitting ? '가입 처리 중...' : '가입하기'}
          </button>
        </form>

        <div className="mt-6 text-center text-xs text-gray-500">
          이미 회원이신가요?{' '}
          <Link to="/login" state={intent} className="font-bold text-blue-600 hover:underline">
            로그인
          </Link>
        </div>
      </div>
    </MobileLayout>
  );
};