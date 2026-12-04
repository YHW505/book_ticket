import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { useLocation, useNavigate, useParams } from 'react-router-dom';
import { ApiClientError, ticketApi } from '../api/client';
import { MobileLayout } from '../components/MobileLayout';
import { useAuth } from '../context/AuthContext';
import { createIdempotencyKey, formatKstDateTime, formatPrice } from '../utils/format';

export const TicketDetailPage = () => {
  const { id } = useParams();
  const navigate = useNavigate();
  const location = useLocation();
  const { isAuthenticated } = useAuth();

  const state = location.state || null;

  const [ticket, setTicket] = useState(null);
  const [selectedShowId, setSelectedShowId] = useState('');
  const [quantity, setQuantity] = useState(1);
  const [bannerNotice, setBannerNotice] = useState(
    state?.restoredDraft?.authNotice ?? null,
  );
  const [errorMsg, setErrorMsg] = useState(null);
  const [loading, setLoading] = useState(true);
  const [submitting, setSubmitting] = useState(false);
  const [idempotencyKey, setIdempotencyKey] = useState(() => createIdempotencyKey());

  const fetchDetail = useCallback(async () => {
    if (!id) return;
    setLoading(true);
    setErrorMsg(null);
    try {
      const data = await ticketApi.getTicketDetail(id);
      setTicket(data);

      const preferredShowId = state?.restoredDraft?.showId;
      const availableShows = (data.shows || []).filter((s) => s.remaining > 0);
      const matched =
        (data.shows || []).find((s) => s.id === preferredShowId && s.remaining > 0) ??
        availableShows[0] ??
        (data.shows || [])[0];

      if (matched) {
        setSelectedShowId(matched.id);
        const maxAllowed = Math.max(1, Math.min(data.maxPerOrder || 4, matched.remaining));
        const desiredQty = state?.restoredDraft?.quantity ?? 1;
        setQuantity(Math.min(Math.max(1, desiredQty), maxAllowed));
      }
    } catch (err) {
      setErrorMsg(err instanceof Error ? err.message : '티켓 정보를 불러오지 못했습니다.');
    } finally {
      setLoading(false);
    }
  }, [id, state?.restoredDraft?.quantity, state?.restoredDraft?.showId]);

  useEffect(() => {
    fetchDetail();
  }, [fetchDetail]);

  const selectedShow = useMemo(
    () => (ticket?.shows || []).find((s) => s.id === selectedShowId) ?? null,
    [ticket, selectedShowId],
  );

  const maxSelectableQty = useMemo(() => {
    if (!ticket || !selectedShow) return 1;
    return Math.max(0, Math.min(ticket.maxPerOrder || 4, selectedShow.remaining));
  }, [ticket, selectedShow]);

  useEffect(() => {
    if (maxSelectableQty > 0 && quantity > maxSelectableQty) {
      setQuantity(maxSelectableQty);
    }
  }, [maxSelectableQty, quantity]);

  const totalPrice = useMemo(() => {
    if (!selectedShow) return 0;
    return selectedShow.price * quantity;
  }, [selectedShow, quantity]);

  const priceRangeText = useMemo(() => {
    if (!ticket) return '';
    if (!ticket.shows || !ticket.shows.length) return `${formatPrice(ticket.minPrice)}~`;
    const prices = ticket.shows.map((s) => s.price);
    const min = Math.min(...prices);
    const max = Math.max(...prices);
    return min === max ? formatPrice(min) : `${formatPrice(min)} - ${formatPrice(max)}`;
  }, [ticket]);

  const canReserve =
    Boolean(ticket) &&
    ticket?.status === 'ON_SALE' &&
    Boolean(selectedShow) &&
    (selectedShow?.remaining ?? 0) > 0 &&
    maxSelectableQty > 0;

  const handleReserveClick = async () => {
    if (!ticket || !selectedShow) return;
    setErrorMsg(null);

    if (!isAuthenticated) {
      navigate('/login', {
        state: {
          returnTo: `/tickets/${ticket.id}`,
          draft: {
            showId: selectedShow.id,
            quantity,
            authNotice: '로그인되었습니다. 예약을 이어서 진행해 주세요.',
          },
        },
      });
      return;
    }

    setSubmitting(true);
    try {
      const created = await ticketApi.createReservation(
        {
          ticketId: ticket.id,
          showId: selectedShow.id,
          quantity,
        },
        idempotencyKey,
      );
      setIdempotencyKey(createIdempotencyKey());
      navigate('/reservations/complete', {
        state: { reservation: created },
      });
    } catch (err) {
      if (err instanceof ApiClientError) {
        if (err.code === 'SOLD_OUT') {
          setErrorMsg('선택한 회차가 매진되었습니다. 다른 회차를 확인해 주세요.');
        } else if (err.code === 'NOT_ENOUGH_SEATS') {
          const rem = err.body.remaining;
          setErrorMsg(
            typeof rem === 'number'
              ? `남은 좌석이 부족합니다. (현재 잔여 ${rem}석)`
              : err.message,
          );
        } else if (err.code === 'NOT_ON_SALE_YET') {
          const openText = err.body.saleOpensAt
            ? ` (오픈 시각: ${formatKstDateTime(err.body.saleOpensAt)})`
            : '';
          setErrorMsg(`아직 예매가 열리지 않았습니다.${openText}`);
        } else {
          setErrorMsg(err.message);
        }
        fetchDetail();
      } else {
        setErrorMsg('예약 처리 중 오류가 발생했습니다.');
      }
    } finally {
      setSubmitting(false);
    }
  };

  return (
    <MobileLayout title="티켓 상세" showBack backTo="/">
      {loading ? (
        <div className="p-4 space-y-4 animate-pulse">
          <div className="h-36 rounded-xl bg-gray-200" />
          <div className="h-5 rounded bg-gray-200 w-2/3" />
          <div className="h-24 rounded-xl bg-gray-200" />
        </div>
      ) : !ticket ? (
        <div className="p-6 text-center space-y-3">
          <p className="text-sm text-gray-600">{errorMsg || '티켓을 찾을 수 없습니다.'}</p>
          <button
            type="button"
            onClick={() => navigate('/')}
            className="px-4 py-2 rounded-lg bg-blue-600 text-white text-xs font-semibold"
          >
            메인으로 돌아가기
          </button>
        </div>
      ) : (
        <div className="flex-1 flex flex-col justify-between pb-6">
          <div className="p-4 space-y-5">
            {bannerNotice && (
              <div className="p-3 rounded-lg bg-blue-50 border border-blue-200 text-xs font-medium text-blue-800 flex items-center justify-between">
                <span>{bannerNotice}</span>
                <button
                  type="button"
                  onClick={() => setBannerNotice(null)}
                  className="text-blue-600 font-bold ml-2"
                >
                  닫기
                </button>
              </div>
            )}

            <div className="flex gap-3.5">
              <div className="w-24 h-32 rounded-xl overflow-hidden bg-slate-800 shrink-0 flex items-center justify-center">
                {ticket.posterUrl ? (
                  <img
                    src={ticket.posterUrl}
                    alt={ticket.title}
                    className="w-full h-full object-cover"
                  />
                ) : (
                  <span className="text-xs font-bold text-white text-center px-2">
                    {ticket.title}
                  </span>
                )}
              </div>
              <div className="min-w-0 flex-1">
                <span className="text-xs font-semibold text-blue-600">{ticket.categoryName}</span>
                <h1 className="text-base font-bold text-gray-900 mt-0.5 leading-snug">
                  {ticket.title}
                </h1>
                <p className="text-xs text-gray-500 mt-1">{ticket.venue}</p>
                <p className="text-xs font-bold text-gray-900 mt-1.5">{priceRangeText}</p>
                {ticket.status === 'COMING_SOON' && ticket.saleOpensAt && (
                  <p className="text-[11px] font-medium text-amber-700 mt-1">
                    예매 오픈: {formatKstDateTime(ticket.saleOpensAt)}
                  </p>
                )}
              </div>
            </div>

            <p className="text-xs text-gray-600 leading-relaxed whitespace-pre-line">
              {ticket.description}
            </p>

            <section className="space-y-2">
              <h2 className="text-sm font-bold text-gray-900">회차 선택</h2>
              <div className="space-y-2">
                {(ticket.shows || []).map((show) => {
                  const isSoldOut = show.remaining <= 0;
                  const isSelected = show.id === selectedShowId;
                  return (
                    <button
                      key={show.id}
                      type="button"
                      disabled={isSoldOut || ticket.status !== 'ON_SALE'}
                      onClick={() => {
                        setSelectedShowId(show.id);
                        setErrorMsg(null);
                      }}
                      className={`w-full p-3 rounded-xl border text-left flex items-center justify-between transition-colors ${
                        isSelected
                          ? 'border-blue-600 bg-blue-50/60'
                          : 'border-gray-200 bg-white hover:bg-gray-50'
                      } disabled:opacity-50 disabled:bg-gray-50`}
                    >
                      <div className="flex items-center gap-2.5">
                        <span
                          className={`w-4 h-4 rounded-full border flex items-center justify-center ${
                            isSelected ? 'border-blue-600' : 'border-gray-300'
                          }`}
                        >
                          {isSelected && <span className="w-2 h-2 rounded-full bg-blue-600" />}
                        </span>
                        <div>
                          <p className="text-xs font-bold text-gray-900">
                            {formatKstDateTime(show.startsAt)}
                          </p>
                          <p className="text-[11px] text-gray-500">
                            {isSoldOut ? '매진' : `잔여 ${show.remaining}석`}
                          </p>
                        </div>
                      </div>
                      <span className="text-xs font-bold text-gray-900">
                        {formatPrice(show.price)}
                      </span>
                    </button>
                  );
                })}
              </div>
            </section>

            <section className="space-y-2">
              <h2 className="text-sm font-bold text-gray-900">매수</h2>
              <div className="flex items-center justify-between p-3 rounded-xl border border-gray-200">
                <span className="text-xs text-gray-600">
                  한 번에 {ticket.maxPerOrder}매까지
                </span>
                <div className="flex items-center gap-3">
                  <button
                    type="button"
                    disabled={quantity <= 1}
                    onClick={() => setQuantity((q) => Math.max(1, q - 1))}
                    className="w-7 h-7 rounded-md border border-gray-300 text-sm font-bold text-gray-700 disabled:opacity-40"
                  >
                    -
                  </button>
                  <span className="text-sm font-bold w-5 text-center">{quantity}</span>
                  <button
                    type="button"
                    disabled={quantity >= maxSelectableQty}
                    onClick={() => setQuantity((q) => Math.min(maxSelectableQty, q + 1))}
                    className="w-7 h-7 rounded-md border border-gray-300 text-sm font-bold text-gray-700 disabled:opacity-40"
                  >
                    +
                  </button>
                </div>
              </div>
            </section>

            <div className="p-3 rounded-xl bg-gray-50 text-[11px] text-gray-500 leading-relaxed whitespace-pre-line space-y-1">
              <p>{ticket.notice}</p>
              <p>과제용 데이터이며 실제 결제나 발권은 이루어지지 않습니다.</p>
            </div>

            {errorMsg && (
              <div className="p-3 rounded-lg bg-red-50 border border-red-200 text-xs text-red-700 font-medium">
                {errorMsg}
              </div>
            )}
          </div>

          <div className="px-4 pt-3 border-t border-gray-100 flex items-center justify-between gap-3 bg-white">
            <div>
              <p className="text-[11px] text-gray-500">총 결제 금액</p>
              <p className="text-base font-extrabold text-blue-600">{formatPrice(totalPrice)}</p>
            </div>
            <button
              type="button"
              disabled={!canReserve || submitting}
              onClick={handleReserveClick}
              className="px-6 py-3 rounded-xl bg-blue-600 text-white text-sm font-bold hover:bg-blue-700 disabled:bg-gray-300 disabled:cursor-not-allowed"
            >
              {submitting
                ? '예약 중...'
                : ticket.status === 'SOLD_OUT'
                  ? '매진'
                  : ticket.status === 'COMING_SOON'
                    ? '오픈 예정'
                    : '예약하기'}
            </button>
          </div>
        </div>
      )}
    </MobileLayout>
  );
};