import XCTest
@testable import IdlixMobile

final class PlayerOptionsTests: XCTestCase {
    private let master = """
    #EXTM3U
    #EXT-X-VERSION:6
    #EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="Indonesia",LANGUAGE="id",DEFAULT=YES,AUTOSELECT=YES,URI="audio/id.m3u8"
    #EXT-X-MEDIA:TYPE=AUDIO,GROUP-ID="aud",NAME="English",LANGUAGE="en",DEFAULT=NO,AUTOSELECT=YES,URI="audio/en.m3u8"
    #EXT-X-MEDIA:TYPE=SUBTITLES,GROUP-ID="subs",NAME="Indonesia",LANGUAGE="id",URI="subs/id.m3u8"
    #EXT-X-STREAM-INF:BANDWIDTH=800000,RESOLUTION=640x360,CODECS="avc1.4d401e,mp4a.40.2",AUDIO="aud",SUBTITLES="subs"
    360/index.m3u8
    #EXT-X-STREAM-INF:BANDWIDTH=5200000,AVERAGE-BANDWIDTH=4500000,RESOLUTION=1920x1080,CODECS="avc1.640028,mp4a.40.2",FRAME-RATE=23.976,AUDIO="aud",SUBTITLES="subs"
    1080/index.m3u8?t=abc123
    #EXT-X-STREAM-INF:BANDWIDTH=2400000,RESOLUTION=1280x720,CODECS="avc1.4d401f,mp4a.40.2",AUDIO="aud",SUBTITLES="subs"
    720/index.m3u8
    #EXT-X-I-FRAME-STREAM-INF:BANDWIDTH=200000,RESOLUTION=1920x1080,URI="1080/iframes.m3u8"
    """

    func testParseVariantsSortedByHeightDesc() {
        let variants = HlsPlaylistParser.parseVariants(
            masterContent: master,
            masterUrl: "https://cdn.example.com/movie/master.m3u8"
        )
        XCTAssertEqual(variants.map(\.height), [1080, 720, 360])
        XCTAssertEqual(variants[0].bandwidth, 5_200_000)
        XCTAssertEqual(variants[0].width, 1920)
        XCTAssertEqual(variants[0].codecs, "avc1.640028,mp4a.40.2")
        XCTAssertEqual(variants[0].frameRate ?? 0, 23.976, accuracy: 0.001)
        XCTAssertEqual(variants[0].audioGroup, "aud")
        XCTAssertEqual(variants[0].uri, "https://cdn.example.com/movie/1080/index.m3u8?t=abc123")
        XCTAssertEqual(variants[0].displayLabel, "1080p \u{00B7} 5.2 Mbps")
        XCTAssertEqual(variants[2].displayLabel, "360p \u{00B7} 0.8 Mbps")
    }

    func testParseVariantsMediaPlaylistReturnsEmpty() {
        let media = """
        #EXTM3U
        #EXT-X-TARGETDURATION:6
        #EXTINF:6.0,
        seg1.ts
        #EXT-X-ENDLIST
        """
        XCTAssertTrue(HlsPlaylistParser.parseVariants(
            masterContent: media,
            masterUrl: "https://cdn.example.com/movie/index.m3u8"
        ).isEmpty)
    }

    func testFilterMasterPlaylistKeepsOnlySelectedVariantAndRenditions() {
        let filtered = HlsPlaylistParser.filterMasterPlaylist(
            masterContent: master,
            masterUrl: "https://cdn.example.com/movie/master.m3u8",
            selectedVariantUri: "https://cdn.example.com/movie/720/index.m3u8"
        )
        XCTAssertTrue(filtered.contains("720/index.m3u8"))
        XCTAssertFalse(filtered.contains("1080/index.m3u8"))
        XCTAssertFalse(filtered.contains("360/index.m3u8"))
        XCTAssertFalse(filtered.contains("EXT-X-I-FRAME-STREAM-INF"))
        XCTAssertTrue(filtered.contains("audio/id.m3u8"))
        XCTAssertTrue(filtered.contains("audio/en.m3u8"))
        XCTAssertTrue(filtered.contains("subs/id.m3u8"))
        XCTAssertEqual(filtered.components(separatedBy: "#EXT-X-STREAM-INF").count - 1, 1)
    }

    func testFilterMasterPlaylistUnknownVariantReturnsOriginal() {
        let filtered = HlsPlaylistParser.filterMasterPlaylist(
            masterContent: master,
            masterUrl: "https://cdn.example.com/movie/master.m3u8",
            selectedVariantUri: "https://cdn.example.com/movie/2160/index.m3u8"
        )
        XCTAssertEqual(filtered, master)
    }

    func testFilterMatchesVariantIgnoringTokenQuery() {
        let filtered = HlsPlaylistParser.filterMasterPlaylist(
            masterContent: master,
            masterUrl: "https://cdn.example.com/movie/master.m3u8",
            selectedVariantUri: "https://cdn.example.com/movie/1080/index.m3u8?t=rotated"
        )
        XCTAssertTrue(filtered.contains("1080/index.m3u8"))
        XCTAssertFalse(filtered.contains("720/index.m3u8"))
    }
}

final class PlayerAspectRatioTests: XCTestCase {
    func testFittedSizeForFixedRatios() {
        let container = CGSize(width: 800, height: 400)
        XCTAssertEqual(
            PlayerAspectRatio.ratio4x3.fittedSize(in: container),
            CGSize(width: 400.0 * 4.0 / 3.0, height: 400)
        )
        XCTAssertEqual(
            PlayerAspectRatio.ratio21x9.fittedSize(in: container),
            CGSize(width: 800, height: 800.0 * 9.0 / 21.0)
        )
        XCTAssertEqual(PlayerAspectRatio.original.fittedSize(in: container), container)
        XCTAssertEqual(PlayerAspectRatio.stretch.fittedSize(in: container), container)
    }
}

final class JumpToTimeParserTests: XCTestCase {
    func testParseHoursMinutesSeconds() {
        XCTAssertEqual(JumpToTimeParser.parse("1:02:03"), 3723)
        XCTAssertEqual(JumpToTimeParser.parse("0:00:00"), 0)
        XCTAssertEqual(JumpToTimeParser.parse(" 2:00:00 "), 7200)
    }

    func testParseMinutesSeconds() {
        XCTAssertEqual(JumpToTimeParser.parse("02:03"), 123)
        XCTAssertEqual(JumpToTimeParser.parse("90:00"), 5400)
    }

    func testParseRejectsInvalid() {
        XCTAssertNil(JumpToTimeParser.parse(""))
        XCTAssertNil(JumpToTimeParser.parse("abc"))
        XCTAssertNil(JumpToTimeParser.parse("10"))
        XCTAssertNil(JumpToTimeParser.parse("1:60:00"))
        XCTAssertNil(JumpToTimeParser.parse("1:00:60"))
        XCTAssertNil(JumpToTimeParser.parse("-1:00"))
        XCTAssertNil(JumpToTimeParser.parse("1:2:3:4"))
    }

    func testFormatClock() {
        XCTAssertEqual(JumpToTimeParser.formatClock(3723), "01:02:03")
        XCTAssertEqual(JumpToTimeParser.formatClock(123), "02:03")
        XCTAssertEqual(JumpToTimeParser.formatClock(0), "00:00")
    }

    func testCodecLabels() {
        XCTAssertEqual(VideoInfo.codecLabel(fourCC: "avc1"), "H.264 (avc1)")
        XCTAssertEqual(VideoInfo.codecLabel(fourCC: "hvc1"), "H.265 (hvc1)")
        XCTAssertEqual(VideoInfo.codecLabel(fourCC: "mp4a"), "AAC (mp4a)")
        XCTAssertEqual(VideoInfo.codecLabel(fourCC: "xxxx"), "xxxx")
    }
}
