import SwiftData
import SwiftUI

/// Alle Aktivitäten der letzten 30 Tage, nach Tagen gruppiert – wie die Umsätze in einer Banking-App.
/// Antippen oder Wischen → Rückfrage → zurücksetzen. Mit „Auswählen“ lassen sich viele Einträge
/// auf einmal zurücksetzen (z. B. alle Wasser-Einträge eines Tages).
struct ActivityHistoryView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \MealEntry.date, order: .reverse) private var meals: [MealEntry]
    @Query(sort: \WaterEntry.date, order: .reverse) private var water: [WaterEntry]
    @Query(sort: \WorkoutSession.startDate, order: .reverse) private var sessions: [WorkoutSession]
    @Query(sort: \BodyMeasurement.date, order: .reverse) private var measurements: [BodyMeasurement]

    @State private var filter: ActivityKind?
    @State private var isSelecting = false
    @State private var selection: Set<PersistentIdentifier> = []
    @State private var pendingReset: [ActivityItem] = []
    @State private var undoneMessage: String?

    private var allItems: [ActivityItem] {
        ActivityLog.items(meals: meals, water: water, sessions: sessions, measurements: measurements, now: AppClock.now)
    }

    var body: some View {
        let items = allItems.filter { filter == nil || $0.kind == filter }
        let days = ActivityLog.days(items)
        List {
            Section {
                filterChips
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            } footer: {
                Text(isSelecting
                     ? "Tippe Einträge an oder wähle ganze Tage aus."
                     : "Letzte \(ActivityLog.defaultDays) Tage. Tippe einen Eintrag an, um ihn zurückzusetzen.")
            }

            if days.isEmpty {
                EmptyStateView(
                    icon: "clock.arrow.circlepath",
                    title: "Noch keine Aktivitäten",
                    message: filter == nil
                        ? "Sobald du isst, trinkst, trainierst oder dich misst, erscheint es hier."
                        : "In den letzten \(ActivityLog.defaultDays) Tagen gibt es keine Einträge für „\(filter?.title ?? "")“."
                )
                .listRowBackground(Color.clear)
            }

            ForEach(days) { day in
                Section {
                    ForEach(day.items) { item in
                        row(item)
                            .listRowBackground(Theme.card)
                    }
                } header: {
                    dayHeader(day)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .screenBackground()
        .navigationTitle("Verlauf")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button(isSelecting ? "Fertig" : "Auswählen") {
                    Haptics.tap()
                    withAnimation(.snappy) {
                        isSelecting.toggle()
                        selection = []
                    }
                }
                .fontWeight(.semibold)
                .disabled(days.isEmpty && !isSelecting)
            }
        }
        .safeAreaInset(edge: .bottom) {
            if isSelecting {
                selectionBar(visible: items)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if let undoneMessage {
                toast(undoneMessage)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        // Nach der eigenen Leiste: so liegt „zurücksetzen“ über der schwebenden Tab-Leiste.
        .floatingTabBarInset()
        .alert(
            pendingReset.count == 1 ? "Aktivität zurücksetzen?" : "\(pendingReset.count) Aktivitäten zurücksetzen?",
            isPresented: Binding(get: { !pendingReset.isEmpty }, set: { if !$0 { pendingReset = [] } })
        ) {
            Button("Zurücksetzen", role: .destructive) { reset(pendingReset) }
            Button("Abbrechen", role: .cancel) { pendingReset = [] }
        } message: {
            Text(confirmationText)
        }
    }

    // MARK: Bausteine

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.s) {
                chip(title: "Alle", icon: "list.bullet", kind: nil)
                ForEach(ActivityKind.allCases) { kind in
                    chip(title: kind.title, icon: kind.icon, kind: kind)
                }
            }
            .padding(.horizontal, Spacing.xs)
            .padding(.vertical, Spacing.xs)
        }
    }

    private func chip(title: String, icon: String, kind: ActivityKind?) -> some View {
        let selected = filter == kind
        return Button {
            Haptics.selection()
            withAnimation(.snappy) { filter = kind }
        } label: {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(selected ? Theme.onAccent : Theme.textPrimary)
                .padding(.horizontal, Spacing.m)
                .frame(minHeight: 40)
                .background {
                    if selected {
                        Capsule().fill(Theme.brandGradientHorizontal)
                    } else {
                        Capsule().fill(Theme.card)
                    }
                }
        }
        .buttonStyle(PressScaleStyle())
    }

    private func dayHeader(_ day: ActivityDay) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(dayTitle(day.day))
                .font(.subheadline.weight(.heavy).italic())
                .foregroundStyle(Theme.textPrimary)
                .textCase(nil)
            Spacer()
            if isSelecting {
                let ids = Set(day.items.map(\.id))
                let all = ids.isSubset(of: selection)
                Button(all ? "Keinen" : "Ganzen Tag") {
                    Haptics.selection()
                    if all { selection.subtract(ids) } else { selection.formUnion(ids) }
                }
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.accent)
                .textCase(nil)
            } else {
                Text(day.summary)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .textCase(nil)
                    .lineLimit(1)
            }
        }
    }

    private func row(_ item: ActivityItem) -> some View {
        let selected = selection.contains(item.id)
        return Button {
            if isSelecting {
                Haptics.selection()
                if selected { selection.remove(item.id) } else { selection.insert(item.id) }
            } else {
                Haptics.tap()
                pendingReset = [item]
            }
        } label: {
            HStack(spacing: Spacing.m) {
                if isSelecting {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 22))
                        .foregroundStyle(selected ? Theme.accent : Theme.textTertiary)
                        .transition(.scale.combined(with: .opacity))
                }
                Image(systemName: item.kind.icon)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(tint(item.kind)))
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(1)
                    Text(item.detail)
                        .font(.caption)
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(1)
                }
                Spacer(minLength: Spacing.s)
                Text(item.amount)
                    .font(.number(15, weight: .bold))
                    .foregroundStyle(item.kind == .water ? Theme.water : Theme.textPrimary)
                    .lineLimit(1)
            }
            .padding(.vertical, 2)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if !isSelecting {
                Button {
                    pendingReset = [item]
                } label: {
                    Label("Zurücksetzen", systemImage: "arrow.uturn.backward")
                }
                .tint(Theme.recoveryStrained)
            }
        }
        .accessibilityHint(isSelecting ? "Auswählen" : "Zurücksetzen")
    }

    private func selectionBar(visible: [ActivityItem]) -> some View {
        let chosen = visible.filter { selection.contains($0.id) }
        return VStack(spacing: Spacing.s) {
            HStack {
                Button(chosen.count == visible.count && !visible.isEmpty ? "Keine auswählen" : "Alle auswählen (\(visible.count))") {
                    Haptics.selection()
                    if chosen.count == visible.count {
                        selection = []
                    } else {
                        selection = Set(visible.map(\.id))
                    }
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.accent)
                Spacer()
                Text("\(chosen.count) ausgewählt")
                    .font(.subheadline)
                    .foregroundStyle(Theme.textSecondary)
            }
            Button {
                Haptics.tap()
                pendingReset = chosen
            } label: {
                Label(chosen.isEmpty ? "Einträge auswählen" : "\(chosen.count) zurücksetzen", systemImage: "arrow.uturn.backward")
            }
            .buttonStyle(PrimaryButtonStyle(fill: chosen.isEmpty ? Theme.cardRaised : Theme.recoveryStrained, foreground: .white))
            .disabled(chosen.isEmpty)
        }
        .padding(Spacing.l)
        .background(.ultraThinMaterial)
    }

    private func toast(_ text: String) -> some View {
        Label(text, systemImage: "checkmark.circle.fill")
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.onAccent)
            .padding(.horizontal, Spacing.l)
            .frame(minHeight: 48)
            .background(Capsule().fill(Theme.brandGradientHorizontal))
            .padding(.bottom, Spacing.m)
    }

    // MARK: Logik

    private var confirmationText: String {
        if pendingReset.count == 1, let item = pendingReset.first {
            let extra = item.kind == .workout ? " Alle Sätze und die XP dafür werden ebenfalls entfernt." : ""
            return "„\(ActivityLog.describe(item, now: AppClock.now))“ wird gelöscht.\(extra) Das lässt sich nicht rückgängig machen."
        }
        let counts = ActivityKind.allCases.compactMap { kind -> String? in
            let n = pendingReset.filter { $0.kind == kind }.count
            return n > 0 ? "\(n) × \(kind.title)" : nil
        }
        return "\(counts.joined(separator: ", ")) werden gelöscht. Das lässt sich nicht rückgängig machen."
    }

    private func reset(_ items: [ActivityItem]) {
        let count = items.count
        withAnimation(.snappy) {
            ActivityLog.delete(items, in: context)
            selection.subtract(items.map(\.id))
            pendingReset = []
            if isSelecting { isSelecting = false }
            undoneMessage = count == 1 ? "Eintrag zurückgesetzt" : "\(count) Einträge zurückgesetzt"
        }
        Haptics.success()
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            withAnimation(.snappy) { undoneMessage = nil }
        }
    }

    private func dayTitle(_ day: Date) -> String {
        let name = ActivityLog.dayName(day, now: AppClock.now)
        switch name {
        case "heute": return "Heute"
        case "gestern": return "Gestern"
        default: return Fmt.weekdayDayMonth(day)
        }
    }

    private func tint(_ kind: ActivityKind) -> Color {
        switch kind {
        case .meal: Theme.mint
        case .water: Theme.water
        case .workout: Theme.lavender
        case .body: Color(hex: 0xF4F4F7)
        }
    }
}

#Preview {
    NavigationStack {
        ActivityHistoryView()
    }
    .modelContainer(DataStore.preview)
    .preferredColorScheme(.dark)
}
