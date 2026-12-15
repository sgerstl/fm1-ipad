// FM-1 .fwsc packages: the identity, the logical image the device reads during an update, and the files' CRCs.
// After Skiff's web/fm1pkg.js and tools/fm1_install.py, and SLOOP's package_damage (GPL-3.0, Leo Kuroshita).
import Foundation

/// The firmware Lupe installs, each pinned by its SHA-256: a file that doesn't match is never installed (FIRMWARE.md).
/// Since 2026-11-08 the GPL builds with Lupe's screen link (Skiff-Lupe) aren't in the app: they're downloaded from Lupe's GitHub releases when chosen (FirmwareStore), so an App Store or TestFlight build
/// carries no GPL firmware. M-VAVE's stock V15 (Apache-2.0) stays in the app, the way back that needs no internet.
public enum LupeFirmware: String, CaseIterable, Identifiable, Sendable {
    /// Skiff 2.5.1 with Lupe's screen link, rebased, and steady 48 kHz USB audio (B1) (skiff-src branch
    /// lupe-skiff-2.5.1-screen-link, 72d4170). This exact file ran on Scott's FM-1 on 2026-11-15 (the Mac, the Pixel 7
    /// and the Pixel 10: no dropouts). Its GitHub release (`release`) is made when Scott accepts it.
    case skiff251 = "Skiff-Lupe-2.5.1"
    /// Skiff-Lupe 2.5.1 with the screen link's v7 and B1 (skiff-src branch lupe-skiff-2.5.1-freetake, 6926117): FREE
    /// TAKE from the iPad (TAKE 94) and UNDO (95), INFO `56 01 07`. Rebuilt with B1 2026-11-15, not on a device yet;
    /// its own release.
    case skiff251Take = "Skiff-Lupe-2.5.1-take"
    /// Skiff-Lupe 2.5.1 with the screen link's v8 (skiff-src branch lupe-skiff-2.5.1-proj-delete, fa66878): the take
    /// build plus PROJ_NAME op 3 DELETE, so Lupe can empty a project slot (Delete, Move to this phone). INFO `56 01 08`.
    /// Ran on Scott's FM-1 from 2026-11-24 (backups before and after identical). Released 2026-12-15 on lupe-firmware-4:
    /// the phone's firmware from Lupe for Android 0.4.0.
    case skiff251v8 = "Skiff-Lupe-2.5.1-v8"
    /// Skiff 2.2 with Lupe's screen link patch (skiff/README.md).
    case skiff = "Skiff-Lupe-2.2"
    // SLOOP-Lupe 2.8.4 left with SLOOP (decision 43, 2026-11-15): the tag sloop-archive-2026-11-15 has it.
    /// M-VAVE's own V15, unmodified: the way back to stock. Installed by M-VAVE's update loader, which it carries.
    case stock = "FM-1_015"

    public var id: String { rawValue }
    /// What the app shows.
    public var title: String {
        switch self {
        case .skiff251: "Skiff-Lupe 2.5.1"
        case .skiff251Take: "Skiff-Lupe 2.5.1 take"
        case .skiff251v8: "Skiff-Lupe 2.5.1 v8"
        case .skiff: "Skiff-Lupe 2.2"
        case .stock: "Stock V15"
        }
    }
    public var detail: String {
        switch self {
        case .skiff251: "Skiff 2.5.1 with Lupe's screen link: FX › DELAY and REVERB, the FILTR insert, chord strum, FREE TAKE."
        case .skiff251Take: "Skiff-Lupe 2.5.1 plus FREE TAKE from the iPad: Lupe's own picker, Keep that, and Undo."
        case .skiff251v8: "Skiff 2.5.1 with Lupe's screen link, and Lupe can delete project slots on the FM-1."
        case .skiff: "Skiff 2.2 with Lupe's screen link: six tracks, songs and Arrange. Skiff v2.2 plus a 73-line patch."
        case .stock: "M-VAVE's own firmware, as the FM-1 shipped. Lupe can't read or show it."
        }
    }
    /// Whose work it is (the picker says it under the choice).
    public var credit: String {
        switch self {
        case .skiff, .skiff251, .skiff251Take, .skiff251v8: "Skiff is by illuminus5, a fork of Felucca by Leo Kuroshita (Hügelton Instruments). Lupe adds only the screen link."
        case .stock: "M-VAVE's firmware, unchanged."
        }
    }
    public var licence: String { isStock ? "Apache-2.0" : "GPL-3.0" }
    /// The package's identity, as the device reports it once installed (and the loader's, with "ota-").
    public var product: String {
        switch self {
        case .skiff251, .skiff251Take, .skiff251v8: "FM-1_725"
        case .skiff: "FM-1_722"
        case .stock: "FM-1_015"
        }
    }
    public var sha256: String {
        switch self {
        case .skiff251: "2cb940c71557049ba3c46f11d35311b1e69e81d1f9348d9e0b906ec82847383b"
        case .skiff251Take: "c44cad2d5242776358ced78ab062c33149ece3eedd7b2e77b41f40fa2f8a7d8f"
        case .skiff251v8: "fc5ec055d0490c7d77a377b242062989430fa948140b288d2c12b497617c8b01"
        case .skiff: "77d4bdff4b4452b4891b4a4fcbfd918e5b1c623a79c6cb399511fdb05d1c06e6"
        case .stock: "db1642b2b6fa5c2cccb11ffd13878068bb28601678d3644049f99dc40e7edb8a"
        }
    }
    public var size: Int {
        switch self {
        case .skiff251, .skiff251Take, .skiff251v8: 610_429
        case .skiff: 610_429
        case .stock: 699_956
        }
    }
    /// Where its source is offered (GPL-3.0), or where the file comes from (V15: Apache-2.0, no source).
    public var source: String {
        switch self {
        case .skiff251: "github.com/sgerstl/skiff, tag lupe-skiff-2.5.1-screen-link.1 (Skiff v2.5.1 plus the screen link and steady USB audio)"
        case .skiff251Take: "github.com/sgerstl/skiff, branch lupe-skiff-2.5.1-freetake at 6926117 (Skiff v2.5.1 plus the screen link v7 and steady USB audio; not published yet, nor is its release)"
        case .skiff251v8: "github.com/sgerstl/skiff, tag lupe-skiff-2.5.1-screen-link.8 (Skiff v2.5.1 plus the screen link v8, steady USB audio and the slot DELETE)"
        case .skiff: "github.com/sgerstl/skiff, tag lupe-skiff-2.2-screen-link.6 (Skiff v2.2 plus skiff/0001-screen-link.patch in Lupe's repository)"
        case .stock: "github.com/m-vave/fm1_open, sdk/firmware/FM-1_015.fwsc (Apache-2.0)"
        }
    }
    /// M-VAVE's own package: no Felucca loader, its own instead.
    public var isStock: Bool { self == .stock }
    /// In the app itself (only stock V15); the others are downloaded.
    public var isBundled: Bool { isStock }

    /// The GitHub release the downloads come from. A new build gets a new tag, a new pin and a new app build.
    public static let releaseTag = "lupe-firmware-1"
    /// Its own release: the first two are on `lupe-firmware-1`; Skiff-Lupe 2.5.1 goes on `lupe-firmware-2` (not made yet:
    /// an asset is never added to a release installed copies already pin).
    public var release: String {
        switch self {
        case .skiff251: "lupe-firmware-2"
        case .skiff251Take: "lupe-firmware-3"                 // (not made yet either)
        case .skiff251v8: "lupe-firmware-4"
        default: Self.releaseTag
        }
    }
    public var fileName: String { "\(rawValue).fwsc" }
    /// Where it's downloaded from (nil: it's in the app).
    public var downloadURL: URL? {
        isBundled ? nil : URL(string: "https://github.com/sgerstl/fm1-ipad/releases/download/\(release)/\(fileName)")
    }

    /// The firmware a running FM-1 or its update loader reports, when it's one of these.
    public static func matching(identity text: String) -> LupeFirmware? {
        let t = text.hasPrefix("ota-") ? String(text.dropFirst(4)) : text
        return allCases.first { $0.product == t }
    }

    /// The file on this device without a download: stock V15 in the app; in a Debug build, the repository's copy of a
    /// release (firmware/releases/, found from this source file's path: the tests, and the simulator's demos).
    public var localCopy: URL? {
        if isBundled { return Bundle.module.url(forResource: rawValue, withExtension: "fwsc", subdirectory: "Firmware") }
        #if DEBUG
        let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent()      // …/ios/SloopKit/Sources/SloopKit
            .appending(path: "../../../../firmware/releases/\(fileName)").standardizedFileURL
        return FileManager.default.fileExists(atPath: repo.path) ? repo : nil
        #else
        return nil
        #endif
    }

    /// The local file, checked against its pin and parsed. Downloaded files go through FirmwareStore.package.
    public func load() throws -> FirmwarePackage {
        guard let url = localCopy, let data = try? Data(contentsOf: url) else { throw PackageError.missing(rawValue) }
        return try FirmwarePackage(data: [UInt8](data), pinned: self)
    }
}

public enum PackageError: Error, Equatable, CustomStringConvertible {
    case missing(String)
    case hashMismatch(expected: String, found: String)
    case wrongIdentity(expected: String, found: String)
    case notFM1(String)
    case noLoader
    case notOfficialLoader
    case damaged(String)

    public var description: String {
        switch self {
        case .missing(let n): "The firmware file \(n) isn't on this device yet. Lupe downloads it before installing."
        case .hashMismatch: "The firmware file isn't the one Lupe was tested with (its SHA-256 differs). Nothing was sent."
        case .wrongIdentity(let e, let f): "The firmware file says it is \(f), not \(e). Nothing was sent."
        case .notFM1(let p): "This isn't an FM-1 firmware package (identity “\(p)”)."
        case .noLoader: "This package has no Felucca update loader. Nothing was sent."
        case .notOfficialLoader: "The stock firmware file doesn't carry M-VAVE's update loader. Nothing was sent."
        case .damaged(let why): "The firmware file is damaged (\(why)). Nothing was sent."
        }
    }
}

/// A parsed package: its identity and the logical image the device reads (cmd 0x30) during both steps.
public struct FirmwarePackage: Sendable {
    public let product: String
    public let sha256: String
    public let image: [UInt8]
    /// flash.bin in the image (offset, size): the write's progress.
    public let flashSpan: (off: Int, size: Int)?
    /// M-VAVE's own package (the pinned V15): its update loader writes the whole flash.bin, the 16 KiB head too, so
    /// the running firmware stages it only when that head equals the unit's (Skiff's and SLOOP's ota.c).
    public let isOfficial: Bool

    static let blocks = 20, blk = 0x30, keep = 0x2F, maxBlocks = 64
    static let loaderMark = Array("FELUCCA-LOADER-1".utf8)
    /// M-VAVE's update loader (usb_hid_ota.bin), as ota.c knows it: header CRC, body CRC, length.
    static let officialLoader = (hcrc: 0xEBAA, dcrc: 0x5881, len: 0x4DE1)

    /// A package checked as SLOOP's installer checks it: an FM-1 identity, Felucca's update loader, an intact header,
    /// file list and files. With `pinned`, the bytes must also be exactly that file. The pinned stock V15 has
    /// M-VAVE's loader instead, and its packer stores other CRCs in the extra entries: only flash.bin and the loader
    /// are checked there (Skiff's files_ok).
    public init(data: [UInt8], pinned: LupeFirmware? = nil) throws {
        let digest = LupeDigest.sha256Hex(Data(data))
        if let p = pinned, digest != p.sha256 { throw PackageError.hashMismatch(expected: p.sha256, found: digest) }
        let product = try Self.productOf(data)
        guard product.range(of: #"^FM-1_\d+$"#, options: .regularExpression) != nil else { throw PackageError.notFM1(product) }
        if let p = pinned, product != p.product { throw PackageError.wrongIdentity(expected: p.product, found: product) }
        let official = pinned?.isStock == true
        let image = Self.logicalImage(data, official: official)
        if official {
            guard Self.hasOfficialLoader(image) else { throw PackageError.notOfficialLoader }
        } else {
            guard Self.contains(data, Self.loaderMark) else { throw PackageError.noLoader }
        }
        if let bad = Self.damage(image, official: official) { throw PackageError.damaged(bad) }
        self.product = product
        self.sha256 = digest
        self.image = image
        self.flashSpan = Self.flashSpan(image)
        self.isOfficial = official
    }

    // MARK: The format

    /// CRC-16/XMODEM, as the package and the device use.
    public static func crc16(_ d: some Collection<UInt8>, _ start: UInt16 = 0) -> UInt16 {
        var c = start
        for b in d {
            c ^= UInt16(b) << 8
            for _ in 0..<8 { c = c & 0x8000 != 0 ? (c << 1) ^ 0x1021 : c << 1 }
        }
        return c
    }

    /// JieLi's ENC stream cipher, key 0xFFFF (its own inverse): the UFW header and entries.
    public static func jlEnc(_ d: some Collection<UInt8>) -> [UInt8] {
        var key: UInt16 = 0xFFFF
        return d.map { b in
            defer { key = (key << 1) ^ (key & 0x8000 != 0 ? 0x1021 : 0) }
            return b ^ UInt8(key & 0xFF)
        }
    }

    static func u16(_ b: [UInt8], _ o: Int) -> Int { Int(b[o]) | Int(b[o + 1]) << 8 }
    static func u32(_ b: [UInt8], _ o: Int) -> Int { u16(b, o) | u16(b, o + 2) << 16 }

    /// The package identity ("FM-1_722"): one marker byte after each of the first 20 blocks.
    public static func productOf(_ raw: [UInt8]) throws -> String {
        guard raw.count >= blocks * blk else { throw PackageError.notFM1("too short") }
        var s = ""
        for i in 0..<blocks {
            let m = raw[i * blk + keep]
            if m != 0x7D { s.unicodeScalars.append(Unicode.Scalar(m &- UInt8(i) &- 1)) }
        }
        return s
    }

    /// Interleave blocks: 20, then more while the marker is the unused 0x7D.
    static func blockCount(_ raw: [UInt8]) -> Int {
        var n = blocks
        while n < maxBlocks, (n + 1) * blk <= raw.count, raw[n * blk + keep] == 0x7D { n += 1 }
        return n
    }

    static func deinterleave(_ raw: [UInt8], _ n: Int) -> [UInt8] {
        var out: [UInt8] = []
        out.reserveCapacity(raw.count - n)
        for i in 0..<n { out += raw[(i * blk)..<(i * blk + keep)] }
        out += raw[(n * blk)...]
        return out
    }

    /// The image the device addresses: the package without the marker bytes (20 blocks, or the detected count
    /// when the files' CRCs agree).
    public static func logicalImage(_ raw: [UInt8], official: Bool = false) -> [UInt8] {
        let n = blockCount(raw)
        if n != blocks {
            let img = deinterleave(raw, n)
            if damage(img, official: official) == nil || damage(deinterleave(raw, blocks), official: official) != nil { return img }
        }
        return deinterleave(raw, blocks)
    }

    /// What is wrong with the image (header, file list, each file's CRC), or nil. The device checks only the loader
    /// before it rewrites the firmware, so a damaged file is caught here (SLOOP's package_damage). `official`: only
    /// flash.bin (type 0) and the loader (100) have a CRC to check, the other entries their bounds.
    public static func damage(_ image: [UInt8], official: Bool = false) -> String? {
        guard image.count >= 0x40 else { return "too short" }
        let hdr = jlEnc(image[0..<0x40])
        guard crc16(hdr[2..<0x40]) == u16(hdr, 0) else { return "header CRC" }
        let count = u16(hdr, 8)
        guard (1...8).contains(count), image.count >= 0x40 + 0x50 * count else { return "file list" }
        let list = Array(image[0x40..<(0x40 + 0x50 * count)])
        guard Int(crc16(list)) == u16(hdr, 2) else { return "file list CRC" }
        for i in 0..<count {
            let e = jlEnc(list[(i * 0x50)..<((i + 1) * 0x50)])
            let off = u32(e, 8), size = u32(e, 12)
            let name = String(decoding: e[0x40..<0x50].prefix { $0 != 0 }, as: UTF8.self)
            guard off + size <= image.count else { return "\(name): cut short" }
            if official, ![0, 100].contains(u16(e, 0)) { continue }
            guard Int(crc16(image[off..<(off + size)])) == u16(e, 4) else { return "\(name): CRC" }
        }
        return nil
    }

    /// Where flash.bin (entry type 0) lies in a logical image, or nil.
    static func flashSpan(_ image: [UInt8]) -> (off: Int, size: Int)? {
        guard image.count >= 0x40 else { return nil }
        let count = u16(jlEnc(image[0..<0x40]), 8)
        for i in 0..<min(count, 8) where 0x90 + i * 0x50 <= image.count {
            let e = jlEnc(image[(0x40 + i * 0x50)..<(0x90 + i * 0x50)])
            let off = u32(e, 8), size = u32(e, 12)
            if u16(e, 0) == 0, size > 0, off + size <= image.count { return (off, size) }
        }
        return nil
    }

    /// The image's loader (entry type 100) is M-VAVE's.
    static func hasOfficialLoader(_ image: [UInt8]) -> Bool {
        guard image.count >= 0x40 else { return false }
        let count = u16(jlEnc(image[0..<0x40]), 8)
        for i in 0..<min(count, 8) where 0x90 + i * 0x50 <= image.count {
            let e = jlEnc(image[(0x40 + i * 0x50)..<(0x90 + i * 0x50)])
            let off = u32(e, 8)
            guard u16(e, 0) == 100, off + 32 <= image.count else { continue }
            let h = Array(image[off..<(off + 32)])
            return u16(h, 0) == officialLoader.hcrc && u16(h, 2) == officialLoader.dcrc && u32(h, 8) == officialLoader.len
        }
        return false
    }

    static func contains(_ hay: [UInt8], _ needle: [UInt8]) -> Bool {
        guard hay.count >= needle.count, let first = needle.first else { return false }
        var i = 0
        while i <= hay.count - needle.count {
            if hay[i] == first, hay[i..<(i + needle.count)].elementsEqual(needle) { return true }
            i += 1
        }
        return false
    }
}
