/** The app registers this URL in each STK request; the token stays server-side. */
export function securedCallbackUrl(): string {
  const raw = Deno.env.get('MPESA_CALLBACK_URL');
  const secret = Deno.env.get('MPESA_CALLBACK_SECRET');
  if (!raw || !secret) throw new Error('Payment callback protection is not configured');
  const url = new URL(raw);
  if (url.protocol !== 'https:') throw new Error('Payment callback must use HTTPS');
  url.searchParams.set('secret', secret);
  return url.toString();
}