export const API_BASE_URL = 'https://ticket.recruit.kayple.com';

const ACCESS_TOKEN_KEY = 'kayple_access_token';
const REFRESH_TOKEN_KEY = 'kayple_refresh_token';
const USER_INFO_KEY = 'kayple_user_info';

export class ApiClientError extends Error {
  constructor(status, code, message, body = {}) {
    super(message);
    this.status = status;
    this.code = code;
    this.body = body;
  }
}

export const tokenStorage = {
  getAccessToken() {
    return localStorage.getItem(ACCESS_TOKEN_KEY);
  },
  getRefreshToken() {
    return localStorage.getItem(REFRESH_TOKEN_KEY);
  },
  getUser() {
    const raw = localStorage.getItem(USER_INFO_KEY);
    if (!raw) return null;
    try {
      return JSON.parse(raw);
    } catch {
      return null;
    }
  },
  saveAuth(auth) {
    localStorage.setItem(ACCESS_TOKEN_KEY, auth.accessToken);
    localStorage.setItem(REFRESH_TOKEN_KEY, auth.refreshToken);
    localStorage.setItem(USER_INFO_KEY, JSON.stringify(auth.user));
  },
  updateTokens(tokens) {
    localStorage.setItem(ACCESS_TOKEN_KEY, tokens.accessToken);
    localStorage.setItem(REFRESH_TOKEN_KEY, tokens.refreshToken);
  },
  clear() {
    localStorage.removeItem(ACCESS_TOKEN_KEY);
    localStorage.removeItem(REFRESH_TOKEN_KEY);
    localStorage.removeItem(USER_INFO_KEY);
  },
};

let refreshPromise = null;

async function refreshAccessToken() {
  if (refreshPromise) {
    return refreshPromise;
  }

  refreshPromise = (async () => {
    const refreshToken = tokenStorage.getRefreshToken();
    if (!refreshToken) {
      tokenStorage.clear();
      return null;
    }

    try {
      const res = await fetch(`${API_BASE_URL}/v1/auth/refresh`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ refreshToken }),
      });

      if (!res.ok) {
        tokenStorage.clear();
        return null;
      }

      const data = await res.json();
      tokenStorage.updateTokens({
        accessToken: data.accessToken,
        refreshToken: data.refreshToken,
      });
      return data.accessToken;
    } catch {
      return null;
    } finally {
      refreshPromise = null;
    }
  })();

  return refreshPromise;
}

async function request(path, options = {}) {
  const {
    method = 'GET',
    body,
    auth = false,
    headers = {},
    retryOn401 = true,
  } = options;

  const finalHeaders = { ...headers };

  if (body !== undefined) {
    finalHeaders['Content-Type'] = 'application/json';
  }

  if (auth) {
    const accessToken = tokenStorage.getAccessToken();
    if (accessToken) {
      finalHeaders['Authorization'] = `Bearer ${accessToken}`;
    }
  }

  const res = await fetch(`${API_BASE_URL}${path}`, {
    method,
    headers: finalHeaders,
    body: body !== undefined ? JSON.stringify(body) : undefined,
  });

  let parsedBody;
  const text = await res.text();
  try {
    parsedBody = text ? JSON.parse(text) : {};
  } catch {
    parsedBody = {};
  }

  if (res.ok) {
    return parsedBody;
  }

  const errObj = parsedBody && typeof parsedBody === 'object' ? parsedBody : {};
  const code = errObj.error || `HTTP_${res.status}`;

  if (res.status === 401 && code === 'TOKEN_EXPIRED' && auth && retryOn401) {
    const newToken = await refreshAccessToken();
    if (newToken) {
      return request(path, { ...options, retryOn401: false });
    }
  }

  const retryAfterHeader = res.headers.get('Retry-After');
  const parsedHeaderSec = retryAfterHeader ? Number(retryAfterHeader) : undefined;
  const retryAfterSec =
    typeof errObj.retryAfter === 'number'
      ? errObj.retryAfter
      : parsedHeaderSec && !Number.isNaN(parsedHeaderSec)
        ? parsedHeaderSec
        : undefined;

  let friendlyMessage = errObj.message || '요청 처리 중 오류가 발생했습니다.';
  if (res.status === 429) {
    friendlyMessage = retryAfterSec
      ? `요청이 많아 잠시 제한되었습니다. ${retryAfterSec}초 뒤에 다시 시도해 주세요.`
      : errObj.message || '요청이 너무 많습니다. 잠시 뒤에 다시 시도해 주세요.';
  } else if (res.status === 503 || res.status === 504) {
    friendlyMessage = '서버 응답이 지연되거나 일시적으로 불안정합니다. 다시 시도해 주세요.';
  }

  throw new ApiClientError(res.status, code, friendlyMessage, {
    ...errObj,
    retryAfter: retryAfterSec,
  });
}

export const ticketApi = {
  getPopular() {
    return request('/v1/tickets/popular');
  },

  getTickets(params = {}) {
    const sp = new URLSearchParams();
    if (params.category) sp.set('category', params.category);
    if (params.limit) sp.set('limit', String(params.limit));
    if (params.cursor) sp.set('cursor', params.cursor);
    const qs = sp.toString();
    return request(`/v1/tickets${qs ? `?${qs}` : ''}`);
  },

  getTicketDetail(id) {
    return request(`/v1/tickets/${encodeURIComponent(id)}`);
  },

  requestPhoneCode(phone) {
    return request('/v1/auth/phone/request', {
      method: 'POST',
      body: { phone },
    });
  },

  verifyPhoneCode(phone, code) {
    return request('/v1/auth/phone/verify', {
      method: 'POST',
      body: { phone, code },
    });
  },

  checkUsername(username) {
    return request(`/v1/auth/check-username?username=${encodeURIComponent(username)}`);
  },

  signup(payload) {
    return request('/v1/auth/signup', {
      method: 'POST',
      body: payload,
    });
  },

  login(username, password) {
    return request('/v1/auth/login', {
      method: 'POST',
      body: { username, password },
    });
  },

  async logout() {
    const refreshToken = tokenStorage.getRefreshToken();
    try {
      if (refreshToken) {
        await request('/v1/auth/logout', {
          method: 'POST',
          body: { refreshToken },
          auth: true,
          retryOn401: false,
        });
      }
    } finally {
      tokenStorage.clear();
    }
  },

  getMe() {
    return request('/v1/me', { auth: true });
  },

  createReservation(payload, idempotencyKey) {
    return request('/v1/reservations', {
      method: 'POST',
      body: payload,
      auth: true,
      headers: idempotencyKey ? { 'Idempotency-Key': idempotencyKey } : {},
    });
  },

  getMyReservations() {
    return request('/v1/me/reservations', { auth: true });
  },
};