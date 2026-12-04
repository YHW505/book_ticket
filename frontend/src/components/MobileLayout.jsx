import React from 'react';
import { Link, useNavigate } from 'react-router-dom';
import { useAuth } from '../context/AuthContext';

export const MobileLayout = ({
  children,
  title,
  showBack = false,
  backTo,
  rightSlot,
}) => {
  const navigate = useNavigate();
  const { isAuthenticated } = useAuth();

  const handleBack = () => {
    if (backTo) {
      navigate(backTo);
    } else if (window.history.length > 1) {
      navigate(-1);
    } else {
      navigate('/');
    }
  };

  return (
    <div className="min-h-screen bg-[#eef2f7] flex justify-center">
      <div className="w-full max-w-[430px] min-h-screen bg-white shadow-xl flex flex-col">
        <header className="sticky top-0 z-20 h-13 px-4 bg-white border-b border-gray-100 flex items-center justify-between">
          <div className="flex items-center gap-2 min-w-0">
            {showBack ? (
              <button
                type="button"
                onClick={handleBack}
                className="text-sm font-medium text-gray-800 hover:text-blue-600 pr-2 py-1"
              >
                &lt; {title ?? '뒤로'}
              </button>
            ) : (
              <Link to="/" className="text-lg font-extrabold tracking-tight text-gray-900">
                TICKET.
              </Link>
            )}
          </div>

          <div className="flex items-center gap-2 shrink-0">
            {rightSlot ??
              (isAuthenticated ? (
                <Link
                  to="/my-reservations"
                  className="text-xs font-semibold text-blue-600 hover:underline"
                >
                  내 예약
                </Link>
              ) : (
                <Link
                  to="/login"
                  className="text-xs font-semibold text-blue-600 hover:underline"
                >
                  로그인
                </Link>
              ))}
          </div>
        </header>

        <main className="flex-1 flex flex-col">{children}</main>
      </div>
    </div>
  );
};