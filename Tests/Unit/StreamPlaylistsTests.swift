import Foundation
import Testing
@testable import JellyTV

struct StreamPlaylistsTests {
    @Test func mainPlaylistKeepsVideoDirectAndRoutesSubtitles() {
        let url = URL(string: "http://server.test/videos/movie/master.m3u8?ApiKey=token")!
        let edited = StreamPlaylists.edited("""
        #EXTM3U
        #EXT-X-MEDIA:TYPE=SUBTITLES,GROUP-ID="subs",NAME="English",DEFAULT=NO,URI="movie/Subtitles/2/subtitles.m3u8?SegmentLength=30",LANGUAGE="eng"
        #EXT-X-STREAM-INF:BANDWIDTH=100,CODECS="hvc1.2.4.L120.B0,ec-3",SUBTITLES="subs"
        main.m3u8?ApiKey=token
        """, from: url)
        #expect(edited == """
        #EXTM3U
        #EXT-X-MEDIA:TYPE=SUBTITLES,GROUP-ID="subs",NAME="English",DEFAULT=NO,URI="jellytv-http://server.test/videos/movie/movie/Subtitles/2/subtitles.m3u8?SegmentLength=30",LANGUAGE="eng"
        #EXT-X-STREAM-INF:BANDWIDTH=100,CODECS="hvc1.2.4.L120.B0,ec-3",SUBTITLES="subs"
        http://server.test/videos/movie/main.m3u8?ApiKey=token
        """)
    }

    @Test func subtitlesBecomeOnePieceCountedFromTenSeconds() {
        let url = URL(string: "http://server.test/videos/movie/movie/Subtitles/2/subtitles.m3u8")!
        let edited = StreamPlaylists.edited("""
        #EXTM3U
        #EXT-X-TARGETDURATION:30
        #EXTINF:30,
        stream.vtt?CopyTimestamps=true&AddVttTimeMap=true&StartPositionTicks=0&EndPositionTicks=300000000&ApiKey=token
        #EXTINF:12.5,
        stream.vtt?CopyTimestamps=true&AddVttTimeMap=true&StartPositionTicks=300000000&EndPositionTicks=425000000&ApiKey=token
        #EXT-X-ENDLIST
        """, from: url)
        #expect(edited == """
        #EXTM3U
        #EXT-X-TARGETDURATION:43
        #EXT-X-VERSION:3
        #EXT-X-MEDIA-SEQUENCE:0
        #EXT-X-PLAYLIST-TYPE:VOD
        #EXTINF:42.5,
        http://server.test/videos/movie/movie/Subtitles/2/stream.vtt?ApiKey=token&CopyTimestamps=false&AddVttTimeMap=true&StartPositionTicks=100000000
        #EXT-X-ENDLIST

        """)
    }

    @Test(arguments: ["http://server.test/a.m3u8?b=c%2Bd", "https://server.test/a.m3u8"])
    func routingCanBeUndone(address: String) throws {
        let url = try #require(URL(string: address))
        #expect(StreamPlaylists.original(StreamPlaylists.routed(url)) == url)
        #expect(StreamPlaylists.original(url) == nil)
    }

    @Test func findsSubtitlePlaylistsInOrder() {
        let url = URL(string: "http://server.test/videos/movie/master.m3u8")!
        let found = StreamPlaylists.subtitlePlaylists(in: """
        #EXTM3U
        #EXT-X-MEDIA:TYPE=SUBTITLES,NAME="English",URI="movie/Subtitles/2/subtitles.m3u8"
        #EXT-X-MEDIA:TYPE=SUBTITLES,NAME="French",URI="movie/Subtitles/3/subtitles.m3u8"
        #EXT-X-MEDIA:TYPE=AUDIO,NAME="English",URI="audio.m3u8"
        """, from: url)
        #expect(found.map(\.path) == ["/videos/movie/movie/Subtitles/2/subtitles.m3u8", "/videos/movie/movie/Subtitles/3/subtitles.m3u8"])
    }
}
