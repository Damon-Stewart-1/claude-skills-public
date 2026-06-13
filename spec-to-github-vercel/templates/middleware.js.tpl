import { NextResponse } from 'next/server'

export function middleware(request) {
  const { pathname } = request.nextUrl

  if (
    pathname.startsWith('/login') ||
    pathname.startsWith('/_next') ||
    pathname.startsWith('/favicon') ||
    pathname.startsWith('/api/auth')
  ) {
    return NextResponse.next()
  }

  const auth = request.cookies.get('auth')?.value
  if (auth && auth === process.env.SITE_PASSWORD) {
    return NextResponse.next()
  }

  const accept = request.headers.get('accept') || ''
  if (accept.includes('text/html')) {
    const url = request.nextUrl.clone()
    url.pathname = '/login'
    return NextResponse.redirect(url)
  }

  return new NextResponse('Unauthorized', { status: 401 })
}

export const config = {
  matcher: ['/((?!_next/static|_next/image|favicon.ico).*)'],
}
