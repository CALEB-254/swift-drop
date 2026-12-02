import { beforeEach, describe, expect, it, vi } from 'vitest';
const invoke = vi.hoisted(() => vi.fn());
vi.mock('@/integrations/supabase/client', () => ({ supabase: { functions: { invoke } } }));
import { authGuard } from '@/lib/authGuard';
beforeEach(() => invoke.mockReset());
describe('authentication cooldown responses', () => {
  it('blocks login when the edge endpoint responds HTTP 429', async () => {
    invoke.mockResolvedValue({ data: null, error: { context: new Response(JSON.stringify({ retry_after: 900 }), { status: 429 }) } });
    await expect(authGuard('login', 'qa@example.invalid')).rejects.toThrow('15 minutes');
  });
  it('permits an allowed request', async () => {
    invoke.mockResolvedValue({ data: { allowed: true }, error: null });
    await expect(authGuard('signup', 'qa@example.invalid')).resolves.toBeUndefined();
  });
  it('does not bypass the guard when protection is unavailable', async () => {
    invoke.mockResolvedValue({ data: null, error: new Error('unavailable') });
    await expect(authGuard('login', 'qa@example.invalid')).rejects.toThrow('temporarily unavailable');
  });
});