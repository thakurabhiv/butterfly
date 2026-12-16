#import "@preview/based:0.2.0": base64

// src-tauri/templates/invoice.typ
#let inv = json(bytes(sys.inputs.data))

#let navy = rgb("#32366b")
#let rule = 0.6pt + rgb("#4a4a4a")

#set page(
  paper: "a4",
  margin: (top: 10mm, bottom: 14mm, left: 10mm, right: 10mm),
  footer: context [
    #set text(size: 8.5pt, fill: rgb("#222222"))
    Page #counter(page).display()/#counter(page).final().first()
  ],
)

#set text(font: ("Roboto", "Noto Sans", "Inter"), size: 8.5pt, fill: rgb("#111111"))

// Top title
#align(center)[
  #text(size: 15pt, weight: "bold", fill: navy)[TAX INVOICE]
]
#v(4pt)

// Outer bordered invoice frame
#block(width: 100%, stroke: rule, inset: 0pt)[
  // 1. Header: Logo + Seller details | Invoice metadata
  #grid(
    columns: (1.05fr, 1fr),
    stroke: (right: rule, bottom: rule),
    [
      #pad(6pt)[
        #grid(
          columns: (72pt, 1fr),
          column-gutter: 6pt,
          align: top,
          if inv.branch_owner.icon != none {
            image(base64.decode(inv.branch_owner.icon), width: 72pt, height: 72pt, fit: "contain")
          } else {
            rect(
              width: 72pt,
              height: 72pt,
              fill: black,
              inset: 4pt,
            )[
              #align(center + horizon)[
                #text(fill: white, weight: "bold", size: 10pt)[#inv.branch_owner.legal_business_name]
              ]
            ]
          },
          [
            #text(weight: "bold")[#inv.branch_owner.legal_business_name] \
            GSTIN: #inv.branch_owner.gstin \
            #for line in inv.branch_owner.address.address_lines [
              #line \
            ]
            Mobile: #inv.branch_owner.phone_number \
            Email: #inv.branch_owner.email
          ],
        )
      ]
    ],
    [
      #pad(x: 10pt, y: 6pt)[
        #grid(
          columns: (1fr, 1fr),
          row-gutter: 12pt,
          [
            Invoice \# \
            #text(size: 14pt, weight: "bold", fill: navy)[#inv.invoice_summary.invoice_number]
          ],
          [
            Invoice Date \
            #text(size: 14pt, weight: "bold", fill: navy)[#inv.invoice_summary.invoice_date]
          ],
          [
            Place Of Supply \
            #text(size: 14pt, weight: "bold", fill: navy)[#inv.invoice_summary.place_of_supply]
          ],
          [
            Financial Year \
            #text(size: 14pt, weight: "bold", fill: navy)[#inv.invoice_summary.financial_year]
          ],
        )
      ]
    ],
  )

  // 2. Vendor / Party details
  #block(width: 100%, stroke: (bottom: rule), inset: (x: 6pt, y: 7pt))[
    Vendor Details: \
    #text(weight: "bold")[#inv.vendor.vendor_name] \
    GSTIN: #inv.vendor.gstin \
    #for line in inv.vendor.address.address_lines [
      #line \
    ]
  ]

  #v(7pt)

  // 3. Line-item table + totals
  #table(
    columns: (32pt, 1.9fr, 48pt, 46pt, 50pt, 52pt, 68pt, 74pt),
    stroke: (x, y) => (
      top: rule,
      bottom: rule,
      left: if x == 0 { none } else { rule },
      right: none,
    ),
    inset: (x: 4pt, y: 5pt),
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
      [*Sr No*],
      [*Item Name*],
      [*HSN*],
      [*No. Of Bags*],
      [*Quantity*],
      [*Unit*],
      [*Price/Unit*],
      [*Amount*],
    ),
    ..inv.transactions.enumerate(start: 1).map(((idx, item)) => (
      [#idx],
      [#item.product_name \ #v(10pt)],
      [#item.hsn_sac],
      [#item.no_of_bags],
      [#item.quantity],
      [#item.unit],
      [#sym.rupee #item.price_per_unit],
      [#sym.rupee #item.amount],
    )).flatten(),

    // Subtotal row
    table.cell(colspan: 3, align: right, stroke: (top: rule, bottom: rule))[
      #text(style: "italic", weight: "bold")[Total]
    ],
    table.cell(align: right, stroke: (top: rule, bottom: rule))[
      #text(weight: "bold")[#inv.total.no_of_bags]
    ],
    table.cell(align: right, stroke: (top: rule, bottom: rule))[
      #text(weight: "bold")[#inv.total.quantity]
    ],
    table.cell(colspan: 3, align: right, stroke: (top: rule, bottom: rule))[
      #text(weight: "bold")[#sym.rupee #inv.total.amount]
    ],

    // Tax and additional charge rows (e.g. CGST, SGST, Packaging Charges, Labour)
    // ..inv.summary_rows.map(row => (
    //   table.cell(colspan: 3, align: right, stroke: (top: rule, bottom: rule))[
    //     #text(style: "italic", weight: "bold")[#row.label]
    //   ],
    //   table.cell(colspan: 5, align: right, stroke: (top: rule, bottom: rule))[
    //     #text(weight: "bold")[#inv.currency #row.amount]
    //   ],
    // )).flatten(),

    // Grand total row
    table.cell(colspan: 3, align: right, stroke: (top: rule, bottom: rule))[
      #text(style: "italic", weight: "bold")[#inv.all_total.product_name]
    ],
    table.cell(colspan: 5, align: right, stroke: (top: rule, bottom: rule))[
      #text(weight: "bold")[#sym.rupee #inv.all_total.amount]
    ],
  )

  // 4. QR code + Bank details | Authorized Signature
  #grid(
    columns: (1.45fr, 1fr),
    stroke: (right: rule, bottom: rule),
    [
      #pad(6pt)[
        #grid(
          columns: (96pt, 1fr),
          column-gutter: 10pt,
          align: top,
          // if inv.qr_path != none {
          //   image(inv.qr_path, width: 96pt, height: 96pt, fit: "contain")
          // } else {
          //   rect(width: 96pt, height: 96pt, stroke: rule)[
          //     #align(center + horizon)[#text(size: 7.5pt)[UPI QR]]
          //   ]
          // },
          rect(width: 96pt, height: 96pt, stroke: rule)[
            #align(center + horizon)[#text(size: 7.5pt)[UPI QR]]
          ],
          [
            Name: #inv.branch_owner.account_holder_name \
            Bank Name: #inv.branch_owner.bank_name \
            Branch Name: #inv.branch_owner.branch_name \
            Account \#: #inv.branch_owner.account_number \
            IFSC Code: #inv.branch_owner.ifsc_code
          ],
        )
      ]
    ],
    [
      #pad(6pt)[
        #align(center)[
          #if inv.branch_owner.signatory != none {
            image(base64.decode(inv.branch_owner.signatory), height: 74pt, fit: "contain")
          } else {
            v(74pt)
          }
          #v(4pt)
          #text(size: 11pt, weight: "bold", fill: navy)[Signature]
        ]
      ]
    ],
  )

  // 5. Notes | Terms & Conditions
  #grid(
    columns: (1fr, 1.35fr),
    stroke: (right: rule),
    [
      #pad(x: 6pt, y: 6pt)[
        #text(weight: "bold")[Notes:] \
        #inv.notes.first()
        #v(28pt)
      ]
    ],
    [
      #pad(x: 6pt, y: 6pt)[
        #text(weight: "bold")[Terms & Conditions] \
        #for (i, term) in inv.terms_and_conditions.enumerate(start: 1) [
          #i) #term \
        ]
        #v(28pt)
      ]
    ],
  )
]
