// ==========================================
// FILE: main.typ
// DESC: MAIN INVOICE ENTRY POINT
// ==========================================
#import "@preview/grayness:0.7.0": image-grayscale
#import "config.typ": *
#import "logic.typ": *
#import "theme.typ": *

// 激活复古主题
#show: retro-theme

// 生成账单数据
#let billing = generate-billing-data()

// 动态计算账单周期
#let dynamic-bill-cycle = [
  #custom-date-format(billing.date-range.start, pattern: "yyyy/MM/dd") -
  #custom-date-format(billing.date-range.end, pattern: "yyyy/MM/dd")
]

// --- HEADER SECTION ---
#let logo-data = read("logo.svg", encoding: none)
#grid(
  columns: table-col-header,
  gutter: sp-md,
  align(left)[
    #image-grayscale(logo-data, format: "svg", width: logo-width)
  ],
  align(right)[
    #text(size: font-lg, weight: "bold")[#carrier-name] \
    \
    #carrier-address \
    SUPPORT: #support-contact
  ]
)

#v(sp-sm)
#line(length: 100%, stroke: line-heavy)
#v(sp-sm)

// --- SUBSCRIBER & INVOICE DETAILS ---
#grid(
  columns: table-col-meta-outer,
  gutter: sp-md,
  block(width: 100%, stroke: line-regular, inset: sp-sm)[
    #text(weight: "bold")[SUBSCRIBER DATA:]\
    #v(sp-xs)
    #grid(
      columns: table-col-meta-inner,
      row-gutter: gutter-row-sm,
      text(weight: "bold")[ACCOUNT NAME:], text(weight: "bold")[#sub-name],
      [], [],
      [ADDRESS:], [#sub-address],
    )
  ],
  block(width: 100%, stroke: line-regular, inset: sp-sm)[
    #text(weight: "bold")[INVOICE METADATA:]\
    #v(sp-xs)
    #grid(
      columns: table-col-meta-inner,
      row-gutter: gutter-row-sm,
      text(weight: "bold")[INVOICE NO:], text(weight: "bold")[#invoice-no],
      [], [],
      [ACCOUNT NO:], [#sub-account],
      [ISSUE DATE:], [#issue-date],
      [BILL CYCLE:], [#dynamic-bill-cycle],
    )
  ]
)

#v(sp-md)
#align(center)[
  #text(size: font-lg, weight: "bold")[TELECOMMUNICATION SERVICES STATEMENT]
]

#section-header("USAGE STATISTICS")

#table(
  columns: (2fr, 1fr, 1fr, 1fr),
  stroke: none,
  table.header([*TOTAL CALLS*], [*COMPLETED*], [*TOTAL DURATION*], [*AVG DURATION*]),
  table.hline(stroke: (thickness: line-regular, dash: "dashed")),
  [#billing.stats.total-calls],
  [#billing.stats.answered-calls],
  [#format-duration(billing.stats.total-seconds)],
  [#format-duration(int(calc.round(billing.stats.avg-duration)))],
)

#if billing.free-minutes-total > 0 {
  table(
    columns: (2fr, 1fr, 1fr, 1fr),
    stroke: none,
    table.header([], [*USED*], [*TOTAL*], [*LEFT*]),
    table.hline(stroke: (thickness: line-regular, dash: "dashed")),
    [*FREE MINUTES*],
    [#format-duration(billing.free-seconds-used)],
    [#str(billing.free-minutes-total)m],
    [#format-duration(billing.free-minutes-remaining)],
  )
}

#section-header("TIERED PRICING BREAKDOWN")

// Build tier labels dynamically from config
#let tier-labels = (:)
#for (idx, tier) in rate-tiers.enumerate() {
  let threshold = tier.at("threshold")
  let range-str = if threshold == none {
    "(" + str(rate-tiers.at(idx - 1).at("threshold") + 1) + "s+)"
  } else if idx == 0 {
    "(0-" + str(threshold) + "s)"
  } else {
    "(" + str(rate-tiers.at(idx - 1).at("threshold") + 1) + "-" + str(threshold) + "s)"
  }
  tier-labels.insert("tier" + str(idx + 1), tier.at("name") + " " + range-str)
}

#table(
  columns: (2fr, 1fr, 1fr, 1fr),
  stroke: none,
  table.header([*TIER*], [*CALLS*], [*DURATION*], align(right)[*COST*]),
  table.hline(stroke: (thickness: line-regular, dash: "dashed")),
  ..for (tier-key, tier-data) in billing.tier-breakdown {
    let idx = int(tier-key.slice(-1)) - 1
    let label = tier-labels.at(tier-key)
    let rate = rate-tiers.at(idx).at("rate")
    (
      [#label @ #calc.round(rate * 10000, digits: 2)/10000/min],
      [#tier-data.calls],
      [#format-duration(tier-data.seconds)],
      align(right)[#format-money(tier-data.cost) #currency-code],
    )
  },
)

#section-header("CALL DETAIL RECORDS (CDR)")

#cdr-running-total.update(0.0)
#cdr-seen.update(true)
#context { cdr-first-page.update(counter(page).at(here()).first()) }

#let table-cells = ()
#for r in billing.records {
  let disp-tag = sts-codes.at(r.disp, default: "???")
  // Hack: 允许超长 IPv6 在 ":" 后换行
  let wrapped-ip = r.ip.replace(":", ":\u{200b}")

  table-cells.push(r.date)
  table-cells.push(r.time)
  table-cells.push(r.src)
  table-cells.push(wrapped-ip)
  table-cells.push(r.dst)
  table-cells.push(align(right)[#format-duration(r.sec)])
  table-cells.push(r.tier)
  table-cells.push(disp-tag)
  table-cells.push(align(right)[
    #cdr-running-total.update(v => v + r.cost)
    #format-money(r.cost)
  ])
}

#if table-cells.len() == 0 {
  table-cells.push(table.cell(colspan: 9, align: center)[NO RECORDS FOUND FOR PREFIX: #caller-prefixes.join(", ")])
}

#table(
  columns: table-col-cdr,
  stroke: none,
  table.header(
    table.cell(colspan: 9, align: center)[
      #context {
        let cur = counter(page).at(here()).first()
        let cont = if cur > cdr-first-page.final() [← CONTINUED FROM PREVIOUS PAGE | ]
        [#cont *PERIOD: #dynamic-bill-cycle*]
      }
    ],
    [*DATE*],
    [*TIME*],
    [*ORIGINATOR*],
    [*SOURCE IP*],
    [*DESTINATION*],
    align(right)[*DUR*],
    [*TIER*],
    [*STS*],
    align(right)[*CHARGE*],
  ),
  table.hline(stroke: (thickness: line-regular, dash: "dashed")),
  ..table-cells,
  table.footer(
    table.cell(colspan: 9, align: center)[
      #context {
        let cur = counter(page).at(here()).first()
        cdr-last-page.update(cur)
        if cur < cdr-last-page.final() {
          [*→ CONTINUED ON NEXT PAGE*]
        } else {
          [*-- END OF CDR --*]
        }
      }
    ],
  ),
)

// --- SERVICE SUBSCRIPTION FEES ---
#let subscription-cells = ()
#for sub in billing.subscriptions {
  subscription-cells.push([#sub.at("name")])
  subscription-cells.push([#sub.at("desc")])
  subscription-cells.push(align(right)[#format-money(sub.at("fee")) #currency-code])
}

#if billing.subscriptions.len() > 0 [
  #section-header("SERVICE SUBSCRIPTION FEES")

  #table(
    columns: (2fr, 3fr, 1fr),
    stroke: none,
    table.header([*SERVICE*], [*DESCRIPTION*], align(right)[*MONTHLY FEE*]),
    table.hline(stroke: (thickness: line-regular, dash: "dashed")),
    ..subscription-cells,
    table.hline(stroke: (thickness: line-light, dash: "dotted")),
    [*SUBTOTAL:*], [], align(right)[#format-money(billing.subscription-total) #currency-code],
  )
]

// --- ACCOUNT BALANCE SUMMARY ---
#if billing.previous-balance != none [
  #section-header("ACCOUNT BALANCE SUMMARY")

  #v(sp-sm)
  #grid(
    columns: table-col-summary,
    row-gutter: gutter-row-md,
    column-gutter: gutter-col-md,
    [PREVIOUS BALANCE:], align(right)[#format-money(billing.previous-balance) #currency-code],
    [PAYMENTS RECEIVED:], align(right)[#format-money(billing.payments-received) #currency-code],
    [ADJUSTMENTS:], align(right)[#format-money(billing.adjustments) #currency-code],
  )

  #if billing.balance.credit > 0 [
    #grid(
      columns: table-col-summary,
      row-gutter: gutter-row-md,
      column-gutter: gutter-col-md,
      [PREVIOUS CREDIT APPLIED:], align(right)[-#format-money(billing.balance.credit) #currency-code],
    )
  ]

  #grid(
    columns: table-col-summary,
    row-gutter: gutter-row-md,
    column-gutter: gutter-col-md,
    grid.hline(stroke: (thickness: line-light, dash: "dashed")),
    [], [],
    text(weight: "bold")[BALANCE CARRIED FORWARD:],
    align(right)[#format-money(billing.balance.balance) #currency-code],
  )
]

// --- FINANCIAL SUMMARY ---
#section-header("FINANCIAL SUMMARY")

#v(sp-sm)
#{
  let fin-cells = (
    [USAGE CHARGES:],
    align(right)[#format-money(billing.usage-subtotal - billing.subscription-total) #currency-code],
    [SUBSCRIPTION FEES:],
    align(right)[#format-money(billing.subscription-total) #currency-code],
  )
  if billing.free-credit > 0 {
    fin-cells += ([INCLUDED MINUTES CREDIT:], align(right)[-#format-money(billing.free-credit) #currency-code])
  }
  fin-cells.push(grid.cell(colspan: 2, line(length: 100%, stroke: (thickness: line-light, dash: "dotted"))))
  fin-cells += ([SUBTOTAL:], align(right)[#format-money(billing.net-usage) #currency-code])
  fin-cells += ([SURCHARGE / TAX (#(tax-rate * 100)%):], align(right)[#format-money(billing.tax) #currency-code])
  grid(
    columns: table-col-summary,
    row-gutter: gutter-row-md,
    column-gutter: gutter-col-md,
    ..fin-cells,
  )
}

#if billing.previous-balance != none [
  #grid(
    columns: table-col-summary,
    row-gutter: gutter-row-md,
    column-gutter: gutter-col-md,
    [BALANCE CARRIED FORWARD:], align(right)[#format-money(billing.balance.balance) #currency-code],
  )
]

#grid(
  columns: table-col-summary,
  row-gutter: gutter-row-md,
  column-gutter: gutter-col-md,
  grid.hline(stroke: (thickness: line-light, dash: "dashed")),
  [], [],
  text(weight: "bold")[TOTAL AMOUNT DUE:],
  align(right, text(weight: "bold", size: font-md)[#format-money(billing.total) #currency-code])
)

// --- TERMS AND CONDITIONS ---
#section-header("TERMS AND CONDITIONS")

#v(sp-xs)
#block(width: 100%, stroke: line-light, inset: sp-sm)[
  #set text(size: font-xs)
  *PAYMENT TERMS:* Payment is due within 30 days of the invoice date. Late payments are subject to a service charge of 1.5% per month on the outstanding balance.

  *SERVICE AGREEMENT:* This bill represents charges for telecommunication services provided during the billing period shown above. All calls are billed in 60-second increments. Calls marked as "NO ANSWER", "BUSY", or "FAILED" are not charged unless otherwise specified.

  *DISPUTES:* Any disputes regarding charges must be reported within 60 days of the invoice date. Please contact customer service at #support-contact for billing inquiries.

  *TAXES AND FEES:* Prices do not include applicable taxes, universal service fees, or regulatory charges unless specified.

  *SERVICE SUSPENSION:* Accounts with balances exceeding 60 days past due may be subject to service suspension without further notice.

  *PRIVACY:* Call records and billing information are maintained in accordance with applicable privacy laws and regulations.
]

// --- ASCII ART DECORATIVE DIVIDER ---
#v(sp-md)
#box(width: 1fr, repeat[-])
#text(weight: "bold")[
  END OF STATEMENT
]
#box(width: 1fr, repeat[-])

// --- REMITTANCE SLIP ---
#place(
  bottom + center,
  float: true,
  clearance: sp-md,
)[
  #v(sp-lg)
  #line(length: 100%, stroke: (thickness: line-regular, dash: "dashed"))
  #v(sp-xs)
  #text(weight: "bold")[PLEASE DETACH AND RETURN WITH YOUR PAYMENT]
  #v(sp-xs)
  #line(length: 100%, stroke: (thickness: line-regular, dash: "dashed"))
  #v(sp-sm)
  #grid(
    columns: table-col-remit,
    [
      *ACCOUNT:* #sub-account \
      *INVOICE:* #invoice-no \
      *DUE DATE:* #due-date
    ],
    align(right)[
      *AMOUNT ENCLOSED:* #currency-code #box(width: 3cm, repeat("_"))
    ]
  )
  #v(sp-sm)
  #grid(
    columns: (auto, 1fr, auto),
    column-gutter: sp-sm,
    align(bottom)[CUSTOMER SIGNATURE:],
    align(bottom)[#box(width: 100%, repeat("_"))],
    align(top)[
      #block(width: 3.5cm, height: 1.6cm, stroke: (thickness: line-regular, dash: "dashed"), inset: sp-xs)[
        #align(center + horizon)[
          #text(size: font-xs, fill: line-color-muted, style: "italic")[OFFICE STAMP / DATE]
        ]
      ]
    ],
  )
]
