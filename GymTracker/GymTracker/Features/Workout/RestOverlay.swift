import SwiftUI

/// Pause zwischen den Sätzen im Vollbild: türkiser Bildschirm, „Zeit für eine Pause“, Countdown.
/// Überspringen, ±15 s oder verkleinern (dann bleibt unten die Leiste `RestTimerBar`).
struct RestOverlay: View {
    let timer: RestTimer
    @State private var didNotify = false
    @State private var breathe = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let remaining = timer.remaining(at: context.date)
            let finished = remaining <= 0
            ZStack {
                Theme.rest.ignoresSafeArea()
                VStack(spacing: Spacing.l) {
                    topBar
                    Spacer(minLength: 0)
                    VStack(spacing: Spacing.s) {
                        Image(systemName: finished ? "bolt.fill" : "wind")
                            .font(.system(size: 34, weight: .bold))
                            .foregroundStyle(Theme.onAccent.opacity(0.75))
                            .contentTransition(.symbolEffect(.replace))
                        Text(finished ? "Los geht's!" : "Zeit für eine Pause")
                            .font(.system(size: 32, weight: .heavy).italic())
                            .foregroundStyle(Theme.onAccent)
                            .multilineTextAlignment(.center)
                    }
                    ring(remaining: remaining, progress: timer.progress(at: context.date))
                    if !timer.reason.isEmpty {
                        Text(timer.reason)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Theme.onAccent.opacity(0.7))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, Spacing.xl)
                    }
                    Spacer(minLength: 0)
                    if let next = timer.next {
                        nextCard(next)
                    }
                    controls
                }
                .padding(.horizontal, Spacing.screen)
                .padding(.bottom, Spacing.l)
            }
            .onChange(of: finished) { _, isFinished in
                if isFinished, !didNotify {
                    didNotify = true
                    Haptics.success()
                }
            }
        }
        .task(id: timer.endDate) {
            didNotify = false
            guard let end = timer.endDate else { return }
            // Nach Ablauf kurz „Los geht's!“ zeigen, dann zurück zum Training.
            let wait = end.timeIntervalSinceNow + 3
            if wait > 0 { try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000)) }
            if !Task.isCancelled, timer.endDate == end { timer.stop() }
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) { breathe = true }
        }
        .accessibilityAddTraits(.isModal)
    }

    private var topBar: some View {
        HStack {
            Button {
                Haptics.tap()
                withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { timer.isMinimized = true }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Theme.onAccent.opacity(0.1)))
            }
            .accessibilityLabel("Verkleinern – Pause läuft weiter")
            Spacer()
            Text("PAUSE")
                .font(.system(.caption, design: .default, weight: .heavy))
                .tracking(2)
                .foregroundStyle(Theme.onAccent.opacity(0.6))
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.top, Spacing.s)
    }

    private func ring(remaining: TimeInterval, progress: Double) -> some View {
        ZStack {
            Circle()
                .fill(Theme.onAccent.opacity(0.06))
                .scaleEffect(breathe ? 1.04 : 0.97)
            Circle()
                .stroke(Theme.onAccent.opacity(0.12), lineWidth: 14)
            Circle()
                .trim(from: 0, to: max(0, 1 - progress))
                .stroke(Theme.onAccent, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.25), value: progress)
            VStack(spacing: 0) {
                Text(format(remaining))
                    .font(.number(76, weight: .heavy))
                    .foregroundStyle(Theme.onAccent)
                    .monospacedDigit()
                    .contentTransition(.numericText(countsDown: true))
                Text(remaining <= 0 ? "Pause vorbei" : "von \(RestAdvisor.format(Int(timer.total)))")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.onAccent.opacity(0.6))
            }
        }
        .frame(width: 270, height: 270)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Noch \(Int(remaining.rounded(.up))) Sekunden Pause")
    }

    private func nextCard(_ next: String) -> some View {
        HStack(spacing: Spacing.m) {
            Image(systemName: "arrow.forward.circle.fill")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Theme.onAccent)
            VStack(alignment: .leading, spacing: 1) {
                Text("Als Nächstes")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.onAccent.opacity(0.6))
                Text(next)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(Theme.onAccent)
                    .lineLimit(2)
            }
            Spacer(minLength: 0)
        }
        .padding(Spacing.m)
        .background(RoundedRectangle(cornerRadius: Radius.card, style: .continuous).fill(Color.white.opacity(0.35)))
    }

    private var controls: some View {
        HStack(spacing: Spacing.s) {
            adjustButton("−15") { timer.add(-15) }
            Button {
                Haptics.tap()
                timer.stop()
            } label: {
                Label("Überspringen", systemImage: "forward.end.fill")
            }
            .buttonStyle(PrimaryButtonStyle(fill: Theme.primaryFill, foreground: Theme.onPrimary))
            adjustButton("+15") { timer.add(15) }
        }
    }

    private func adjustButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.selection()
            action()
        } label: {
            Text(title)
                .font(.number(17, weight: .bold))
                .foregroundStyle(Theme.onAccent)
                .frame(width: Metrics.minTap, height: Metrics.minTap)
                .background(Circle().fill(Color.white.opacity(0.35)))
        }
        .buttonStyle(PressScaleStyle())
        .accessibilityLabel(title.hasPrefix("+") ? "15 Sekunden länger" : "15 Sekunden kürzer")
    }

    private func format(_ interval: TimeInterval) -> String {
        RestAdvisor.format(Int(interval.rounded(.up)))
    }
}
