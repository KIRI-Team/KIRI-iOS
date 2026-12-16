//
// MARK: - 파일 가이드
// 파일: Core/Components/KIRIContentImage.swift
// 담당 영역: 공통 컴포넌트·디자인 시스템·네트워크·저장소
// 주요 책임: 이 파일의 View·상태·서비스 연결을 담당합니다.
// UI 수정: 이 파일의 body와 private computed view의 frame, padding, spacing, font, color를 확인하세요.
// 데이터 흐름: 상위 라우터/화면에서 상태를 받고 하위 컴포넌트에 전달합니다.
// 주의: 공통 컴포넌트·네트워크·저장소 변경은 여러 화면에 영향을 줄 수 있습니다.
//

import SwiftUI
import UIKit
import ImageIO
import UniformTypeIdentifiers

private actor KIRIImagePipeline {
    static let shared = KIRIImagePipeline()

    private struct CacheKey: Hashable {
        let url: URL
        let maxPixelSize: Int
    }

    private var cache: [CacheKey: Data] = [:]
    private var inFlight: [CacheKey: Task<Data?, Never>] = [:]

    private var diskCacheDirectory: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        let directory = base.appendingPathComponent("KIRIImages", isDirectory: true)
        if !FileManager.default.fileExists(atPath: directory.path) {
            try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        return directory
    }

    private func diskURL(for url: URL, maxPixelSize: Int) -> URL {
        // URL-safe, deterministic key that survives relaunches without logging the URL.
        let encoded = Data(url.absoluteString.utf8)
            .base64EncodedString()
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "=", with: "")
        let sizeSuffix = "_\(maxPixelSize)"
        let key = encoded.count > 200
            ? String(encoded.prefix(180)) + String(encoded.suffix(20))
            : encoded
        return diskCacheDirectory.appendingPathComponent(key + sizeSuffix)
    }

    func data(for url: URL, maxPixelSize: Int) async -> Data? {
        let key = CacheKey(url: url, maxPixelSize: maxPixelSize)
        let startedAt = Date()
        if let cached = cache[key] {
            #if DEBUG
            print("[KIRI][ImagePerf] cache hit elapsedMs=\(Int(Date().timeIntervalSince(startedAt) * 1000))")
            #endif
            return cached
        }
        if let task = inFlight[key] { return await task.value }

        if let persisted = try? Data(contentsOf: diskURL(for: url, maxPixelSize: maxPixelSize)) {
            cache[key] = persisted
            #if DEBUG
            print("[KIRI][ImagePerf] disk cache hit")
            #endif
            return persisted
        }

        let task: Task<Data?, Never> = Task.detached(priority: .userInitiated) {
            let request = URLRequest(url: url, cachePolicy: .returnCacheDataElseLoad)
            guard let (raw, urlResponse) = try? await URLSession.shared.data(for: request) else { return nil }
            #if DEBUG
            if let http = urlResponse as? HTTPURLResponse {
                print("[KIRI][ImagePerf] network status=\(http.statusCode)")
            }
            #endif
            return Self.downsample(raw, maxPixelSize: maxPixelSize)
        }
        inFlight[key] = task
        let result = await task.value
        inFlight[key] = nil
        if let result {
            cache[key] = result
            try? result.write(to: diskURL(for: url, maxPixelSize: maxPixelSize), options: Data.WritingOptions.atomic)
        }
        #if DEBUG
        print("[KIRI][ImagePerf] fetch complete elapsedMs=\(Int(Date().timeIntervalSince(startedAt) * 1000)) success=\(result != nil)")
        #endif
        return result
    }

    func prefetch(urls: [URL], maxPixelSize: Int) async {
        await withTaskGroup(of: Void.self) { group in
            for url in urls {
                group.addTask { _ = await self.data(for: url, maxPixelSize: maxPixelSize) }
            }
        }
    }

    private static func downsample(_ data: Data, maxPixelSize: Int) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return data }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            kCGImageSourceCreateThumbnailWithTransform: true
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return data
        }
        let output = NSMutableData()
        let type = CGImageSourceGetType(source) ?? UTType.jpeg.identifier as CFString
        guard let destination = CGImageDestinationCreateWithData(output, type, 1, nil) else { return data }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return data }
        return output as Data
    }
}

enum KIRIImagePrefetcher {
    static func prefetch(_ urls: [URL], maxPixelSize: Int = 1200) async {
        await KIRIImagePipeline.shared.prefetch(urls: urls, maxPixelSize: maxPixelSize)
    }
}

/// API 이미지가 있으면 우선 표시하고, 없거나 실패하면 콘텐츠별 목 에셋을 사용한다.
struct KIRIContentImage<Placeholder: View>: View {
    let imageURL: URL?
    let mockAssetName: String?
    let contentMode: ContentMode
    let maxPixelSize: Int
    let placeholder: () -> Placeholder
    @State private var imageData: Data?
    @State private var decodedImage: UIImage?

    init(imageURL: URL? = nil, mockAssetName: String? = nil,
         contentMode: ContentMode = .fill, maxPixelSize: Int = 1200,
         @ViewBuilder placeholder: @escaping () -> Placeholder) {
        self.imageURL = imageURL
        self.mockAssetName = mockAssetName
        self.contentMode = contentMode
        self.maxPixelSize = maxPixelSize
        self.placeholder = placeholder
    }

    var body: some View {
        Group {
            if let decodedImage {
                Image(uiImage: decodedImage)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                fallback
            }
        }
        .task(id: "\(imageURL?.absoluteString ?? ""):\(maxPixelSize)") {
            imageData = nil
            decodedImage = nil
            guard let imageURL else { return }
            let startedAt = Date()
            guard let data = await KIRIImagePipeline.shared.data(for: imageURL, maxPixelSize: maxPixelSize) else { return }
            imageData = data
            // UIImage(data:) can synchronously prepare compressed image data for
            // display. Do that away from SwiftUI's main actor so visible mission
            // cards don't stall taps and scrolling while images arrive.
            let image = await Task.detached(priority: .userInitiated) {
                UIImage(data: data)?.preparingForDisplay()
            }.value
            guard !Task.isCancelled else { return }
            decodedImage = image
            #if DEBUG
            print("[KIRI][ImagePerf] image ready elapsedMs=\(Int(Date().timeIntervalSince(startedAt) * 1000)) success=\(image != nil)")
            #endif
        }
    }

    @ViewBuilder
    private var fallback: some View {
        if let mockAssetName {
            Image(mockAssetName).resizable().aspectRatio(contentMode: contentMode)
        } else {
            placeholder()
        }
    }
}
