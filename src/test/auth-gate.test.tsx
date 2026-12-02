import { describe, it, expect, vi, afterEach } from 'vitest';
import { cleanup, render, screen } from '@testing-library/react';
import { MemoryRouter, Routes, Route } from 'react-router-dom';
import React from 'react';
const riderQuery = vi.hoisted(() => ({ result: { data: null, error: null } as any }));
vi.mock('@/integrations/supabase/client', () => ({ supabase: { auth: {}, from: () => ({ select: () => ({ eq: () => ({ maybeSingle: async () => riderQuery.result }) }) }) } }));
const ctxRef = vi.hoisted(() => ({ current: {} as any }));
vi.mock('@/contexts/AuthContext', () => ({ useAuthContext: () => ctxRef.current }));
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }));
import { ProtectedRoute } from '@/components/ProtectedRoute';
afterEach(cleanup);
function openProtected(role?: 'sender' | 'rider' | 'admin' | 'agent') {
  render(<MemoryRouter initialEntries={['/private']}><Routes>
    <Route path="/private" element={<ProtectedRoute requiredRole={role}><div>secret dashboard</div></ProtectedRoute>} />
    <Route path="/auth/login" element={<div>sign in</div>} />
    <Route path="/sender" element={<div>sender home</div>} />
    <Route path="/rider" element={<div>rider home</div>} />
  </Routes></MemoryRouter>);
}
describe('verified-only access gate', () => {
  it('renders children when verified', () => {
    ctxRef.current = { loading: false, refresh: vi.fn(), user: { email: 'a@b.com', email_confirmed_at: 'x', app_metadata: {} }, profile: { role: 'sender' } };
    openProtected();
    expect(screen.getByText('secret dashboard')).toBeTruthy();
  });

  it('keeps signed-out visitors out of protected content', () => {
    ctxRef.current = { loading: false, refresh: vi.fn(), user: null, profile: null };
    openProtected('sender');
    expect(screen.queryByText('secret dashboard')).toBeNull();
    expect(screen.getByText('sign in')).toBeTruthy();
  });
  it('denies an admin page when the trusted profile is missing', () => {
    ctxRef.current = { loading: false, refresh: vi.fn(), user: { id: 'u', email_confirmed_at: 'x' }, profile: null };
    openProtected('admin');
    expect(screen.getByText('sign in')).toBeTruthy();
    expect(screen.queryByText('secret dashboard')).toBeNull();
  });
  it('keeps senders out of admin pages', () => {
    ctxRef.current = { loading: false, refresh: vi.fn(), user: { id: 'u', email_confirmed_at: 'x' }, profile: { role: 'sender' } };
    openProtected('admin');
    expect(screen.getByText('sender home')).toBeTruthy();
  });
  it('allows a rider record even when the profile role is sender', async () => {
    riderQuery.result = { data: { id: 'r' }, error: null };
    ctxRef.current = { loading: false, refresh: vi.fn(), user: { id: 'u', email_confirmed_at: 'x' }, profile: { role: 'sender' } };
    openProtected('rider');
    expect(await screen.findByText('secret dashboard')).toBeTruthy();
  });
});
