import { NextResponse, type NextRequest } from 'next/server';

// Diagnostic isolation: keep login public and protect all other routes
// while temporarily removing Supabase initialization from middleware.
export function middleware(request: NextRequest) {
  if (request.nextUrl.pathname === '/login') {
    return NextResponse.next();
  }

  return NextResponse.redirect(new URL('/login', request.url));
}

export const config = {
  matcher: ['/((?!_next/static|_next/image|favicon.ico).*)'],
};
