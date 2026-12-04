import React from 'react';
import { Link, useLocation, useNavigate } from 'react-router-dom';
import { MobileLayout } from '../components/MobileLayout';
import { formatKstDateTime, formatPrice } from '../utils/format';

export const ReservationCompletePage = () => {
  const navigate = useNavigate();
  const location = useLocation();
  const reservation = location.state?.reservation;

  if (!reservation) {
    return (
      <MobileLayout title="예약 완료" showBack backTo="/">
        <div className="p-6 text-center space-y-4">
          <p className="text-sm text-gray-600">표시할 예약 내역 정보가 없습니다.</p>
          <Link
            to="/my-reservations"
            className="inline-block px-5 py-2.5 rounded-xl bg-blue-600 text-white text-xs font-bold"
          >
            내 예약 보기
          </Link>
        </div>
      </MobileLayout>
    );
  }

  return (
    <MobileLayout title="예약 완료" showBack backTo="/">
      <div className="p-5 flex-1 flex flex-col justify-between">
        <div className="space-y-6">
          <div className="pt-4 text-center space-y-2">
            <div className="w-12 h-12 rounded-full bg-emerald-100 text-emerald-600 flex items-center justify-center mx-auto text-xl font-bold">
              ✓
            </div>
            <h1 className="text-lg font-extrabold text-gray-900">예약이 완료되었습니다</h1>
            <p className="text-xs text-gray-500">예약 내역은 내 예약에서 다시 볼 수 있습니다.</p>
          </div>

          <div className="p-4 rounded-2xl bg-gray-50 border border-gray-100 space-y-3 text-xs">
            <div className="flex justify-between gap-2">
              <span className="text-gray-500">예약 번호</span>
              <span className="font-bold text-gray-900">{reservation.id}</span>
            </div>
            <div className="flex justify-between gap-2">
              <span className="text-gray-500">티켓</span>
              <span className="font-bold text-gray-900 text-right">{reservation.ticket?.title}</span>
            </div>
            <div className="flex justify-between gap-2">
              <span className="text-gray-500">일시</span>
              <span className="font-semibold text-gray-800">
                {formatKstDateTime(reservation.show?.startsAt)}
              </span>
            </div>
            <div className="flex justify-between gap-2">
              <span className="text-gray-500">장소</span>
              <span className="font-semibold text-gray-800 text-right">
                {reservation.ticket?.venue}
              </span>
            </div>
            <div className="flex justify-between gap-2">
              <span className="text-gray-500">매수</span>
              <span className="font-semibold text-gray-800">{reservation.quantity}매</span>
            </div>
            <div className="pt-2 border-t border-gray-200 flex justify-between gap-2">
              <span className="text-gray-500 font-semibold">결제 금액</span>
              <span className="text-sm font-extrabold text-blue-600">
                {formatPrice(reservation.totalPrice)}
              </span>
            </div>
          </div>
        </div>

        <div className="grid grid-cols-2 gap-2.5 pt-6">
          <button
            type="button"
            onClick={() => navigate('/')}
            className="py-3 rounded-xl border border-gray-300 text-xs font-bold text-gray-700 hover:bg-gray-50"
          >
            홈으로
          </button>
          <button
            type="button"
            onClick={() => navigate('/my-reservations')}
            className="py-3 rounded-xl bg-blue-600 text-white text-xs font-bold hover:bg-blue-700"
          >
            내 예약 보기
          </button>
        </div>
      </div>
    </MobileLayout>
  );
};