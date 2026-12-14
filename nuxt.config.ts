// nuxt.config.ts
export default defineNuxtConfig({
  compatibilityDate: '2025-07-15',
  modules: ['nuxt-auth-utils'],
  css: ['~/assets/css/main.css'],

  app: {
    head: {
      title: 'Telecom Statement Builder',
      meta: [
        {
          name: 'description',
          content: 'Build DN42 telephony statements from your authorized CDR data.',
        },
      ],
      link: [
        { rel: 'icon', type: 'image/svg+xml', href: '/favicon.svg' },
        { rel: 'icon', type: 'image/x-icon', href: '/favicon.ico' },
      ],
    },
  },

  build: {
    transpile: ['naive-ui', 'vueuc', 'date-fns'],
  },

  vite: {
    optimizeDeps: {
      exclude: [
        '@myriaddreamin/typst.ts',
        '@myriaddreamin/typst-ts-web-compiler',
        '@myriaddreamin/typst-ts-renderer',
      ],
    },
  },

  runtimeConfig: {
    cdrSourceUrl: process.env.NUXT_CDR_SOURCE_URL || '',
    cdrBasicUser: process.env.NUXT_CDR_BASIC_USER || '',
    cdrBasicPass: process.env.NUXT_CDR_BASIC_PASS || '',
    cdrCacheTtlSec: Number(process.env.NUXT_CDR_CACHE_TTL_SEC || 300),
    oidcProvidersFile: process.env.NUXT_OIDC_PROVIDERS_FILE || './oidc-providers.json',
  },

  nitro: {
    experimental: { tasks: true },
    storage: {
      cdrCache: { driver: 'fs', base: './.data/cdr-cache' },
    },
    scheduledTasks: {
      '*/10 * * * *': ['cdr:refresh'],
    },
  },
})
