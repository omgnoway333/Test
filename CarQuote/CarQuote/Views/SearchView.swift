import SwiftUI

struct SearchView: View {
    @State private var searchText = ""

    private var filteredCars: [Car] {
        guard !searchText.isEmpty else { return SampleData.cars }
        let query = searchText.lowercased()
        return SampleData.cars.filter {
            "\($0.make) \($0.model) \($0.trim)".lowercased().contains(query)
        }
    }

    var body: some View {
        NavigationStack {
            List(filteredCars) { car in
                NavigationLink(value: car) {
                    CarRow(car: car)
                }
            }
            .listStyle(.plain)
            .navigationTitle("Car Prices")
            .navigationDestination(for: Car.self) { car in
                CarDetailView(car: car)
            }
            .searchable(text: $searchText, prompt: "Search make or model")
            .overlay {
                if filteredCars.isEmpty {
                    ContentUnavailableView.search(text: searchText)
                }
            }
        }
    }
}

#Preview {
    SearchView()
}
