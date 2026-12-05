import SwiftUI

public struct RecipeLedgerCard: View {
    public let config: SchumannPresetConfig
    public let onViewLedger: () -> Void

    public var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("RECIPE FINGERPRINT")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(Aura.emerald)
                Spacer()
                Button(action: onViewLedger) {
                    HStack(spacing: 4) {
                        Image(systemName: "list.bullet.rectangle")
                        Text("LEDGER")
                    }
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(Aura.cyan)
                }
            }

            let hash = config.computeRecipeHash()
            Text(hash)
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(.gray)
                .lineLimit(1)
                .truncationMode(.middle)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Aura.obsidian)
                .cornerRadius(4)
        }
        .padding(14)
        .background(Aura.glass)
        .cornerRadius(8)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Aura.borderline, lineWidth: 1))
    }
}

public struct SessionLedgerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var records = SessionLedgerStore.shared.fetchRecords()

    public var body: some View {
        ZStack {
            Aura.obsidian.ignoresSafeArea()
            VStack(spacing: 16) {
                HStack {
                    Text("SESSION LEDGER")
                        .font(.system(size: 14, weight: .bold, design: .monospaced))
                        .foregroundStyle(Aura.cyan)
                    Spacer()
                    Button("Close") { dismiss() }
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(Aura.amber)
                }
                .padding([.top, .horizontal], 16)

                List(records) { r in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(r.timestamp.formatted(date: .abbreviated, time: .shortened))
                                .font(.system(size: 10, weight: .bold, design: .monospaced))
                                .foregroundStyle(.white)
                            Spacer()
                            Text(r.completionStatus)
                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                .foregroundStyle(r.completionStatus == "COMPLETED" ? Aura.emerald : Aura.crimson)
                        }
                        Text(String(format: "Target: %.2f Hz | Carrier: %.0f Hz | Duration: %.0fs", r.targetBeatHz, r.carrierHz, r.durationSeconds))
                            .font(.system(size: 9, design: .monospaced))
                            .foregroundStyle(.gray)
                        Text(r.recipeHash)
                            .font(.system(size: 8, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .listRowBackground(Aura.glass)
                }
                .scrollContentBackground(.hidden)
            }
        }
    }
}

public struct GlossarySectionView: View {
    public let onSelectTerm: (GlossaryTerm) -> Void
    @State private var selectedFilter: GlossaryCategory?

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("NEUROACOUSTIC ARCHITECTURE")
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(Aura.amber)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    filterChip(title: "ALL", category: nil)
                    ForEach(GlossaryCategory.allCases, id: \.self) { cat in
                        filterChip(title: cat.rawValue.uppercased(), category: cat)
                    }
                }
            }

            VStack(spacing: 8) {
                ForEach(filteredItems) { term in
                    Button(action: { onSelectTerm(term) }) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(term.title)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.white)
                                Text(term.formula)
                                    .font(.system(size: 9, design: .monospaced))
                                    .foregroundStyle(Aura.cyan)
                            }
                            Spacer()
                            Text(term.symbol)
                                .font(.system(size: 11, weight: .bold, design: .monospaced))
                                .foregroundStyle(Aura.violet)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Aura.violet.opacity(0.15))
                                .cornerRadius(4)
                        }
                        .padding(10)
                        .background(Aura.glass)
                        .cornerRadius(6)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Aura.borderline, lineWidth: 1))
                    }
                }
            }
        }
        .padding(14)
        .background(Aura.glass)
        .cornerRadius(8)
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Aura.borderline, lineWidth: 1))
    }

    private var filteredItems: [GlossaryTerm] {
        if let filter = selectedFilter {
            return GlossaryCatalog.shared.items.filter { $0.category == filter }
        }
        return GlossaryCatalog.shared.items
    }

    private func filterChip(title: String, category: GlossaryCategory?) -> some View {
        let isSelected = selectedFilter == category
        return Button(action: { selectedFilter = category }) {
            Text(title)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundStyle(isSelected ? Aura.obsidian : .gray)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(isSelected ? Aura.cyan : Aura.glass)
                .cornerRadius(4)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Aura.borderline, lineWidth: 1))
        }
    }
}

public struct GlossaryDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    public let term: GlossaryTerm

    public var body: some View {
        ZStack {
            Aura.obsidian.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(term.category.rawValue.uppercased())
                            .font(.system(size: 9, weight: .bold, design: .monospaced))
                            .foregroundStyle(Aura.violet)
                        Text(term.title)
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.white)
                    }
                    Spacer()
                    Button("Done") { dismiss() }
                        .font(.system(size: 12, weight: .bold, design: .monospaced))
                        .foregroundStyle(Aura.cyan)
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("MATHEMATICAL FORMULATION")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(.gray)
                    Text(term.formula)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(Aura.cyan)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Aura.glass)
                        .cornerRadius(6)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Aura.borderline, lineWidth: 1))
                }

                VStack(alignment: .leading, spacing: 6) {
                    Text("MECHANISTIC DESCRIPTION")
                        .font(.system(size: 9, weight: .bold, design: .monospaced))
                        .foregroundStyle(.gray)
                    Text(term.narrative)
                        .font(.system(size: 12))
                        .lineSpacing(4)
                        .foregroundStyle(.white)
                }

                Spacer()
            }
            .padding(20)
        }
    }
}
