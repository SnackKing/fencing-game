import AVFoundation
import Accelerate
import CoreGraphics
import CoreVideo
import Foundation
import ImageIO

// Native macOS H.264 + AAC .mp4 encoder using built-in AVFoundation.
// Usage: epee-encode <frames_dir> <frame_count> <fps> <width> <height> <wav_path> <output_mp4>
guard CommandLine.arguments.count == 8 else {
    fputs("Usage: epee-encode <frames_dir> <count> <fps> <width> <height> <wav_path> <output_mp4>\n", stderr)
    exit(2)
}

let framesDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
guard let frameCount = Int(CommandLine.arguments[2]),
      let fps = Int32(CommandLine.arguments[3]),
      let outW = Int(CommandLine.arguments[4]),
      let outH = Int(CommandLine.arguments[5]),
      frameCount > 0, fps > 0, outW > 0, outH > 0 else {
    fputs("Invalid numeric arguments\n", stderr)
    exit(2)
}
let wavPath = CommandLine.arguments[6]
let outURL = URL(fileURLWithPath: CommandLine.arguments[7])

try? FileManager.default.removeItem(at: outURL)

let writer: AVAssetWriter
do {
    writer = try AVAssetWriter(outputURL: outURL, fileType: .mp4)
} catch {
    fputs("AVAssetWriter init failed: \(error)\n", stderr)
    exit(1)
}
writer.shouldOptimizeForNetworkUse = true

let bitrate = max(2_500_000, outW * outH * 5)
let videoSettings: [String: Any] = [
    AVVideoCodecKey: AVVideoCodecType.h264,
    AVVideoWidthKey: outW,
    AVVideoHeightKey: outH,
    AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: bitrate,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
        AVVideoMaxKeyFrameIntervalKey: Int(fps)
    ]
]
let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
videoInput.expectsMediaDataInRealTime = false

let rawURL = framesDir.appendingPathComponent("frames.rgba")
let rawHandle = try? FileHandle(forReadingFrom: rawURL)
let useRawRGBA = (rawHandle != nil)

let pixelAttrs: [String: Any] = [
    kCVPixelBufferPixelFormatTypeKey as String: Int(useRawRGBA ? kCVPixelFormatType_32BGRA : kCVPixelFormatType_32ARGB),
    kCVPixelBufferWidthKey as String: outW,
    kCVPixelBufferHeightKey as String: outH,
    kCVPixelBufferCGImageCompatibilityKey as String: true,
    kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
]
let adaptor = AVAssetWriterInputPixelBufferAdaptor(
    assetWriterInput: videoInput,
    sourcePixelBufferAttributes: pixelAttrs
)
guard writer.canAdd(videoInput) else {
    fputs("Cannot add video input\n", stderr)
    exit(1)
}
writer.add(videoInput)

var audioReader: AVAssetReader?
var audioTrackOutput: AVAssetReaderTrackOutput?
var audioWriterInput: AVAssetWriterInput?

if !wavPath.isEmpty && FileManager.default.fileExists(atPath: wavPath) {
    let audioAsset = AVURLAsset(url: URL(fileURLWithPath: wavPath))
    let sem = DispatchSemaphore(value: 0)
    var tracks: [AVAssetTrack] = []
    audioAsset.loadTracks(withMediaType: .audio) { loaded, _ in
        tracks = loaded ?? []
        sem.signal()
    }
    sem.wait()
    if let track = tracks.first, let reader = try? AVAssetReader(asset: audioAsset) {
        let pcmSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsNonInterleaved: false
        ]
        let trackOut = AVAssetReaderTrackOutput(track: track, outputSettings: pcmSettings)
        if reader.canAdd(trackOut) {
            reader.add(trackOut)
            let aacSettings: [String: Any] = [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 48000,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 128_000
            ]
            let aInput = AVAssetWriterInput(mediaType: .audio, outputSettings: aacSettings)
            aInput.expectsMediaDataInRealTime = false
            if writer.canAdd(aInput) && reader.startReading() {
                writer.add(aInput)
                audioReader = reader
                audioTrackOutput = trackOut
                audioWriterInput = aInput
            }
        }
    }
}

guard writer.startWriting() else {
    fputs("startWriting failed: \(String(describing: writer.error))\n", stderr)
    exit(1)
}
writer.startSession(atSourceTime: .zero)

// Feed video and audio concurrently via requestMediaDataWhenReady so
// AVAssetWriter's multi-track interleaver never stalls on >1.5s clips.
let group = DispatchGroup()
let videoQueue = DispatchQueue(label: "com.projectepee.encode.video")
let audioQueue = DispatchQueue(label: "com.projectepee.encode.audio")
let colorSpace = CGColorSpaceCreateDeviceRGB()
var encodeFailed = false

group.enter()
var nextFrame = 0
var videoFinished = false
let rawFrameBytes = outW * outH * 4
let permuteMap: [UInt8] = [2, 1, 0, 3]
videoInput.requestMediaDataWhenReady(on: videoQueue) {
    if videoFinished { return }
    while videoInput.isReadyForMoreMediaData {
        if nextFrame >= frameCount {
            try? rawHandle?.close()
            videoFinished = true
            videoInput.markAsFinished()
            group.leave()
            return
        }
        guard let pool = adaptor.pixelBufferPool else {
            fputs("Missing pixelBufferPool at \(nextFrame)\n", stderr)
            encodeFailed = true
            videoFinished = true
            videoInput.markAsFinished()
            group.leave()
            return
        }
        var pbOut: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pbOut) == kCVReturnSuccess,
              let pb = pbOut else {
            fputs("PixelBuffer allocation failed at \(nextFrame)\n", stderr)
            encodeFailed = true
            videoFinished = true
            videoInput.markAsFinished()
            group.leave()
            return
        }
        if useRawRGBA, let fh = rawHandle {
            guard let frameData = try? fh.read(upToCount: rawFrameBytes),
                  frameData.count == rawFrameBytes else {
                fputs("Failed to read raw RGBA frame \(nextFrame)\n", stderr)
                encodeFailed = true
                videoFinished = true
                videoInput.markAsFinished()
                group.leave()
                return
            }
            CVPixelBufferLockBaseAddress(pb, [])
            if let dstBase = CVPixelBufferGetBaseAddress(pb) {
                frameData.withUnsafeBytes { rawBuf in
                    guard let srcPtr = rawBuf.baseAddress else { return }
                    var srcV = vImage_Buffer(
                        data: UnsafeMutableRawPointer(mutating: srcPtr),
                        height: vImagePixelCount(outH),
                        width: vImagePixelCount(outW),
                        rowBytes: outW * 4
                    )
                    var dstV = vImage_Buffer(
                        data: dstBase,
                        height: vImagePixelCount(outH),
                        width: vImagePixelCount(outW),
                        rowBytes: CVPixelBufferGetBytesPerRow(pb)
                    )
                    vImagePermuteChannels_ARGB8888(&srcV, &dstV, permuteMap, vImage_Flags(kvImageNoFlags))
                }
            }
            CVPixelBufferUnlockBaseAddress(pb, [])
        } else {
            let frameURL = framesDir.appendingPathComponent(String(format: "f_%04d.jpg", nextFrame))
            guard let src = CGImageSourceCreateWithURL(frameURL as CFURL, nil),
                  let cgImg = CGImageSourceCreateImageAtIndex(src, 0, nil) else {
                fputs("Failed to load frame \(nextFrame)\n", stderr)
                encodeFailed = true
                videoFinished = true
                videoInput.markAsFinished()
                group.leave()
                return
            }
            CVPixelBufferLockBaseAddress(pb, [])
            if let base = CVPixelBufferGetBaseAddress(pb),
               let ctx = CGContext(
                   data: base,
                   width: outW,
                   height: outH,
                   bitsPerComponent: 8,
                   bytesPerRow: CVPixelBufferGetBytesPerRow(pb),
                   space: colorSpace,
                   bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
               ) {
                ctx.interpolationQuality = .high
                ctx.draw(cgImg, in: CGRect(x: 0, y: 0, width: outW, height: outH))
            }
            CVPixelBufferUnlockBaseAddress(pb, [])
        }
        let pts = CMTime(value: CMTimeValue(nextFrame), timescale: fps)
        if !adaptor.append(pb, withPresentationTime: pts) {
            fputs("append failed at \(nextFrame): \(String(describing: writer.error))\n", stderr)
            encodeFailed = true
            videoFinished = true
            videoInput.markAsFinished()
            group.leave()
            return
        }
        nextFrame += 1
    }
}

if let aInput = audioWriterInput, let aOut = audioTrackOutput {
    let maxDuration = CMTime(value: CMTimeValue(frameCount), timescale: fps)
    group.enter()
    var audioFinished = false
    aInput.requestMediaDataWhenReady(on: audioQueue) {
        if audioFinished { return }
        while aInput.isReadyForMoreMediaData {
            guard let sample = aOut.copyNextSampleBuffer(),
                  CMSampleBufferGetPresentationTimeStamp(sample) < maxDuration else {
                audioFinished = true
                aInput.markAsFinished()
                audioReader?.cancelReading()
                group.leave()
                return
            }
            if !aInput.append(sample) {
                audioFinished = true
                aInput.markAsFinished()
                audioReader?.cancelReading()
                group.leave()
                return
            }
        }
    }
}

group.wait()

let finishSem = DispatchSemaphore(value: 0)
writer.finishWriting {
    finishSem.signal()
}
finishSem.wait()

if encodeFailed || writer.status != .completed {
    fputs("Writer failed: \(String(describing: writer.error))\n", stderr)
    exit(1)
}
