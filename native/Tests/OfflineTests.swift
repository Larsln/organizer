import Foundation
import Testing
@testable import Organizer

private let home = "11111111-0000-0000-0000-000000000000"

private func household(hideEmptyItems: Bool = false) -> Household {
    Household(id: home, name: "Zuhause", role: "owner", hideEmptyItems: hideEmptyItems)
}

/// An inventory with a cabinet "Regal" (1), a box "Kiste" (2) in it and a loose box "Karton" (3).
private func furnished() throws -> Inventory {
    var inventory = Inventory(householdId: home)
    try inventory.createCategory(id: "cat-tools", name: "Werkzeug")
    inventory.createCabinet(id: "regal", number: 1, title: "Regal", description: "", location: "Keller", categories: [])
    try inventory.createBox(id: "kiste", number: 2, title: "Kiste", description: "", categories: [], place: Place(cabinetId: "regal"))
    try inventory.createBox(id: "karton", number: 3, title: "Karton", description: "", categories: [], place: .loose)
    return inventory
}

/// What the device's copy of a household does with the changes the app makes: the same as the server.
struct InventoryTests {
    @Test func aNewItemLiesAtItsPlaceWithItsPieces() throws {
        var inventory = try furnished()
        let item = try inventory.createItem(
            id: "hammer", number: 4, title: "Hammer", quantity: 3, place: Place(cabinetId: "regal", boxId: "kiste"),
            categories: ["Werkzeug", "Unbekannt"])

        // A thing in a box is not also directly in the cabinet, and only known categories stick.
        #expect(item.boxId == "kiste" && item.cabinetId == nil)
        #expect(item.categories == ["Werkzeug"])
        #expect(inventory.items(at: Place(boxId: "kiste")).map(\.placeQuantity) == [3])
        #expect(inventory.items(at: Place(cabinetId: "regal")).isEmpty)
        #expect(inventory.items(at: .loose).isEmpty)
        #expect(inventory.locations(of: "hammer").map(\.placeTitle) == ["Kiste"])
        #expect(inventory.locations(of: "hammer").first?.placeCode == "2")

        #expect(throws: BackendError.invalid("")) {
            try inventory.createItem(id: "x", number: 5, title: "X", quantity: 1, place: Place(boxId: "gone"))
        }
    }

    @Test func movingPartOfAnItemSplitsItAndMovingAllJoinsIt() throws {
        var inventory = try furnished()
        try inventory.createItem(id: "nails", number: 4, title: "Nägel", quantity: 10, place: Place(boxId: "kiste"))

        try inventory.move(item: "nails", quantity: 4, from: Place(boxId: "kiste"), to: Place(cabinetId: "regal"))
        #expect(inventory.locations(of: "nails").map(\.quantity) == [6, 4])
        #expect(try inventory.item("nails").boxId == "kiste")

        // More to a place it already lies at adds up there.
        try inventory.move(item: "nails", quantity: 1, from: Place(boxId: "kiste"), to: Place(cabinetId: "regal"))
        #expect(inventory.locations(of: "nails").map(\.quantity) == [5, 5])

        // Everything moves: one place is left, and it is the main one.
        try inventory.move(item: "nails", quantity: 10, from: Place(boxId: "kiste"), to: Place(boxId: "karton"))
        #expect(inventory.locations(of: "nails").map(\.quantity) == [10])
        #expect(try inventory.item("nails").boxId == "karton")
        #expect(try inventory.item("nails").quantity == 10)
    }

    @Test func piecesThatAreOutStillCountButCannotBeTakenTwice() throws {
        var inventory = try furnished()
        try inventory.createItem(id: "drill", number: 4, title: "Bohrer", quantity: 5, place: Place(cabinetId: "regal"))

        try inventory.takeOut(item: "drill", quantity: 3, from: Place(cabinetId: "regal"), removal: "r1", note: " für Oma ")
        #expect(try inventory.item("drill").quantity == 5)
        let out = inventory.removals(of: "drill")
        #expect(out.map(\.quantityOut) == [3])
        #expect(out.first?.note == "für Oma")
        #expect(out.first?.fromCabinetTitle == "Keller Regal")
        #expect(out.first?.itemQuantity == 5)

        #expect(throws: BackendError.invalid("")) {
            try inventory.takeOut(item: "drill", quantity: 3, from: Place(cabinetId: "regal"), removal: "r2")
        }
        try inventory.takeOut(item: "drill", quantity: 2, from: Place(cabinetId: "regal"), removal: "r2")
        #expect(inventory.out.removals.count == 2)
    }

    @Test func puttingBackClosesTheOldestRemovalFirst() throws {
        var inventory = try furnished()
        try inventory.createItem(id: "drill", number: 4, title: "Bohrer", quantity: 5, place: Place(cabinetId: "regal"))
        let early = Date(timeIntervalSince1970: 1000)
        try inventory.takeOut(item: "drill", quantity: 2, from: Place(cabinetId: "regal"), removal: "old", at: early)
        try inventory.takeOut(item: "drill", quantity: 2, from: Place(cabinetId: "regal"), removal: "new", at: early + 60)

        #expect(throws: BackendError.invalid("")) {
            try inventory.putBack(item: "drill", quantity: 5, removals: nil)
        }
        try inventory.putBack(item: "drill", quantity: 3, removals: nil)
        #expect(inventory.removals(of: "drill").map(\.id) == ["new"])
        #expect(inventory.removals(of: "drill").map(\.quantityOut) == [1])

        // The last piece goes somewhere else.
        try inventory.putBack(item: "drill", quantity: 1, removals: ["new"], to: Place(boxId: "karton"))
        #expect(inventory.removals(of: "drill").isEmpty)
        #expect(inventory.locations(of: "drill").map(\.quantity) == [4, 1])
        #expect(inventory.histories["drill"]?.map(\.kind) == [.returned, .returned, .returned, .takenOut, .takenOut])
    }

    @Test func whatIsGoneForGoodLowersTheStock() throws {
        var inventory = try furnished()
        try inventory.createItem(id: "flour", number: 4, title: "Mehl", quantity: 2, place: Place(boxId: "kiste"))

        try inventory.takeOut(item: "flour", quantity: 1, from: Place(boxId: "kiste"), removal: "", reason: .consumed)
        #expect(try inventory.item("flour").quantity == 1)

        // Out first, then never back: written off where it came from.
        try inventory.takeOut(item: "flour", quantity: 1, from: Place(boxId: "kiste"), removal: "lent")
        try inventory.putBack(item: "flour", quantity: 1, removals: ["lent"], writeOff: .lost)
        #expect(try inventory.item("flour").quantity == 0)
        #expect(inventory.removals(of: "flour").isEmpty)
        // Empty, but still in the list of its box.
        #expect(inventory.items(at: Place(boxId: "kiste")).map(\.title) == ["Mehl"])
        #expect(inventory.usedUpItems.isEmpty)
    }

    @Test func aUsedUpItemLeavesTheListsWhenItIsSetTo() throws {
        var inventory = try furnished()
        try inventory.createItem(id: "flour", number: 4, title: "Mehl", quantity: 1, place: Place(boxId: "kiste"))

        try inventory.takeOut(
            item: "flour", quantity: 1, from: Place(boxId: "kiste"), removal: "", reason: .consumed, hideWhenEmpty: true)

        #expect(inventory.items(at: Place(boxId: "kiste")).isEmpty)
        #expect(inventory.usedUpItems.map(\.title) == ["Mehl"])
        #expect(inventory.search("Mehl").hits.isEmpty)
        // Its label still finds it, and refilling brings it back.
        #expect(inventory.item(number: 4)?.id == "flour")
        try inventory.changeStock(item: "flour", by: 2)
        #expect(inventory.items(at: Place(boxId: "kiste")).map(\.placeQuantity) == [2])
    }

    @Test func newItemsStartWithWhatTheHouseholdChose() throws {
        var inventory = Inventory(HouseholdSnapshot(household: household(hideEmptyItems: true)))
        let item = try inventory.createItem(id: "a", number: 1, title: "Kerze", quantity: 1, place: .loose)
        #expect(item.hideWhenEmpty)
    }

    @Test func stockIsRefilledAndCorrectedButNeverBelowZero() throws {
        var inventory = try furnished()
        try inventory.createItem(id: "nails", number: 4, title: "Nägel", quantity: 2, place: .loose)
        try inventory.changeStock(item: "nails", by: 5)
        #expect(try inventory.item("nails").quantity == 7)
        try inventory.changeStock(item: "nails", by: -20)
        #expect(try inventory.item("nails").quantity == 0)
    }

    @Test func aBoxMovesWithItsContentsButNeverIntoItself() throws {
        var inventory = try furnished()
        try inventory.createBox(id: "dose", number: 4, title: "Dose", description: "", categories: [], place: Place(boxId: "kiste"))

        #expect(throws: BackendError.invalid("")) { try inventory.moveBox("kiste", to: Place(boxId: "dose")) }
        #expect(throws: BackendError.invalid("")) { try inventory.moveBox("kiste", to: Place(boxId: "kiste")) }

        try inventory.moveBox("kiste", to: Place(boxId: "karton"))
        #expect(try inventory.box("kiste").parentBoxId == "karton")
        #expect(try inventory.box("kiste").cabinetId == nil)
        #expect(inventory.boxes(inBox: "kiste").map(\.title) == ["Dose"])
    }

    @Test func deletingABoxKeepsOrDeletesWhatIsInIt() throws {
        var inventory = try furnished()
        try inventory.createBox(id: "dose", number: 4, title: "Dose", description: "", categories: [], place: Place(boxId: "kiste"))
        try inventory.createItem(id: "hammer", number: 5, title: "Hammer", quantity: 1, place: Place(boxId: "kiste"))
        try inventory.createItem(id: "nails", number: 6, title: "Nägel", quantity: 9, place: Place(boxId: "dose"))
        try inventory.takeOut(box: "kiste")

        var kept = inventory
        try kept.deleteBox("kiste", withContents: false)
        #expect(kept.items(at: .loose).map(\.title) == ["Hammer"])
        #expect(try kept.box("dose").isLoose)
        #expect(kept.items(at: Place(boxId: "dose")).map(\.title) == ["Nägel"])
        #expect(kept.out.boxes.isEmpty)

        try inventory.deleteBox("kiste", withContents: true)
        #expect(inventory.items.isEmpty)
        #expect(inventory.boxes.map(\.id) == ["karton"])
    }

    @Test func deletingACabinetKeepsOrDeletesWhatIsInIt() throws {
        var inventory = try furnished()
        try inventory.createItem(id: "hammer", number: 4, title: "Hammer", quantity: 1, place: Place(cabinetId: "regal"))
        try inventory.createItem(id: "nails", number: 5, title: "Nägel", quantity: 9, place: Place(boxId: "kiste"))
        try inventory.createItem(id: "tape", number: 6, title: "Klebeband", quantity: 1, place: Place(boxId: "karton"))

        var kept = inventory
        try kept.deleteCabinet("regal", withContents: false)
        #expect(kept.items(at: .loose).map(\.title) == ["Hammer"])
        #expect(try kept.box("kiste").isLoose)
        #expect(kept.items(at: Place(boxId: "kiste")).map(\.title) == ["Nägel"])

        try inventory.deleteCabinet("regal", withContents: true)
        #expect(inventory.items.map(\.title) == ["Klebeband"])
        #expect(inventory.boxes.map(\.id) == ["karton"])
        #expect(inventory.cabinets.isEmpty)
    }

    @Test func photosKeepTheOrderThePersonGaveThem() throws {
        var inventory = try furnished()
        try inventory.createItem(id: "vase", number: 30, title: "Vase", quantity: 1, place: .loose)
        try inventory.createItem(id: "lampe", number: 31, title: "Lampe", quantity: 1, place: .loose)
        for id in ["a", "b", "c"] { try inventory.addPhoto(id: id, item: "vase") }
        try inventory.addPhoto(id: "x", item: "lampe")

        try inventory.reorderPhotos(item: "vase", ids: ["c", "unknown", "a"])
        #expect(inventory.photos(of: "vase").map(\.id) == ["c", "a", "b"])
        #expect(inventory.photos(of: "lampe").map(\.id) == ["x"])

        // Another order shows something else; the order among items does not matter.
        var other = inventory
        try other.reorderPhotos(item: "lampe", ids: ["x"])
        #expect(other.essence == inventory.essence)
        try other.reorderPhotos(item: "vase", ids: ["a"])
        #expect(other.essence != inventory.essence)
    }

    @Test func aCabinetIsCalledByItsRoomAndFoundByBoth() throws {
        var inventory = try furnished()
        inventory.createCabinet(id: "k1", number: 10, title: "Kleiderschrank", description: "", location: "Schlafzimmer", categories: [])
        inventory.createCabinet(id: "k2", number: 11, title: "Kleiderschrank", description: "", location: "Gästezimmer", categories: [])
        inventory.createCabinet(id: "k3", number: 12, title: "Flur Garderobe", description: "", location: "flur", categories: [])
        try inventory.createItem(id: "hemd", number: 20, title: "Hemd", quantity: 1, place: Place(cabinetId: "k1"))

        #expect(try inventory.cabinet("k1").name == "Schlafzimmer Kleiderschrank")
        // The title names the room already.
        #expect(try inventory.cabinet("k3").name == "Flur Garderobe")
        #expect(inventory.search("Kleiderschrank").hits.map(\.title) == ["Gästezimmer Kleiderschrank", "Schlafzimmer Kleiderschrank"])
        #expect(inventory.search("schlaf kleider").hits.map(\.title) == ["Schlafzimmer Kleiderschrank"])
        #expect(inventory.locations(of: "hemd").map(\.placeTitle) == ["Schlafzimmer Kleiderschrank"])
    }

    @Test func searchFindsByTitleAndByTheCodeOnTheLabel() throws {
        var inventory = try furnished()
        try inventory.createItem(id: "hammer", number: 100, title: "Hammer", quantity: 1, place: .loose)
        try inventory.createItem(id: "s2", number: 7, title: "Schraube 2S", quantity: 1, place: .loose)

        #expect(inventory.search("ki").hits.map(\.title) == ["Kiste"])
        #expect(inventory.search("HAMM").hits.map(\.title) == ["Hammer"])
        // "2S" is the code of number 100; the thing with that label comes first.
        let byCode = inventory.search("2s")
        #expect(byCode.hits.map(\.title) == ["Hammer", "Schraube 2S"])
        #expect(byCode.direct == nil)
        // Number 3 is the box "Karton" and nothing else matches: open it.
        #expect(inventory.search("3").direct?.title == "Karton")
        #expect(inventory.search("  ").hits.isEmpty)
    }

    @Test func tagsOfAnItemAreSetFromTheHouseholdsAndFoundByTheSearch() throws {
        var inventory = try furnished()
        try inventory.createTag(id: "t1", name: "Camping")
        try inventory.createItem(id: "tent", number: 4, title: "Zelt", quantity: 1, place: .loose)

        try inventory.updateItem(
            "tent", title: "Zelt", description: "", categories: [], tags: ["Camping", "Unbekannt"],
            externalBarcode: "", hideWhenEmpty: false)
        #expect(try inventory.item("tent").tags == ["Camping"])
        #expect(inventory.search("camp").hits.map(\.title) == ["Zelt"])

        try inventory.deleteTag("t1")
        #expect(try inventory.item("tent").tags.isEmpty)
        #expect(inventory.search("camp").hits.isEmpty)
    }

    @Test func categoriesAreUniqueAndLeaveWithTheirName() throws {
        var inventory = try furnished()
        #expect(throws: BackendError.invalid("")) { try inventory.createCategory(id: "c2", name: " werkzeug ") }
        try inventory.createItem(id: "hammer", number: 4, title: "Hammer", quantity: 1, place: .loose, categories: ["Werkzeug"])
        let weight = inventory.createField(id: "weight", name: "Gewicht", kind: .number, unit: "g")
        try inventory.link(field: weight.id, toCategories: ["Werkzeug"])
        #expect(try inventory.wantedFields(for: "hammer").map(\.name) == ["Gewicht"])

        try inventory.deleteCategory("cat-tools")
        #expect(try inventory.item("hammer").categories.isEmpty)
        #expect(try inventory.wantedFields(for: "hammer").isEmpty)
    }

    @Test func propertiesTakeValuesOfTheirKind() throws {
        var inventory = try furnished()
        try inventory.createItem(id: "flour", number: 4, title: "Mehl", quantity: 1, place: .loose)
        let weight = inventory.createField(id: "weight", name: "Gewicht", kind: .number, unit: " g ")
        // The same name again, in another case, is the same property.
        #expect(inventory.createField(id: "other", name: "gewicht", kind: .text).id == "weight")
        #expect(weight.unit == "g")

        try inventory.setValue(item: "flour", field: "weight", to: .double(500))
        #expect(throws: BackendError.invalid("")) {
            try inventory.setValue(item: "flour", field: "weight", to: .string("viel"))
        }
        #expect(inventory.fieldValues(of: "flour").map(\.number) == [500])
        inventory.removeValue(item: "flour", field: "weight")
        #expect(inventory.fieldValues(of: "flour").isEmpty)
    }

    @Test func aBestBeforeDateDefinesTheExpiryPropertyOnceAndFeedsWhatExpiresSoon() throws {
        var inventory = try furnished()
        try inventory.createItem(id: "flour", number: 4, title: "Mehl", quantity: 1, place: .loose)
        try inventory.createItem(id: "rice", number: 5, title: "Reis", quantity: 1, place: .loose)
        try inventory.createItem(id: "salt", number: 6, title: "Salz", quantity: 0, place: .loose)
        let today = try #require(Timestamps.day("2027-03-01"))

        try inventory.setBestBefore(item: "flour", day: "2027-03-20", fieldName: "Haltbar bis", fieldId: "expiry-1")
        try inventory.setBestBefore(item: "rice", day: "2027-03-05", fieldName: "Haltbar bis", fieldId: "expiry-2")
        try inventory.setBestBefore(item: "salt", day: "2027-03-02", fieldName: "Haltbar bis", fieldId: "expiry-3")
        try inventory.setBestBefore(item: "flour", day: "2027-03-25", fieldName: "Haltbar bis", fieldId: "expiry-4")

        #expect(inventory.fields.map(\.id) == ["expiry-1"])
        // Soonest first; nothing is left of the salt that could expire.
        #expect(inventory.expiring(withinDays: 30, today: today).map(\.title) == ["Reis", "Mehl"])
        #expect(inventory.expiring(withinDays: 7, today: today).map(\.title) == ["Reis"])
    }

    @Test func whatTheServerSendsBackAfterAChangeShowsNothingNew() throws {
        var mine = try furnished()
        try mine.createItem(id: "nails", number: 4, title: "Nägel", quantity: 3, place: Place(boxId: "kiste"))
        try mine.createItem(id: "drill", number: 5, title: "Bohrer", quantity: 1, place: Place(cabinetId: "regal"))
        try mine.takeOut(item: "nails", quantity: 1, from: Place(boxId: "kiste"), removal: "r1", note: "")
        try mine.takeOut(box: "karton")

        // The same household as the server would send it: its own ids for places and for the box
        // that is out, its own clock, its own order.
        var snapshot = HouseholdSnapshot(household: household())
        snapshot.categories = mine.categories
        snapshot.cabinets = mine.cabinets
        snapshot.boxes = mine.boxes.reversed()
        snapshot.items = mine.items.reversed()
        snapshot.locations = mine.locations.reversed().map {
            ItemLocation(id: "server-\($0.id)", itemId: $0.itemId, quantity: $0.quantity, cabinetId: $0.cabinetId,
                         boxId: $0.boxId, placeTitle: "Irgendwo", placeNumber: 9)
        }
        snapshot.removals = mine.out.removals.map {
            ActiveRemoval(id: $0.id, itemId: $0.itemId, householdId: $0.householdId, quantityOut: $0.quantityOut,
                          itemQuantity: $0.itemQuantity, fromCabinetId: $0.fromCabinetId, fromBoxId: $0.fromBoxId,
                          note: $0.note, removedAt: $0.removedAt + 2, itemTitle: $0.itemTitle,
                          fromCabinetTitle: nil, fromBoxTitle: $0.fromBoxTitle)
        }
        snapshot.boxRemovals = [BoxRemoval(id: "server", boxId: "karton", removedAt: .now + 2, boxTitle: "Karton")]
        let theirs = Inventory(snapshot)

        #expect(theirs != mine)
        #expect(theirs.essence == mine.essence)

        // Something another person changed does show.
        try mine.changeStock(item: "drill", by: 1)
        #expect(theirs.essence != mine.essence)
    }

    @Test func theCopySurvivesBeingWrittenToDisk() throws {
        var inventory = try furnished()
        try inventory.createItem(id: "drill", number: 4, title: "Bohrer", quantity: 5, place: Place(cabinetId: "regal"))
        try inventory.takeOut(item: "drill", quantity: 1, from: Place(cabinetId: "regal"), removal: "r1")
        try inventory.setBestBefore(item: "drill", day: "2027-03-20", fieldName: "Haltbar bis", fieldId: "expiry")

        let restored = try JSONDecoder().decode(Inventory.self, from: JSONEncoder().encode(inventory))
        #expect(restored.items == inventory.items)
        #expect(restored.locations == inventory.locations)
        #expect(restored.removals == inventory.removals)
        #expect(restored.values == inventory.values)
        #expect(restored.histories["drill"]?.map(\.kind) == [.takenOut])
    }
}

/// A server for the local store to talk to: it can be out of reach, lose an answer or refuse a change.
private actor PretendServer {
    var isReachable = true
    var snapshot = HouseholdSnapshot(household: household())
    private(set) var delivered: [PendingChange] = []
    private(set) var reserved = 0
    private var refusal: (@Sendable (PendingChange) -> BackendError?)?
    private var answers: [String: String] = [:]
    private var losesNextAnswer = false

    func goOffline() { isReachable = false }
    func comeBack() { isReachable = true }
    func loseNextAnswer() { losesNextAnswer = true }
    func refuse(_ rule: @escaping @Sendable (PendingChange) -> BackendError?) { refusal = rule }
    func answer(_ path: String, with json: String) { answers[path] = json }
    func show(_ snapshot: HouseholdSnapshot) { self.snapshot = snapshot }

    private func deliver(_ change: PendingChange) throws -> Data {
        guard isReachable else { throw BackendError.unreachable }
        if let error = refusal?(change) { throw error }
        // The server carries a change out once per key.
        if !delivered.contains(where: { $0.id == change.id }) { delivered.append(change) }
        if losesNextAnswer {
            losesNextAnswer = false
            throw BackendError.unreachable
        }
        return Data((answers[change.path] ?? "{}").utf8)
    }

    private func reserve(_ count: Int) throws -> ClosedRange<Int> {
        guard isReachable else { throw BackendError.unreachable }
        defer { reserved += count }
        return (reserved + 1)...(reserved + count)
    }

    private func currentSnapshot() throws -> HouseholdSnapshot {
        guard isReachable else { throw BackendError.unreachable }
        return snapshot
    }

    nonisolated var remote: Remote {
        Remote(
            isSignedIn: { true },
            deliver: { change, _ in try await self.deliver(change) },
            snapshot: { _ in try await self.currentSnapshot() },
            reserveNumbers: { _, count in try await self.reserve(count) },
            history: { _ in [] })
    }
}

/// The device's copy, the queue of changes and the reserve of numbers, against a pretend server.
struct LocalStoreTests {
    private let server = PretendServer()
    private let directory = FileManager.default.temporaryDirectory.appending(path: "store-\(UUID().uuidString)")

    private func openStore() async -> LocalStore {
        let store = LocalStore(directory: directory, remote: server.remote)
        await store.open(home)
        return store
    }

    private func addItem(_ title: String, to store: LocalStore, id: String = UUID().uuidString.lowercased()) async throws {
        let number = try await store.takeNumber(household: home)
        _ = try await store.write(
            PendingChange("POST", "households/\(home)/items", ["id": .string(id), "number": .integer(number)]),
            about: .text(title)
        ) { try $0.createItem(id: id, number: number, title: title, quantity: 1, place: .loose) }
    }

    /// Waits for something the store does on the side.
    private func eventually(_ condition: () async -> Bool) async -> Bool {
        for _ in 0..<150 {
            if await condition() { return true }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return false
    }

    @Test func aChangeGoesStraightToTheServerWhenItIsThere() async throws {
        let store = await openStore()
        try await addItem("Hammer", to: store)

        #expect(await server.delivered.map(\.subject) == ["Hammer"])
        #expect(await store.status.pending == 0)
        #expect(try await store.read { $0.items.map(\.title) } == ["Hammer"])
    }

    @Test func offlineChangesWaitAndArriveInOrder() async throws {
        let store = await openStore()
        await server.goOffline()

        try await addItem("Hammer", to: store)
        try await addItem("Zange", to: store)
        var status = await store.status
        #expect(!status.isOnline)
        #expect(status.pending == 2)
        #expect(try await store.read { $0.items.map(\.title) } == ["Hammer", "Zange"])
        #expect(await server.delivered.isEmpty)

        await server.comeBack()
        await store.sync()
        status = await store.status
        #expect(status.isOnline)
        #expect(status.pending == 0)
        #expect(await server.delivered.map(\.subject) == ["Hammer", "Zange"])
    }

    @Test func aChangeWhoseAnswerGotLostIsSentAgainUnderTheSameKey() async throws {
        let store = await openStore()
        await server.loseNextAnswer()

        try await addItem("Hammer", to: store)
        #expect(await store.status.pending == 1)
        #expect(try await store.read { $0.items.count } == 1)

        await store.sync()
        // The pretend server, like the real one, counts a key once.
        #expect(await server.delivered.count == 1)
        #expect(await store.status.pending == 0)
    }

    @Test func theCopyIsNotReplacedWhileChangesWait() async throws {
        let store = await openStore()
        await server.goOffline()
        try await addItem("Hammer", to: store)

        // The server comes back, but only for reading: it still shows the household without the hammer.
        await server.comeBack()
        await server.refuse { _ in .unreachable }
        await store.sync()
        #expect(try await store.read { $0.items.map(\.title) } == ["Hammer"])
        #expect(await store.status.pending == 1)

        // Once the change is through, the copy is what the server has.
        await server.refuse { _ in nil }
        var snapshot = HouseholdSnapshot(household: household())
        snapshot.items = [Item(
            id: "h", householdId: home, itemNumber: 1, title: "Hammer (Server)", description: "", externalBarcode: "",
            categories: [], tags: [], quantity: 1, cabinetId: nil, boxId: nil, placeQuantity: nil, hideWhenEmpty: false)]
        await server.show(snapshot)
        await store.sync()
        #expect(try await store.read { $0.items.map(\.title) } == ["Hammer (Server)"])
    }

    @Test func whatTheServerRefusesIsReportedAndTheRestGoesOn() async throws {
        let store = await openStore()
        await server.goOffline()
        try await addItem("Hammer", to: store)
        try await addItem("Zange", to: store)
        _ = try await store.write(PendingChange("DELETE", "items/gone"), about: .text("Alt")) { _ in }
        _ = try await store.write(PendingChange("POST", "households/\(home)/categories").quiet) { _ in }

        await server.comeBack()
        await server.refuse { change in
            switch (change.subject, change.method) {
            case ("Hammer", _): .invalid("nein")
            case (_, "DELETE"): .notFound
            case ("", _): .invalid("gibt es schon")
            default: nil
            }
        }
        await store.sync()

        let status = await store.status
        #expect(status.pending == 0)
        // Deleting what is gone already and a quiet change are not worth a word.
        #expect(status.problems.count == 1)
        #expect(status.problems.first?.contains("Hammer") == true)
        #expect(await server.delivered.map(\.subject) == ["Zange"])

        await store.clearProblems()
        #expect(await store.status.problems.isEmpty)
    }

    @Test func aThingWhosePlaceIsGoneIsCreatedWithoutOne() async throws {
        let store = await openStore()
        await server.goOffline()
        var change = PendingChange("POST", "households/\(home)/items", ["title": .string("Hammer"), "box_id": .string("b1")])
        change.bodyWithoutPlace = ["title": .string("Hammer")]
        _ = try await store.write(change, about: .text("Hammer")) { _ in }

        await server.comeBack()
        await server.refuse { $0.body["box_id"] == nil ? nil : .invalid("box") }
        await store.sync()

        #expect(await server.delivered.map(\.body) == [["title": .string("Hammer")]])
        #expect(await store.status.problems.count == 1)
        #expect(await store.status.pending == 0)
    }

    @Test func aStumblingServerDoesNotLoseTheChange() async throws {
        let store = await openStore()
        await server.goOffline()
        try await addItem("Hammer", to: store)

        await server.comeBack()
        await server.refuse { _ in .server(503) }
        await store.sync()
        #expect(await store.status.pending == 1)
        #expect(await store.status.problems.isEmpty)

        await server.refuse { _ in nil }
        await store.sync()
        #expect(await store.status.pending == 0)
        #expect(await server.delivered.count == 1)
    }

    @Test func laterChangesFollowTheIdTheServerKnowsAThingBy() async throws {
        let store = await openStore()
        await server.goOffline()
        // Someone else defined the same property meanwhile; the server answers with theirs.
        _ = try await store.write(
            PendingChange("POST", "households/\(home)/fields", ["id": .string("mine"), "name": .string("Gewicht")])
        ) { _ in }
        _ = try await store.write(PendingChange("PUT", "items/i1/fields/mine", ["value": .integer(5)])) { _ in }
        _ = try await store.write(PendingChange("POST", "fields/mine/categories", ["field": .string("mine")])) { _ in }

        await server.comeBack()
        await server.answer("households/\(home)/fields", with: #"{"data": {"id": "THEIRS"}}"#)
        await store.sync()

        #expect(await server.delivered.map(\.path) == [
            "households/\(home)/fields", "items/i1/fields/theirs", "fields/theirs/categories",
        ])
        #expect(await server.delivered.last?.body == ["field": .string("theirs")])
    }

    @Test func theReserveOfNumbersLastsOfflineAndTellsWhenItIsUsedUp() async throws {
        let store = await openStore()
        #expect(await store.status.numbersLeft == LocalStore.Reserve.full)

        await server.goOffline()
        try await addItem("Erstes", to: store)
        #expect(await store.status.numbersLeft == LocalStore.Reserve.full - 1)
        #expect(!(await store.status.isOutOfNumbers))

        for _ in 1..<LocalStore.Reserve.full { _ = try await store.takeNumber(household: home) }
        #expect(await store.status.isOutOfNumbers)
        await #expect(throws: OfflineError.outOfNumbers) { try await store.takeNumber(household: home) }

        // A number whose thing was not created goes back into the reserve.
        await store.giveBack(100, household: home)
        #expect(await store.status.numbersLeft == 1)
        #expect(try await store.takeNumber(household: home) == 100)

        // Back in reach: the queue goes out and the reserve fills up again, with numbers nobody had.
        await server.comeBack()
        await store.sync()
        #expect(await store.status.numbersLeft == LocalStore.Reserve.full)
        #expect(try await store.takeNumber(household: home) == LocalStore.Reserve.full + 1)
    }

    @Test func theReserveIsToppedUpWhileTheServerIsInReach() async throws {
        let store = await openStore()
        for _ in 0..<(LocalStore.Reserve.full - LocalStore.Reserve.low) { _ = try await store.takeNumber(household: home) }

        #expect(await eventually { await store.status.numbersLeft == LocalStore.Reserve.full })
        #expect(await server.reserved == 2 * LocalStore.Reserve.full - LocalStore.Reserve.low)
    }

    @Test func aChangeTheCopyRefusesIsNotSent() async throws {
        let store = await openStore()

        await #expect(throws: BackendError.notFound) {
            try await store.write(PendingChange("POST", "items/nope/stock")) { try $0.changeStock(item: "nope", by: 1) }
        }
        #expect(await server.delivered.isEmpty)
        #expect(await store.status.pending == 0)
    }

    @Test func aChangeTheServerRefusesLeavesTheCopyAsItWas() async throws {
        let store = await openStore()
        try await addItem("Hammer", to: store, id: "hammer")
        await server.refuse { _ in .invalid("nein") }

        await #expect(throws: BackendError.invalid("nein")) {
            try await store.write(PendingChange("POST", "items/hammer/stock")) { try $0.changeStock(item: "hammer", by: 5) }
        }
        #expect(try await store.read { try $0.item("hammer").quantity } == 1)
        #expect(await store.status.pending == 0)
    }

    @Test func everythingSurvivesARestartOfTheApp() async throws {
        var store = await openStore()
        await server.goOffline()
        try await addItem("Hammer", to: store)
        let before = await store.status

        store = LocalStore(directory: directory, remote: server.remote)
        await store.open(home)

        // Still offline: the copy, the queue and the reserve come from the disk.
        #expect(try await store.read { $0.items.map(\.title) } == ["Hammer"])
        #expect(await eventually { await !store.status.isOnline })
        #expect(await store.status.pending == 1)
        #expect(await store.status.numbersLeft == before.numbersLeft)
    }

    @Test func aHouseholdNeverSeenCannotBeOpenedOffline() async throws {
        await server.goOffline()
        let store = await openStore()

        await #expect(throws: BackendError.unreachable) { try await store.read { $0.items } }
        await #expect(throws: BackendError.unreachable) { try await store.takeNumber(household: home) }

        await server.comeBack()
        await store.sync()
        #expect(try await store.read { $0.items }.isEmpty)
    }

    @Test func theDeviceKeepsOnePersonsDataAndNothingAfterSigningOut() async throws {
        let server = URL(string: "https://example.org")!
        let account = Account(id: 7, name: "Kim", email: "someone@example.org")
        let store = LocalStore(directory: directory, remote: self.server.remote)
        await store.signedIn(account, server: server)
        await store.remember(households: [household()])
        await store.open(home)
        await self.server.goOffline()
        try await addItem("Hammer", to: store)

        // The same person on the same server finds everything again, also after a restart.
        var later = LocalStore(directory: directory, remote: self.server.remote)
        #expect(await later.remembered(server: server, user: 7)?.households.map(\.id) == [home])
        #expect(await later.remembered(server: server, user: 8) == nil)
        #expect(await later.remembered(server: URL(string: "https://example.com")!, user: 7) == nil)
        await later.signedIn(account, server: server)
        #expect(await later.status.pending == 1)

        // Someone else signing in gets none of it.
        await later.signedIn(Account(id: 8, name: "Alex", email: "other@example.org"), server: server)
        #expect(await later.status.pending == 0)
        #expect(await later.households.isEmpty)

        try await addItemAfterReopening(later)
        await later.forget()
        later = LocalStore(directory: directory, remote: self.server.remote)
        #expect(await later.status.pending == 0)
        #expect(await later.remembered(server: server, user: 8) == nil)
    }

    private func addItemAfterReopening(_ store: LocalStore) async throws {
        await server.comeBack()
        await store.open(home)
        await server.goOffline()
        try await addItem("Zange", to: store)
        #expect(await store.status.pending == 1)
    }
}
