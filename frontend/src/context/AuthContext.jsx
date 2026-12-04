import React, { createContext, useCallback, useContext, useEffect, useState } from 'react';
import { ticketApi, tokenStorage } from '../api/client';

const AuthContext = createContext(null);

export const AuthProvider = ({ children }) => {
  const [user, setUser] = useState(() => tokenStorage.getUser());

  const refreshUser = useCallback(async () => {
    if (!tokenStorage.getAccessToken() && !tokenStorage.getRefreshToken()) {
      setUser(null);
      return;
    }
    try {
      const me = await ticketApi.getMe();
      setUser(me);
    } catch {
      setUser(tokenStorage.getUser());
    }
  }, []);

  useEffect(() => {
    refreshUser();
  }, [refreshUser]);

  const setAuthSession = useCallback((auth) => {
    tokenStorage.saveAuth(auth);
    setUser(auth.user);
  }, []);

  const logout = useCallback(async () => {
    await ticketApi.logout();
    setUser(null);
  }, []);

  return (
    <AuthContext.Provider
      value={{
        user,
        isAuthenticated: Boolean(user || tokenStorage.getAccessToken()),
        setAuthSession,
        logout,
        refreshUser,
      }}
    >
      {children}
    </AuthContext.Provider>
  );
};

export function useAuth() {
  const ctx = useContext(AuthContext);
  if (!ctx) throw new Error('useAuth must be used inside AuthProvider');
  return ctx;
}