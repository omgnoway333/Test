import SwiftUI

struct PCPCalculatorView: View {
    let car: Car

    @State private var depositPercent: Double = 10
    @State private var apr: Double = 9.9
    @State private var termMonths: Int = 36
    @State private var annualMileage: Int = 10000
    @State private var useCustomBalloon = false
    @State private var customBalloon: Double = 0

    private var deposit: Double {
        car.newPrice * depositPercent / 100
    }

    private var estimatedBalloon: Double {
        PCPCalculator.estimatedBalloonPayment(price: car.newPrice, termMonths: termMonths, annualMileage: annualMileage)
    }

    private var balloonPayment: Double {
        useCustomBalloon ? customBalloon : estimatedBalloon
    }

    private var quote: PCPQuote {
        PCPCalculator.quote(price: car.newPrice, deposit: deposit, apr: apr, termMonths: termMonths, balloonPayment: balloonPayment)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("PCP Finance Calculator")
                .font(.headline)

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Deposit")
                    Spacer()
                    Text("\(Int(depositPercent))% (\(deposit.formattedGBP))")
                        .foregroundStyle(.secondary)
                }
                Slider(value: $depositPercent, in: 0...50, step: 5)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("APR")
                    Spacer()
                    Text(String(format: "%.1f%%", apr))
                        .foregroundStyle(.secondary)
                }
                Slider(value: $apr, in: 0...15, step: 0.1)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("Term")
                Picker("Term", selection: $termMonths) {
                    Text("24 mo").tag(24)
                    Text("36 mo").tag(36)
                    Text("48 mo").tag(48)
                    Text("60 mo").tag(60)
                }
                .pickerStyle(.segmented)
            }

            Stepper("Annual mileage: \(annualMileage.formatted()) mi", value: $annualMileage, in: 5000...30000, step: 1000)

            Toggle("Set my own final payment", isOn: $useCustomBalloon)

            if useCustomBalloon {
                HStack {
                    Text("Final (balloon) payment")
                    Spacer()
                    TextField("Amount", value: $customBalloon, format: .number)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 100)
                }
            } else {
                HStack {
                    Text("Estimated final payment")
                    Spacer()
                    Text(balloonPayment.formattedGBP)
                        .foregroundStyle(.secondary)
                }
                .onAppear { customBalloon = estimatedBalloon }
            }

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                summaryRow("Amount financed", quote.amountFinanced.formattedGBP)
                summaryRow("Monthly payment", quote.monthlyPayment.formattedGBP, highlight: true)
                summaryRow("Final payment", quote.balloonPayment.formattedGBP)
                summaryRow("Total cost of finance", quote.totalCost.formattedGBP)
            }
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func summaryRow(_ title: String, _ value: String, highlight: Bool = false) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(highlight ? .primary : .secondary)
            Spacer()
            Text(value)
                .font(highlight ? .title3.bold() : .body)
        }
    }
}

#Preview {
    ScrollView {
        PCPCalculatorView(car: SampleData.cars[0])
            .padding()
    }
}
