import { NextRequest, NextResponse } from 'next/server';
import { createClient } from '@/lib/supabase/server';

export async function GET(request: NextRequest) {
  const requestUrl = new URL(request.url);
  const code = requestUrl.searchParams.get('code');
  const requestedNext = requestUrl.searchParams.get('next');
  // Only allow a same-origin relative destination; recovery always lands on the reset form.
  const next = requestedNext === '/reset-password' ? '/reset-password' : '/';

  if (!code) {
    return NextResponse.redirect(new URL('/reset-password?error=missing_code', request.url));
  }

  const supabase = await createClient();
  const { error } = await supabase.auth.exchangeCodeForSession(code);

  if (error) {
    return NextResponse.redirect(new URL('/reset-password?error=invalid_or_expired_link', request.url));
  }

  return NextResponse.redirect(new URL(next, request.url));
}
