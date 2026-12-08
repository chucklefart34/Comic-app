import SwiftData
import SwiftUI

/// List mode: every scanned book stacks up as a row with its cover, key notes and value, under a running total —
/// like Key Collector's scanner, but priced from completed sales of the exact edition.
struct ScanList: View {
    @Environment(WebBot.self) private var bot
    @Environment(\.modelContext) private var modelContext
    let session: ScanSession
    let onComps: (TrayItem) -> Void
    let onFix: (TrayItem) -> Void
    let onSearch: (TrayItem) -> Void
    let onAddAll: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().overlay(Color.white.opacity(0.08))
            if session.items.isEmpty {
                ContentUnavailableView {
                    Label("Start scanning", systemImage: "barcode.viewfinder")
                } description: {
                    Text("Point at barcodes or covers. Each book stacks up here with its value; scanning one again adds to its count.")
                }
                .frame(maxHeight: .infinity)
            } else {
                List {
                    ForEach(session.items) { item in
                        ScanListRow(item: item)
                            .contentShape(Rectangle())
                            .onTapGesture { if item.record != nil { onComps(item) } else { onSearch(item) } }
                            .contextMenu { menu(for: item) }
                            .swipeActions(edge: .trailing) {
                                Button(role: .destructive) { session.remove(item) } label: {
                                    Label("Remove", systemImage: "trash")
                                }
                            }
                            .swipeActions(edge: .leading) {
                                Button { item.quantity += 1 } label: { Label("+1", systemImage: "plus") }
                                    .tint(Theme.good)
                                if item.quantity > 1 {
                                    Button { item.quantity -= 1 } label: { Label("−1", systemImage: "minus") }
                                }
                            }
                            .listRowBackground(Theme.card)
                            .listRowInsets(EdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 14))
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
        .background(Theme.card)
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(session.bookCount == 1 ? "1 book" : "\(session.bookCount) books")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
                HStack(spacing: 8) {
                    Text(formatCents(session.totalCents))
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.snappy, value: session.totalCents)
                    if session.anyWorking { ProgressView().controlSize(.small).tint(Theme.secondary) }
                }
            }
            Spacer()
            Menu {
                Section("Price every book as") {
                    ForEach(PriceBand.allCases) { band in
                        Button("\(band.rawValue) (\(band.gradeRange))") { session.setBand(band) }
                    }
                }
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.headline)
                    .frame(width: 44, height: 44)
                    .foregroundStyle(.white)
                    .background(Theme.cardRaised, in: Circle())
            }
            .disabled(session.items.isEmpty)
            .accessibilityLabel("Condition for every book")
            Button(action: onAddAll) {
                HStack(spacing: 6) {
                    Text("Add \(session.addableCount)")
                    Image(systemName: "chevron.right").font(.subheadline.weight(.bold))
                }
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .frame(height: 44)
                .background(session.addableCount > 0 ? Theme.accent : Theme.cardRaised, in: Capsule())
            }
            .disabled(session.addableCount == 0)
            .accessibilityLabel("Add \(session.addableCount) to Collection")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private func menu(for item: TrayItem) -> some View {
        if let record = item.record {
            Section("Condition") {
                ForEach(PriceBand.allCases) { band in
                    Button {
                        if record.spec.graded {
                            var spec = record.spec
                            spec.graded = false
                            record.update(spec: spec)
                        }
                        record.condition = band.condition
                        record.refreshValue()
                    } label: {
                        let current = record.condition == .graded ? nil : (record.condition?.band ?? .mid)
                        if current == band {
                            Label("\(band.rawValue) (\(band.gradeRange))", systemImage: "checkmark")
                        } else {
                            Text("\(band.rawValue) (\(band.gradeRange))")
                        }
                    }
                }
            }
            Button { onComps(item) } label: { Label("Comps & details", systemImage: "chart.line.uptrend.xyaxis") }
            Button { session.startAddingPhoto(to: item) } label: { Label("Wrong? Scan barcode", systemImage: "barcode.viewfinder") }
            Button { onFix(item) } label: { Label("Pick the right one", systemImage: "pencil") }
            Button { session.reprice(item, bot: bot, context: modelContext) } label: { Label("Refresh price", systemImage: "arrow.clockwise") }
        } else {
            Button { onSearch(item) } label: { Label("Search by title", systemImage: "magnifyingglass") }
        }
        Button(role: .destructive) { session.remove(item) } label: { Label("Remove", systemImage: "trash") }
    }
}

/// One book in the scan list.
struct ScanListRow: View {
    let item: TrayItem

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            cover
                .frame(width: 46, height: 69)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                    .lineLimit(2)
                if let spec = item.record?.spec {
                    let line = [spec.publisher.nilIfEmpty, spec.year.nilIfEmpty, spec.detailLine.nilIfEmpty].compactMap { $0 }.joined(separator: " · ")
                    if !line.isEmpty {
                        Text(line).font(.caption).foregroundStyle(Theme.secondary).lineLimit(1)
                    }
                    if let key = spec.keyNotes.first {
                        HStack(spacing: 5) {
                            Text("KEY")
                                .font(.caption2.weight(.heavy))
                                .padding(.horizontal, 5).padding(.vertical, 1)
                                .background(Theme.caution, in: RoundedRectangle(cornerRadius: 4))
                                .foregroundStyle(.black)
                            Text(key + (spec.keyNotes.count > 1 ? " +\(spec.keyNotes.count - 1)" : ""))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(Theme.caution)
                                .lineLimit(1)
                        }
                    }
                }
                if item.addingPhoto {
                    Label("Scan its barcode now", systemImage: "barcode.viewfinder")
                        .font(.caption.weight(.semibold)).foregroundStyle(Theme.caution)
                } else if item.needsCheck && !item.isWorking {
                    Label("Check match", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.semibold)).foregroundStyle(Theme.caution)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            price
        }
    }

    private var title: String {
        guard let spec = item.record?.spec else {
            if case .notFound = item.state { return "Not identified — tap to search" }
            return item.status
        }
        let name = spec.title.isEmpty ? "Unknown comic" : spec.title
        return spec.issue.isEmpty ? name : "\(name) #\(spec.issue)"
    }

    @ViewBuilder
    private var cover: some View {
        if let record = item.record, record.imageURL != nil {
            CoverArt(url: record.imageURL, cornerRadius: 4)
        } else if let photo = item.photo {
            Image(uiImage: photo).resizable().scaledToFill().clipShape(RoundedRectangle(cornerRadius: 4))
        } else {
            CoverArt(cornerRadius: 4)
        }
    }

    private var price: some View {
        VStack(alignment: .trailing, spacing: 3) {
            switch item.state {
            case .identifying, .waitingSecond:
                ProgressView().tint(Theme.accent)
            case .notFound:
                Image(systemName: "questionmark.circle").foregroundStyle(Theme.tertiary)
            case .pricing, .done:
                if let cents = item.unitCents {
                    Text(formatCents(cents))
                        .font(.headline)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                } else if item.state == .pricing {
                    ProgressView().controlSize(.small)
                } else {
                    Text("N/A").font(.headline).foregroundStyle(Theme.tertiary)
                }
                if item.quantity > 1 {
                    Text("×\(item.quantity) = \(formatCents(item.totalCents))")
                        .font(.caption.weight(.semibold))
                        .monospacedDigit()
                }
                Text(basis)
                    .font(.caption2)
                    .foregroundStyle(basisColor)
                    .lineLimit(1)
                Text(conditionLabel)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Theme.secondary)
            }
        }
        .frame(minWidth: 72, alignment: .trailing)
    }

    /// How solid the price is: number of matching sales, or "estimate".
    private var basis: String {
        if item.state == .pricing { return "pricing…" }
        guard let valuation = item.record?.valuation else { return item.priceError ?? "" }
        let value = valuation.value(for: item.record?.condition, spec: item.record?.spec ?? ComicSpec())
        if value.cents == nil { return item.priceError ?? "no sales" }
        if value.basis == .estimate { return "estimate" }
        let count = valuation.rawSaleCount + valuation.graded.reduce(0) { $0 + $1.count }
        return count == 1 ? "1 sale" : "\(count) sales"
    }

    private var basisColor: Color {
        switch item.record?.valuation?.confidence {
        case .high: return Theme.good
        case .medium: return Theme.secondary
        default: return Theme.caution
        }
    }

    private var conditionLabel: String {
        guard let record = item.record else { return "" }
        if record.condition == .graded { return "\(record.spec.company.rawValue) \(record.spec.gradeText)" }
        return (record.condition?.band ?? .mid).rawValue
    }
}
