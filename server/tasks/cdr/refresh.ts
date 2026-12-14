export default defineTask({
  meta: {
    name: 'cdr:refresh',
    description: 'Fetch CDR CSV via Basic Auth and refresh local cache',
  },
  async run() {
    await refreshCdrCache(true)
    return { result: 'ok', at: new Date().toISOString() }
  },
})
