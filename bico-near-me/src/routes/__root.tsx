import { Outlet, Link, createRootRoute, HeadContent, Scripts } from '@tanstack/react-router'
import { QueryClient, QueryClientProvider } from '@tanstack/react-query'
import { Toaster } from '@/components/ui/sonner'

import appCss from '../styles.css?url'

const queryClient = new QueryClient({
  defaultOptions: {
    queries: { staleTime: 20 * 1000, retry: 1 },
  },
})

function NotFoundComponent() {
  return (
    <div className='flex min-h-screen items-center justify-center bg-background px-4'>
      <div className='max-w-md text-center'>
        <h1 className='text-7xl font-bold text-foreground'>404</h1>
        <h2 className='mt-4 text-xl font-semibold text-foreground'>Page not found</h2>
        <p className='mt-2 text-sm text-muted-foreground'>The page you're looking for doesn't exist or has been moved.</p>
        <div className='mt-6'>
          <Link to='/' className='inline-flex items-center justify-center rounded-md bg-primary px-4 py-2 text-sm font-medium text-primary-foreground transition-colors hover:bg-primary/90'>
            Go home
          </Link>
        </div>
      </div>
    </div>
  )
}

export const Route = createRootRoute({
  head: () => ({
    meta: [
      { charSet: 'utf-8' },
      { name: 'viewport', content: 'width=device-width, initial-scale=1' },
      { name: 'google-site-verification', content: '8nrXrxWA-ZXHCcMvUxEluBd1KUfumEIXvz0u11ci2iY' },
      { title: 'Bicano — Bicos e trabalhos próximos de você' },
      { name: 'description', content: 'Encontre bicos próximos em tempo real. Plataforma para achar e oferecer trabalhos informais e freelas perto de você, com geolocalização.' },
      { name: 'keywords', content: 'bico, bicos, bicos próximos, bicos perto de mim, trabalho informal, freelas, serviços, ganhar dinheiro' },
      { name: 'author', content: 'Bicano' },
      { property: 'og:title', content: 'Bicano — Bicos e trabalhos próximos de você' },
      { property: 'og:description', content: 'Encontre bicos próximos em tempo real. Ache e ofereça trabalhos informais perto de você.' },
      { property: 'og:type', content: 'website' },
      { property: 'og:locale', content: 'pt_BR' },
      { property: 'og:url', content: 'https://bicano.com.br/' },
      { property: 'og:image', content: 'https://bicano.com.br/logo-bico.png' },
      { name: 'twitter:card', content: 'summary' },
      { name: 'twitter:title', content: 'Bicano — Bicos e trabalhos próximos de você' },
      { name: 'twitter:description', content: 'Encontre bicos próximos em tempo real. Ache e ofereça trabalhos informais perto de você.' },
    ],
    links: [
      { rel: 'stylesheet', href: appCss },
      { rel: 'icon', type: 'image/png', href: '/logo-bico.png' },
      { rel: 'preconnect', href: 'https://fonts.googleapis.com' },
      { rel: 'preconnect', href: 'https://fonts.gstatic.com', crossOrigin: 'anonymous' },
      {
        rel: 'stylesheet',
        href: 'https://fonts.googleapis.com/css2?family=Space+Grotesk:wght@500;600;700&family=Inter:wght@400;500;600&display=swap',
      },
    ],
  }),
  shellComponent: RootShell,
  component: RootComponent,
  notFoundComponent: NotFoundComponent,
})

function RootShell({ children }: { children: React.ReactNode }) {
  return (
    <html lang='pt-BR'>
      <head>
        <HeadContent />
      </head>
      <body>
        {children}
        <Scripts />
      </body>
    </html>
  )
}

function RootComponent() {
  return (
    <QueryClientProvider client={queryClient}>
      <Outlet />
      <Toaster richColors />
    </QueryClientProvider>
  )
}
