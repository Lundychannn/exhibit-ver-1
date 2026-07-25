import SwiftUI

struct CandidateChipRow: View {
    let label: String
    let candidates: [String]
    let accessibilityPrefix: String
    let onSelect: (String) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label)
                .font(.caption)
                .foregroundStyle(.secondary)

            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(Array(candidates.enumerated()), id: \.offset) { index, candidate in
                        Button(candidate) {
                            onSelect(candidate)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .accessibilityIdentifier("\(accessibilityPrefix)-\(index)")
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }
}
