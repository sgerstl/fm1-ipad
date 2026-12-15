import Foundation

// Which Skiff-Lupe Lupe is talking to (INFO's version string), and what moves between them. Skiff 2.5 (2026-11-09)
// inserted FX › DELAY and FX › REVERB and took INSERT 2 out of its PAGES, so the screen link's page numbers moved
// (vault skiff-2.5.1-rebase.md, "Page numbers"). Lupe keeps one numbering of its own, Skiff 2.2's, with the two new
// pages past its end, and the driver translates SCREEN and SCREEN_GOTO at the wire: everything above the driver
// (SkiffButtonMap, the Sound pages, the SEQ cursor) stays as it was.

/// A Skiff release Lupe speaks.
public enum SkiffFirmware: String, CaseIterable, Sendable {
    case v2_2 = "FELUCCA v2.2"
    case v2_5_1 = "FELUCCA v2.5.1"
    /// Skiff 2.6 (2026-11-12): 2.5.1 plus CAST (editor cmd 83, INFO 59 01). Nothing Lupe uses changed (pages, params,
    /// engines, the project format), so Lupe speaks it as 2.5.1. Stock only: Skiff-Lupe stays on 2.5.1, so installing it
    /// on a 2.6 unit goes back a version (the phones say so).
    case v2_6 = "FELUCCA v2.6"
    /// Skiff 2.7 (2026-11-17), 2.7.1, 2.7.2 and 2.8 (2026-12-12): the Screen tab (CAST replayed in the browser, PANEL 84
    /// for its buttons and knobs), SYNC OUT, PROGRAM CHANGE, CPU CLOCK, and from 2.8 TRANSPORT's seventh byte (saved or
    /// not). Pages, parameter ids, the project format, the pool and the song lists are 2.5.1's (git diff v2.6 v2.8,
    /// 2026-12-15), so Lupe speaks them as 2.6. Stock only, like 2.6.
    case v2_7 = "FELUCCA v2.7"
    case v2_7_1 = "FELUCCA v2.7.1"
    case v2_7_2 = "FELUCCA v2.7.2"
    case v2_8 = "FELUCCA v2.8"

    public init?(version: String) { self.init(rawValue: version) }

    /// The device's undo (ui.c UNDO_N: SAVE held, then OCT− / OCT+): 8 on 2.2, 6 on 2.5 (the take log took the room).
    public var undoLevels: Int { self == .v2_2 ? 8 : 6 }
    /// FX › DELAY and FX › REVERB (2.5): KNOB 1 the track's send, KNOBS 2–4 the bus's globals.
    public var hasSendPages: Bool { self != .v2_2 }
    /// G_DMODE (GSID 27), INSERT's FILTR (type 9), SCL › CHORD's STRUM and DIR, MENU › CONTROL › KEEP SENDS (id 21).
    public var hasDelayMode: Bool { self != .v2_2 }
    /// FREE TAKE (2.5): a take kept on the FM-1 (SHIFT + SAVE after playing while stopped) replaces a track's pattern.
    public var hasFreeTake: Bool { self != .v2_2 }
    public var pageMap: SkiffPageMap { self == .v2_2 ? .identity : .v2_5 }
    /// Newer than the Skiff that Skiff-Lupe is built on (2.5.1): installing Skiff-Lupe goes back a version.
    public var isNewerThanLupe: Bool { self != .v2_2 && self != .v2_5_1 }
    /// What a step back to Skiff-Lupe 2.5.1 takes away, for the install offer ("CAST" on 2.6).
    public var lostGoingBack: String {
        switch self {
        case .v2_2, .v2_5_1: ""
        case .v2_6: "CAST"
        default: "CAST, the Screen tab and SYNC OUT"
        }
    }
    /// "2.2", "2.5.1", "2.6"
    public var short: String { String(rawValue.dropFirst("FELUCCA v".count)) }
    /// "Skiff 2.2, 2.5.1 or 2.6 to 2.8": every release Lupe speaks, for messages, so the words follow the list
    /// (2026-11-19, the iPad still said "2.2 or 2.5.1" after 2.6 was added). The run from 2.6 on is one range.
    public static var spoken: String {
        let early = allCases.filter { !$0.isNewerThanLupe }.map(\.short)
        let late = allCases.filter(\.isNewerThanLupe).map(\.short)
        let parts = early + (late.isEmpty ? [] : [late.count == 1 ? late[0] : "\(late[0]) to \(late.last!)"])
        return "Skiff " + (parts.count < 2 ? parts.joined() : parts.dropLast().joined(separator: ", ") + " or " + parts.last!)
    }
}

/// Lupe's page numbers (Skiff 2.2's PAGES, plus FX › DELAY 46 and FX › REVERB 47) ↔ the connected firmware's.
public struct SkiffPageMap: Equatable, Sendable {
    /// Lupe's numbers for the two pages 2.2 doesn't have.
    public static let fxDelay = 46, fxReverb = 47
    /// device page → Lupe's; nil for identity
    let toLupe: [Int]?
    /// Lupe's page → device's (nil: no such page on this firmware)
    let toDevice: [Int?]?

    public static let identity = SkiffPageMap(toLupe: nil, toDevice: nil)

    /// Skiff 2.5.1's PAGES (params.c, NPAGES 47): ENV … FX 0–5 as before, FX › DELAY 6, FX › REVERB 7, DRIVE 8, INSERT 9,
    /// then 2.2's SLICER … SONG (9–45) one later (10–46). INSERT 2 is gone: its MIX is on INSERT's PRESETS card, so
    /// Lupe's INSERT 2 opens INSERT there.
    public static let v2_5: SkiffPageMap = {
        var lupe = [Int](repeating: 0, count: 47)
        for p in 0...5 { lupe[p] = p }
        lupe[6] = fxDelay; lupe[7] = fxReverb; lupe[8] = 6; lupe[9] = 7
        for p in 10...46 { lupe[p] = p - 1 }
        var device = [Int?](repeating: nil, count: 48)
        for (d, l) in lupe.enumerated() { device[l] = d }
        device[8] = 9                                           // INSERT 2 → INSERT
        return SkiffPageMap(toLupe: lupe, toDevice: device)
    }()

    /// The device's page in Lupe's numbers (127, HOME's, as it is; a page past the table as it is).
    public func lupe(_ device: Int) -> Int {
        guard let t = toLupe, device != 127, t.indices.contains(device) else { return device }
        return t[device]
    }
    /// Lupe's page as the device numbers it; nil where this firmware has no such page (FX › DELAY on 2.2).
    public func device(_ lupe: Int) -> Int? {
        if lupe == 127 { return 127 }
        guard let t = toDevice else { return lupe < SkiffPageMap.fxDelay ? lupe : nil }
        return t.indices.contains(lupe) ? t[lupe] : nil
    }
    /// A SCREEN reply or push in Lupe's numbers.
    public func lupe(_ s: UIState) -> UIState {
        var s = s
        s.page = lupe(s.page)
        return s
    }
}
