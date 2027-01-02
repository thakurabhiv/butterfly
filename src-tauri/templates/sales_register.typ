#import "@preview/based:0.2.0": base64

#let report = json("data.json")

#let navy = rgb("#32366b")
#let rule = 0.5pt + rgb("#8a8a8a")
#let watermark-icon = report.at("icon", default: none)
#let watermark-name = report.at("company_name", default: "Butterfly")
#let watermark-content = if (watermark-icon != none and watermark-icon != "") {
  image(base64.decode(watermark-icon), width: 585pt, height: 585pt, fit: "contain")
} else {
  text(size: 56pt, weight: "bold", fill: rgb("#e3e4f0"))[#watermark-name]
}

#let money(value) = {
  let rounded = calc.round(value * 100)
  let whole = calc.floor(rounded / 100)
  let fraction = rounded - whole * 100
  let digits = str(whole)
  let grouped = ""
  for index in range(digits.len()) {
    if index > 0 and calc.rem(digits.len() - index, 3) == 0 {
      grouped += ","
    }
    grouped += digits.at(index)
  }
  let decimals = str(fraction)
  if fraction < 10 {
    decimals = "0" + decimals
  }
  [#sym.rupee #grouped.#decimals]
}

#set page(background: watermark(watermark-content))

#set page(
  paper: "a4",
  flipped: true,
  margin: (top: 28pt, bottom: 28pt, left: 28pt, right: 28pt),
  footer: context [
    #set text(size: 8pt, fill: rgb("#444444"))
    Page #counter(page).display()/#counter(page).final().first()
  ],
)

#set text(font: ("Roboto", "Noto Sans"), size: 8pt, fill: rgb("#111111"))

#align(center)[
  #text(size: 17pt, weight: "bold", fill: navy)[#report.company_name]
  #linebreak()
  #text(size: 15pt, weight: "bold", fill: navy)[SALES REGISTER]
  #linebreak()
  #text(size: 10pt)[Financial Year: #report.financial_year]
  #linebreak()
  #text(size: 8pt, fill: rgb("#555555"))[#report.filters]
  #linebreak()
  #text(size: 7pt, fill: rgb("#666666"))[Generated: #report.generated_at]
]

#v(14pt)

#grid(
  columns: (1fr, 1fr, 1fr),
  gutter: 8pt,
  [
    #text(size: 8pt, fill: rgb("#555555"))[Invoices]
    #linebreak()
    #text(size: 15pt, weight: "bold")[#report.summary.invoice_count]
  ],
  [
    #text(size: 8pt, fill: rgb("#555555"))[Tax Collected]
    #linebreak()
    #text(size: 15pt, weight: "bold", fill: rgb("#b7791f"))[#money(report.summary.tax_collected)]
  ],
  [
    #text(size: 8pt, fill: rgb("#555555"))[Total Sales]
    #linebreak()
    #text(size: 15pt, weight: "bold", fill: rgb("#218739"))[#money(report.summary.total_sales)]
  ],
)

#v(14pt)

#grid(
  columns: (1fr, 1fr),
  gutter: 18pt,
  [
    #text(size: 9pt, weight: "bold", fill: navy)[Vendor Summary]
    #table(
      columns: (1fr, 42pt, 78pt),
      inset: (x: 3pt, y: 3pt),
      stroke: (bottom: rule),
      table.header([Vendor], [Invoices], [Total]),
      ..report.vendor_totals.map(row => (
        [#row.label],
        [#align(right)[#row.invoices]],
        [#align(right)[#money(row.amount)]],
      )).flatten(),
    )
  ],
  [
    #text(size: 9pt, weight: "bold", fill: navy)[Monthly Summary]
    #table(
      columns: (1fr, 42pt, 78pt),
      inset: (x: 3pt, y: 3pt),
      stroke: (bottom: rule),
      table.header([Month], [Invoices], [Total]),
      ..report.month_totals.map(row => (
        [#row.label],
        [#align(right)[#row.invoices]],
        [#align(right)[#money(row.amount)]],
      )).flatten(),
    )
  ],
)

#v(14pt)

#text(size: 9pt, weight: "bold", fill: navy)[Invoice Register]
#v(4pt)

#table(
  columns: (64pt, 58pt, 1.35fr, 1fr, 68pt, 72pt, 72pt, 58pt, 58pt, 58pt, 78pt),
  inset: (x: 4pt, y: 5pt),
  stroke: (x, y) => (
    top: rule,
    bottom: rule,
    left: if x == 0 { rule } else { none },
    right: if x == 10 { rule } else { none },
  ),
  align: (x, y) => {
    if y == 0 {
      if x >= 4 { right } else { left }
    } else if x >= 4 {
      right
    } else {
      left
    }
  },
  table.header(
    [#text(weight: "bold")[Invoice]],
    [#text(weight: "bold")[Date]],
    [#text(weight: "bold")[Vendor]],
    [#text(weight: "bold")[State]],
    [#text(weight: "bold")[Amount]],
    [#text(weight: "bold")[Packaging]],
    [#text(weight: "bold")[Taxable]],
    [#text(weight: "bold")[IGST]],
    [#text(weight: "bold")[CGST]],
    [#text(weight: "bold")[SGST]],
    [#text(weight: "bold")[Total]],
  ),
  ..report.rows.map(row => (
    [#row.invoice_number],
    [#row.invoice_date],
    [#row.vendor_name],
    [#row.vendor_state],
    [#money(row.amount)],
    [#money(row.pkg_charges)],
    [#money(row.taxable_amount)],
    [#money(row.tax1)],
    [#money(row.tax2)],
    [#money(row.tax3)],
    [#text(weight: "bold")[#money(row.total_amount)]],
  )).flatten(),
)
