import { supabase } from '@/integrations/supabase/client';

/**
 * Server-side attempt guard for authentication actions.
 * The auth-guard edge function records the attempt and enforces cooldowns;
 * a "Too many attempts" error is thrown when the caller is rate limited.
 * Unavailable protection produces a retryable error, not an allowed request.
 */
export async function authGuard(
  action: 'login' | 'signup' | 'reset',
  identifier: string,
): Promise<void> {
  try {
    const { data, error } = await supabase.functions.invoke('auth-guard', {
      body: { action, identifier },
    });
    let result = data;
    if (error && 'context' in error && error.context instanceof Response) {
      result = await error.context.clone().json().catch(() => null);
    }
    if (result && (result.allowed === false || result.retry_after > 0)) {
      const mins = Math.max(1, Math.ceil(((result.retry_after ?? 60) as number) / 60));
      throw new Error(
        `Too many attempts. Please try again in about ${mins} minute${mins === 1 ? '' : 's'}.`,
      );
    }
    if (error || result?.allowed !== true) throw new Error('Sign-in protection is temporarily unavailable. Please retry shortly.');
  } catch (e) {
    if (e instanceof Error) throw e;
    throw new Error('Sign-in protection is temporarily unavailable. Please retry shortly.');
  }
}
