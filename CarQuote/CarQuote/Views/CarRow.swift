import SwiftUI

struct CarRow: View {
    let car: Car

    var body: some View {
        HStack {
            Image(systemName: car.imageSystemName)
                .font(.title2)
                .foregroundStyle(.tint)
                .frame(width: 36)
            VStack(alignment: .leading) {
                Text("\(car.make) \(car.model)")
                    .font(.headline)
                Text(car.trim)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text(car.newPrice.formattedGBP)
                    .font(.subheadline.bold())
                Text("New")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}
