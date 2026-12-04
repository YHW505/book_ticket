import React, { useCallback, useEffect, useState } from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { ticketApi } from '../api/client';
import { MobileLayout } from '../components/MobileLayout';
import { useAuth } from '../context/AuthContext';
import { formatKstDateTime, formatPrice } from '../utils/format';

export const MyReservationsPage = () => {
  const navigate = useNavigate();
  const { user, logout } = useAuth();

  const [items, setItems] = useState([]);
  const [loading, setLoading] = useState(true);
  const [errorMsg, setErrorMsg] = useState(null);
  const [loggingOut, setLoggingOut] = useState(false);

  const loadReservations = useCallback(async () => {
    setLoading(true);
    setErrorMsg(null);
    try {
      const res = await ticketApi.getMyReservations();
      setItems(res.items || []);
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : '예약 내역을 불러오지 못했습니다.');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    loadReservations();
  }, [loadReservations]);

  const handleLogout = async () => {
    setLoggingOut(true);
    try {
      await logout();
      navigate('/', { replace: true });
    } finally {
      setLoggingOut(false);
    }
  };

  return (
    <MobileLayout
      title="내 예약"
      showBack
      backTo="/"
      rightSlot={
        <button
          type="button"
          disabled={loggingOut}
          onClick={handleLogout}
          className="text-xs font-semibold text-gray-500 hover:text-gray-900"
        >
          {loggingOut ? '로그아웃 중...' : '로그아웃'}
        </button>
      }
    >
      <div className="p-4 space-y-4 pb-10">
        <div className="flex items-center justify-between text-xs text-gray-600 bg-gray-50 px-3.5 py-2.5 rounded-xl">
          <span>
            <strong className="text-gray-900">{user?.name ?? '회원'}</strong> 님의 예약 내역입니다.
          </span>
          <button
            type="button"
            disabled={loggingOut}
            onClick={handleLogout}
            className="text-gray-500 underline hover:text-gray-900 shrink-0"
          >
            로그아웃
          </button>
        </div>

        {errorMsg && (
          <div className="p-3 rounded-lg bg-red-50 border border-red-200 text-xs text-red-700 flex items-center justify-between">
            <span>{errorMsg}</span>
            <button type="button" onClick={loadReservations} className="font-bold underline ml-2">
              재시도
            </button>
          </div>
        )}

        {loading ? (
          <div className="space-y-3 animate-pulse">
            {[1, 2, 3].map((n) => (
              <div key={n} className="h-24 rounded-xl bg-gray-200" />
            ))}
          </div>
        ) : items.length === 0 ? (
          <div className="py-12 text-center space-y-3">
            <p className="text-sm text-gray-500">아직 예약한 티켓이 없습니다.</p>
            <Link
              to="/"
              className="inline-block px-4 py-2 rounded-xl bg-blue-600 text-white text-xs font-bold"
            >
              티켓 둘러보기
            </Link>
          </div>
        ) : (
          <div className="space-y-3">
            {items.map((r) => {
              const isConfirmed = r.status === 'CONFIRMED';
              return (
                <div
                  key={r.id}
                  className="p-3 rounded-xl border border-gray-200 bg-white flex gap-3 items-start"
                >
                  <div className="w-16 h-20 rounded-lg overflow-hidden bg-slate-800 shrink-0 flex items-center justify-center">
                    {r.ticket?.posterUrl ? (
                      <img
                        src={r.ticket.posterUrl}
                        alt={r.ticket.title}
                        className="w-full h-full object-cover"
                      />
                    ) : (
                      <span className="text-[10px] font-bold text-white text-center px-1">
                        {r.ticket?.title}
                      </span>
                    )}
                  </div>

                  <div className="flex-1 min-w-0">
                    <span
                      className={`inline-block px-2 py-0.5 rounded text-[10px] font-bold ${
                        isConfirmed
                          ? 'bg-emerald-50 text-emerald-700'
                          : 'bg-gray-100 text-gray-600'
                      }`}
                    >
                      {isConfirmed ? '예약 확정' : '취소됨'}
                    </span>
                    <p className="text-sm font-bold text-gray-900 truncate mt-1">
                      {r.ticket?.title}
                    </p>
                    <p className="text-xs text-gray-500 mt-0.5">
                      {formatKstDateTime(r.show?.startsAt)}
                    </p>
                    <p className="text-xs text-gray-500 truncate">{r.ticket?.venue}</p>
                    <p className="text-xs font-bold text-gray-900 mt-1.5">
                      {r.quantity}매 · {formatPrice(r.totalPrice)}
                    </p>
                  </div>
                </div>
              );
            })}
          </div>
        )}
      </div>
    </MobileLayout>
  );
};