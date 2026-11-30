// Encodes the App Store preview from the frames Godot wrote, on a Mac, which has no ffmpeg: what app_store_mp4 in
// make_trailer.py does on Windows, and the same file out of it.
//
// The game renders 1920x888, four screen pixels to the game pixel, because App Store Connect takes 1920x886 and 886 is
// not a whole number of game pixels. The spare row at the top and the one at the bottom are cropped away here, so the
// art is never resized by a fraction. Out comes H.264 at 11 Mbps with AAC stereo, inside Apple's 10 to 12 Mbps, its 30
// frames a second, and its 15 to 30 seconds.
//
//   swiftc -O -o app_store_encode tools/trailer/app_store_encode.swift
//   ./app_store_encode marketing/recordings/videos/app_store_preview/app_store_preview.png
//
// The crop is taken from the middle unless --top=N says how many rows to drop from the top instead, which a game that
// renders the whole 1920x1080 needs when its interface would be cut in half by a crop from both edges.
//
// The frames are <stem>00000001.png beside <stem>.wav; the finished video is written to <stem>.mp4.
import AVFoundation
import CoreGraphics
import Foundation
import ImageIO

let WIDTH = 1920, HEIGHT = 886, FPS: Int32 = 30, BITRATE = 11_000_000

func die(_ message: String) -> Never {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    exit(1)
}

var arguments = Array(CommandLine.arguments.dropFirst())
var fromTop: Int? = nil
if let flag = arguments.first(where: { $0.hasPrefix("--top=") }) {
    fromTop = Int(flag.dropFirst(6))
    if fromTop == nil { die("--top= needs a number of rows") }
    arguments.removeAll { $0 == flag }
}
guard let first = arguments.first else { die("usage: app_store_encode <frames.png> [out.mp4] [--top=N]") }
let pattern = URL(fileURLWithPath: first)
let folder = pattern.deletingLastPathComponent()
let stem = pattern.deletingPathExtension().lastPathComponent
let output = arguments.count > 1 ? URL(fileURLWithPath: arguments[1]) : folder.appendingPathComponent(stem + ".mp4")
let wav = folder.appendingPathComponent(stem + ".wav")

let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
let frames = names.filter { $0.hasPrefix(stem) && $0.hasSuffix(".png") && $0 != stem + ".png" }
    .sorted().map { folder.appendingPathComponent($0) }
guard !frames.isEmpty else { die("no frames named \(stem)*.png in \(folder.path)") }
let seconds = Double(frames.count) / Double(FPS)
print("\(frames.count) frames, \(String(format: "%.2f", seconds))s")
if seconds < 15 || seconds > 30 {
    print("warning: App Store Connect takes 15 to 30 seconds, and this is \(String(format: "%.2f", seconds))")
}

try? FileManager.default.removeItem(at: output)
guard let writer = try? AVAssetWriter(outputURL: output, fileType: .mp4) else { die("could not write \(output.path)") }
writer.shouldOptimizeForNetworkUse = true

let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264,
    AVVideoWidthKey: WIDTH,
    AVVideoHeightKey: HEIGHT,
    AVVideoCompressionPropertiesKey: [
        AVVideoAverageBitRateKey: BITRATE,
        AVVideoProfileLevelKey: AVVideoProfileLevelH264High40,
        AVVideoExpectedSourceFrameRateKey: FPS,
        AVVideoMaxKeyFrameIntervalKey: 60,
        AVVideoAllowFrameReorderingKey: true,
    ],
])
video.expectsMediaDataInRealTime = false
let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
    kCVPixelBufferWidthKey as String: WIDTH,
    kCVPixelBufferHeightKey as String: HEIGHT,
])
guard writer.canAdd(video) else { die("cannot add the picture") }
writer.add(video)

// The sound Godot wrote beside the frames, re-encoded as the AAC stereo App Store Connect asks for, at the rate it
// already has; Apple takes 44.1 or 48 kHz, which are the only rates Godot mixes at.
var audio: AVAssetWriterInput?
var reader: AVAssetReader?
var track: AVAssetReaderTrackOutput?
if FileManager.default.fileExists(atPath: wav.path) {
    let asset = AVURLAsset(url: wav)
    let semaphore = DispatchSemaphore(value: 0)
    var tracks: [AVAssetTrack] = []
    asset.loadTracks(withMediaType: .audio) { found, _ in tracks = found ?? []; semaphore.signal() }
    semaphore.wait()
    if let source = tracks.first {
        var rate = 48000.0
        var channels = 2
        if let description = source.formatDescriptions.first {
            let format = description as! CMAudioFormatDescription
            if let basic = CMAudioFormatDescriptionGetStreamBasicDescription(format)?.pointee {
                rate = basic.mSampleRate
                channels = Int(basic.mChannelsPerFrame)
            }
        }
        if rate != 44100 && rate != 48000 { print("warning: the sound is \(rate) Hz; Apple takes 44100 or 48000") }
        let input = AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: rate,
            AVNumberOfChannelsKey: channels,
            AVEncoderBitRateKey: 256_000,
        ])
        input.expectsMediaDataInRealTime = false
        if writer.canAdd(input) {
            writer.add(input)
            audio = input
            let made = try? AVAssetReader(asset: asset)
            let output = AVAssetReaderTrackOutput(track: source, outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ])
            if let made, made.canAdd(output) { made.add(output); reader = made; track = output }
        }
    }
} else {
    print("no \(wav.lastPathComponent), so the preview is silent")
}

guard writer.startWriting() else { die("could not start writing: \(writer.error?.localizedDescription ?? "?")") }
writer.startSession(atSourceTime: .zero)
reader?.startReading()

let group = DispatchGroup()
group.enter()
video.requestMediaDataWhenReady(on: DispatchQueue(label: "picture")) {
    struct Counter { static var index = 0 }
    while video.isReadyForMoreMediaData {
        if Counter.index >= frames.count { video.markAsFinished(); group.leave(); return }
        let url = frames[Counter.index] as CFURL
        guard let source = CGImageSourceCreateWithURL(url, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            die("could not read \(frames[Counter.index].lastPathComponent)")
        }
        guard let pool = adaptor.pixelBufferPool else { die("no pixel buffers") }
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &buffer)
        guard let buffer else { die("no pixel buffer") }
        CVPixelBufferLockBaseAddress(buffer, [])
        let space = CGColorSpaceCreateDeviceRGB()
        let bitmap = CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        if let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: WIDTH, height: HEIGHT,
                                   bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                                   space: space, bitmapInfo: bitmap) {
            context.interpolationQuality = .none
            // The frame is taller than Apple's 1920x886, so rows are dropped: from both edges by default, or all
            // from the top where --top says so.
            // The rect is placed by its bottom edge, so a count of rows to drop from the top becomes what is left
            // below the crop.
            let spare = image.height - HEIGHT
            let off = fromTop.map { spare - $0 } ?? spare / 2
            context.draw(image, in: CGRect(x: 0, y: -off, width: image.width, height: image.height))
        }
        CVPixelBufferUnlockBaseAddress(buffer, [])
        let when = CMTime(value: Int64(Counter.index), timescale: FPS)
        if !adaptor.append(buffer, withPresentationTime: when) {
            die("could not append frame \(Counter.index): \(writer.error?.localizedDescription ?? "?")")
        }
        Counter.index += 1
    }
}

if let audio, let track {
    group.enter()
    audio.requestMediaDataWhenReady(on: DispatchQueue(label: "sound")) {
        while audio.isReadyForMoreMediaData {
            guard let sample = track.copyNextSampleBuffer() else { audio.markAsFinished(); group.leave(); return }
            if !audio.append(sample) { audio.markAsFinished(); group.leave(); return }
        }
    }
}

group.wait()
let finished = DispatchSemaphore(value: 0)
writer.finishWriting { finished.signal() }
finished.wait()
if writer.status != .completed { die("writing failed: \(writer.error?.localizedDescription ?? "?")") }
let size = (try? FileManager.default.attributesOfItem(atPath: output.path)[.size] as? Int) ?? 0
print("ready: \(output.path) (\(String(format: "%.1f", Double(size ?? 0) / 1e6)) MB)")
