# CarQuote

An iPhone app (SwiftUI, iOS 17+) for searching cars and comparing new price,
used price range, and estimated PCP (Personal Contract Purchase) monthly
payments.

## Features

- Search across make, model, and trim
- New (RRP) price and a used price range per car
- A PCP finance calculator with adjustable deposit, APR, term (24/36/60
  months), and annual mileage, with an auto-estimated final (balloon)
  payment that can be overridden manually
- "Check real prices" deep links from each car's detail screen out to
  Carwow (new deals) and Autotrader (used listings) for that make/model

## Data

All car and pricing data lives in `CarQuote/Data/SampleData.swift` and is
illustrative sample data, not live market pricing. To use real prices, swap
`SampleData` for calls into a car-pricing or finance API and keep the rest
of the app (models, views, PCP math) unchanged.

Carwow and Autotrader don't offer a public pricing API, so real prices
aren't pulled into the app directly — `Car.carwowURL` and `Car.autotraderURL`
in `Models/Car.swift` instead build best-effort deep links to those sites'
own search/deal pages for the selected make and model, opened in Safari via
`Link`. If a specific slug or query param ever changes on their end, the
link still lands on the right site rather than breaking.

## PCP calculation

`CarQuote/Models/PCPCalculator.swift` implements the standard PCP
amortization formula: interest accrues on the financed amount, and the
final "balloon" payment is treated as a lump sum due at the end of the
term and discounted back at the monthly rate.

## Running the app

Requires a Mac with Xcode 15 or later.

1. Open `CarQuote.xcodeproj` in Xcode
2. Select an iPhone simulator (or a connected device)
3. Press Run (⌘R)

## Project structure

```
CarQuote/
  CarQuoteApp.swift        App entry point
  Models/
    Car.swift               Car model + currency formatting
    PCPCalculator.swift      PCP finance math
  Data/
    SampleData.swift        Sample car/price dataset
  Views/
    SearchView.swift         Search list (root screen)
    CarRow.swift              List row
    CarDetailView.swift       Car detail screen
    PCPCalculatorView.swift   PCP calculator UI
```
