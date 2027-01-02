#import "@preview/based:0.2.0": base64
#import "@preview/tiaoma:0.4.0"

#let inv = json("data.json")

#let navy = rgb("#32366b")
#let rule = 0.6pt + rgb("#4a4a4a")
#let placeholder = "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII="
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
#let summary-stroke = (
  top: rule,
  bottom: rule,
  left: none,
  right: none,
)

#let border-inset = 1cm
#let watermark-content = if (
  inv.branch_owner.watermark_icon != none
    and inv.branch_owner.watermark_icon != ""
    and inv.branch_owner.watermark_icon != placeholder
) {
  image(
    base64.decode(inv.branch_owner.watermark_icon),
    width: 585pt,
    height: 585pt,
    fit: "contain",
  )
} else {
  text(size: 56pt, weight: "bold", fill: rgb("#e3e4f0"))[
    #inv.branch_owner.legal_business_name
  ]
}

#set page(
  paper: "a4",
  margin: (top: 28pt, bottom: 28pt, left: 28pt, right: 28pt),
  footer: context [
    #set text(size: 9pt, fill: rgb("#222222"))
    Page #counter(page).display()/#counter(page).final().first()
  ],
  background: watermark(watermark-content),
  foreground: rect(
    width: 100% - 2 * border-inset,
    height: 100% - 2 * border-inset,
    stroke: 0.4pt + black,
  ),

)

#set text(font: ("Roboto", "Noto Sans"), size: 9pt, fill: rgb("#111111"))

#block(width: 100%, stroke: (bottom: rule), inset: 0pt)[
  #set block(spacing: 0pt)

  #block(width: 100%, stroke: (bottom: rule), inset: 5pt)[
    #align(center)[#text(size: 15pt, weight: "bold", fill: navy)[TAX INVOICE]]
  ]

  #grid(
    columns: (1fr, 1fr),
    inset: (x: 8pt, y: 5pt),
    stroke: (right: rule, bottom: rule),
    [
      #grid(
        columns: (82pt, 1fr),
        column-gutter: 4pt,
        align: top,
        if inv.branch_owner.icon != none and inv.branch_owner.icon != placeholder {
          image(base64.decode(inv.branch_owner.icon), width: 82pt, height: 82pt, fit: "contain")
        } else {
          rect(width: 82pt, height: 82pt, fill: black, inset: 3pt)[
            #align(center + horizon)[
              #text(fill: white, weight: "bold", size: 10pt)[#inv.branch_owner.legal_business_name]
            ]
          ]
        },
        [
          #text(weight: "bold")[#inv.branch_owner.legal_business_name] #linebreak()
          GSTIN: #inv.branch_owner.gstin #linebreak()
          #for line in inv.branch_owner.address.address_lines [#line #linebreak()
          ]
          #inv.branch_owner.address.state, #inv.branch_owner.address.pin_code #linebreak()
          Mobile: #inv.branch_owner.phone_number #linebreak()
          Email: #inv.branch_owner.email
        ],
      )
    ],
    [
      #grid(
        columns: (1fr, 1fr),
        row-gutter: 14pt,
        [Invoice \# #linebreak()
          #text(size: 10pt, weight: "bold", fill: navy)[#inv.invoice_summary.invoice_number]],
        [Invoice Date #linebreak()
          #text(size: 10pt, weight: "bold", fill: navy)[#inv.invoice_summary.invoice_date.slice(0, 10)]],
        [Place Of Supply #linebreak()
          #text(size: 10pt, weight: "bold", fill: navy)[#inv.invoice_summary.place_of_supply]],
        [Financial Year #linebreak()
          #text(size: 10pt, weight: "bold", fill: navy)[#inv.invoice_summary.financial_year]],
      )
    ],
  )

  #block(width: 100%, inset: (x: 6pt, y: 6pt))[
    Vendor Details: #linebreak()
    #text(weight: "bold")[#inv.vendor.vendor_name] #linebreak()
    GSTIN: #inv.vendor.gstin #linebreak()
    #for line in inv.vendor.address.address_lines [
      #line #linebreak()
    ]
    #inv.vendor.address.state, #inv.vendor.address.pin_code
  ]

  #v(5pt)
  #set text(size: 8.5pt)
  #let empty-item-row = (
    [#v(20pt)],
    [#v(20pt)],
    [#v(20pt)],
    [#v(20pt)],
    [#v(20pt)],
    [#v(20pt)],
    [#v(20pt)],
    [#v(20pt)],
  )
  #let empty-item-rows = if inv.transactions.len() < 4 {
    range(4 - inv.transactions.len()).map(_ => empty-item-row).flatten()
  } else {
    ()
  }
  #table(
    columns: (40pt, 1.9fr, 45pt, 48pt, 45pt, 44pt, 90pt, 88pt),
    stroke: (x, y) => (
      top: rule,
      bottom: rule,
      left: if x == 0 { none } else { rule },
      right: none,
    ),
    inset: (x: 4pt, y: 4pt),
    align: (x, y) => {
      if y == 0 {
        if x in (3, 4, 6, 7) { right } else { left }
      } else if x in (3, 4, 6, 7) {
        right
      } else {
        left
      }
    },
    table.header(
      [#text(weight: "bold")[Sr No]],
      [#text(weight: "bold")[Item Name]],
      [#text(weight: "bold")[HSN]],
      [#text(weight: "bold")[No. Of Bags]],
      [#text(weight: "bold")[Quantity]],
      [#text(weight: "bold")[Unit]],
      [#text(weight: "bold")[Price/Unit]],
      [#text(weight: "bold")[Amount]],
    ),
    ..inv.transactions.enumerate(start: 1).map(((idx, item)) => (
      [#text(weight: "bold")[#idx]],
      [#text(weight: "bold")[#item.product_name] \ #v(8pt)],
      [#item.hsn_sac],
      [#text(weight: "bold")[#item.no_of_bags]],
      [#text(weight: "bold")[#item.quantity]],
      [#item.unit],
      [#align(right)[#money(item.price_per_unit)]],
      [#align(right)[#money(item.amount)]],
    )).flatten(),
    ..empty-item-rows,

    table.cell(colspan: 2, align: right, stroke: summary-stroke)[
      #text(style: "italic", weight: "bold")[Total]
    ],
    table.cell(colspan: 1, stroke: summary-stroke)[],
    table.cell(align: right, stroke: summary-stroke)[
      #text(weight: "bold")[#inv.total.no_of_bags]
    ],
    table.cell(align: right, stroke: summary-stroke)[
      #text(weight: "bold")[#inv.total.quantity]
    ],
    table.cell(colspan: 2, stroke: summary-stroke)[],
    table.cell(align: right, stroke: summary-stroke)[
      #text(weight: "bold")[#money(inv.total.amount)]
    ],

    ..inv.gst_charges.map(row => (
      table.cell(colspan: 2, align: right, stroke: summary-stroke)[
        #text(style: "italic", weight: "bold")[#row.name (#row.percent%)]
      ],
      table.cell(colspan: 5, stroke: summary-stroke)[],
      table.cell(align: right, stroke: summary-stroke)[
        #text(weight: "bold")[#money(row.amount)]
      ],
    )).flatten(),

    ..inv.other_charges.map(row => (
      table.cell(colspan: 2, align: right, stroke: summary-stroke)[
        #text(style: "italic", weight: "bold")[#row.name]
      ],
      table.cell(colspan: 5, stroke: summary-stroke)[],
      table.cell(align: right, stroke: summary-stroke)[
        #text(weight: "bold")[#money(row.amount)]
      ],
    )).flatten(),

    table.cell(colspan: 2, align: right, stroke: summary-stroke)[
      #text(style: "italic", weight: "bold")[#inv.all_total.product_name]
    ],
    table.cell(colspan: 5, stroke: summary-stroke)[],
    table.cell(align: right, stroke: summary-stroke)[
      #text(weight: "bold")[#money(inv.all_total.amount)]
    ]
  )

  #grid(
    columns: (1.4fr, 1fr),
    inset: 5pt,
    stroke: (right: rule, bottom: rule),
    [
      #if inv.branch_owner.upi_id != none and inv.branch_owner.upi_id != "" [
        #grid(
          columns: (116pt, 1fr),
          column-gutter: 12pt,
          align: top,
          [
            #let qr_str = "upi://pay?pa=" + inv.branch_owner.upi_id + "&am=" + str(inv.all_total.amount) + "&cu=INR"
            #tiaoma.qrcode(qr_str, width: 116pt)
          ],
          [
            Name: #inv.branch_owner.account_holder_name #linebreak()
            Bank Name: #inv.branch_owner.bank_name #linebreak()
            Branch Name: #inv.branch_owner.branch_name #linebreak()
            Account \#: #inv.branch_owner.account_number #linebreak()
            IFSC Code: #inv.branch_owner.ifsc_code
          ],
        )
      ] else [
        Name: #inv.branch_owner.account_holder_name #linebreak()
        Bank Name: #inv.branch_owner.bank_name #linebreak()
        Branch Name: #inv.branch_owner.branch_name #linebreak()
        Account \#: #inv.branch_owner.account_number #linebreak()
        IFSC Code: #inv.branch_owner.ifsc_code
      ]
    ],
    [
      #align(center)[
        #if inv.branch_owner.signatory != none and inv.branch_owner.signatory != placeholder {
          image(base64.decode(inv.branch_owner.signatory), height: 74pt, fit: "contain")
        } else {
          v(116pt)
        }
        #v(2pt)
        #text(size: 11pt, weight: "bold", fill: navy)[Signature]
      ]
    ],
  )

  #grid(
    columns: (1fr,),
    inset: (x: 6pt, y: 6pt),
    stroke: (bottom: rule),
    [
      #text(weight: "bold")[Terms & Conditions] #linebreak()
      #for (i, term) in inv.terms_and_conditions.enumerate(start: 1) [
        #i) #term #linebreak()
      ]
      #v(48pt)
    ],
  )
]
