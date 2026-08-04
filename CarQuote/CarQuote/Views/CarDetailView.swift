import SwiftUI

struct CarDetailView: View {
    let car: Car

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(car.make) \(car.model)")
                        .font(.largeTitle.bold())
                    Text(car.trim)
                        .font(.title3)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        Label(car.bodyType, systemImage: "car.fill")
                        Label(car.fuelType, systemImage: "fuelpump.fill")
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }

                HStack(spacing: 12) {
                    priceCard(title: "New (RRP)", value: car.newPrice.formattedGBP, icon: "sparkles")
                    priceCard(title: "Used range", value: car.usedPriceRangeText, icon: "arrow.triangle.2.circlepath")
                }

                PCPCalculatorView(car: car)

                realPricesSection
            }
            .padding()
        }
        .navigationTitle("\(car.make) \(car.model)")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var realPricesSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Check real prices")
                .font(.headline)
                .padding(.bottom, 4)

            if let url = car.carwowURL {
                Link(destination: url) {
                    externalLinkRow(title: "New deals on Carwow", systemImage: "sparkles")
                }
            }
            if let url = car.autotraderURL {
                Link(destination: url) {
                    externalLinkRow(title: "Used listings on Autotrader", systemImage: "arrow.triangle.2.circlepath")
                }
            }

            Text("Opens the live site in Safari. Prices there are real and current; the figures above are sample data for this demo.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.top, 6)
        }
        .padding()
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func externalLinkRow(title: String, systemImage: String) -> some View {
        HStack {
            Label(title, systemImage: systemImage)
                .foregroundStyle(.primary)
            Spacer()
            Image(systemName: "arrow.up.right.square")
                .foregroundStyle(.secondary)
        }
        .padding(.vertical, 8)
    }

    private func priceCard(title: String, value: String, icon: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.headline)
        }
        .padding()
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

#Preview {
    NavigationStack {
        CarDetailView(car: SampleData.cars[0])
    }
}
