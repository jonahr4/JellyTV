import AVFoundation
import CoreGraphics

/// Makes a short movie on the spot, so tests can play something without a server or a stored video.
enum FakeMovie {
    static let seconds = 60

    static func url() async throws -> URL {
        let url = URL.temporaryDirectory.appending(path: "fake-movie-\(seconds).mp4")
        if FileManager.default.fileExists(atPath: url.path()) { return url }
        // Written under another name first, so nobody opens half a movie.
        let draft = URL.temporaryDirectory.appending(path: "\(UUID().uuidString).mp4")
        try await write(to: draft)
        try? FileManager.default.moveItem(at: draft, to: url)
        return url
    }

    private static func write(to url: URL) async throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let size = (width: 640, height: 360)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: size.width, AVVideoHeightKey: size.height,
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: size.width, kCVPixelBufferHeightKey as String: size.height,
        ])
        writer.add(input)
        guard writer.startWriting() else { throw writer.error ?? JellyfinError.cannotPlay }
        writer.startSession(atSourceTime: .zero)
        for second in 0..<seconds {
            while !input.isReadyForMoreMediaData { try await Task.sleep(for: .milliseconds(5)) }
            var buffer: CVPixelBuffer?
            guard let pool = adaptor.pixelBufferPool,
                  CVPixelBufferPoolCreatePixelBuffer(nil, pool, &buffer) == kCVReturnSuccess, let buffer
            else { throw JellyfinError.cannotPlay }
            CVPixelBufferLockBaseAddress(buffer, [])
            // A slowly changing gray, so a screenshot shows that frames are being drawn.
            memset(CVPixelBufferGetBaseAddress(buffer), Int32(60 + second * 2), CVPixelBufferGetDataSize(buffer))
            CVPixelBufferUnlockBaseAddress(buffer, [])
            guard adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(second), timescale: 1)) else {
                throw writer.error ?? JellyfinError.cannotPlay
            }
        }
        input.markAsFinished()
        writer.endSession(atSourceTime: CMTime(value: CMTimeValue(seconds), timescale: 1))
        await writer.finishWriting()
        if let error = writer.error { throw error }
    }
}
