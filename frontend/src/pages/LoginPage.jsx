import React, { useState } from 'react';
import { Link, useLocation, useNavigate } from 'react-router-dom';
import { ApiClientError, ticketApi } from '../api/client';
import { MobileLayout } from '../components/MobileLayout';
import { useAuth } from '../context/AuthContext';

export const LoginPage = () => {
  const navigate = useNavigate();
  const location = useLocation();
  const { setAuthSession } = useAuth();

  const intent = location.state || null;

  const [username, setUsername] = useState('');
  const [password, setPassword] = useState('');
  const [errorMsg, setErrorMsg] = useState(null);
  const [submitting, setSubmitting] = useState(false);

  const handleSubmit = async (e) => {
    e.preventDefault();
    setErrorMsg(null);
    setSubmitting(true);

    try {
      const auth = await ticketApi.login(username.trim(), password);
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
        if (err.code === 'INVALID_CREDENTIALS') {
          setErrorMsg('아이디 또는 비밀번호가 올바르지 않습니다.');
        } else if (err.code === 'TOO_MANY_ATTEMPTS') {
          const sec = err.body.retryAfter;
          setErrorMsg(
            sec
              ? `로그인 시도 횟수를 초과했습니다. ${sec}초 뒤에 다시 시도해 주세요.`
              : '로그인 시도 횟수를 초과했습니다. 잠시 뒤에 다시 시도해 주세요.',
          );
        } else {
          setErrorMsg(err.message);
        }
      } else {
        setErrorMsg('로그인 중 오류가 발생했습니다.');
      }
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <MobileLayout title="로그인" showBack>
      <div className="p-5 flex-1 flex flex-col justify-between">
        <div>
          <h1 className="text-xl font-extrabold text-gray-900">로그인</h1>
          <p className="text-xs text-gray-500 mt-1">아이디와 비밀번호를 입력해 주세요.</p>

          {intent?.returnTo && (
            <div className="mt-4 p-3 rounded-xl bg-blue-50 border border-blue-100 text-xs text-blue-800 leading-relaxed">
              예약을 계속하려면 로그인해 주세요. 로그인하면 보던 티켓으로 돌아갑니다.
            </div>
          )}

          <form onSubmit={handleSubmit} className="mt-5 space-y-4">
            <div>
              <label className="block text-xs font-bold text-gray-700 mb-1.5">아이디</label>
              <input
                type="text"
                value={username}
                onChange={(e) => setUsername(e.target.value)}
                placeholder="아이디"
                required
                className="w-full px-3.5 py-2.5 rounded-xl border border-gray-300 text-sm focus:outline-none focus:border-blue-600"
              />
            </div>

            <div>
              <label className="block text-xs font-bold text-gray-700 mb-1.5">비밀번호</label>
              <input
                type="password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                placeholder="비밀번호"
                required
                className="w-full px-3.5 py-2.5 rounded-xl border border-gray-300 text-sm focus:outline-none focus:border-blue-600"
              />
            </div>

            {errorMsg && (
              <p className="text-xs font-medium text-red-600 bg-red-50 p-2.5 rounded-lg">
                {errorMsg}
              </p>
            )}

            <button
              type="submit"
              disabled={submitting}
              className="w-full py-3 rounded-xl bg-blue-600 text-white text-sm font-bold hover:bg-blue-700 disabled:opacity-50"
            >
              {submitting ? '로그인 중...' : '로그인'}
            </button>
          </form>

          <div className="mt-6 text-center text-xs text-gray-500">
            아직 회원이 아니신가요?{' '}
            <Link
              to="/signup"
              state={intent}
              className="font-bold text-blue-600 hover:underline"
            >
              회원가입
            </Link>
          </div>
        </div>
      </div>
    </MobileLayout>
  );
};