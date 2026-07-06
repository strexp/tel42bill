// ==========================================
// FILE: theme.typ
// DESC: DESIGN TOKENS AND RETRO THEME ENGINE
// ==========================================
#import "config.typ": *
#import "logic.typ": *

// ------------------------------------------
// 0. CROSS-PAGE STATE (跨页累计状态)
// ------------------------------------------
// CDR 表跨页 running subtotal 与续页标记依赖以下 state。
// main.typ 在 CDR 表前后更新它们，页脚/表头表尾读取。
#let cdr-running-total = state("cdr-running-total", 0.0)
#let cdr-seen = state("cdr-seen", false)
#let cdr-first-page = state("cdr-first-page", 0)
#let cdr-last-page = state("cdr-last-page", 0)

// ------------------------------------------
// 1. DESIGN TOKENS (设计令牌 / 全局变量)
// ------------------------------------------

// --- PAGE FORMAT (页面与边距) ---
#let page-paper-size = "a4"
#let page-margin-x = 1.2cm
#let page-margin-y = 2cm

// --- TYPOGRAPHY (排版与字体) ---
#let font-family = "Chivo Mono"
#let font-xs = 8pt    // 页眉/页脚小字
#let font-sm = 8pt  // 默认正文大小
#let font-md = 10pt   // 强调/小计金额
#let font-lg = 13pt   // 大标题/公司名称
#let text-leading = 0.6em

// --- SPACING (间距与行距) ---
#let sp-xs = 0.5em
#let sp-sm = 1em
#let sp-md = 2em
#let sp-lg = 3em
#let gutter-row-sm = 0.6em
#let gutter-row-md = 0.8em
#let gutter-col-md = 1.5em

// --- STROKES & LINES (线框粗细) ---
#let line-light = 0.5pt
#let line-regular = 1pt
#let line-heavy = 2pt
#let line-color-muted = luma(50%)

// --- WIDTHS & GRIDS (宽度与表格列分配) ---
#let logo-width = 2cm
#let summary-box-width = 50%
#let table-col-header = (auto, 1fr)
#let table-col-meta-outer = (1fr, 1fr)
#let table-col-meta-inner = (1fr, 1fr)
#let table-col-cdr = (auto, auto, auto, 2fr, auto, auto, auto, auto, auto)
#let table-col-summary = (1fr, auto)
#let table-col-remit = (1fr, 1fr)


// ------------------------------------------
// 2. THEME ENGINE (主题注入引擎)
// ------------------------------------------
#let retro-theme(body) = {
  // 全局页面设置
  set page(
    paper: page-paper-size,
    margin: (x: page-margin-x, y: page-margin-y),
    header: [
      #set text(font: font-family, size: font-xs)
      #context [
        RUN DATE: #custom-date-format(datetime.today(), pattern: "yyyy-MM-dd") | FORM #form-no (#form-rev) | PAGE #counter(page).display("1")
      ]
      #line(length: 100%, stroke: (thickness: line-light, dash: "dash-dotted", paint: line-color-muted))
    ],
    footer: context [
      #set text(font: font-family, size: font-xs)
      #line(length: 100%, stroke: (thickness: line-light, dash: "dash-dotted", paint: line-color-muted))
      #grid(
        columns: (1fr, auto, 1fr),
        align(left)[
          #if cdr-seen.get() [
            CDR RUNNING SUBTOTAL: #format-money(cdr-running-total.get()) #currency-code
          ]
        ],
        align(center)[
          PAGE #counter(page).display("1") OF #counter(page).final().first()
        ],
        align(right)[FORM #form-no (#form-rev)],
      )
    ],
  )

  // 全局字体设置
  set text(font: font-family, size: font-sm, fill: black)
  set par(leading: text-leading)

  body
}

// ------------------------------------------
// 3. UI COMPONENTS (通用组件)
// ------------------------------------------
#let section-header(title) = {
  v(sp-sm)
  "===="
  text(weight: "bold")[
    #title
  ]
  box(width: 1fr, repeat[=])
  v(sp-xs)
}

// Empty checkbox glyph for remittance / payment-method rows
#let checkbox = box(width: 0.8em, height: 0.8em, stroke: 0.5pt, baseline: -0.2em)[]
