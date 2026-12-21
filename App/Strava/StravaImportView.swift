import RemoteSync
import SwiftUI

struct StravaImportView: View {
    let model: StravaModel
    @State private var runs: [StravaRunCandidate] = []
    @State private var state = StravaImportState.loading
    @State private var working: Set<Int64> = []
    @State private var feedback: String?

    private typealias T = StravaImportText

    var body: some View {
        TrainerPlanPageFrame(title: T.title) {
            Text(T.intro).font(.subheadline).foregroundStyle(BrandColors.text)
            switch state {
            case .loading:
                DSStatusLine(tone: nil, text: T.loading)
            case .failed(let message):
                DSStatusLine(tone: .bad, text: T.failedTitle + MoreText.sentenceEnd + message, actionTitle: T.retry) { Task { await load() } }
            case .ready where runs.isEmpty:
                Text(T.emptyTitle).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                Text(T.empty).font(.footnote).foregroundStyle(BrandColors.dim)
            case .ready:
                ForEach(runs) { run in row(run) }
            }
            if let feedback {
                DSStatusLine(tone: nil, text: feedback)
            }
            if state == .ready, runs.count > 1 {
                Button(T.importAll(runs.count)) { Task { await importRuns(runs) } }
                    .buttonStyle(.ds(.primary))
                    .disabled(!working.isEmpty)
            }
            Text(T.footer).font(.footnote).foregroundStyle(BrandColors.dim)
        }
        .task { await load() }
        .refreshable { await load() }
    }

    private func row(_ run: StravaRunCandidate) -> some View {
        VStack(alignment: .leading, spacing: DSSpacing.s2) {
            HStack(alignment: .firstTextBaseline) {
                Text(T.runTitle(run)).font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.text)
                Spacer(minLength: DSSpacing.s2)
                Text(T.distance(run)).font(BrandFonts.number(DSLaneConstants.valueSize)).foregroundStyle(BrandColors.text)
            }
            HStack(spacing: DSSpacing.s1) {
                ForEach(Array(T.detail(run).enumerated()), id: \.offset) { index, part in
                    if index > 0 { Text(MoreText.separator).foregroundStyle(BrandColors.dim) }
                    Text(T.mark(part)).foregroundStyle(T.isWarning(part) ? BrandColors.attentionText : BrandColors.dim)
                        .fontWeight(T.isWarning(part) ? .semibold : .regular)
                }
            }
            .font(.footnote)
            .monospacedDigit()
            HStack(spacing: DSSpacing.s5) {
                if working.contains(run.id) {
                    Text(T.importing).font(.footnote).foregroundStyle(BrandColors.dim)
                } else {
                    Button(T.importButton) { Task { await importRuns([run]) } }
                        .font(.subheadline.weight(.semibold)).foregroundStyle(BrandColors.accent)
                    Button(T.ignoreButton) { Task { await ignore(run) } }
                        .font(.subheadline).foregroundStyle(BrandColors.dim)
                }
            }
            .buttonStyle(.plain)
            .frame(minHeight: DSLaneConstants.minHeight)
            .disabled(!working.isEmpty && !working.contains(run.id))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .brandCard()
    }

    private func load() async {
        state = .loading
        do {
            runs = try await model.runCandidates()
            state = .ready
        } catch StravaLinkError.retryLater {
            state = .failed(T.retryLater)
        } catch {
            state = .failed(T.failed)
        }
    }

    private func importRuns(_ selected: [StravaRunCandidate]) async {
        working = Set(selected.map(\.id))
        defer { working = [] }
        do {
            let count = try await model.importRuns(selected)
            feedback = T.imported(count)
        } catch StravaLinkError.retryLater {
            feedback = T.retryLater
        } catch {
            feedback = T.failed
        }
        if let fresh = try? await model.runCandidates() { runs = fresh }
    }

    private func ignore(_ run: StravaRunCandidate) async {
        await model.ignore([run.id])
        runs.removeAll { $0.id == run.id }
    }
}
