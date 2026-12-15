import Foundation
import Testing
@testable import AndroidLink
@testable import PhoneCore
@testable import SloopKit

/// The `projectTransfer` intent and the `projects` area over FakeSkiff with the screen link's v8 (QA 2026-12-15): "new" leaves the
/// music on no slot (as Skiff's project_restore_runtime does), "deleteSlot" empties a slot, read-only is in the area and refused
/// before anything goes out, and an unplugged FM-1 leaves an empty area, not the last one's slots.
@Suite(.serialized, .timeLimit(.minutes(3))) @MainActor struct ProjectTransferTests {
    final class Box {
        var transfers: [TransferArea] = []
        var projects: [ProjectsArea] = []
        var writes = true
    }

    func connected(_ box: Box, link: Int = 8) async throws -> (PhoneCore, NotePlug, FakeSkiff) {
        let fake = FakeSkiff(try SkiffFixture.load())
        fake.screenLink = true
        fake.screenLinkVersion = link
        let plug = NotePlug(fake)
        plug.gate.readOnly = false          // the gate's own guard off: the core's canWrite is what these tests turn
        let core = PhoneCore(session: DeviceSession(transport: { plug.gate.makeTransport() }), publish: { area, json in
            let d = Data(json.utf8)
            if area == "transfer", let t = try? JSONDecoder().decode(TransferArea.self, from: d) { box.transfers.append(t) }
            if area == "projects", let p = try? JSONDecoder().decode(ProjectsArea.self, from: d) { box.projects.append(p) }
        }, canWrite: { box.writes })
        core.start()
        try await Task.sleep(for: .milliseconds(200))
        plug.plugIn()
        try await wait("ready") { core.session.isConnected && core.session.skiffProjects != nil && core.session.screenLinked }
        await core.session.refreshSkiffProjects()
        return (core, plug, fake)
    }

    func wait(_ what: String, _ seconds: Double = 15, _ ok: () -> Bool) async throws {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end, !ok() { try await Task.sleep(for: .milliseconds(20)) }
        #expect(ok(), "\(what)")
    }

    func transfer(_ core: PhoneCore, _ box: Box, _ id: Int, _ op: String, slot: Int? = nil) async throws -> TransferArea? {
        core.handle(json: #"{"intent":"projectTransfer","id":\#(id),"op":"\#(op)"\#(slot.map { ",\"slot\":\($0)" } ?? "")}"#)
        try await wait("transfer \(id) answered", 30) { box.transfers.contains { $0.id == id && $0.phase != "progress" } }
        return box.transfers.last { $0.id == id && $0.phase != "progress" }
    }

    @Test func newLeavesTheMusicOnNoSlot() async throws {
        let box = Box()
        let (core, plug, fake) = try await connected(box)
        defer { core.stop(); plug.unplug() }
        #expect(core.projectsArea().slots.first { $0.current }?.slot == 0)
        let t = try await transfer(core, box, 101, "new")
        #expect(t?.phase == "done", "\(String(describing: t))")
        #expect(box.transfers.contains { $0.id == 101 && $0.phase == "progress" })
        #expect(fake.putObjects.last == 0)
        // the FM-1 read again: no slot is the music's, and P1 is still there as it was saved
        let a = core.projectsArea()
        #expect(a.slots.allSatisfy { !$0.current } && a.name == "" && a.slots[0].used && !a.busy)
        try await wait("published") { box.projects.last.map { p in p.slots.count == 4 && p.slots.allSatisfy { !$0.current } } ?? false }
    }

    @Test func deleteSlotEmptiesItAndCanDeleteFollowsTheFirmware() async throws {
        let box = Box()
        let (core, plug, fake) = try await connected(box)
        defer { core.stop(); plug.unplug() }
        #expect(core.projectsArea().canDelete)
        #expect(await core.session.saveSkiffProject(slot: 2, name: "night set") == 0)
        let t = try await transfer(core, box, 201, "deleteSlot", slot: 2)
        #expect(t?.phase == "done", "\(String(describing: t))")
        #expect(fake.projectSlots[2] == nil)
        let a = core.projectsArea()
        #expect(!a.slots[2].used && a.slots.allSatisfy { !$0.current } && a.name == "NIGHT SET")   // the music keeps its name
        // an empty slot is refused
        #expect(try await transfer(core, box, 202, "deleteSlot", slot: 2)?.error == "empty")
    }

    @Test func olderFirmwareCantDelete() async throws {
        let box = Box()
        let (core, plug, _) = try await connected(box, link: 6)
        defer { core.stop(); plug.unplug() }
        #expect(!core.projectsArea().canDelete)
        #expect(try await transfer(core, box, 301, "deleteSlot", slot: 0)?.error == "unsupported")
    }

    @Test func readOnlyIsInTheAreaAndRefusedFirst() async throws {
        let box = Box()
        box.writes = false
        let (core, plug, fake) = try await connected(box)
        defer { core.stop(); plug.unplug() }
        #expect(core.projectsArea().readOnly)
        let t = try await transfer(core, box, 401, "new")
        #expect(t?.error == "readOnly" && fake.putObjects.isEmpty)
        box.writes = true
        #expect(!core.projectsArea().readOnly)
    }

    @Test func unpluggedLeavesAnEmptyArea() async throws {
        let box = Box()
        let (core, plug, _) = try await connected(box)
        defer { core.stop() }
        try await wait("slots published") { box.projects.last?.slots.count == 4 }
        plug.unplug()
        try await wait("the empty area published") { box.projects.last.map { $0.slots.isEmpty && !$0.canDelete && !$0.busy } ?? false }
    }
}
