import Foundation
import Network

/// A change on its way to the server.
struct PendingChange: Codable, Equatable, Sendable, Identifiable {
    /// Goes along as the key under which the server carries the change out once, however often
    /// it arrives.
    var id = UUID().uuidString.lowercased()
    /// The household the change belongs to; the store fills it in.
    var household = ""
    let method: String
    var path: String
    var body: Row = [:]
    var query: [String: String] = [:]
    /// The id of a photo in the photo cache that goes up with the change.
    var photo: String?
    /// What the change is about, in the person's words. Named when the server refuses it.
    var subject = ""
    /// What to send when the server refuses the change because its place no longer exists: the
    /// thing is then created without a place instead of not at all.
    var bodyWithoutPlace: Row?
    /// A refusal the person does not need to hear about, such as a name that exists by now.
    var isQuiet = false
    /// How often the server failed on it.
    var attempts = 0

    init(_ method: String, _ path: String, _ body: Row = [:], query: [String: String] = [:]) {
        self.method = method
        self.path = path
        self.body = body
        self.query = query
    }

    /// The same change, not worth a word when the server refuses it.
    var quiet: PendingChange {
        var change = self
        change.isQuiet = true
        return change
    }
}

/// What a change is about: a name, or a thing whose name the store looks up.
enum Subject: Sendable {
    case text(String)
    case cabinet(String)
    case box(String)
    case item(String)

    func name(in inventory: Inventory) -> String {
        switch self {
        case .text(let text): text
        case .cabinet(let id): (try? inventory.cabinet(id).title) ?? ""
        case .box(let id): (try? inventory.box(id).title) ?? ""
        case .item(let id): (try? inventory.item(id).title) ?? ""
        }
    }
}

/// What goes wrong only on the device.
enum OfflineError: Error, Equatable {
    /// No number is left for the label of a new thing, and the server cannot be asked for more.
    case outOfNumbers
}

/// What the local store needs from the server. Tests put a pretend server in its place.
struct Remote: Sendable {
    var isSignedIn: @Sendable () -> Bool
    /// Sends a change and hands back the raw answer.
    var deliver: @Sendable (_ change: PendingChange, _ jpeg: Data?) async throws -> Data
    var snapshot: @Sendable (_ household: String) async throws -> HouseholdSnapshot
    /// Sets label numbers aside for this device.
    var reserveNumbers: @Sendable (_ household: String, _ count: Int) async throws -> ClosedRange<Int>
    var history: @Sendable (_ item: String) async throws -> [HistoryEntry]

    static let backend = Remote(
        isSignedIn: { Backend.token != nil },
        deliver: { change, jpeg in
            try await Backend.deliver(
                change.method, change.path, query: change.query, body: change.body, key: change.id, jpeg: jpeg)
        },
        snapshot: { try await Backend.getPlain("households/\($0)/snapshot", timeout: Backend.changeTimeout) },
        reserveNumbers: { household, count in
            struct Block: Decodable, Sendable {
                let first: Int
                let last: Int
            }
            let block: Block = try await Backend.send("POST", "households/\(household)/numbers", ["count": .integer(count)])
            return block.first...max(block.first, block.last)
        },
        history: { try await Backend.get("items/\($0)/history") })
}

/// The device's own copy of the inventory, and the changes that still have to reach the server.
///
/// - Reading never waits for the network: it is answered from the copy of the open household.
/// - A change goes to the server right away when that works. When the server cannot be reached,
///   the change is carried out on the copy and queued; the queue is sent in order as soon as the
///   server answers again. While changes of a household wait, its copy is not replaced: it is
///   the only place that knows them.
/// - New things get their label number from a reserve the server set aside for this device, so
///   labels can be printed offline. The reserve is refilled whenever the server is in reach.
actor LocalStore {
    static let shared = LocalStore(
        directory: URL.applicationSupportDirectory.appending(path: "Offline", directoryHint: .isDirectory),
        remote: .backend)

    /// How many numbers the device keeps for new things, and when it asks for more.
    ///
    /// Enough for a long session of putting things away without a connection. Numbers a device
    /// holds are missing from the household's sequence until the device uses them, so the
    /// reserve is not larger than that.
    enum Reserve {
        /// Tests start the app with `--small-reserve` to see it run out.
        private static let isSmall = ProcessInfo.processInfo.arguments.contains("--small-reserve")
        static let full = isSmall ? 3 : 100
        static let low = isSmall ? 1 : 60
    }

    /// What the app shows about the connection and the queue.
    struct Status: Equatable, Sendable {
        var isOnline = true
        /// Changes that wait for the server.
        var pending = 0
        /// Numbers left for the labels of new things in the open household.
        var numbersLeft = 0
        /// What the server refused for good, in the person's words.
        var problems: [String] = []

        /// Nothing new can be created until the server is in reach again.
        var isOutOfNumbers: Bool { !isOnline && numbersLeft == 0 }
    }

    /// Who used the device last, and their households.
    struct Remembered: Equatable, Sendable {
        let account: Account
        let households: [Household]
    }

    enum Event: Sendable, Equatable {
        case status(Status)
        /// The copy of the open household changed without the app doing it.
        case inventoryChanged
        /// The open household is gone, or the person no longer belongs to it.
        case householdGone
    }

    /// What the app has to know about, in the order it happened.
    nonisolated let events: AsyncStream<Event>
    private let announce: AsyncStream<Event>.Continuation

    private let directory: URL
    private let remote: Remote

    /// What is kept across households.
    private struct Ledger: Codable {
        var server: String?
        var user: Int?
        var account: Account?
        var households: [Household] = []
        var outbox: [PendingChange] = []
        var problems: [String] = []
        /// Ids the device chose for things the server already had under another id.
        var renamed: [String: String] = [:]
    }

    private struct HouseholdFile: Codable {
        var inventory: Inventory
        var numbers: [Int]
    }

    private var ledger = Ledger()
    private var openId: String?
    private var inventory: Inventory?
    private var numbers: [Int] = []
    /// Links to photos; they work for a few hours, so they are not kept on disk.
    private var links: [String: URL] = [:]

    private var isOnline = true
    /// Goes up with every change on the device; a snapshot asked for before says nothing about it.
    private var epoch = 0
    private var pullsStarted = 0
    private var pullsApplied = 0
    private var lastPull = Date.distantPast
    private var isSyncing = false
    private var isRefilling = false
    private var isWriting = false
    private var writers: [CheckedContinuation<Void, Never>] = []
    private var followUp: Task<Void, Never>?
    private var heartbeat: Task<Void, Never>?
    private var monitor: NWPathMonitor?

    init(directory: URL, remote: Remote) {
        self.directory = directory
        self.remote = remote
        let stream = AsyncStream.makeStream(of: Event.self)
        events = stream.stream
        announce = stream.continuation
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        if let data = try? Data(contentsOf: directory.appending(path: "ledger.json")),
           let stored = try? JSONDecoder().decode(Ledger.self, from: data) {
            ledger = stored
        }
    }

    // MARK: Whose data this is

    /// The account and households of the last session, if the device still belongs to that
    /// person on that server. With them the app starts without waiting for the server.
    func remembered(server: URL, user: Int?) -> Remembered? {
        guard let account = ledger.account, ledger.server == server.absoluteString, ledger.user == user,
              account.id == user else { return nil }
        return Remembered(account: account, households: ledger.households)
    }

    /// Someone signed in. What another person or another server left on the device is removed.
    func signedIn(_ account: Account, server: URL) {
        if ledger.server != server.absoluteString || ledger.user != account.id {
            erase()
            ledger.server = server.absoluteString
            ledger.user = account.id
        }
        ledger.account = account
        saveLedger()
        keepInTouch()
    }

    /// The person signed out: nothing of theirs stays on the device.
    func forget() {
        heartbeat?.cancel()
        heartbeat = nil
        monitor?.cancel()
        monitor = nil
        erase()
        announceStatus()
    }

    private func erase() {
        followUp?.cancel()
        try? FileManager.default.removeItem(at: directory)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        PhotoCache.removeAll()
        ledger = Ledger()
        openId = nil
        inventory = nil
        numbers = []
        links = [:]
        isOnline = true
        epoch += 1
    }

    func remember(households: [Household]) {
        guard ledger.households != households else { return }
        ledger.households = households
        saveLedger()
    }

    var households: [Household] { ledger.households }

    /// Whether the last request found no server.
    var isOffline: Bool { !isOnline }

    var status: Status {
        Status(isOnline: isOnline, pending: ledger.outbox.count, numbersLeft: numbers.count, problems: ledger.problems)
    }

    func clearProblems() {
        ledger.problems = []
        saveLedger()
        announceStatus()
    }

    // MARK: The open household

    /// Opens a household: from the copy on the device when there is one, from the server otherwise.
    func open(_ household: String) async {
        keepInTouch()
        guard openId != household || inventory == nil else {
            refreshIfStale()
            return
        }
        openId = household
        inventory = nil
        numbers = []
        links = [:]
        epoch += 1
        if let stored = readHousehold(household) {
            inventory = stored.inventory
            numbers = stored.numbers
            announceStatus()
            Task { await self.sync() }
        } else {
            announceStatus()
            await pull()
            await refill()
        }
    }

    /// Forgets a household the person deleted or left.
    func drop(_ household: String) {
        try? FileManager.default.removeItem(at: file(household))
        ledger.outbox.removeAll { $0.household == household }
        ledger.households.removeAll { $0.id == household }
        saveLedger()
        if openId == household {
            openId = nil
            inventory = nil
            numbers = []
            epoch += 1
        }
        announceStatus()
    }

    // MARK: Reading

    /// Answers from the copy of the open household. Without a copy the server is asked once.
    func read<Value: Sendable>(_ body: @Sendable (Inventory) throws -> Value) async throws -> Value {
        if inventory == nil, openId != nil, isOnline { await pull() }
        guard let inventory else { throw BackendError.unreachable }
        refreshIfStale()
        return try body(inventory)
    }

    /// The photos of an item, with a link for those the device does not hold yet.
    func photos(of item: String) async throws -> [ItemPhoto] {
        try await read { $0.photos(of: item) }.map { ItemPhoto(id: $0.id, itemId: $0.itemId, url: links[$0.id]) }
    }

    /// What happened to an item: from the server when it is in reach and knows everything the
    /// device did, otherwise what the device has seen.
    func history(of item: String) async throws -> [HistoryEntry] {
        if isOnline, let openId, !hasPending(openId) {
            do {
                let entries = try await remote.history(item)
                if inventory?.items.contains(where: { $0.id == item }) == true {
                    inventory?.histories[item] = entries
                    saveHousehold()
                }
                return entries
            } catch BackendError.unreachable {
                setOnline(false)
            }
        }
        return try await read { $0.histories[item] ?? [] }
    }

    // MARK: Changing

    /// Carries a change out: on the server when it can be reached, otherwise on the copy alone,
    /// with the change queued for later.
    ///
    /// `apply` makes the change on the copy by the rules the server follows. When it refuses, the
    /// change is not sent at all. When the server refuses, the copy stays as it was.
    func write<Value: Sendable>(
        _ change: PendingChange, about subject: Subject = .text(""),
        apply: @Sendable (inout Inventory) throws -> Value
    ) async throws -> Value {
        await lock()
        defer { unlock() }
        guard let current = inventory else { throw BackendError.unreachable }
        var change = change
        change.household = current.householdId
        change.subject = subject.name(in: current)
        epoch += 1

        if isOnline, !hasPending(change.household) {
            var result: (inventory: Inventory, value: Value)
            do {
                result = try attempt(apply)
            } catch {
                // The copy may be behind what the server has; look again with a fresh one.
                guard await pull(), inventory?.householdId == change.household else { throw error }
                result = try attempt(apply)
            }
            do {
                _ = try await send(change)
                epoch += 1
                inventory = result.inventory
                saveHousehold()
                convergeSoon()
                return result.value
            } catch BackendError.unreachable {
                setOnline(false)
            } catch {
                convergeSoon()
                throw error
            }
        }

        let result = try attempt(apply)
        epoch += 1
        inventory = result.inventory
        ledger.outbox.append(change)
        saveHousehold()
        saveLedger()
        announceStatus()
        return result.value
    }

    private func attempt<Value>(_ apply: (inout Inventory) throws -> Value) throws -> (inventory: Inventory, value: Value) {
        guard var draft = inventory else { throw BackendError.unreachable }
        let value = try apply(&draft)
        return (draft, value)
    }

    /// Takes a photo back whose upload still waits; false when it is already on the server.
    func cancelUpload(of photo: String) async -> Bool {
        await lock()
        defer { unlock() }
        // The first change in the queue may be on its way to the server right now.
        guard let index = ledger.outbox.firstIndex(where: { $0.photo == photo }), !(index == 0 && isSyncing) else {
            return false
        }
        ledger.outbox.remove(at: index)
        epoch += 1
        inventory?.deletePhoto(photo)
        PhotoCache.remove(photo)
        saveLedger()
        saveHousehold()
        announceStatus()
        return true
    }

    // MARK: Numbers for new things

    /// A number for the label of a new cabinet, box or item.
    func takeNumber(household: String) async throws -> Int {
        guard openId == household, inventory != nil else { throw BackendError.unreachable }
        if numbers.isEmpty { await refill() }
        guard !numbers.isEmpty else { throw OfflineError.outOfNumbers }
        let number = numbers.removeFirst()
        saveHousehold()
        announceStatus()
        if numbers.count <= Reserve.low { Task { await self.refill() } }
        return number
    }

    /// Returns a number whose thing was not created after all.
    func giveBack(_ number: Int, household: String) {
        guard openId == household, !numbers.contains(number) else { return }
        numbers.append(number)
        numbers.sort()
        saveHousehold()
        announceStatus()
    }

    private func refill() async {
        guard let household = openId, inventory != nil, isOnline, !isRefilling, remote.isSignedIn(),
              numbers.count <= Reserve.low else { return }
        isRefilling = true
        defer { isRefilling = false }
        do {
            let block = try await remote.reserveNumbers(household, Reserve.full - numbers.count)
            if openId == household {
                numbers.append(contentsOf: block)
                saveHousehold()
                announceStatus()
            } else if var stored = readHousehold(household) {
                // Another household was opened meanwhile; the numbers still belong to this one.
                stored.numbers.append(contentsOf: block)
                store(stored, for: household)
            }
        } catch BackendError.unreachable {
            setOnline(false)
        } catch {}
    }

    // MARK: Sync

    /// Sends what is queued, in order, then fetches what the server has now.
    func sync() async {
        guard !isSyncing, remote.isSignedIn() else { return }
        isSyncing = true
        defer { isSyncing = false }

        while let change = ledger.outbox.first {
            do {
                let answer = try await send(change)
                noteId(of: change, in: answer)
            } catch BackendError.unreachable {
                setOnline(false)
                return
            } catch BackendError.notSignedIn {
                return
            } catch BackendError.server(let code) where code >= 500 && change.attempts < 4 {
                // The server is there but stumbled; the change keeps its place for a few tries.
                if let index = ledger.outbox.firstIndex(where: { $0.id == change.id }) {
                    ledger.outbox[index].attempts += 1
                    saveLedger()
                }
                return
            } catch {
                do {
                    try await settleRefusal(of: change, error)
                } catch {
                    setOnline(false)
                    return
                }
            }
            ledger.outbox.removeAll { $0.id == change.id }
            saveLedger()
            setOnline(true)
            announceStatus()
        }
        if ledger.renamed.isEmpty == false, ledger.outbox.isEmpty {
            ledger.renamed = [:]
            saveLedger()
        }
        await pull()
        await refill()
    }

    /// The server refused a change for good. Throws only when it cannot be reached any more.
    private func settleRefusal(of change: PendingChange, _ error: Error) async throws {
        if change.method == "DELETE", error as? BackendError == .notFound { return }
        if let fallback = change.bodyWithoutPlace {
            var retry = change
            retry.body = fallback
            do {
                _ = try await send(retry)
                ledger.problems.append(String(localized: "„\(change.subject)“ liegt jetzt ohne festen Ort: Der Ort wurde inzwischen gelöscht."))
                return
            } catch BackendError.unreachable {
                throw BackendError.unreachable
            } catch {}
        }
        if !change.isQuiet {
            ledger.problems.append(String(localized: "„\(change.subject)“: Die Änderung wurde nicht übernommen."))
        }
    }

    /// Fetches the open household from the server and makes it the copy, unless changes on the
    /// device are newer than what was fetched. True when the copy now is what the server has.
    @discardableResult
    private func pull() async -> Bool {
        guard let household = openId, remote.isSignedIn(), !hasPending(household) else { return false }
        let before = epoch
        pullsStarted += 1
        let mine = pullsStarted
        lastPull = .now
        do {
            let snapshot = try await remote.snapshot(household)
            setOnline(true)
            guard epoch == before, openId == household, !hasPending(household), mine > pullsApplied else {
                return false
            }
            pullsApplied = mine
            links = Dictionary(
                snapshot.photos.compactMap { photo in photo.url.map { (photo.id, $0) } },
                uniquingKeysWith: { _, latest in latest })
            let fresh = Inventory(snapshot, histories: inventory?.histories ?? [:])
            if fresh != inventory {
                // Screens load again only when something changed that they show. Right after a
                // change of the device's own, the server's version differs in ids and order alone.
                let showsSomethingNew = fresh.essence != inventory?.essence
                inventory = fresh
                saveHousehold()
                if showsSomethingNew { announce.yield(.inventoryChanged) }
            }
            return true
        } catch BackendError.unreachable {
            setOnline(false)
        } catch BackendError.notFound, BackendError.forbidden {
            drop(household)
            announce.yield(.householdGone)
        } catch {}
        return false
    }

    /// Checks with the server now. Called when the person pulls to refresh.
    func refresh() async {
        await sync()
    }

    /// Reading is answered from the copy; when the copy has not been checked for a while, the
    /// server is asked along the way.
    private func refreshIfStale() {
        guard isOnline, Date.now.timeIntervalSince(lastPull) > 15 else { return }
        lastPull = .now
        Task { await self.pull() }
    }

    /// After a change went through: fetch what the server made of it, once things are quiet.
    private func convergeSoon() {
        followUp?.cancel()
        followUp = Task {
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            await self.pull()
            await self.refill()
        }
    }

    /// Keeps trying while something waits or the server is out of reach, and looks for news of
    /// other people in between.
    private func keepInTouch() {
        guard heartbeat == nil else { return }
        heartbeat = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(20))
                await self?.beat()
            }
        }
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            guard path.status == .satisfied else { return }
            Task { await self?.networkReturned() }
        }
        monitor.start(queue: .global(qos: .utility))
        self.monitor = monitor
    }

    private func beat() async {
        if !ledger.outbox.isEmpty || !isOnline {
            await sync()
        } else if Date.now.timeIntervalSince(lastPull) > 60 {
            await pull()
        }
    }

    private func networkReturned() async {
        if !ledger.outbox.isEmpty || !isOnline { await sync() }
    }

    // MARK: Sending

    private func hasPending(_ household: String) -> Bool {
        ledger.outbox.contains { $0.household == household }
    }

    /// Sends a change as the server knows the things in it.
    private func send(_ change: PendingChange) async throws -> Data {
        var change = change
        for (mine, theirs) in ledger.renamed {
            change.path = change.path.replacingOccurrences(of: mine, with: theirs)
            change.body = change.body.mapValues { $0.replacing(mine, with: theirs) }
        }
        var jpeg: Data?
        if let photo = change.photo {
            guard let data = PhotoCache.data(photo) else { throw BackendError.notFound }
            jpeg = data
        }
        return try await remote.deliver(change, jpeg)
    }

    /// A thing the device created may exist on the server under another id, when someone else
    /// created the same meanwhile. Later changes in the queue then mean that one.
    private func noteId(of change: PendingChange, in answer: Data) {
        struct Answer: Decodable {
            struct Thing: Decodable { let id: String }
            let data: Thing
        }
        guard case .string(let mine)? = change.body["id"],
              let theirs = (try? JSONDecoder().decode(Answer.self, from: answer))?.data.id.lowercased(),
              theirs != mine.lowercased() else { return }
        ledger.renamed[mine] = theirs
    }

    private func setOnline(_ online: Bool) {
        guard isOnline != online else { return }
        isOnline = online
        announceStatus()
    }

    private func announceStatus() {
        announce.yield(.status(status))
    }

    /// One change at a time, in the order they were made.
    private func lock() async {
        if isWriting {
            await withCheckedContinuation { writers.append($0) }
        } else {
            isWriting = true
        }
    }

    private func unlock() {
        if writers.isEmpty { isWriting = false } else { writers.removeFirst().resume() }
    }

    // MARK: Disk

    private func file(_ household: String) -> URL {
        directory.appending(path: "household-\(household).json")
    }

    private func readHousehold(_ household: String) -> HouseholdFile? {
        guard let data = try? Data(contentsOf: file(household)) else { return nil }
        return try? JSONDecoder().decode(HouseholdFile.self, from: data)
    }

    private func store(_ stored: HouseholdFile, for household: String) {
        guard let data = try? JSONEncoder().encode(stored) else { return }
        try? data.write(to: file(household), options: .atomic)
    }

    private func saveHousehold() {
        guard let openId, let inventory else { return }
        store(HouseholdFile(inventory: inventory, numbers: numbers), for: openId)
    }

    private func saveLedger() {
        guard let data = try? JSONEncoder().encode(ledger) else { return }
        try? data.write(to: directory.appending(path: "ledger.json"), options: .atomic)
    }
}

private extension JSON {
    /// The value with one id replaced by another wherever it stands.
    func replacing(_ old: String, with new: String) -> JSON {
        switch self {
        case .string(let text): .string(text == old ? new : text)
        case .array(let values): .array(values.map { $0.replacing(old, with: new) })
        case .object(let values): .object(values.mapValues { $0.replacing(old, with: new) })
        default: self
        }
    }
}

/// The pictures of photos, kept on the device under the id of the photo: those that were looked
/// at, and those taken offline that still have to go up. That is why they do not lie among the
/// caches, which the system may empty.
enum PhotoCache {
    private static let directory = URL.applicationSupportDirectory.appending(path: "Photos", directoryHint: .isDirectory)

    private static func file(_ id: String) -> URL {
        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            // Nearly all of them can be fetched again; no need to carry them into backups.
            var folder = directory
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? folder.setResourceValues(values)
        }
        return directory.appending(path: "\(id).jpg")
    }

    static func removeAll() {
        try? FileManager.default.removeItem(at: directory)
    }

    static func data(_ id: String) -> Data? { try? Data(contentsOf: file(id)) }

    static func store(_ data: Data, as id: String) {
        try? data.write(to: file(id), options: .atomic)
    }

    static func remove(_ id: String) {
        try? FileManager.default.removeItem(at: file(id))
    }

    /// The picture of a photo: from the device, or fetched once and kept.
    static func picture(of photo: ItemPhoto) async -> Data? {
        if let data = data(photo.id) { return data }
        guard let url = photo.url, let (data, response) = try? await URLSession.shared.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        store(data, as: photo.id)
        return data
    }
}
