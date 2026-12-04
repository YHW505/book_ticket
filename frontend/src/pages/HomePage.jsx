import React, { useCallback, useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import { ticketApi } from '../api/client';
import { MobileLayout } from '../components/MobileLayout';
import { formatKstShortDate, formatPrice } from '../utils/format';

const CATEGORIES = [
  { label: '전체', value: '' },
  { label: '콘서트', value: 'CONCERT' },
  { label: '뮤지컬', value: 'MUSICAL' },
  { label: '전시', value: 'EXHIBITION' },
  { label: '스포츠', value: 'SPORTS' },
];

function StatusBadge({ status }) {
  if (status === 'SOLD_OUT') {
    return (
      <span className="inline-block px-1.5 py-0.5 text-[10px] font-bold rounded bg-gray-800 text-white">
        매진
      </span>
    );
  }
  if (status === 'COMING_SOON') {
    return (
      <span className="inline-block px-1.5 py-0.5 text-[10px] font-bold rounded bg-amber-100 text-amber-800">
        오픈 예정
      </span>
    );
  }
  return null;
}

export const HomePage = () => {
  const [popular, setPopular] = useState([]);
  const [tickets, setTickets] = useState([]);
  const [category, setCategory] = useState('');
  const [nextCursor, setNextCursor] = useState(null);
  const [loadingPopular, setLoadingPopular] = useState(true);
  const [loadingList, setLoadingList] = useState(true);
  const [loadingMore, setLoadingMore] = useState(false);
  const [errorMsg, setErrorMsg] = useState(null);

  const loadPopular = useCallback(async () => {
    setLoadingPopular(true);
    try {
      const res = await ticketApi.getPopular();
      setPopular((res.items || []).slice(0, 6));
    } catch {
      // 인기 티켓 실패 시 전체 티켓은 계속 노출
    } finally {
      setLoadingPopular(false);
    }
  }, []);

  const loadTickets = useCallback(async (selectedCategory) => {
    setLoadingList(true);
    setErrorMsg(null);
    try {
      const res = await ticketApi.getTickets({
        category: selectedCategory,
        limit: 10,
      });
      setTickets(res.items || []);
      setNextCursor(res.nextCursor ?? null);
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : '티켓 목록을 불러오지 못했습니다.');
    } finally {
      setLoadingList(false);
    }
  }, []);

  useEffect(() => {
    loadPopular();
  }, [loadPopular]);

  useEffect(() => {
    loadTickets(category);
  }, [category, loadTickets]);

  const handleLoadMore = async () => {
    if (!nextCursor || loadingMore) return;
    setLoadingMore(true);
    try {
      const res = await ticketApi.getTickets({
        category,
        limit: 10,
        cursor: nextCursor,
      });
      setTickets((prev) => [...prev, ...(res.items || [])]);
      setNextCursor(res.nextCursor ?? null);
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : '추가 목록을 불러오지 못했습니다.');
    } finally {
      setLoadingMore(false);
    }
  };

  return (
    <MobileLayout>
      <div className="p-4 space-y-6 pb-10">
        <section>
          <h2 className="text-base font-bold text-gray-900 mb-3">지금 인기 티켓</h2>
          {loadingPopular ? (
            <div className="flex gap-3 overflow-x-auto pb-1">
              {[1, 2, 3].map((n) => (
                <div key={n} className="w-32 shrink-0 animate-pulse">
                  <div className="h-40 rounded-lg bg-gray-200 mb-2" />
                  <div className="h-3.5 bg-gray-200 rounded w-3/4 mb-1" />
                  <div className="h-3 bg-gray-200 rounded w-1/2" />
                </div>
              ))}
            </div>
          ) : (
            <div className="flex gap-3 overflow-x-auto pb-2">
              {popular.map((item) => (
                <Link
                  key={item.id}
                  to={`/tickets/${item.id}`}
                  className="w-32 shrink-0 group block"
                >
                  <div className="relative h-40 rounded-lg overflow-hidden bg-slate-800 mb-2">
                    <span className="absolute top-2 left-2 z-10 w-5 h-5 rounded bg-blue-600 text-white text-[11px] font-bold flex items-center justify-center">
                      {item.rank}
                    </span>
                    {item.posterUrl ? (
                      <img
                        src={item.posterUrl}
                        alt={item.title}
                        className="w-full h-full object-cover group-hover:scale-105 transition-transform"
                      />
                    ) : (
                      <div className="w-full h-full flex items-center justify-center p-2 text-center text-xs font-semibold text-white">
                        {item.title}
                      </div>
                    )}
                  </div>
                  <p className="text-xs font-bold text-gray-900 line-clamp-1">{item.title}</p>
                  <p className="text-xs text-gray-600 mt-0.5">{formatPrice(item.minPrice)}~</p>
                  <div className="mt-1">
                    <StatusBadge status={item.status} />
                  </div>
                </Link>
              ))}
            </div>
          )}
        </section>

        <section>
          <h2 className="text-base font-bold text-gray-900 mb-3">전체 티켓</h2>

          <div className="flex gap-1.5 overflow-x-auto pb-3">
            {CATEGORIES.map((cat) => {
              const active = category === cat.value;
              return (
                <button
                  key={cat.label}
                  type="button"
                  onClick={() => setCategory(cat.value)}
                  className={`px-3 py-1.5 rounded-full text-xs font-semibold shrink-0 transition-colors ${
                    active
                      ? 'bg-blue-600 text-white'
                      : 'bg-gray-100 text-gray-700 hover:bg-gray-200'
                  }`}
                >
                  {cat.label}
                </button>
              );
            })}
          </div>

          {errorMsg && (
            <div className="p-3 rounded-lg bg-red-50 border border-red-200 text-xs text-red-700 mb-3 flex items-center justify-between gap-2">
              <span>{errorMsg}</span>
              <button
                type="button"
                onClick={() => loadTickets(category)}
                className="font-bold underline shrink-0"
              >
                재시도
              </button>
            </div>
          )}

          {loadingList ? (
            <div className="space-y-3">
              {[1, 2, 3, 4].map((n) => (
                <div key={n} className="flex gap-3 animate-pulse">
                  <div className="w-16 h-20 rounded-lg bg-gray-200 shrink-0" />
                  <div className="flex-1 space-y-2 py-1">
                    <div className="h-3 bg-gray-200 rounded w-1/4" />
                    <div className="h-4 bg-gray-200 rounded w-2/3" />
                    <div className="h-3 bg-gray-200 rounded w-1/2" />
                  </div>
                </div>
              ))}
            </div>
          ) : tickets.length === 0 ? (
            <p className="text-sm text-gray-500 py-8 text-center">표시할 티켓이 없습니다.</p>
          ) : (
            <div className="space-y-3">
              {tickets.map((t) => {
                const dateLabel = t.nextShowAt ? `${formatKstShortDate(t.nextShowAt)}부터` : '';
                return (
                  <Link
                    key={t.id}
                    to={`/tickets/${t.id}`}
                    className="flex gap-3 p-2 rounded-xl hover:bg-gray-50 transition-colors border border-transparent hover:border-gray-100"
                  >
                    <div className="w-16 h-20 rounded-lg overflow-hidden bg-slate-800 shrink-0 flex items-center justify-center">
                      {t.posterUrl ? (
                        <img
                          src={t.posterUrl}
                          alt={t.title}
                          className="w-full h-full object-cover"
                        />
                      ) : (
                        <span className="text-[11px] font-bold text-white px-1 text-center">
                          {t.categoryName}
                        </span>
                      )}
                    </div>
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center gap-1.5">
                        <span className="text-[11px] font-semibold text-blue-600">
                          {t.categoryName}
                        </span>
                        <StatusBadge status={t.status} />
                      </div>
                      <p className="text-sm font-bold text-gray-900 truncate mt-0.5">{t.title}</p>
                      <p className="text-xs text-gray-500 truncate mt-0.5">
                        {[t.venue, dateLabel].filter(Boolean).join(', ')}
                      </p>
                      <p className="text-xs font-bold text-gray-900 mt-1">
                        {formatPrice(t.minPrice)}~
                      </p>
                    </div>
                  </Link>
                );
              })}
            </div>
          )}

          {nextCursor && (
            <button
              type="button"
              onClick={handleLoadMore}
              disabled={loadingMore}
              className="mt-4 w-full py-2.5 rounded-lg border border-gray-300 text-xs font-semibold text-gray-700 hover:bg-gray-50 disabled:opacity-50"
            >
              {loadingMore ? '불러오는 중...' : '더 보기'}
            </button>
          )}
        </section>
      </div>
    </MobileLayout>
  );
};