//
// MARK: - 파일 가이드
// 파일: Features/Record/ActivityReviewStore.swift
// 담당 영역: 기능별 SwiftUI 화면과 상태
// 주요 책임: 이 파일의 View·상태·서비스 연결을 담당합니다.
// UI 수정: 이 파일의 body와 private computed view의 frame, padding, spacing, font, color를 확인하세요.
// 데이터 흐름: 상위 라우터/화면에서 상태를 받고 하위 컴포넌트에 전달합니다.
// 주의: 공통 컴포넌트·네트워크·저장소 변경은 여러 화면에 영향을 줄 수 있습니다.
//

import Foundation
import UIKit

@Observable
final class ActivityReviewStore {
    private(set) var reviews: [String: ActivityReviewWriteView.Draft] = [:]

    private let storageKey = "kiri.activityReviews.v1"
    private var imageDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("KIRI/ReviewDraftImages", isDirectory: true)
    }
    private var hasLoaded = false

    init() {
        // RecordView 값은 상위 탭의 body가 다시 계산될 때마다 새로 만들어질 수 있습니다.
        // 초기화 중 파일 접근이나 이미지 디코딩을 하지 않고, 보관된 State 인스턴스가
        // 처음 화면에 나타날 때 loadIfNeeded()를 통해 한 번만 읽습니다.
    }

    func save(
        _ draft: ActivityReviewWriteView.Draft,
        for key: String
    ) {
        reviews[key] = draft
        persist()
    }

    func remove(for key: String) {
        reviews.removeValue(forKey: key)
        persist()
    }

    private struct PersistedReview: Codable {
        let rating: Int
        let comment: String
        let wantsToRepeat: Bool
        let imageFileNames: [String]?
        // 이전 버전 마이그레이션 전용. 새 저장값에는 포함하지 않습니다.
        let imageData: [Data]?

        enum CodingKeys: String, CodingKey {
            case rating, comment, wantsToRepeat, imageFileNames, imageData
        }

        init(rating: Int, comment: String, wantsToRepeat: Bool, imageFileNames: [String]) {
            self.rating = rating
            self.comment = comment
            self.wantsToRepeat = wantsToRepeat
            self.imageFileNames = imageFileNames
            self.imageData = nil
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            rating = try c.decode(Int.self, forKey: .rating)
            comment = try c.decode(String.self, forKey: .comment)
            wantsToRepeat = try c.decode(Bool.self, forKey: .wantsToRepeat)
            imageFileNames = try c.decodeIfPresent([String].self, forKey: .imageFileNames)
            imageData = try c.decodeIfPresent([Data].self, forKey: .imageData)
        }
    }

    private func persist() {
        try? FileManager.default.createDirectory(at: imageDirectory, withIntermediateDirectories: true)
        let payload = reviews.reduce(into: [String: PersistedReview]()) { result, entry in
            let imageFileNames: [String] = entry.value.images.enumerated().compactMap { pair in
                let index = pair.offset
                let image = pair.element
                guard let data = image.jpegData(compressionQuality: 0.85) else { return nil }
                let fileName = "\(safeFilePrefix(entry.key))-\(index).jpg"
                do {
                    try data.write(to: imageDirectory.appendingPathComponent(fileName), options: .atomic)
                    return fileName
                } catch {
                    return nil
                }
            }
            result[entry.key] = PersistedReview(
                rating: entry.value.rating,
                comment: entry.value.comment,
                wantsToRepeat: entry.value.wantsToRepeat,
                imageFileNames: imageFileNames
            )
        }

        guard let data = try? JSONEncoder().encode(payload) else { return }
        UserDefaults.standard.set(data, forKey: storageKey)
    }

    func loadIfNeeded() {
        guard !hasLoaded else { return }
        hasLoaded = true

        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let payload = try? JSONDecoder().decode(
                [String: PersistedReview].self,
                from: data
              ) else {
            return
        }

        var requiresLegacyMigration = false
        reviews = payload.reduce(into: [:]) { result, entry in
            let imageURLs = entry.value.imageFileNames?.map { imageDirectory.appendingPathComponent($0) } ?? []
            var images = imageURLs.compactMap { UIImage(contentsOfFile: $0.path) }
            if images.isEmpty, let legacyImageData = entry.value.imageData {
                images = legacyImageData.compactMap(UIImage.init(data:))
                requiresLegacyMigration = requiresLegacyMigration || !images.isEmpty
            }
            guard !images.isEmpty else { return }
            result[entry.key] = ActivityReviewWriteView.Draft(
                rating: entry.value.rating,
                images: images,
                comment: entry.value.comment,
                wantsToRepeat: entry.value.wantsToRepeat
            )
        }
        // 이전 버전의 이미지 바이트가 실제로 발견된 경우에만 한 번 파일 형식으로 이전합니다.
        if requiresLegacyMigration { persist() }
    }

    private func safeFilePrefix(_ key: String) -> String {
        let allowed = key.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }
        return String(String.UnicodeScalarView(allowed)).prefix(40).description
    }
}
