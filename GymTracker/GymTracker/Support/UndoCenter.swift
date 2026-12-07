import Foundation
import SwiftData
import SwiftUI

/// Zeigt nach jedem Eintrag kurz „Rückgängig“ an (wie in Mail/Fotos) und warnt bei unplausiblen Mengen.
/// Schnell hintereinander getippte Wasser-Einträge werden zusammengefasst („+750 ml · 3×“) und lassen sich
/// mit einem Tipp gemeinsam zurücknehmen.
@Observable
final class UndoCenter {
    struct Toast: Identifiable, Equatable {
        let id = UUID()
        var message: String
        var icon: String
        /// Plausibilitäts-Hinweis, z. B. „Schon 6,5 l heute – vertippt?“
        var warning: String?
    }

    /// Ab dieser Tagesmenge fragt die App nach, ob man sich vertippt hat.
    static let waterWarningMl = 6000
    /// Ab so vielen kcal in einem Eintrag.
    static let mealWarningKcal = 2000.0
    static let visibleSeconds: Double = 6

    private(set) var toast: Toast?
    @ObservationIgnored private var models: [any PersistentModel] = []
    @ObservationIgnored private weak var context: ModelContext?
    @ObservationIgnored private var waterBurst: (count: Int, ml: Int)?
    @ObservationIgnored private var hideTask: Task<Void, Never>?

    // MARK: Erfassen

    @MainActor
    func recordWater(_ entry: WaterEntry, in context: ModelContext) {
        let total = Self.waterTotal(on: entry.date, in: context)
        var burst = (count: 1, ml: entry.milliliters)
        if toast != nil, let previous = waterBurst, self.context === context {
            burst = (previous.count + 1, previous.ml + entry.milliliters)
            models.append(entry)
        } else {
            models = [entry]
        }
        waterBurst = burst
        self.context = context
        let message = burst.count > 1 ? "+\(Fmt.number(Double(burst.ml))) ml Wasser · \(burst.count)×" : "+\(entry.milliliters) ml Wasser"
        let warning = total >= Self.waterWarningMl ? "Schon \(Fmt.liters(fromMilliliters: total)) l heute – vertippt?" : nil
        show(Toast(message: message, icon: "drop.fill", warning: warning))
    }

    @MainActor
    func recordMeal(_ entries: [any PersistentModel], title: String, kcal: Double, in context: ModelContext) {
        models = entries
        waterBurst = nil
        self.context = context
        let warning = kcal >= Self.mealWarningKcal ? "\(Fmt.number(kcal)) kcal in einem Eintrag – Menge richtig?" : nil
        show(Toast(message: "\(title) eingetragen", icon: "fork.knife", warning: warning))
    }

    // MARK: Aktionen

    @MainActor
    func undo() {
        guard let context, !models.isEmpty else { return dismiss() }
        for model in models {
            context.delete(model)
        }
        try? context.save()
        Haptics.success()
        models = []
        waterBurst = nil
        hideTask?.cancel()
        withAnimation(.snappy) {
            toast = Toast(message: "Zurückgenommen", icon: "arrow.uturn.backward", warning: nil)
        }
        scheduleHide(after: 1.5)
    }

    @MainActor
    func dismiss() {
        hideTask?.cancel()
        models = []
        waterBurst = nil
        withAnimation(.snappy) { toast = nil }
    }

    @MainActor
    private func show(_ newToast: Toast) {
        withAnimation(.snappy) { toast = newToast }
        scheduleHide(after: newToast.warning == nil ? Self.visibleSeconds : Self.visibleSeconds + 3)
    }

    @MainActor
    private func scheduleHide(after seconds: Double) {
        hideTask?.cancel()
        hideTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled else { return }
            self?.dismiss()
        }
    }

    /// Wasser eines Tages in ml.
    static func waterTotal(on date: Date, in context: ModelContext, calendar: Calendar = .gym) -> Int {
        let start = calendar.startOfDay(for: date)
        let end = start.addingTimeInterval(86_400)
        let descriptor = FetchDescriptor<WaterEntry>(predicate: #Predicate { $0.date >= start && $0.date < end })
        return ((try? context.fetch(descriptor)) ?? []).reduce(0) { $0 + $1.milliliters }
    }
}

/// Der Hinweis über der Tab-Leiste.
struct UndoToastView: View {
    let toast: UndoCenter.Toast
    var onUndo: () -> Void
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            HStack(spacing: Spacing.m) {
                Image(systemName: toast.icon)
                    .font(.system(size: 15, weight: .bold))
                Text(toast.message)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer(minLength: Spacing.s)
                if toast.message != "Zurückgenommen" {
                    Button("Rückgängig", action: onUndo)
                        .font(.subheadline.weight(.heavy))
                        .padding(.horizontal, Spacing.m)
                        .frame(minHeight: 36)
                        .background(Capsule().fill(Theme.primaryFill))
                        .foregroundStyle(Theme.onPrimary)
                }
            }
            if let warning = toast.warning {
                Label(warning, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption.weight(.semibold))
            }
        }
        .foregroundStyle(Theme.onAccent)
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.m)
        .background(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(toast.warning == nil ? AnyShapeStyle(Theme.brandGradientHorizontal) : AnyShapeStyle(Color(hex: 0xFFD27A)))
                .shadow(color: .black.opacity(0.3), radius: 14, y: 6)
        )
        .padding(.horizontal, Spacing.l)
        .gesture(DragGesture(minimumDistance: 10).onEnded { value in
            if value.translation.height > 10 { onClose() }
        })
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Rückgängig", onUndo)
    }
}
