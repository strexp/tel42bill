export default defineEventHandler(async () => {
  const providers = await getOidcProviders()
  return providers.map(p => ({ id: p.id, label: p.label }))
})
