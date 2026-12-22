//
// MARK: - 파일 가이드
// 파일: App/AppRouter.swift
// 담당 영역: 앱 시작·라우팅·탭 구성
// 주요 책임: 이 파일의 View·상태·서비스 연결을 담당합니다.
// UI 수정: 이 파일의 body와 private computed view의 frame, padding, spacing, font, color를 확인하세요.
// 데이터 흐름: 상위 라우터/화면에서 상태를 받고 하위 컴포넌트에 전달합니다.
// 주의: 공통 컴포넌트·네트워크·저장소 변경은 여러 화면에 영향을 줄 수 있습니다.
//

import SwiftUI

@MainActor
@Observable
final class AppRouter {
    enum AppState {
        case authentication
        case onboarding
        case main
    }

    enum UserMode {
        case family
        case browse
    }

    enum FamilyState: Equatable {
        case loading
        case hasFamily
        case noFamily
        case unknown
    }

    var appState: AppState {
        didSet {
            #if DEBUG
            print(
                "[KIRI][Router] appState changed: "
                    + "\(Self.stateName(oldValue)) -> \(Self.stateName(appState))"
            )
            #endif
        }
    }
    var userMode: UserMode

    var pendingInvitation: FamilyInvitation?
    var familyName: String?
    var familyInviteCode: String?
    var nickname: String?
    var memberId: Int?
    var familyId: Int?
    var familyRole: String?
    var familyState: FamilyState = .unknown
    /// JWT `sub` used only to scope local tutorial completion.
    var tutorialIdentity: String?
    /// 세션 복원 중 약관 미동의가 확인된 경우 AuthFlowView가 표시할 약관 목록.
    var pendingTerms: [Term]?
    var pendingTermAgreements: [TermAgreement] = []
    var lastSessionError: String?
    private(set) var isLoggingOut = false
    private(set) var isDeletingAccount = false

    private let sessionStore: AppSessionStore
    private let tokenStore: AuthTokenStoring
    private var authenticationExpiredObserver: NSObjectProtocol?
    private var fcmTokenObserver: NSObjectProtocol?
    private var isRegisteringPushDevice = false

    var hasPendingInvitation: Bool {
        pendingInvitation != nil
    }

    var hasCompletedOnboarding: Bool {
        sessionStore.isOnboardingCompleted
    }

    init(
        sessionStore: AppSessionStore = AppSessionStore(),
        tokenStore: AuthTokenStoring = KeychainAuthTokenStore.shared
    ) {
        self.sessionStore = sessionStore
        self.tokenStore = tokenStore
        sessionStore.synchronizeServerEnvironment(host: APIConfig.baseURL.host)
        // Observer가 self를 캡처하기 전에 @Observable 저장 프로퍼티를 초기화합니다.
        self.appState = .authentication
        self.userMode = .browse
        authenticationExpiredObserver = NotificationCenter.default.addObserver(
            forName: .kiriAuthenticationExpired,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.handleAuthenticationExpired()
            }
        }
        fcmTokenObserver = NotificationCenter.default.addObserver(
            forName: .kiriFCMTokenDidRefresh,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                await self?.registerPushDeviceIfPossible()
            }
        }
        familyName = sessionStore.familyName
        familyInviteCode = sessionStore.familyInviteCode
        nickname = sessionStore.nickname
        memberId = sessionStore.memberId
        familyId = sessionStore.familyId
        familyRole = sessionStore.familyRole
        tutorialIdentity = Self.tokenSubject(using: tokenStore)

        #if DEBUG
        print(
            "[KIRI][Router] init: "
                + "authenticatedFlag=\(sessionStore.isAuthenticated), "
                + "tokenPresent=\(Self.storedSessionExists(using: tokenStore)), "
                + "onboardingCompleted=\(sessionStore.isOnboardingCompleted), "
                + "storedMode=\(sessionStore.userMode?.rawValue ?? "none")"
        )
        #endif

        // UserDefaults는 로그아웃·앱 삭제·이전 버전 데이터로 인해
        // 토큰과 불일치할 수 있으므로, 실제 Keychain 세션이 있을 때만
        // 인증 완료 상태를 신뢰한다.
        guard sessionStore.isAuthenticated,
              Self.storedSessionExists(using: tokenStore)
        else {
            sessionStore.clearSession()
            appState = .authentication
            userMode = .browse
            #if DEBUG
            print("[KIRI][Router] initial route: authentication")
            #endif
            return
        }

        if !sessionStore.isOnboardingCompleted {
            appState = .onboarding
            userMode = .browse
            #if DEBUG
            print("[KIRI][Router] initial route: onboarding")
            #endif
            return
        }

        switch sessionStore.userMode {
        case .family:
            userMode = .family

        case .browse:
            userMode = .browse

        case .none:
            userMode = .browse
        }

        appState = .main
        #if DEBUG
        print("[KIRI][Router] initial route: main")
        #endif
    }

    /// API 요청에서 refresh token까지 거절된 경우에만 호출됩니다.
    /// 서버 5xx나 네트워크 오류에는 이 경로를 사용하지 않습니다.
    private func handleAuthenticationExpired() {
        do { try tokenStore.clear() } catch {
            #if DEBUG
            print("[KIRI][Router] expired session token clear failed")
            #endif
        }
        sessionStore.clearSession()
        pendingTerms = nil
        pendingTermAgreements = []
        familyState = .unknown
        userMode = .browse
        appState = .authentication
    }

    #if DEBUG
    private static func stateName(_ state: AppState) -> String {
        switch state {
        case .authentication: return "authentication"
        case .onboarding: return "onboarding"
        case .main: return "main"
        }
    }
    #endif

    private static func storedSessionExists(
        using tokenStore: AuthTokenStoring
    ) -> Bool {
        do {
            guard let tokens = try tokenStore.read(),
                  !tokens.accessToken.trimmingCharacters(
                    in: .whitespacesAndNewlines
                  ).isEmpty
            else {
                return false
            }

            return true
        } catch {
            return false
        }
    }

    private static func tokenSubject(using tokenStore: AuthTokenStoring) -> String? {
        guard let token = try? tokenStore.read()?.accessToken else { return nil }
        let parts = token.split(separator: ".")
        guard parts.count == 3 else { return nil }
        var encoded = String(parts[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        encoded += String(repeating: "=", count: (4 - encoded.count % 4) % 4)
        guard let data = Data(base64Encoded: encoded),
              let object = try? JSONSerialization.jsonObject(with: data),
              let payload = object as? [String: Any],
              let subject = payload["sub"] as? String,
              !subject.isEmpty else { return nil }
        return subject
    }

    func receiveInvitation(
        code: String,
        familyName: String? = nil
    ) {
        pendingInvitation = FamilyInvitation(
            code: code,
            familyName: familyName
        )

        if sessionStore.isAuthenticated {
            appState = .onboarding
        } else {
            appState = .authentication
        }
    }

    func receiveInvitationToken(_ token: String) {
        let normalized = token.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return }
        pendingInvitation = FamilyInvitation(token: normalized)
        if sessionStore.isAuthenticated {
            appState = .onboarding
        } else {
            appState = .authentication
        }
    }

    func completeAuthentication(isNewUser: Bool = false) async {
        sessionStore.saveAuthenticationCompleted()
        tutorialIdentity = Self.tokenSubject(using: tokenStore)
        schedulePushDeviceRegistration()
        _ = try? await syncServerIdentity()
        pendingTerms = nil
        pendingTermAgreements = []

        // 로그인 응답의 신규 회원 여부는 서버가 확인한 가입 상태다.
        // 기존 회원을 로컬 온보딩 플래그의 유무만으로 신규 흐름에 보내면
        // 로그아웃 후 재로그인 때 닉네임 입력이 반복되므로, 기존 회원은
        // 저장된 모드가 없더라도 메인으로 복귀시킨 뒤 회원·가족 상태를 갱신한다.
        if isNewUser {
            appState = .onboarding
            return
        }

        if pendingInvitation != nil {
            appState = .onboarding
            return
        }

        switch sessionStore.userMode {
        case .family:
            userMode = .family
        case .browse, .none:
            userMode = .browse
        }
        appState = .main
        await refreshFamilyState()
    }

    func showAuthentication() {
        appState = .authentication
    }

    func showOnboarding() {
        appState = .onboarding
    }

    /// 온보딩 첫 단계에서 약관으로 돌아갈 때 서버의 최신 목록과 동의 상태를 다시 읽는다.
    func returnToTerms() async {
        let terms: [Term]
        do {
            terms = try await AuthService.shared.terms()
        } catch {
            #if DEBUG
            print("[KIRI][Router] returnToTerms failed: \(error.localizedDescription)")
            #endif
            // 네트워크/API 실패가 뒤로가기를 막지 않도록 빈 상태로 약관 화면을 연다.
            // 약관 화면의 재시도 버튼으로 최신 목록을 다시 요청할 수 있다.
            pendingTerms = []
            pendingTermAgreements = []
            appState = .authentication
            return
        }

        let agreements: [TermAgreement]
        do {
            agreements = try await AuthService.shared.agreementStatus().agreements
        } catch {
            #if DEBUG
            print("[KIRI][Router] agreement status unavailable: \(error.localizedDescription)")
            #endif
            agreements = []
        }

        pendingTerms = terms
        pendingTermAgreements = agreements
        appState = .authentication
    }

    func enterFamilyMode(familyName: String, inviteCode: String, familyId: Int? = nil) {
        let storedInviteCode = inviteCode.isEmpty ? (sessionStore.familyInviteCode ?? "") : inviteCode
        sessionStore.saveFamily(name: familyName, inviteCode: storedInviteCode, familyId: familyId)
        self.familyName = familyName
        self.familyInviteCode = storedInviteCode.isEmpty ? nil : storedInviteCode
        self.nickname = sessionStore.nickname
        self.familyId = sessionStore.familyId
        self.familyRole = sessionStore.familyRole
        familyState = .hasFamily
        sessionStore.saveOnboardingCompleted(
            userMode: .family
        )
        saveAccountSnapshot(hasFamily: true)

        pendingInvitation = nil
        userMode = .family
        appState = .main
    }

    func enterBrowseMode() {
        self.nickname = sessionStore.nickname
        sessionStore.saveOnboardingCompleted(
            userMode: .browse
        )
        saveAccountSnapshot(hasFamily: false)

        userMode = .browse
        appState = .main
    }

    func clearInvitation() {
        pendingInvitation = nil
    }

    func updateNickname(_ value: String) async -> String? {
        let nicknameToSave = String(value)
        #if DEBUG
        print("[KIRI][AppRouter] updateNickname inputLength=\(nicknameToSave.count)")
        #endif
        do {
            let result = try await AuthService.shared.updateNickname(nicknameToSave)
            sessionStore.saveNickname(result.nickname)
            nickname = result.nickname
            saveAccountSnapshot()
            return nil
        } catch let APIError.serverError(code, message) {
            switch code {
            case "MEMBER400_1":
                return message.isEmpty ? "닉네임에 사용할 수 없는 표현이 포함되어 있습니다." : message
            case "MEMBER409_1":
                return "이미 사용 중인 닉네임입니다."
            case "COMMON400_1":
                return message.isEmpty ? "닉네임 형식을 확인해 주세요." : message
            default:
                return "닉네임을 저장하지 못했어요. 다시 시도해 주세요."
            }
        } catch {
            return "닉네임을 저장하지 못했어요. 다시 시도해 주세요."
        }
    }

    func updateFamilyName(_ value: String) async -> String? {
        guard let familyId else { return "가족공간 정보를 확인할 수 없습니다." }
        let familyNameToSave = String(value)
        #if DEBUG
        print("[KIRI][AppRouter] updateFamilyName callback charLength=\(familyNameToSave.count) utf8Length=\(familyNameToSave.utf8.count)")
        #endif
        guard !familyNameToSave.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return "가족명을 입력해 주세요."
        }
        #if DEBUG
        print("[KIRI][AppRouter] updateFamilyName inputLength=\(familyNameToSave.count)")
        #endif
        do {
            let result = try await AuthService.shared.updateFamilyName(familyId: familyId, name: familyNameToSave)
            sessionStore.saveFamily(name: result.name, inviteCode: sessionStore.familyInviteCode ?? "", familyId: result.familyId)
            familyName = result.name
            self.familyId = result.familyId
            saveAccountSnapshot(hasFamily: true)
            return nil
        } catch let APIError.serverError(code, message) {
            if code == "FAMILY400_1" {
                return message.isEmpty ? "가족 이름에 사용할 수 없는 표현이 포함되어 있습니다." : message
            }
            return message.isEmpty ? "가족명을 저장하지 못했어요. 다시 시도해 주세요." : message
        } catch {
            return "가족명을 저장하지 못했어요. 다시 시도해 주세요."
        }
    }

    /// 스플래시 이후 저장된 세션을 서버에서 재검증한다.
    /// refresh token 재발급과 약관 상태 조회가 모두 성공한 경우에만 기존 화면을 복원한다.
    func restoreSession() async {
        #if DEBUG
        print("[KIRI][Router] restoreSession: started")
        #endif

        guard Self.storedSessionExists(using: tokenStore) else {
            sessionStore.clearSession()
            pendingTerms = nil
            appState = .authentication
            return
        }

        do {
            _ = try await AuthService.shared.reissue()
            sessionStore.saveAuthenticationCompleted()

            let agreementStatus = try await AuthService.shared.agreementStatus()
            if !agreementStatus.termsAgreed {
                pendingTerms = try await AuthService.shared.terms()
                pendingTermAgreements = agreementStatus.agreements
                appState = .authentication
                #if DEBUG
                print("[KIRI][Router] restoreSession: terms required")
                #endif
                return
            }

            pendingTerms = nil
            pendingTermAgreements = []
            schedulePushDeviceRegistration()
            // 재발급 응답에는 프로필·가족 온보딩 상태가 포함되지 않는다.
            // 로컬 완료 상태가 없더라도 기존 회원을 닉네임 온보딩으로
            // 되돌리지 않고 메인으로 복원한다. 서버 회원 상태 조회 API가
            // 추가되면 family/browse 및 미완료 단계만 그 응답으로 보완한다.
            appState = .main
            await refreshFamilyState()
            // A Universal Link can arrive while the splash/session restore is
            // still running. Keep the token captured by RootView and continue
            // into the invitation flow after the existing session is restored.
            if pendingInvitation != nil {
                appState = .onboarding
            }
            #if DEBUG
            print("[KIRI][Router] restoreSession: restored \(Self.stateName(appState))")
            #endif
        } catch let error as APIError {
            #if DEBUG
            print("[KIRI][Router] restoreSession: failed \(error.localizedDescription)")
            #endif
            lastSessionError = error.localizedDescription
            // 인증 만료(401)만 세션을 폐기한다. 서버 5xx/네트워크 오류에서는
            // refresh token을 보존해 재시도할 수 있게 한다.
            if case .unauthorized = error {
                do { try tokenStore.clear() } catch {
                    #if DEBUG
                    print("[KIRI][Router] restoreSession: token clear failed")
                    #endif
                }
                sessionStore.clearSession()
                pendingTerms = nil
                pendingTermAgreements = []
            }
            appState = .authentication
        } catch {
            lastSessionError = error.localizedDescription
            appState = .authentication
        }
    }

    /// Missing local family data is not evidence that the account has no
    /// family. Resolve membership from the authenticated server response first.
    func refreshFamilyState() async {
        familyState = .loading
        do {
            try await syncServerIdentity()
            guard let familyId else {
                familyState = .noFamily
                userMode = .browse
                saveAccountSnapshot(hasFamily: false)
                return
            }
            familyState = .hasFamily
            userMode = .family
            // Family info is presentation data; refresh it when the server has
            // confirmed the current family id rather than trusting a nickname
            // or stale local snapshot.
            if let info = try? await AuthService.shared.familyInfo(familyId: familyId) {
                familyName = info.familyName
                sessionStore.saveFamily(name: info.familyName, inviteCode: sessionStore.familyInviteCode ?? "", familyId: familyId)
            }
            saveAccountSnapshot(hasFamily: true)
        } catch let error as APIError {
            if case .serverError(let code, _) = error, code == "FAMILY404_1" {
                sessionStore.clearActiveFamilyState()
                familyName = nil
                familyInviteCode = nil
                familyId = nil
                userMode = .browse
                familyState = .noFamily
                saveAccountSnapshot(hasFamily: false)
            } else {
                familyState = .unknown
                lastSessionError = error.localizedDescription
            }
        } catch {
            familyState = .unknown
            lastSessionError = error.localizedDescription
            #if DEBUG
            print("[KIRI][Router] family state unavailable: \(error.localizedDescription)")
            #endif
        }
    }

    /// Resolves the current family's server-owned invitation without relying on
    /// the invite code cached at login/onboarding time.  Invite codes are
    /// intentionally not persisted as the source of truth because they may be
    /// absent after a fresh session restore or replaced by a reissue.
    func loadFamilyInviteCode() async throws -> String {
        var resolvedFamilyId = familyId
        if resolvedFamilyId == nil {
            let result = try await AuthService.shared.familyIdForCurrentMember()
            resolvedFamilyId = result.familyId
            familyId = result.familyId
        }
        guard let resolvedFamilyId else {
            throw AuthServiceError.missingStoredSession
        }

        let invite = try await AuthService.shared.familyInvite(familyId: resolvedFamilyId)
        familyInviteCode = invite.inviteCode
        sessionStore.saveFamily(
            name: familyName ?? sessionStore.familyName ?? "",
            inviteCode: invite.inviteCode,
            familyId: resolvedFamilyId
        )
        saveAccountSnapshot(hasFamily: true)
        return invite.inviteCode
    }

    private func restoreAccountSnapshot() {
        guard let identity = tutorialIdentity,
              let snapshot = sessionStore.accountSnapshot(for: identity)
        else { return }

        sessionStore.applyAccountSnapshot(snapshot)
        familyName = sessionStore.familyName
        familyInviteCode = sessionStore.familyInviteCode
        nickname = sessionStore.nickname
        memberId = sessionStore.memberId
        familyId = sessionStore.familyId
        familyRole = sessionStore.familyRole
        if snapshot.userMode == .family {
            userMode = .family
        } else if snapshot.userMode == .browse {
            userMode = .browse
        }
    }

    private func restoreProfileSnapshotOnly() {
        guard let identity = tutorialIdentity,
              let snapshot = sessionStore.accountSnapshot(for: identity)
        else { return }
        if let nickname = snapshot.nickname {
            sessionStore.saveNickname(nickname)
            self.nickname = nickname
        }
        if let familyRole = snapshot.familyRole {
            sessionStore.saveFamilyRole(familyRole)
            self.familyRole = familyRole
        }
    }

    private func saveAccountSnapshot(hasFamily: Bool? = nil) {
        guard let identity = tutorialIdentity else { return }
        let snapshot = AppSessionStore.AccountSnapshot(
            identity: identity,
            nickname: sessionStore.nickname,
            memberId: sessionStore.memberId,
            familyRole: sessionStore.familyRole,
            familyId: sessionStore.familyId,
            familyName: sessionStore.familyName,
            familyInviteCode: sessionStore.familyInviteCode,
            userMode: sessionStore.userMode,
            hasFamily: hasFamily
        )
        sessionStore.saveAccountSnapshot(snapshot)
    }

    /// Refreshes server-owned identity values after login and on session restore.
    /// A missing family is represented by FAMILY404_1; transport and other
    /// server failures remain unknown rather than being treated as no-family.
    @discardableResult
    private func syncServerIdentity() async throws -> MemberMyInfoResult {
        let info = try await AuthService.shared.myInfo()
        sessionStore.saveMemberId(info.memberId)
        memberId = info.memberId
        sessionStore.saveNickname(info.nickname)
        nickname = info.nickname
        if let role = info.familyRole {
            sessionStore.saveFamilyRole(role)
            familyRole = role
        }
        do {
            let family = try await AuthService.shared.familyIdForCurrentMember()
            familyId = family.familyId
            sessionStore.saveFamily(name: info.familyName ?? sessionStore.familyName ?? "", inviteCode: sessionStore.familyInviteCode ?? "", familyId: family.familyId)
            familyName = info.familyName ?? sessionStore.familyName
        } catch let error as APIError {
            if case .serverError(let code, _) = error, code == "FAMILY404_1" {
                sessionStore.clearActiveFamilyState()
                familyId = nil
                familyName = nil
                familyInviteCode = nil
            } else {
                throw error
            }
        }
        saveAccountSnapshot(hasFamily: familyId != nil)
        return info
    }

    func logout() async {
        guard !isLoggingOut else { return }
        isLoggingOut = true
        var serverLogoutFailed = false
        let deviceUnregisterFailed = await unregisterPushDeviceIfPossible()
        if Self.storedSessionExists(using: tokenStore) {
            do {
                try await AuthService.shared.logout()
            } catch {
                serverLogoutFailed = true
                #if DEBUG
                print("[KIRI][Router] logout: server request failed \(error.localizedDescription)")
                #endif
            }
        }
        do {
            try tokenStore.clear()
        } catch {
            #if DEBUG
            print("[KIRI][Router] logout: local token clear failed")
            #endif
            isLoggingOut = false
            lastSessionError = "기기에서 로그인 정보를 삭제하지 못했습니다."
            return
        }
        sessionStore.clearSession()
        tutorialIdentity = nil

        pendingInvitation = nil
        userMode = .browse
        pendingTerms = nil
        pendingTermAgreements = []
        if deviceUnregisterFailed {
            lastSessionError = "로그아웃은 완료했지만 푸시 기기 정보를 삭제하지 못했어요."
        } else {
            lastSessionError = serverLogoutFailed
                ? "서버 로그아웃에 실패했지만 이 기기에서는 로그아웃했습니다."
                : nil
        }
        appState = .authentication
        isLoggingOut = false
    }

    /// Deletes the server account first. Local credentials and the account
    /// snapshot are removed only after the server confirms success.
    func deleteAccount() async -> String? {
        guard !isDeletingAccount else { return "탈퇴 요청이 진행 중입니다." }
        isDeletingAccount = true
        defer { isDeletingAccount = false }

        do {
            _ = await unregisterPushDeviceIfPossible()
            try await AuthService.shared.deleteAccount()
            finishAccountDeletion()
            return nil
        } catch let APIError.serverError(code, _) where code == "MEMBER409_2" {
            // 이미 탈퇴 처리된 회원은 서버에 재요청하지 않고 남아 있는
            // 로컬 세션만 정리해 로그인 화면으로 보냅니다.
            finishAccountDeletion()
            return nil
        } catch {
            lastSessionError = error.localizedDescription
            return error.localizedDescription
        }
    }

    /// 서버 탈퇴가 끝난 뒤 로컬 상태를 정리합니다. Keychain 삭제가 일시적으로
    /// 실패해도 UserDefaults의 인증 플래그와 화면 상태는 반드시 제거해, 탈퇴
    /// 요청을 다시 보내지 않고 로그인 화면으로 복귀하게 합니다.
    private func finishAccountDeletion() {
        let identity = tutorialIdentity
        var tokenCleared = false
        for _ in 0..<2 where !tokenCleared {
            do {
                try tokenStore.clear()
                tokenCleared = !Self.storedSessionExists(using: tokenStore)
            } catch {
                #if DEBUG
                print("[KIRI][Router] account deletion: local token clear retry")
                #endif
            }
        }
        if !tokenCleared {
            #if DEBUG
            print("[KIRI][Router] account deletion: local token clear pending")
            #endif
        }

        if let identity {
            sessionStore.removeAccountSnapshot(for: identity)
            UserDefaults.standard.removeObject(forKey: "kiri_home_tutorial_completed.\(identity)")
        }
        sessionStore.clearSession()
        tutorialIdentity = nil
        pendingInvitation = nil
        pendingTerms = nil
        pendingTermAgreements = []
        userMode = .browse
        familyState = .unknown
        lastSessionError = nil
        appState = .authentication
    }

    private func schedulePushDeviceRegistration() {
        Task { @MainActor in
            await registerPushDeviceIfPossible()
        }
    }

    private func registerPushDeviceIfPossible() async {
        guard !isLoggingOut,
              !isDeletingAccount,
              !isRegisteringPushDevice,
              Self.storedSessionExists(using: tokenStore),
              let fcmToken = PushDeviceRegistrationStore.fcmToken
        else { return }
        isRegisteringPushDevice = true
        defer { isRegisteringPushDevice = false }
        var tokenToRegister: String? = fcmToken
        while let token = tokenToRegister {
            do {
                try await AuthService.shared.registerDevice(
                    fcmToken: token,
                    deviceIdentifier: PushDeviceRegistrationStore.deviceIdentifier
                )
                #if DEBUG
                print("[KIRI][Push] authenticated device registration succeeded")
                #endif
            } catch {
                #if DEBUG
                print("[KIRI][Push] authenticated device registration failed: \(error.localizedDescription)")
                #endif
                if PushDeviceRegistrationStore.fcmToken == token { break }
            }
            let latestToken = PushDeviceRegistrationStore.fcmToken
            guard latestToken != token else { break }
            tokenToRegister = latestToken
        }
    }

    /// Returns true when an existing device registration could not be removed.
    private func unregisterPushDeviceIfPossible() async -> Bool {
        while isRegisteringPushDevice {
            try? await Task.sleep(for: .milliseconds(25))
        }
        guard Self.storedSessionExists(using: tokenStore) else { return false }
        do {
            try await AuthService.shared.deleteDevice(
                deviceIdentifier: PushDeviceRegistrationStore.deviceIdentifier
            )
            return false
        } catch let APIError.serverError(code, _) where code == "MEMBER_DEVICE404_1" {
            return false
        } catch {
            #if DEBUG
            print("[KIRI][Push] device unregister failed: \(error.localizedDescription)")
            #endif
            return true
        }
    }
}
