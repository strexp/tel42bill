import type { SubscriberProfile } from '~~/shared/types/billing'
import { BILLING_CURRENCY_CODE } from '~~/shared/utils/billing'

let typstPromise: Promise<typeof import('@myriaddreamin/typst.ts/dist/esm/contrib/snippet.mjs')['$typst']> | null = null
let renderQueue: Promise<unknown> = Promise.resolve()

export function useTypstInvoice() {
  const isCompiling = ref(false)
  const compileError = ref<string | null>(null)
  const svgOutput = ref<string>('')

  const getTypst = () => {
    if (!typstPromise) {
      typstPromise = (async () => {
        const [
          { $typst, TypstSnippet },
          { default: compilerWasmUrl },
          { default: rendererWasmUrl },
        ] = await Promise.all([
          import('@myriaddreamin/typst.ts/dist/esm/contrib/snippet.mjs'),
          import('@myriaddreamin/typst-ts-web-compiler/pkg/typst_ts_web_compiler_bg.wasm?url'),
          import('@myriaddreamin/typst-ts-renderer/pkg/typst_ts_renderer_bg.wasm?url'),
        ])

        $typst.setCompilerInitOptions({
          getModule: () => compilerWasmUrl,
        })
        $typst.setRendererInitOptions({
          getModule: () => rendererWasmUrl,
        })

        const fontBytes = new Uint8Array(
          await fetch('/fonts/ChivoMono.ttf').then(r => r.arrayBuffer()),
        )
        $typst.use(
          TypstSnippet.fetchPackageRegistry(),
          TypstSnippet.preloadFontData(fontBytes),
        )

        const staticTextFiles = ['main.typ', 'logic.typ', 'theme.typ']
        await Promise.all(
          staticTextFiles.map(async (name) => {
            const text = await fetch(`/typst/${name}`).then(r => r.text())
            await $typst.addSource(`/${name}`, text)
          }),
        )

        const logoBytes = new Uint8Array(
          await fetch('/typst/logo.svg').then(r => r.arrayBuffer()),
        )
        await $typst.mapShadow('/logo.svg', logoBytes)

        return $typst
      })().catch((err) => {
        typstPromise = null
        throw err
      })
    }
    return typstPromise
  }

  const runExclusive = <T>(task: () => Promise<T>): Promise<T> => {
    const next = renderQueue.then(task, task)
    renderQueue = next.catch(() => {})
    return next
  }

  const buildConfigTyp = (profile: SubscriberProfile, activePrefixes: string[]) => {
    const esc = (s: string) => s.replace(/\\/g, '\\\\').replace(/"/g, '\\"')
    const addrContent = profile.subAddress
      .split(/\r?\n/)
      .map(line => line.trim())
      .filter(Boolean)
      .join(' \\ ')
    const prefixTuple = activePrefixes.map(p => `"${esc(p)}"`).join(', ')

    return `
#import "@preview/datify:1.0.1": *
#let caller-prefixes = (${prefixTuple}${activePrefixes.length ? ',' : ''})
#let carrier-name = "Strategic Explorations Ltd."
#let carrier-address = "71-75, Shelton Street\\nLondon, Greater London\\n WC2H 9JQ, United Kingdom"
#let support-contact = "+042-4-0803-9905"
#let form-no = "TEL-42-B"
#let form-rev = "REV.2026"
#let sub-name = "${esc(profile.subName)}"
#let sub-address = [${addrContent || 'N/A'}]
#let sub-account = "${esc(profile.subAccount)}"
#let fallback-startday = datetime(year: 2025, month: 1, day: 1)
#let fallback-endday = datetime(year: 2025, month: 1, day: 31)
#let today = datetime.today()
#let dueday = today + duration(days: 30)
#let invoice-no = [INV-#custom-date-format(today, pattern: "yyyyMMdd")-01]
#let issue-date = custom-date-format(today, pattern: "yyyy/MM/dd")
#let due-date = custom-date-format(dueday, pattern: "yyyy/MM/dd")
#let currency-code = "${esc(BILLING_CURRENCY_CODE)}"
#let rate-tiers = (
  (name: "TIER I", threshold: 60, rate: 0.00),
  (name: "TIER II", threshold: 300, rate: 0.1),
  (name: "TIER III", threshold: 3000, rate: 0.5),
  (name: "TIER IV", threshold: none, rate: 1),
)
#let tax-rate = 0.00
#let free-minutes = 600
#let free-minutes-scope = "answered"
#let subscription-fees = (
  (name: "Basic Line Service", fee: 00.00, desc: "Monthly line usage and basic features"),
)
#let previous-balance = 0.00
#let payments-received = 0.00
#let adjustments = 0.00
#let previous-credit = 0.00
`
  }

  const updateDynamicFiles = async (
    csvText: string,
    profile: SubscriberProfile,
    activePrefixes: string[],
  ) => {
    const $typst = await getTypst()
    await $typst.addSource('/config.typ', buildConfigTyp(profile, activePrefixes))
    await $typst.mapShadow('/calls.csv', new TextEncoder().encode(csvText))
    return $typst
  }

  const renderPreview = (
    csvText: string,
    profile: SubscriberProfile,
    activePrefixes: string[],
  ) => runExclusive(async () => {
    isCompiling.value = true
    compileError.value = null
    try {
      const $typst = await updateDynamicFiles(csvText, profile, activePrefixes)
      svgOutput.value = await $typst.svg({ mainFilePath: '/main.typ' })
    } catch (e: any) {
      compileError.value = e?.message || String(e)
    } finally {
      isCompiling.value = false
    }
  })

  const downloadPdf = (
    csvText: string,
    profile: SubscriberProfile,
    activePrefixes: string[],
    filename = 'statement.pdf',
  ) => runExclusive(async () => {
    isCompiling.value = true
    compileError.value = null
    try {
      const $typst = await updateDynamicFiles(csvText, profile, activePrefixes)
      const pdfBytes = await $typst.pdf({ mainFilePath: '/main.typ' })
      if (!pdfBytes) return
      const blob = new Blob([pdfBytes], { type: 'application/pdf' })
      const url = URL.createObjectURL(blob)
      const a = document.createElement('a')
      a.href = url
      a.download = filename
      a.click()
      URL.revokeObjectURL(url)
    } catch (e: any) {
      compileError.value = e?.message || String(e)
    } finally {
      isCompiling.value = false
    }
  })

  return { isCompiling, compileError, svgOutput, renderPreview, downloadPdf }
}
