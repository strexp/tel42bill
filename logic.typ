// ==========================================
// FILE: logic.typ
// DESC: CSV PARSING AND DATA PROCESSING
// ==========================================
#import "config.typ": *

// Helper: Insert thousands separators into an integer string
#let add-thousands(s) = {
  let out = ""
  let n = s.len()
  for (i, c) in s.clusters().enumerate() {
    if i > 0 and calc.rem(n - i, 3) == 0 {
      out += ","
    }
    out += c
  }
  out
}

// Helper: Format currency to 2 decimals with thousands separators;
// negative values are wrapped in parentheses (accounting style).
#let format-money(amount) = {
  let neg = amount < 0
  let abs = calc.abs(amount)
  let rounded = calc.round(abs, digits: 2)
  let parts = str(rounded).split(".")
  let int-part = parts.at(0)
  let dec-part = if parts.len() > 1 { parts.at(1) } else { "00" }
  if dec-part.len() == 1 { dec-part += "0" }
  let result = add-thousands(int-part) + "." + dec-part
  if neg { "(" + result + ")" } else { result }
}

// Helper: Format a duration (seconds) as "Xs" or "Xm Ys"
#let format-duration(sec) = {
  if sec < 60 { str(sec) + "s" }
  else {
    let m = int(sec / 60)
    let s = sec - m * 60
    if s == 0 { str(m) + "m" } else { str(m) + "m " + str(s) + "s" }
  }
}

// Helper: Format a per-minute rate, trimming trailing zeros
#let format-rate(rate) = {
  if rate == 0 { "0" }
  else {
    let s = str(calc.round(rate, digits: 5))
    while s.ends-with("0") and s.contains(".") { s = s.slice(0, s.len() - 1) }
    if s.ends-with(".") { s = s.slice(0, s.len() - 1) }
    s
  }
}

// Helper: Convert small integers to lowercase Roman numerals (I..X)
#let to-roman(n) = {
  let romans = ("", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X")
  if n >= 1 and n < romans.len() { romans.at(n) } else { str(n) }
}

// Helper: Map Asterisk disposition to a 3-letter CDR status code
#let sts-codes = (ANSWERED: "ANS", BUSY: "BUS", "NO ANSWER": "NOA", FAILED: "FAL")

// Helper: Extract actual number from CLID (e.g. """Name"" <Number>" -> "Number")
#let extract-clid(raw-clid) = {
  let parts = raw-clid.split("<")
  if parts.len() > 1 {
    parts.at(1).replace(">", "").trim()
  } else {
    raw-clid.trim()
  }
}

// Helper: Find the rate tier for a given call duration.
// Returns (rate, idx, name) so callers reuse a single lookup.
#let find-tier(seconds) = {
  for (idx, tier) in rate-tiers.enumerate() {
    let threshold = tier.at("threshold")
    if threshold == none or seconds <= threshold {
      return (rate: tier.at("rate"), idx: idx, name: tier.at("name"))
    }
  }
  let last = rate-tiers.last()
  (rate: last.at("rate"), idx: rate-tiers.len() - 1, name: last.at("name"))
}

// Helper: Parse date string to datetime object
#let parse-date(date-str) = {
  if date-str.len() >= 10 {
    let year = int(date-str.slice(0, 4))
    let month = int(date-str.slice(5, 7))
    let day = int(date-str.slice(8, 10))
    datetime(year: year, month: month, day: day)
  } else {
    none
  }
}

// Helper: Calculate subscription fees total
#let calculate-subscription-total() = {
  let total = 0.0
  for sub in subscription-fees {
    total += sub.at("fee", default: 0.0)
  }
  total
}

// Helper: Calculate balance carried forward
#let calculate-balance-forward() = {
  if previous-balance == none {
    return (balance: 0.0, credit: 0.0)
  }
  let net-balance = previous-balance - payments-received + adjustments
  // If there's a credit from previous period, apply it
  net-balance -= previous-credit
  (
    balance: net-balance,
    credit: previous-credit,
  )
}

// Main logic: Load CSV and calculate costs
#let generate-billing-data() = {
  let raw-data = csv("calls.csv", row-type: dictionary)

  let processed-rows = ()
  let subtotal = 0.0
  let all-dates = ()
  // Free minutes consumption tracking
  let free-seconds-remaining = free-minutes * 60
  let free-seconds-used = 0
  let free-credit = 0.0
  // Initialize tier breakdown dynamically from rate-tiers
  let tier-breakdown = (:)
  for (idx, tier) in rate-tiers.enumerate() {
    tier-breakdown.insert("tier" + str(idx + 1), (calls: 0, seconds: 0, cost: 0.0))
  }

  for row in raw-data {
    let clid-raw = row.at("CLID", default: "")
    let caller-num = extract-clid(clid-raw)

    // Apply prefix filter
    if caller-prefixes.any(p => caller-num.starts-with(p)) {
      let start-str = row.at("start", default: "")
      let date = if start-str.len() >= 10 { start-str.slice(0, 10) } else { "N/A" }
      let time = if start-str.len() >= 19 { start-str.slice(11, 19) } else { "N/A" }

      // Collect dates for dynamic range calculation
      let parsed-date = parse-date(start-str)
      if parsed-date != none {
        all-dates.push(parsed-date)
      }

      // Parse Userfield -> [SRC IP] dialing [DESTINATION]
      let uf = row.at("userfield", default: "")
      let src-ip = "UNKNOWN"
      let real-dst = row.at("dst", default: "") // Fallback to dst

      let uf-parts = uf.split(" dialing ")
      if uf-parts.len() == 2 {
        src-ip = uf-parts.at(0).trim()
        real-dst = uf-parts.at(1).trim()
      }

      let billsec = int(row.at("billsec", default: "0"))
      let disp = row.at("disposition", default: "")

      // Calculate charge with tiered pricing (only if ANSWERED)
      let cost = 0.0
      let tier-roman = "-"
      let rate = 0.0
      if disp == "ANSWERED" {
        let tier-info = find-tier(billsec)
        rate = tier-info.rate
        cost = (billsec * rate) / 60.0

        let tier-idx-num = tier-info.idx + 1
        tier-roman = to-roman(tier-idx-num)
        let tier-idx = "tier" + str(tier-idx-num)
        tier-breakdown.at(tier-idx).calls += 1
        tier-breakdown.at(tier-idx).seconds += billsec
        tier-breakdown.at(tier-idx).cost += cost
      }

      // Free minutes consumption (tracked as credit; cost kept full).
      // Scope "answered" consumes only on connected calls; "all" on any with billsec.
      let applies = if free-minutes-scope == "answered" { disp == "ANSWERED" } else { billsec > 0 }
      if applies and free-seconds-remaining > 0 and billsec > 0 {
        let covered = calc.min(billsec, free-seconds-remaining)
        free-seconds-used += covered
        free-seconds-remaining -= covered
        free-credit += covered * rate / 60.0
      }

      subtotal += cost

      processed-rows.push((
        date: date,
        time: time,
        src: caller-num,
        ip: src-ip,
        dst: real-dst,
        sec: billsec,
        disp: disp,
        cost: cost,
        tier: tier-roman,
      ))
    }
  }

  // Calculate date range from actual data
  let min-date = if all-dates.len() > 0 {
    all-dates.fold(all-dates.at(0), (a, b) => if a < b { a } else { b })
  } else { fallback-startday }
  let max-date = if all-dates.len() > 0 {
    all-dates.fold(all-dates.at(0), (a, b) => if a > b { a } else { b })
  } else { fallback-endday }

  // Calculate statistics
  let total-calls = processed-rows.len()
  let answered-calls = processed-rows.filter(r => r.disp == "ANSWERED").len()
  let total-seconds = processed-rows.filter(r => r.disp == "ANSWERED").map(r => r.sec).sum(default: 0)
  let avg-duration = if answered-calls > 0 { total-seconds / answered-calls } else { 0 }

  // Calculate subscription fees
  let subscription-total = calculate-subscription-total()

  // Calculate previous balance
  let balance-info = calculate-balance-forward()
  let usage-subtotal = subtotal + subscription-total
  let net-usage = usage-subtotal - free-credit
  let tax-amount = net-usage * tax-rate
  let total-due = net-usage + tax-amount + balance-info.balance

  return (
    records: processed-rows,
    usage-subtotal: usage-subtotal,
    net-usage: net-usage,
    subscription-total: subscription-total,
    subscriptions: subscription-fees,
    balance: balance-info,
    previous-balance: previous-balance,
    payments-received: payments-received,
    adjustments: adjustments,
    tax: tax-amount,
    total: total-due,
    free-credit: free-credit,
    free-minutes-total: free-minutes,
    free-seconds-used: free-seconds-used,
    free-minutes-remaining: free-seconds-remaining,
    date-range: (
      start: min-date,
      end: max-date,
    ),
    stats: (
      total-calls: total-calls,
      answered-calls: answered-calls,
      total-seconds: total-seconds,
      avg-duration: avg-duration,
    ),
    tier-breakdown: tier-breakdown,
  )
}
