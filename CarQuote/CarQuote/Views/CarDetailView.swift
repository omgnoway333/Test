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
            }
            .padding()
        }
        .navigationTitle("\(car.make) \(car.model)")
        .navigationBarTitleDisplayMode(.inline)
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
