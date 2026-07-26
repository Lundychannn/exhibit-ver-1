import SwiftData
import SwiftUI

struct PhotoFullScreenViewer: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let exhibition: ExhibitionRecord
    let photoLibrary: any PhotoLibraryServing

    @State private var selectedIdentifier: String
    @State private var controlsAreVisible = true
    @State private var artworkNote = ""
    @State private var errorMessage: String?

    init(
        exhibition: ExhibitionRecord,
        initialIdentifier: String,
        photoLibrary: any PhotoLibraryServing
    ) {
        self.exhibition = exhibition
        self.photoLibrary = photoLibrary
        _selectedIdentifier = State(initialValue: initialIdentifier)
        _artworkNote = State(
            initialValue: exhibition.photos.first {
                $0.localIdentifier == initialIdentifier
            }?.artworkNote ?? ""
        )
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                TabView(selection: $selectedIdentifier) {
                    ForEach(orderedPhotos) { reference in
                        ZoomablePhotoPage(
                            reference: reference,
                            isSelected: selectedIdentifier
                                == reference.localIdentifier,
                            photoLibrary: photoLibrary,
                            onSingleTap: toggleControls
                        )
                        .tag(reference.localIdentifier)
                    }
                }
                .tabViewStyle(.page(indexDisplayMode: .never))

                if controlsAreVisible, selectedReference != nil {
                    photoControls
                        .transition(
                            .move(edge: .bottom).combined(with: .opacity)
                        )
                }
            }
            .background(.black)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                }
                ToolbarItem(placement: .principal) {
                    Text(pageCounter)
                        .font(.subheadline.monospacedDigit())
                }
            }
            .toolbar(
                controlsAreVisible ? .visible : .hidden,
                for: .navigationBar
            )
        }
        .preferredColorScheme(.dark)
        .onChange(of: selectedIdentifier) { _, _ in
            artworkNote = selectedReference?.artworkNote ?? ""
        }
        .alert("無法保存", isPresented: errorIsPresented) {
            Button("好", role: .cancel) {}
        } message: {
            Text(errorMessage ?? "請稍後再試。")
        }
        .accessibilityIdentifier("photo-full-screen-viewer")
    }

    private var photoControls: some View {
        VStack(spacing: 10) {
            HStack {
                TextField("作品一行筆記", text: $artworkNote)
                    .textFieldStyle(.roundedBorder)
                    .lineLimit(1)
                    .onSubmit(saveArtworkNote)
                    .accessibilityIdentifier("photo-artwork-note-field")
                Button("保存", action: saveArtworkNote)
                    .accessibilityIdentifier("photo-save-note-button")
            }

            HStack {
                if let selectedReference {
                    if exhibition.coverPhotoIdentifier
                        == selectedReference.localIdentifier {
                        Button("清除指定封面", action: clearCover)
                    } else {
                        Button("設為封面", action: setCover)
                    }
                }
                Spacer()
                Text(selectedReference?.capturedAt?.formatted(
                    .dateTime.year().month().day()
                ) ?? "無拍攝日期")
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding()
        .background(.bar)
    }

    private var orderedPhotos: [PhotoReferenceRecord] {
        exhibition.photos.sorted {
            if $0.sortOrder == $1.sortOrder {
                return $0.localIdentifier < $1.localIdentifier
            }
            return $0.sortOrder < $1.sortOrder
        }
    }

    private var selectedReference: PhotoReferenceRecord? {
        orderedPhotos.first {
            $0.localIdentifier == selectedIdentifier
        }
    }

    private var pageCounter: String {
        guard let index = orderedPhotos.firstIndex(
            where: { $0.localIdentifier == selectedIdentifier }
        ) else {
            return ""
        }
        return "\(index + 1) / \(orderedPhotos.count)"
    }

    private var errorIsPresented: Binding<Bool> {
        Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )
    }

    private func saveArtworkNote() {
        guard let selectedReference else { return }
        do {
            try ExhibitionDetailService(context: modelContext)
                .updateArtworkNote(artworkNote, for: selectedReference)
            artworkNote = selectedReference.artworkNote
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func setCover() {
        guard let selectedReference else { return }
        do {
            try ExhibitionDetailService(context: modelContext)
                .setCover(selectedReference, for: exhibition)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func clearCover() {
        do {
            try ExhibitionDetailService(context: modelContext)
                .setCover(nil, for: exhibition)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func toggleControls() {
        withAnimation(.easeInOut(duration: 0.15)) {
            controlsAreVisible.toggle()
        }
    }
}

private struct PhotoPageLoadKey: Equatable {
    let localIdentifier: String
    let isSelected: Bool
}

private struct ZoomablePhotoPage: View {
    let reference: PhotoReferenceRecord
    let isSelected: Bool
    let photoLibrary: any PhotoLibraryServing
    let onSingleTap: () -> Void

    @State private var image: UIImage?
    @State private var settledScale: CGFloat = 1
    @GestureState private var gestureScale: CGFloat = 1

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .scaleEffect(effectiveScale)
                    .gesture(magnifyGesture)
            } else if isSelected {
                ProgressView()
                    .tint(.white)
            } else {
                Color.black
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .contentShape(Rectangle())
        .onTapGesture(perform: onSingleTap)
        .task(id: loadKey) {
            guard isSelected else { return }
            do {
                let data = try await photoLibrary.originalImageData(
                    for: reference.localIdentifier
                )
                guard !Task.isCancelled else { return }
                image = UIImage(data: data)
            } catch {
                image = nil
            }
        }
        .onChange(of: isSelected) { _, selected in
            if !selected {
                settledScale = 1
            }
        }
    }

    private var loadKey: PhotoPageLoadKey {
        PhotoPageLoadKey(
            localIdentifier: reference.localIdentifier,
            isSelected: isSelected
        )
    }

    private var effectiveScale: CGFloat {
        max(1, min(5, settledScale * gestureScale))
    }

    private var magnifyGesture: some Gesture {
        MagnifyGesture()
            .updating($gestureScale) { value, gestureState, _ in
                gestureState = value.magnification
            }
            .onEnded { value in
                settledScale = max(
                    1,
                    min(5, settledScale * value.magnification)
                )
            }
    }
}
