#import "@preview/based:0.2.0": base64

#let report = json("data.json")

#let navy = rgb("#32366b")
#let rule = 0.5pt + rgb("#8a8a8a")
#let amber = rgb("#b7791f")
#let green = rgb("#218739")
#let watermark-icon = report.at("icon", default: none)
#let watermark-name = report.at("company_name", default: report.title)
#let watermark-content = if (watermark-icon != none and watermark-icon != "") {
  image(base64.decode(watermark-icon), width: 585pt, height: 585pt, fit: "contain")
} else {
  text(size: 56pt, weight: "bold", fill: rgb("#e3e4f0"))[#watermark-name]
}

#let summary-color(label) = {
  if label == "Tax Collected" or label == "Total Tax" {
    amber
  } else if label == "Total Sales" or label == "Sales Including Tax" {
    green
  } else {
    rgb("#111111")
  }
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
  #text(size: 17pt, weight: "bold", fill: navy)[#report.title]
  #linebreak()
  #text(size: 10pt)[Financial Year: #report.financial_year]
  #linebreak()
  #text(size: 8pt, fill: rgb("#555555"))[#report.filters]
  #linebreak()
  #text(size: 7pt, fill: rgb("#666666"))[Generated: #report.generated_at]
]

#v(14pt)

#if report.summary.len() > 0 [
  #grid(
    columns: report.summary.map(_ => 1fr),
    gutter: 8pt,
    ..report.summary.map(item => [
      #text(size: 8pt, fill: rgb("#555555"))[#item.label]
      #linebreak()
      #text(size: 14pt, weight: "bold", fill: summary-color(item.label))[#item.value]
    ]).flatten(),
  )
  #v(14pt)
]

#table(
  columns: report.columns.map(_ => 1fr),
  inset: (x: 4pt, y: 5pt),
  stroke: (x, y) => (
    top: rule,
    bottom: rule,
    left: if x == 0 { rule } else { none },
    right: if x == report.columns.len() - 1 { rule } else { none },
  ),
  table.header(
    ..report.columns.map(column => [#text(weight: "bold")[#column]]).flatten(),
  ),
  ..report.rows.map(row => (
    ..row.enumerate().map(((index, cell)) => [
      #text(
        fill: if report.title == "GST Tax Report" and index == 1 { amber } else { rgb("#111111") },
      )[#cell]
    ]).flatten(),
  )).flatten(),
)
