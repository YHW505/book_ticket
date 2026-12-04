const KST_WEEKDAYS = ['일', '월', '화', '수', '목', '금', '토'];

export function formatKstDateTime(utcIso) {
  if (!utcIso) return '-';
  const date = new Date(utcIso);
  if (Number.isNaN(date.getTime())) return utcIso;

  const kst = new Date(date.getTime() + 9 * 60 * 60 * 1000);
  const month = kst.getUTCMonth() + 1;
  const day = kst.getUTCDate();
  const weekday = KST_WEEKDAYS[kst.getUTCDay()];
  const hours = String(kst.getUTCHours()).padStart(2, '0');
  const minutes = String(kst.getUTCMinutes()).padStart(2, '0');

  return `${month}월 ${day}일(${weekday}) ${hours}:${minutes}`;
}

export function formatKstShortDate(utcIso) {
  if (!utcIso) return '';
  const date = new Date(utcIso);
  if (Number.isNaN(date.getTime())) return '';

  const kst = new Date(date.getTime() + 9 * 60 * 60 * 1000);
  const month = kst.getUTCMonth() + 1;
  const day = kst.getUTCDate();
  const weekday = KST_WEEKDAYS[kst.getUTCDay()];
  return `${month}월 ${day}일(${weekday})`;
}

export function formatPrice(price) {
  if (price === 0) return '무료';
  return `${Number(price).toLocaleString('ko-KR')}원`;
}

export function createIdempotencyKey() {
  if (typeof crypto !== 'undefined' && typeof crypto.randomUUID === 'function') {
    return `rsv_${crypto.randomUUID().replace(/-/g, '')}`;
  }
  return `rsv_${Date.now()}_${Math.random().toString(36).slice(2, 12)}`;
}