import Foundation
import Testing
@testable import SloopKit

/// Stock Skiff 2.6 (2026-11-12): 2.5.1 plus CAST (editor cmd 83, INFO 59 01), nothing else Lupe uses. Lupe speaks it as
/// 2.5.1. Played by FakeSkiff on the 2.5.1 fixture with INFO's version string changed, no screen link (stock).
@Suite(.serialized) @MainActor struct Skiff26Tests {
    /// The 2.5.1 fixture as stock 2.6 would answer INFO: the same bytes, "FELUCCA v2.6" in the version field.
    static func fixture26() throws -> SkiffFixture {
        var fx = try SkiffFixture.load(.v2_5_1)
        let old = Array("FELUCCA v2.5.1".utf8), new = Array("FELUCCA v2.6".utf8)   // (null-terminated: two bytes shorter)
        let at = try #require(fx.info.indices.first { fx.info[$0...].starts(with: old) })
        fx.info.replaceSubrange(at..<(at + old.count), with: new)
        return fx
    }

    @Test func theVersionIsKnown() {
        #expect(SkiffFirmware(version: "FELUCCA v2.6") == .v2_6)
        #expect(SkiffFirmware.v2_6.short == "2.6")
        #expect(SkiffFirmware.v2_6.pageMap == SkiffFirmware.v2_5_1.pageMap)
        #expect(SkiffFirmware.v2_6.undoLevels == 6 && SkiffFirmware.v2_6.hasSendPages && SkiffFirmware.v2_6.hasFreeTake)
        #expect(SkiffFirmware.v2_6.isNewerThanLupe && !SkiffFirmware.v2_5_1.isNewerThanLupe)
        #expect(SkiffProjectData.blank(for: .v2_6).firmware == SkiffFirmware.v2_5_1.rawValue)
    }

    @Test func aStock26UnitConnects() async throws {
        let fx = try Self.fixture26()
        #expect(SkiffInfo(fx.info)?.firmware == .v2_6)
        let fake = FakeSkiff(fx)
        fake.screenLink = false
        var once = false
        let s = DeviceSession(transport: { if once { return nil }; once = true; return fake })
        s.resyncInterval = .seconds(60)
        let run = Task { await s.run() }
        defer { run.cancel() }
        try await waitFor(10) { if case .connected = s.status { true } else { false } }
        #expect(s.dialect == .skiff)
        #expect(s.skiffFirmware == .v2_6)
        #expect(!s.screenLinked)
        #expect(s.tracks.count == 6)
    }
}

/// The messages name every release from one list (2026-11-19: they still said "2.2 or 2.5.1" after 2.6), the run from
/// 2.6 on as one range (2026-12-15).
@Test func theMessagesNameEverySkiffLupeSpeaks() {
    #expect(SkiffFirmware.spoken == "Skiff 2.2, 2.5.1 or 2.6 to 2.8")
}

/// Stock Skiff 2.7, 2.7.1, 2.7.2 and 2.8 (2026-11-17 … 12-12): nothing Lupe uses changed from 2.6 (git diff v2.6 v2.8:
/// pages, params, the project format), so Lupe speaks them as 2.6. Until 2026-12-15 Lupe refused them as "other firmware".
@Suite(.serialized) @MainActor struct Skiff27And28Tests {
    static let versions: [(String, SkiffFirmware)] = [("2.7", .v2_7), ("2.7.1", .v2_7_1), ("2.7.2", .v2_7_2), ("2.8", .v2_8)]

    /// The 2.5.1 fixture answering INFO as stock `short` would: its version string, and Skiff 2.6's CAST tag (59 01 03)
    /// after 58 01 as 2.7 sends it on the FM-1.
    static func fixture(_ short: String) throws -> SkiffFixture {
        var fx = try SkiffFixture.load(.v2_5_1)
        let old = Array("FELUCCA v2.5.1".utf8), new = Array("FELUCCA v\(short)".utf8)
        let at = try #require(fx.info.indices.first { fx.info[$0...].starts(with: old) })
        fx.info.replaceSubrange(at..<(at + old.count), with: new)   // (null-terminated: shorter, as the 2.6 fixture)
        return fx
    }

    @Test func theVersionsAreKnownAndSpokenAs26() {
        for (short, f) in Self.versions {
            #expect(SkiffFirmware(version: "FELUCCA v\(short)") == f)
            #expect(f.short == short && f.pageMap == SkiffFirmware.v2_5_1.pageMap && f.hasSendPages && f.hasFreeTake)
            #expect(f.isNewerThanLupe && f.lostGoingBack == "CAST, the Screen tab and SYNC OUT")
            #expect(SkiffProjectData.blank(for: f).firmware == SkiffFirmware.v2_5_1.rawValue)
        }
        #expect(SkiffFirmware.v2_6.lostGoingBack == "CAST")
    }

    @Test func infoReadsPastTheCastTag() throws {
        // a Skiff-Lupe on 2.6 or later would end INFO 58 01 x, 59 01 x, 56 01 v: the reader must keep going past 59
        var body = try Self.fixture("2.8").info
        if body.count >= 3, body[body.count - 3] == 0x56 { body.removeLast(3) }
        body += [0x59, 1, 3, 0x56, 1, 6]
        let info = try #require(SkiffInfo(body))
        #expect(info.tags[0x59] == [3] && info.tags[0x56] == [6] && info.firmware == .v2_8)
    }

    @Test func aStock28UnitConnects() async throws {
        let fx = try Self.fixture("2.8")
        #expect(SkiffInfo(fx.info)?.firmware == .v2_8)
        let fake = FakeSkiff(fx)
        fake.screenLink = false
        var once = false
        let s = DeviceSession(transport: { if once { return nil }; once = true; return fake })
        s.resyncInterval = .seconds(60)
        let run = Task { await s.run() }
        defer { run.cancel() }
        try await waitFor(10) { if case .connected = s.status { true } else { false } }
        #expect(s.dialect == .skiff && s.skiffFirmware == .v2_8 && !s.screenLinked && s.tracks.count == 6)
    }
}
