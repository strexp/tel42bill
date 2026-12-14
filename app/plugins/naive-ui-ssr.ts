import { setup } from '@css-render/vue3-ssr'

export default defineNuxtPlugin((nuxtApp) => {
  if (!import.meta.server) return

  const { collect } = setup(nuxtApp.vueApp)

  nuxtApp.hook('app:rendered', ({ ssrContext }) => {
    const styles = collect()
    if (styles) {
      ssrContext?.head.push({ style: [styles] })
    }
  })
})
