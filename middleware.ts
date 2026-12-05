import { NextResponse, type NextRequest } from 'next/server';

// Preview-only diagnostic: verify the Node.js middleware runtime.
// Login remains public; all other paths remain protected by redirect.
export function middleware(request: NextRequest) {
  if (request.nextUrl.pathname === '/login') {
    return NextResponse.next();
  }

  return NextResponse.redirect(new URL('/login', request.url));
}

export const config = {
  matcher: ['/((?!_next/static|_next/image|favicon.ico).*)'],
  runtime: 'nodejs',
};
