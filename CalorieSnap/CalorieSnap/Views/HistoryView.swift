import SwiftUI
import SwiftData
import Charts

struct HistoryView: View {
    @AppStorage("dailyCalorieGoal") private var goal: Double = 2000
    @Query private var entries: [FoodEntry]
    @State private var range = 7

    init() {
        let since = Calendar.current.date(byAdding: .day, value: -90, to: Calendar.current.startOfDay(for: .now)) ?? .distantPast
        _entries = Query(filter: #Predicate<FoodEntry> { $0.date >= since }, sort: \FoodEntry.date)
    }

    private struct DayTotal: Identifiable {
        let day: Date
        let calories: Double
        let protein: Double
        let carbs: Double
        let fat: Double
        var id: Date { day }
    }

    /// One total per day for the selected range, including days with nothing logged.
    private var dayTotals: [DayTotal] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: entries) { calendar.startOfDay(for: $0.date) }
        let today = calendar.startOfDay(for: .now)
        return (0..<range).reversed().compactMap { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today) else { return nil }
            let items = grouped[day] ?? []
            return DayTotal(
                day: day,
                calories: items.reduce(0) { $0 + $1.calories },
                protein: items.reduce(0) { $0 + $1.protein },
                carbs: items.reduce(0) { $0 + $1.carbs },
                fat: items.reduce(0) { $0 + $1.fat }
            )
        }
    }

    var body: some View {
        let totals = dayTotals
        let logged = totals.filter { $0.calories > 0 }
        let average = logged.isEmpty ? 0 : logged.reduce(0) { $0 + $1.calories } / Double(logged.count)

        NavigationStack {
            List {
                Section {
                    Picker("Range", selection: $range) {
                        Text("7 days").tag(7)
                        Text("30 days").tag(30)
                        Text("90 days").tag(90)
                    }
                    .pickerStyle(.segmented)

                    Chart {
                        ForEach(totals) { total in
                            BarMark(
                                x: .value("Day", total.day, unit: .day),
                                y: .value("Calories", total.calories)
                            )
                            .foregroundStyle(total.calories > goal ? Color.red.gradient : Color.accentColor.gradient)
                        }
                        RuleMark(y: .value("Goal", goal))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: [5, 4]))
                            .foregroundStyle(.secondary)
                            .annotation(position: .top, alignment: .leading) {
                                Text("Goal").font(.caption2).foregroundStyle(.secondary)
                            }
                    }
                    .frame(height: 220)
                    .padding(.vertical, 8)
                }

                Section("Summary") {
                    LabeledContent("Average (days logged)", value: "\(average.rounded0) kcal")
                    LabeledContent("Days logged", value: "\(logged.count) of \(range)")
                    LabeledContent("Days under goal", value: "\(logged.filter { $0.calories <= goal }.count)")
                }

                Section("Days") {
                    if logged.isEmpty {
                        Text("No entries in this period.").foregroundStyle(.secondary)
                    }
                    ForEach(logged.reversed()) { total in
                        HStack {
                            VStack(alignment: .leading) {
                                Text(total.day.formatted(.dateTime.weekday(.abbreviated).day().month()))
                                Text("P \(total.protein.rounded0) · C \(total.carbs.rounded0) · F \(total.fat.rounded0) g")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text("\(total.calories.rounded0) kcal")
                                .monospacedDigit()
                                .foregroundStyle(total.calories > goal ? Color.red : Color.primary)
                        }
                    }
                }
            }
            .navigationTitle("History")
        }
    }
}
