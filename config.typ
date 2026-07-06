// ==========================================
// FILE: config.typ
// DESC: BILLING PARAMETERS AND METADATA
// ==========================================

#import "@preview/datify:1.0.1": *

// --- BILLING RULES ---
// Filter by caller prefixes (CLID). Multiple prefixes supported.
// Example: ("+04240803001", "+04240803002") or ("424",)
#let caller-prefixes = ("+042408039910",)

// --- CARRIER / OPERATOR INFO ---
#let carrier-name = "Strategic Explorations Ltd."
#let carrier-address = "71-75, Shelton Street\nLondon, Greater London\n WC2H 9JQ, United Kingdom"
#let support-contact = "+042-4-0803-9905"

// --- FORM METADATA (复古表单编号) ---
#let form-no = "TEL-42-B"
#let form-rev = "REV.2026"

// --- SUBSCRIBER INFO ---
#let sub-name = "Yukari Chiba"
#let sub-address = [Somewhere\ Hakurei Shrine\ Gensokyo]
#let sub-account = "ACT-042-4-0803"

// --- INVOICE DATES (will be dynamically calculated from CSV data in logic.typ) ---
// These are fallback values, actual dates come from CSV analysis
#let fallback-startday = datetime(year: 2025, month: 1, day: 1)
#let fallback-endday = datetime(year: 2025, month: 1, day: 31)
#let today = datetime.today()
#let dueday = today + duration(days: 30)

// --- INVOICE METADATA ---
#let invoice-no = [INV-#custom-date-format(today, pattern: "yyyyMMdd")-01]
#let issue-date = custom-date-format(today, pattern: "yyyy/MM/dd")
#let due-date = custom-date-format(today + duration(days: 30), pattern: "yyyy/MM/dd")

// --- CURRENCY SETTINGS ---
#let currency-code = "DNC"

// --- TIERED RATE STRUCTURE ---
// Define rate tiers: (threshold seconds, rate per minute)
// Use none for unlimited threshold
#let rate-tiers = (
  (name: "TIER I", threshold: 60, rate: 0.00000),
  (name: "TIER II", threshold: 300, rate: 0.00001),
  (name: "TIER III", threshold: 3000, rate: 0.00005),
  (name: "TIER IV", threshold: none, rate: 0.0001),
)

// Universal Service Tax / VAT
#let tax-rate = 0.00 // Set to 0.0825 for 8.25% tax

// --- FREE MINUTES (包含免费分钟数) ---
// Set free-minutes = 0 to disable. Scope: "answered" (only connected calls) or "all".
#let free-minutes = 600
#let free-minutes-scope = "answered"

// --- SERVICE SUBSCRIPTION FEES ---
// Recurring monthly charges (name, monthly fee, description)
// Leave empty () if no subscriptions
#let subscription-fees = (
  (name: "Basic Line Service", fee: 00.00, desc: "Monthly line usage and basic features"),
)

// --- ACCOUNT BALANCE ---
// Previous billing period balance
// Set previous-balance = none to disable balance section
#let previous-balance = 0.00
#let payments-received = 0.00
#let adjustments = 0.00
// Set to positive for credit (we owe customer), negative for debit (customer owes us)
#let previous-credit = 0.00
