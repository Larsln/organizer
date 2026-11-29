import PhotosUI
import SwiftUI

/// Creates items, one after the other.
///
/// The name is the only thing that has to be typed. Everything else is one tap on a chip below
/// it: number, photo, category, best-before date, note, product code and place. A chip that is
/// set shows its value, so the row of chips is also the summary of what will be saved. After
/// "add" the sheet stays open for the next item; category and place carry over, because things
/// that are put away together usually share them.
struct QuickAddSheet: View {
    /// Where the items go; a loose place with no name lets the person choose in the sheet.
    @State var place: Place
    @State var placeName: String?
    let onChange: () -> Void

    @Environment(Session.self) private var session
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var quantity = 1
    @State private var photos: [Data] = []
    @State private var category: String?
    @State private var bestBefore: Date?
    @State private var note = ""
    @State private var showsNote = false
    @State private var barcode: String?

    @State private var added: [Item] = []
    @State private var isSaving = false
    @State private var failure: String?

    @State private var isPickingDate = false
    @State private var isTakingPhoto = false
    @State private var isScanningBarcode = false
    @State private var isChoosingPlace = false
    @State private var isChoosingCategory = false
    @State private var labelToPrint: Item?
    @FocusState private var nameFocused: Bool

    init(place: Place = .loose, placeName: String? = nil, onChange: @escaping () -> Void) {
        _place = State(initialValue: place)
        _placeName = State(initialValue: placeName)
        self.onChange = onChange
    }

    private var canAdd: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && !isSaving }

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(placeName.map { String(localized: "In \($0) legen") } ?? String(localized: "Gegenstand anlegen"))
                        .brandFont(size: 24, relativeTo: .title2).foregroundStyle(.ink).lineLimit(1)
                    Spacer()
                    Button("Fertig") { dismiss() }.accessibilityIdentifier("quickadd-done")
                }

                TextField("Name des Gegenstands", text: $name)
                    .font(.title3)
                    .focused($nameFocused)
                    .submitLabel(.done)
                    .onSubmit(add)
                    .accessibilityIdentifier("quickadd-name")
                    .fieldStyle()

                // Everything optional: one chip each, showing its value once set.
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        quantityChip
                        chip("camera", photos.isEmpty ? String(localized: "Foto") : String(localized: "\(photos.count) Fotos"),
                             isSet: !photos.isEmpty, clear: { photos.removeAll() }) { isTakingPhoto = true }
                        categoryChip
                        chip("calendar", bestBefore.map { String(localized: "bis \($0.formatted(date: .numeric, time: .omitted))") }
                                ?? String(localized: "Haltbar bis"),
                             isSet: bestBefore != nil, clear: { bestBefore = nil }) { isPickingDate = true }
                        chip("text.alignleft", String(localized: "Notiz"), isSet: showsNote,
                             clear: { showsNote = false; note = "" }) { showsNote = true }
                        chip("barcode.viewfinder", barcode ?? String(localized: "Produktcode"), isSet: barcode != nil,
                             clear: { barcode = nil }) { isScanningBarcode = true }
                        chip("mappin.and.ellipse", placeName ?? String(localized: "Ort wählen"), isSet: placeName != nil,
                             clear: nil) { isChoosingPlace = true }
                    }
                    .padding(.horizontal, 24)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -24)

                if showsNote {
                    TextField("Notiz", text: $note, axis: .vertical).lineLimit(1...3).fieldStyle()
                }
                if let failure {
                    Text(failure).font(.subheadline).foregroundStyle(.danger)
                }

                Button(action: add) {
                    if isSaving { ProgressView().tint(.onAccent) } else { Text("Hinzufügen") }
                }
                .buttonStyle(.primary)
                .disabled(!canAdd)
                .accessibilityIdentifier("quickadd-submit")

                if !added.isEmpty {
                    Divider()
                    ForEach(added.prefix(4)) { item in
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark").foregroundStyle(.accent)
                            Text(item.quantity > 1 ? "\(item.quantity) × \(item.title)" : item.title).lineLimit(1)
                            Spacer()
                            CodeBadge(code: item.code)
                            Button("Etikett drucken", systemImage: "printer") { labelToPrint = item }
                                .labelStyle(.iconOnly)
                                .frame(width: 44, height: 44)
                        }
                    }
                }
            }
        }
        .onAppear { nameFocused = true }
        .sheet(isPresented: $isPickingDate) {
            DatePickerSheet(title: String(localized: "Haltbar bis"), date: bestBefore ?? .now) { bestBefore = $0 }
        }
        .sheet(isPresented: $isTakingPhoto) {
            PhotoSourceSheet { data in photos.append(data) }
        }
        .sheet(isPresented: $isScanningBarcode) {
            ScanSheet(title: String(localized: "Produktcode scannen")) { text in
                barcode = text
                return true
            }
        }
        .sheet(isPresented: $isChoosingPlace) {
            MoveSheet(subject: name.isEmpty ? String(localized: "Gegenstand") : name, current: place) { target in
                place = target.place
                placeName = target.label
            }
        }
        .sheet(item: $labelToPrint) { item in
            PrintSheet(content: LabelContent(data: item.entityCode.text, code: item.code, title: item.title), isItem: true)
        }
    }

    private var quantityChip: some View {
        HStack(spacing: 2) {
            Button { quantity -= 1 } label: { Image(systemName: "minus").frame(width: 36, height: 40) }
                .disabled(quantity <= 1)
            Text("\(quantity)").font(.body.weight(.semibold)).frame(minWidth: 22)
                .contentTransition(.numericText())
            Button { quantity += 1 } label: { Image(systemName: "plus").frame(width: 36, height: 40) }
                .accessibilityIdentifier("quickadd-more")
        }
        .foregroundStyle(.ink)
        .background(quantity > 1 ? Color.accentSoft : Color.surface, in: .capsule)
        .overlay(Capsule().strokeBorder(quantity > 1 ? Color.accent : Color.line))
    }

    private var categoryChip: some View {
        Button {
            isChoosingCategory = true
        } label: {
            Label(category ?? String(localized: "Kategorie"), systemImage: "square.grid.2x2")
        }
        .buttonStyle(ChipButtonStyle(isOn: category != nil))
        .accessibilityIdentifier("quickadd-category")
        .menuPopover(
            isPresented: $isChoosingCategory,
            entries: session.categories.map { entry in
                MenuEntry("category-\(entry.name)", entry.name) { category = entry.name }
            } + (category == nil ? [] : [
                MenuEntry("category-none", String(localized: "Keine Kategorie"), isDestructive: true) { category = nil },
            ]))
    }

    private func chip(
        _ symbol: String, _ label: String, isSet: Bool, clear: (() -> Void)?, action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 0) {
            Button(action: action) { Label(label, systemImage: symbol).lineLimit(1) }
            if isSet, let clear {
                Button(action: clear) {
                    Image(systemName: "xmark").font(.caption.weight(.bold)).frame(width: 30, height: 40)
                }
                .accessibilityLabel("\(label) entfernen")
            }
        }
        .buttonStyle(.plain)
        .font(.subheadline.weight(isSet ? .semibold : .regular))
        .padding(.leading, 14)
        .padding(.trailing, isSet && clear != nil ? 4 : 14)
        .frame(minHeight: 40)
        .foregroundStyle(isSet ? Color.accentDeep : Color.ink)
        .background(isSet ? Color.accentSoft : Color.surface, in: .capsule)
        .overlay(Capsule().strokeBorder(isSet ? Color.accent : Color.line))
    }

    private func add() {
        let title = name.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty, !isSaving, let household = session.household else { return }
        isSaving = true
        failure = nil
        Task {
            do {
                let item = try await InventoryAPI.createItem(
                    household: household.id, title: title, quantity: quantity, place: place,
                    description: showsNote ? note.trimmingCharacters(in: .whitespacesAndNewlines) : "",
                    categories: category.map { [$0] } ?? [], externalBarcode: barcode ?? "")

                // The item exists; a failed extra must not make it look unsaved.
                var extrasFailed = false
                for photo in photos {
                    do { try await InventoryAPI.addPhoto(item: item.id, household: household.id, jpeg: photo) }
                    catch { extrasFailed = true }
                }
                if let bestBefore {
                    do {
                        try await FieldsAPI.setBestBefore(
                            item: item.id, household: household.id, date: bestBefore,
                            fieldName: String(localized: "Haltbar bis"))
                    } catch { extrasFailed = true }
                }

                withAnimation { added.insert(item, at: 0) }
                name = ""
                quantity = 1
                photos = []
                bestBefore = nil
                note = ""
                showsNote = false
                barcode = nil
                failure = extrasFailed
                    ? String(localized: "Angelegt, aber Foto oder Haltbarkeit konnten nicht gespeichert werden.") : nil
                session.touch()
                onChange()
                nameFocused = true
            } catch {
                failure = String(localized: "Der Gegenstand konnte nicht angelegt werden.")
            }
            isSaving = false
        }
    }
}

/// Picks a date in a small sheet.
struct DatePickerSheet: View {
    let title: String
    @State var date: Date
    let onPick: (Date) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            DatePicker(title, selection: $date, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .padding(.horizontal)
                .navigationTitle(title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Übernehmen") {
                            onPick(date)
                            dismiss()
                        }
                    }
                }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Asks whether a photo comes from the camera or the library and hands back a JPEG.
struct PhotoSourceSheet: View {
    let onPhoto: (Data) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var libraryItem: PhotosPickerItem?
    @State private var showsCamera = false

    var body: some View {
        FittedSheet {
            VStack(spacing: 12) {
                SheetHeader(title: String(localized: "Foto hinzufügen"))
                if UIImagePickerController.isSourceTypeAvailable(.camera) {
                    Button("Foto aufnehmen", systemImage: "camera") { showsCamera = true }
                        .buttonStyle(.primary)
                }
                PhotosPicker(selection: $libraryItem, matching: .images) {
                    Label("Aus Mediathek wählen", systemImage: "photo.on.rectangle")
                }
                .buttonStyle(.secondary)
                .frame(maxWidth: .infinity)
            }
        }
        .onChange(of: libraryItem) {
            guard let libraryItem else { return }
            Task {
                if let data = try? await libraryItem.loadTransferable(type: Data.self),
                   let jpeg = UIImage(data: data)?.preparedForUpload() {
                    onPhoto(jpeg)
                }
                dismiss()
            }
        }
        .fullScreenCover(isPresented: $showsCamera) {
            CameraPicker { image in
                if let jpeg = image.preparedForUpload() { onPhoto(jpeg) }
                dismiss()
            }
            .ignoresSafeArea()
        }
    }
}

/// The system camera for taking one photo.
struct CameraPicker: UIViewControllerRepresentable {
    let onImage: (UIImage) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onImage: onImage) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onImage: (UIImage) -> Void

        init(onImage: @escaping (UIImage) -> Void) { self.onImage = onImage }

        func imagePickerController(
            _ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage { onImage(image) }
            picker.dismiss(animated: true)
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
}

extension UIImage {
    /// A JPEG no larger than 1920 points on its longer side.
    func preparedForUpload() -> Data? {
        let longest = max(size.width, size.height)
        guard longest > 0 else { return nil }
        let scale = min(1, 1920 / longest)
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: 0.85)
    }
}
