//
// MARK: - 파일 가이드
// 파일: Features/MyPage/MyPageSupportViews.swift
// 담당 영역: 기능별 SwiftUI 화면과 상태
// 주요 책임: 이 파일의 View·상태·서비스 연결을 담당합니다.
// UI 수정: 이 파일의 body와 private computed view의 frame, padding, spacing, font, color를 확인하세요.
// 데이터 흐름: 상위 라우터/화면에서 상태를 받고 하위 컴포넌트에 전달합니다.
// 주의: 공통 컴포넌트·네트워크·저장소 변경은 여러 화면에 영향을 줄 수 있습니다.
//

import SwiftUI
import UIKit
import UserNotifications
import CoreLocation
import MapKit
import WebKit
import PhotosUI

struct ThemeSettingsView: View {
    @AppStorage("kiri.theme.preference") private var themeRawValue = KIRIThemePreference.system.rawValue

    private var selection: KIRIThemePreference {
        KIRIThemePreference(rawValue: themeRawValue) ?? .system
    }

    var body: some View {
        ZStack(alignment: .top) {
            KIRIColor.Background.base.ignoresSafeArea()
            MyPageAppBar(title: "화면 테마") {
                VStack(spacing: 0) {
                    ForEach(KIRIThemePreference.allCases) { preference in
                        Button {
                            themeRawValue = preference.rawValue
                        } label: {
                            MyPageSettingsRow(
                                title: preference.title,
                                leadingSymbol: preference.symbol
                            ) {
                                if selection == preference {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(KIRIColor.Icon.accent)
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .background(KIRIColor.Background.secondary)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .padding(.horizontal, 18)
                .padding(.top, 31)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }
}

/// Shared 56pt settings row used by the My Page menu and its detail screens.
struct MyPageSettingsRow<Trailing: View>: View {
    let title: String
    var leadingSymbol: String?
    let trailing: () -> Trailing

    init(
        title: String,
        leadingSymbol: String? = nil,
        @ViewBuilder trailing: @escaping () -> Trailing
    ) {
        self.title = title
        self.leadingSymbol = leadingSymbol
        self.trailing = trailing
    }

    var body: some View {
        HStack(spacing: 12) {
            if let leadingSymbol {
                Image(systemName: leadingSymbol)
                    .font(.system(size: 20, weight: .regular))
                    .frame(width: 24, height: 24)
                    .foregroundStyle(KIRIColor.Icon.primary)
                    .accessibilityHidden(true)
            }
            Text(title)
                .font(KIRITypography.bodyMedium)
                .foregroundStyle(KIRIColor.Text.primary)
            Spacer(minLength: 0)
            trailing()
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .contentShape(Rectangle())
    }
}

private struct MyPageAppBar<Content: View>: View {
    let title: String
    let content: () -> Content
    @Environment(\.dismiss) private var dismiss
    @Environment(\.kiriTabBarVisibility) private var tabBarVisibility
    @Environment(\.kiriTabBarSubscreenCount) private var tabBarSubscreenCount
    @State private var didRegisterSubscreen = false

    init(title: String, @ViewBuilder content: @escaping () -> Content) {
        self.title = title
        self.content = content
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                KIRIBackButton { dismiss() }
                Spacer()
                Text(title).font(KIRITypography.headingSmall).foregroundStyle(KIRIColor.Text.strong)
                Spacer()
                Color.clear.frame(width: 52, height: 52)
            }
            content()
        }
        .onAppear {
            tabBarVisibility.wrappedValue = false
            if !didRegisterSubscreen {
                tabBarSubscreenCount.wrappedValue += 1
                didRegisterSubscreen = true
            }
        }
        .onDisappear {
            if didRegisterSubscreen {
                tabBarSubscreenCount.wrappedValue = max(0, tabBarSubscreenCount.wrappedValue - 1)
                didRegisterSubscreen = false
            }
            tabBarVisibility.wrappedValue = tabBarSubscreenCount.wrappedValue == 0
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Figma 9901:25866의 KIRI/Icon/Navigation/Back 원본을 메뉴 방향으로 표시합니다.
/// SVG는 24×24 캔버스 안에 8×16 path를 포함하므로, 이미지 프레임도 24pt로
/// 유지해야 실제 화살표가 축소되지 않습니다. 행의 터치·정렬 영역은 36pt입니다.
struct MyPageChevron: View {
    var body: some View {
        Image("figma_navigation_back")
            .resizable()
            .scaledToFit()
            .frame(width: 24, height: 24)
            .rotationEffect(.degrees(180))
            .frame(width: 36, height: 36)
            .accessibilityHidden(true)
    }
}

private struct MyPageRows: View {
    let rows: [(String, String)]
    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack {
                    Text(row.0).font(KIRITypography.bodyMedium).foregroundStyle(KIRIColor.Text.primary)
                    Spacer()
                    if !row.1.isEmpty { Text(row.1).font(KIRITypography.bodySmall).foregroundStyle(KIRIColor.Text.secondary) }
                    MyPageChevron()
                }.padding(.horizontal, 16).frame(height: 56)
            }
        }.background(KIRIColor.Background.secondary)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

struct AccountInfoView: View {
    let onLogout: () -> Void
    let onDeleteAccount: () async -> String?
    @State private var isLogoutAlertPresented = false

    var body: some View {
        ZStack { KIRIColor.Background.base.ignoresSafeArea()
            MyPageAppBar(title: "계정 정보") {
                ScrollView {
                    VStack(spacing: 36) {
                        VStack(spacing: 0) {
                            NavigationLink { TermsView() } label: { accountRow("이용 약관") }
                            NavigationLink { OpenLicenseView() } label: { accountRow("오픈 라이선스") }
                            accountRow("앱 버전", trailingText: "1.0.0", showsChevron: false)
                        }
                        .background(KIRIColor.Background.secondary)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                        VStack(spacing: 0) {
                            Button { isLogoutAlertPresented = true } label: { accountRow("로그아웃") }
                                .buttonStyle(.plain)
                            NavigationLink { WithdrawalView(onDeleteAccount: onDeleteAccount) } label: { accountRow("회원탈퇴", tint: KIRIColor.Status.error) }
                        }
                        .background(KIRIColor.Background.secondary)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }.padding(.horizontal, 18).padding(.top, 31).padding(.bottom, 24)
                }
            }
            if isLogoutAlertPresented {
                logoutDialog
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var logoutDialog: some View {
        ZStack {
            Color.black.opacity(0.58).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 0) {
                Text("정말로 로그아웃 하시겠어요?")
                    .font(KIRITypography.headingSmall)
                    .foregroundStyle(KIRIColor.Text.strong)
                Text("다시 로그인하면 우리 가족의 기록을 이어갈 수 있어요.")
                    .font(KIRITypography.caption)
                    .foregroundStyle(KIRIColor.Text.secondary)
                    .padding(.top, 2)
                Image("figma_logout")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 72, height: 72)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 20)
                Spacer(minLength: 0)
                HStack(spacing: 12) {
                    Button("취소") { isLogoutAlertPresented = false }
                        .buttonStyle(MyPageDialogButtonStyle(isPrimary: false))
                    Button("로그아웃") {
                        isLogoutAlertPresented = false
                        onLogout()
                    }
                    .buttonStyle(MyPageDialogButtonStyle(isPrimary: true))
                }
            }
            .padding(22)
            .frame(width: 340, height: 280, alignment: .topLeading)
            .background(KIRIColor.Background.secondary)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .transition(.opacity)
    }

    private func accountRow(
        _ title: String,
        trailingText: String = "",
        showsChevron: Bool = true,
        tint: Color? = nil
    ) -> some View {
        HStack {
            Text(title)
                .font(KIRITypography.bodyMedium)
                .foregroundStyle(tint ?? KIRIColor.Text.primary)
            Spacer()
            if !trailingText.isEmpty {
                Text(trailingText)
                    .font(KIRITypography.bodySmall)
                    .foregroundStyle(KIRIColor.Text.secondary)
            }
            if showsChevron {
                MyPageChevron()
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 56)
        .contentShape(Rectangle())
    }
}

struct TermsView: View {
    @State private var terms: [Term] = []
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        ZStack { KIRIColor.Background.base.ignoresSafeArea()
            MyPageAppBar(title: "이용 약관") {
                content
            }
        }.toolbar(.hidden, for: .navigationBar)
        .task { await loadTerms() }
    }

    @ViewBuilder
    private var content: some View {
        if isLoading {
            ProgressView().tint(KIRIColor.Text.accent).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if let errorMessage {
            VStack(spacing: 12) {
                Text(errorMessage).font(KIRITypography.bodyMedium).foregroundStyle(KIRIColor.Text.secondary).multilineTextAlignment(.center)
                Button("다시 시도") { Task { await loadTerms() } }
                    .buttonStyle(.borderedProminent)
                    .tint(KIRIColor.Button.FilledAccent.backgroundDefault)
                    .foregroundStyle(KIRIColor.Button.FilledAccent.contentDefault)
            }.frame(maxWidth: .infinity, maxHeight: .infinity).padding(18)
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 16) {
                    Text("약관")
                        .font(KIRITypography.headingSmall)
                        .foregroundStyle(KIRIColor.Text.primary)
                    VStack(spacing: 0) {
                        ForEach(terms) { term in
                            NavigationLink { SharedTermDetailView(term: term) } label: {
                                HStack(alignment: .center, spacing: 8) {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(term.title).font(KIRITypography.bodyMedium).foregroundStyle(KIRIColor.Text.primary)
                                        Text(term.isRequired ? "필수" : "선택").font(KIRITypography.caption).foregroundStyle(term.isRequired ? KIRIColor.Text.accent : KIRIColor.Text.secondary)
                                    }
                                    Spacer()
                                    MyPageChevron()
                                }
                                .padding(.horizontal, 16)
                                .frame(minHeight: 64)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if term.id != terms.last?.id { Divider().overlay(KIRIColor.Border.subtle) }
                        }
                    }
                    .background(KIRIColor.Background.secondary)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }.padding(18)
            }
        }
    }

    private func loadTerms() async {
        await MainActor.run { isLoading = true; errorMessage = nil }
        do {
            let result = try await AuthService.shared.terms()
            await MainActor.run {
                terms = result.filter { !$0.title.localizedCaseInsensitiveContains("라이선스") && !$0.title.localizedCaseInsensitiveContains("license") }
                isLoading = false
                if terms.isEmpty { errorMessage = "약관 정보를 불러오지 못했어요." }
            }
        } catch {
            await MainActor.run { isLoading = false; errorMessage = "약관 정보를 불러오지 못했어요. 다시 시도해 주세요." }
        }
    }
}

/// 서버가 내려준 약관 전문을 열람하는 공통 화면입니다.
/// 가입 화면과 마이페이지가 동일한 description을 사용하므로 오래된 하드코딩 본문이 노출되지 않습니다.
struct SharedTermDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let term: Term

    var body: some View {
        ZStack { KIRIColor.Background.base.ignoresSafeArea()
            MyPageAppBar(title: term.title) {
                ScrollView {
                    Text(term.description)
                        .font(KIRITypography.body)
                        .foregroundStyle(KIRIColor.Text.primary)
                        .lineSpacing(6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(18)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct OpenLicenseView: View {
    var body: some View {
        ZStack { KIRIColor.Background.base.ignoresSafeArea()
            MyPageAppBar(title: "오픈라이선스") {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        Text("앱에 포함된 외부 패키지")
                            .font(KIRITypography.headingSmall).foregroundStyle(KIRIColor.Text.primary)
                        ForEach(VerifiedLicense.entries) { entry in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(entry.name).font(KIRITypography.bodyMedium).foregroundStyle(KIRIColor.Text.primary)
                                Text(entry.license).font(KIRITypography.caption).foregroundStyle(KIRIColor.Text.accent)
                                Text(entry.notice).font(KIRITypography.caption).foregroundStyle(KIRIColor.Text.secondary)
                                NavigationLink("라이선스 원문 보기") {
                                    ScrollView { Text(entry.licenseText).font(.system(size: 12, design: .monospaced)).foregroundStyle(KIRIColor.Text.primary).frame(maxWidth: .infinity, alignment: .leading).padding(18) }.background(KIRIColor.Background.base.ignoresSafeArea())
                                }.font(KIRITypography.caption).foregroundStyle(KIRIColor.Text.accent)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(KIRIColor.Background.secondary)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        Text("라이선스 원문과 NOTICE는 실제 배포 번들에 포함된 패키지 고지 파일을 기준으로 제공합니다.")
                            .font(KIRITypography.caption).foregroundStyle(KIRIColor.Text.tertiary)
                    }.padding(18)
                }
            }
        }.toolbar(.hidden, for: .navigationBar)
    }
}

private struct VerifiedLicense: Identifiable {
    let id = UUID()
    let name: String
    let license: String
    let notice: String
    let licenseText: String

    // Package.resolved 및 각 checkout의 LICENSE/NOTICE를 확인한 직접 의존성만 표시합니다.
    static let entries = [
        Self(name: "Alamofire 5.12.2", license: "MIT License", notice: "Copyright © Alamofire Software Foundation.", licenseText: VerifiedLicenseText.mit),
        Self(name: "Kakao iOS SDK 2.29.0", license: "Apache License 2.0", notice: "Kakao iOS SDK notice.html 기준.", licenseText: VerifiedLicenseText.apache),
        Self(name: "Google Sign-In iOS 10.0.0", license: "Apache License 2.0", notice: "Google LLC LICENSE 기준.", licenseText: VerifiedLicenseText.apache),
        Self(name: "Firebase iOS SDK 12.19.3", license: "Apache License 2.0", notice: "Firebase SDK LICENSE 및 CoreOnly/NOTICES 기준.", licenseText: VerifiedLicenseText.apache),
        Self(name: "AppAuth-iOS 3.0.0", license: "Apache License 2.0", notice: "OpenID Foundation LICENSE 기준.", licenseText: VerifiedLicenseText.apache)
    ]
}

private enum VerifiedLicenseText {
    static let mit: String = """
Copyright (c) 2014-2022 Alamofire Software Foundation (http://alamofire.org/)

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
THE SOFTWARE.

"""
    static let apache: String = """

                                 Apache License
                           Version 2.0, January 2004
                        http://www.apache.org/licenses/

   TERMS AND CONDITIONS FOR USE, REPRODUCTION, AND DISTRIBUTION

   1. Definitions.

      "License" shall mean the terms and conditions for use, reproduction,
      and distribution as defined by Sections 1 through 9 of this document.

      "Licensor" shall mean the copyright owner or entity authorized by
      the copyright owner that is granting the License.

      "Legal Entity" shall mean the union of the acting entity and all
      other entities that control, are controlled by, or are under common
      control with that entity. For the purposes of this definition,
      "control" means (i) the power, direct or indirect, to cause the
      direction or management of such entity, whether by contract or
      otherwise, or (ii) ownership of fifty percent (50%) or more of the
      outstanding shares, or (iii) beneficial ownership of such entity.

      "You" (or "Your") shall mean an individual or Legal Entity
      exercising permissions granted by this License.

      "Source" form shall mean the preferred form for making modifications,
      including but not limited to software source code, documentation
      source, and configuration files.

      "Object" form shall mean any form resulting from mechanical
      transformation or translation of a Source form, including but
      not limited to compiled object code, generated documentation,
      and conversions to other media types.

      "Work" shall mean the work of authorship, whether in Source or
      Object form, made available under the License, as indicated by a
      copyright notice that is included in or attached to the work
      (an example is provided in the Appendix below).

      "Derivative Works" shall mean any work, whether in Source or Object
      form, that is based on (or derived from) the Work and for which the
      editorial revisions, annotations, elaborations, or other modifications
      represent, as a whole, an original work of authorship. For the purposes
      of this License, Derivative Works shall not include works that remain
      separable from, or merely link (or bind by name) to the interfaces of,
      the Work and Derivative Works thereof.

      "Contribution" shall mean any work of authorship, including
      the original version of the Work and any modifications or additions
      to that Work or Derivative Works thereof, that is intentionally
      submitted to Licensor for inclusion in the Work by the copyright owner
      or by an individual or Legal Entity authorized to submit on behalf of
      the copyright owner. For the purposes of this definition, "submitted"
      means any form of electronic, verbal, or written communication sent
      to the Licensor or its representatives, including but not limited to
      communication on electronic mailing lists, source code control systems,
      and issue tracking systems that are managed by, or on behalf of, the
      Licensor for the purpose of discussing and improving the Work, but
      excluding communication that is conspicuously marked or otherwise
      designated in writing by the copyright owner as "Not a Contribution."

      "Contributor" shall mean Licensor and any individual or Legal Entity
      on behalf of whom a Contribution has been received by Licensor and
      subsequently incorporated within the Work.

   2. Grant of Copyright License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      copyright license to reproduce, prepare Derivative Works of,
      publicly display, publicly perform, sublicense, and distribute the
      Work and such Derivative Works in Source or Object form.

   3. Grant of Patent License. Subject to the terms and conditions of
      this License, each Contributor hereby grants to You a perpetual,
      worldwide, non-exclusive, no-charge, royalty-free, irrevocable
      (except as stated in this section) patent license to make, have made,
      use, offer to sell, sell, import, and otherwise transfer the Work,
      where such license applies only to those patent claims licensable
      by such Contributor that are necessarily infringed by their
      Contribution(s) alone or by combination of their Contribution(s)
      with the Work to which such Contribution(s) was submitted. If You
      institute patent litigation against any entity (including a
      cross-claim or counterclaim in a lawsuit) alleging that the Work
      or a Contribution incorporated within the Work constitutes direct
      or contributory patent infringement, then any patent licenses
      granted to You under this License for that Work shall terminate
      as of the date such litigation is filed.

   4. Redistribution. You may reproduce and distribute copies of the
      Work or Derivative Works thereof in any medium, with or without
      modifications, and in Source or Object form, provided that You
      meet the following conditions:

      (a) You must give any other recipients of the Work or
          Derivative Works a copy of this License; and

      (b) You must cause any modified files to carry prominent notices
          stating that You changed the files; and

      (c) You must retain, in the Source form of any Derivative Works
          that You distribute, all copyright, patent, trademark, and
          attribution notices from the Source form of the Work,
          excluding those notices that do not pertain to any part of
          the Derivative Works; and

      (d) If the Work includes a "NOTICE" text file as part of its
          distribution, then any Derivative Works that You distribute must
          include a readable copy of the attribution notices contained
          within such NOTICE file, excluding those notices that do not
          pertain to any part of the Derivative Works, in at least one
          of the following places: within a NOTICE text file distributed
          as part of the Derivative Works; within the Source form or
          documentation, if provided along with the Derivative Works; or,
          within a display generated by the Derivative Works, if and
          wherever such third-party notices normally appear. The contents
          of the NOTICE file are for informational purposes only and
          do not modify the License. You may add Your own attribution
          notices within Derivative Works that You distribute, alongside
          or as an addendum to the NOTICE text from the Work, provided
          that such additional attribution notices cannot be construed
          as modifying the License.

      You may add Your own copyright statement to Your modifications and
      may provide additional or different license terms and conditions
      for use, reproduction, or distribution of Your modifications, or
      for any such Derivative Works as a whole, provided Your use,
      reproduction, and distribution of the Work otherwise complies with
      the conditions stated in this License.

   5. Submission of Contributions. Unless You explicitly state otherwise,
      any Contribution intentionally submitted for inclusion in the Work
      by You to the Licensor shall be under the terms and conditions of
      this License, without any additional terms or conditions.
      Notwithstanding the above, nothing herein shall supersede or modify
      the terms of any separate license agreement you may have executed
      with Licensor regarding such Contributions.

   6. Trademarks. This License does not grant permission to use the trade
      names, trademarks, service marks, or product names of the Licensor,
      except as required for reasonable and customary use in describing the
      origin of the Work and reproducing the content of the NOTICE file.

   7. Disclaimer of Warranty. Unless required by applicable law or
      agreed to in writing, Licensor provides the Work (and each
      Contributor provides its Contributions) on an "AS IS" BASIS,
      WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or
      implied, including, without limitation, any warranties or conditions
      of TITLE, NON-INFRINGEMENT, MERCHANTABILITY, or FITNESS FOR A
      PARTICULAR PURPOSE. You are solely responsible for determining the
      appropriateness of using or redistributing the Work and assume any
      risks associated with Your exercise of permissions under this License.

   8. Limitation of Liability. In no event and under no legal theory,
      whether in tort (including negligence), contract, or otherwise,
      unless required by applicable law (such as deliberate and grossly
      negligent acts) or agreed to in writing, shall any Contributor be
      liable to You for damages, including any direct, indirect, special,
      incidental, or consequential damages of any character arising as a
      result of this License or out of the use or inability to use the
      Work (including but not limited to damages for loss of goodwill,
      work stoppage, computer failure or malfunction, or any and all
      other commercial damages or losses), even if such Contributor
      has been advised of the possibility of such damages.

   9. Accepting Warranty or Additional Liability. While redistributing
      the Work or Derivative Works thereof, You may choose to offer,
      and charge a fee for, acceptance of support, warranty, indemnity,
      or other liability obligations and/or rights consistent with this
      License. However, in accepting such obligations, You may act only
      on Your own behalf and on Your sole responsibility, not on behalf
      of any other Contributor, and only if You agree to indemnify,
      defend, and hold each Contributor harmless for any liability
      incurred by, or claims asserted against, such Contributor by reason
      of your accepting any such warranty or additional liability.

   END OF TERMS AND CONDITIONS

   APPENDIX: How to apply the Apache License to your work.

      To apply the Apache License to your work, attach the following
      boilerplate notice, with the fields enclosed by brackets "[]"
      replaced with your own identifying information. (Don't include
      the brackets!)  The text should be enclosed in the appropriate
      comment syntax for the file format. We also recommend that a
      file or class name and description of purpose be included on the
      same "printed page" as the copyright notice for easier
      identification within third-party archives.

   Copyright [yyyy] [name of copyright owner]

   Licensed under the Apache License, Version 2.0 (the "License");
   you may not use this file except in compliance with the License.
   You may obtain a copy of the License at

       http://www.apache.org/licenses/LICENSE-2.0

   Unless required by applicable law or agreed to in writing, software
   distributed under the License is distributed on an "AS IS" BASIS,
   WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
   See the License for the specific language governing permissions and
   limitations under the License.

"""
}

struct WithdrawalView: View {
    @Environment(\.kiriTabBarVisibility) private var tabBarVisibility
    let onDeleteAccount: () async -> String?
    @State private var confirmed = false
    @State private var isConfirmPresented = false
    @State private var isSubmitting = false
    @State private var errorMessage: String?
    var body: some View {
        ZStack { KIRIColor.Background.base.ignoresSafeArea()
            MyPageAppBar(title: "회원탈퇴") {
                VStack(alignment: .leading, spacing: 0) {
                    Text("잠깐! 떠나기 전에 확인해주세요")
                        .font(KIRITypography.title)
                        .foregroundStyle(KIRIColor.Text.strong)
                        .padding(.top, 24)
                    Text("탈퇴하면 계정은 삭제되지만,\n가족이 함께한 기록은 남을 수 있어요.")
                        .font(KIRITypography.body)
                        .foregroundStyle(KIRIColor.Text.tertiary)
                        .padding(.top, 4)
                    Text("삭제되는 내 정보")
                        .font(KIRITypography.headingSmall)
                        .foregroundStyle(KIRIColor.Text.primary)
                        .padding(.top, 34)
                    Text("• 계정 인증정보와 개인 프로필\n• 내 취향과 개인 설정\n• 가족공간의 내 참여 관계")
                        .font(KIRITypography.body)
                        .foregroundStyle(KIRIColor.Text.primary)
                        .lineSpacing(0)
                        .padding(.top, 12)
                    Text("가족과 함께한 기록")
                        .font(KIRITypography.headingSmall)
                        .foregroundStyle(KIRIColor.Text.primary)
                        .padding(.top, 36)
                    Text("• 가족의 과거 일정과 완료 활동은 유지돼요.\n• 기록의 작성자는 ‘탈퇴한 멤버’로 표시돼요.\n• 가족 활동 맥락에 필요한 버킷 항목은 남아요.")
                        .font(KIRITypography.body)
                        .foregroundStyle(KIRIColor.Text.primary)
                        .lineSpacing(0)
                        .padding(.top, 12)
                    if let errorMessage {
                        Text(errorMessage).font(KIRITypography.caption).foregroundStyle(KIRIColor.Status.error).padding(.top, 8)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 18)
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    Button("탈퇴할게요") { isConfirmPresented = true }
                        .disabled(isSubmitting)
                        .buttonStyle(MyPageDialogButtonStyle(isPrimary: false))
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 18)
                        .padding(.bottom, 40)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        // 상위 마이페이지의 생명주기와 관계없이 탈퇴 화면에서는 탭바를 숨깁니다.
        // safeAreaInset의 버튼은 홈 인디케이터 영역 위에 배치됩니다.
        .onAppear { tabBarVisibility.wrappedValue = false }
        .onDisappear { tabBarVisibility.wrappedValue = true }
        .alert("정말 탈퇴할까요?", isPresented: $isConfirmPresented) {
            Button("취소", role: .cancel) {}
            Button("탈퇴", role: .destructive) {
                isSubmitting = true
                Task { @MainActor in
                    errorMessage = await onDeleteAccount()
                    isSubmitting = false
                }
            }
        } message: {
            Text("회원탈퇴 후에는 계정을 복구할 수 없습니다.")
        }
    }
}

struct MyPageDialogButtonStyle: ButtonStyle {
    let isPrimary: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(KIRITypography.bodyMedium)
                // Figma 9901:26148: 강조 버튼은 밝은 초록 배경 위에 검정 텍스트를 사용합니다.
                // 취소/중립 버튼은 기존 밝은 텍스트 색을 유지합니다.
                .foregroundStyle(isPrimary ? KIRIColor.Text.onGreen : KIRIColor.Text.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(isPrimary ? KIRIColor.Primary.default : KIRIColor.Background.tertiary)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .opacity(configuration.isPressed ? 0.75 : 1)
    }
}

struct PushNotificationView: View {
    // 서버에서 제공하는 전체 푸시 수신 여부와 질문 알림 시간을 동기화합니다.
    // 질문 알림 on/off 항목은 API 계약에 없어 기존 로컬 상태를 유지합니다.
    @AppStorage("kiri.push.allEnabled") private var allEnabled = true
    @AppStorage("kiri.push.reminderEnabled") private var reminderEnabled = true
    @AppStorage("kiri.push.reminderHour") private var reminderHour = 9
    @AppStorage("kiri.push.reminderMinute") private var reminderMinute = 0
    @State private var isTimeModalPresented = false
    @State private var draftHour = 9
    @State private var draftMinute = 0
    @State private var isUpdatingSettings = false
    @State private var settingsToastMessage: String?
    @State private var settingsToastIsError = false

    var body: some View {
        ZStack {
            KIRIColor.Background.base.ignoresSafeArea()
            MyPageAppBar(title: "알림 설정") {
                VStack(alignment: .leading, spacing: 0) {
                    notificationToggleRow(
                        "전체 알림 설정",
                        isOn: Binding(
                            get: { allEnabled },
                            set: { value in Task { await updateAllNotificationsEnabled(value) } }
                        )
                    )
                    notificationToggleRow("정기 알림 시간 설정", isOn: $reminderEnabled)

                    Button {
                        draftHour = min(max(reminderHour, 9), 21)
                        draftMinute = reminderMinute
                        isTimeModalPresented = true
                    } label: {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("현재 알림 발송 시각")
                                    .font(KIRITypography.bodySmall)
                                    .foregroundStyle(KIRIColor.Text.secondary)
                                Text(alarmTimeText(hour: reminderHour, minute: reminderMinute))
                                    .font(KIRITypography.bodyMedium)
                                    .foregroundStyle(KIRIColor.Text.accent)
                            }
                            Spacer(minLength: 0)
                            MyPageChevron()
                                .foregroundStyle(KIRIColor.Text.accent)
                        }
                        .padding(.horizontal, 16)
                        .frame(maxWidth: .infinity, minHeight: 70, alignment: .leading)
                        .background(KIRIColor.Background.secondary)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .disabled(!reminderEnabled)
                    .opacity(reminderEnabled ? 1 : 0.48)
                    .padding(.top, 16)

                    Text("푸시 알림을 꺼도 앱 안의 알림함에서 소식을 확인할 수 있어요.")
                        .font(KIRITypography.caption)
                        .foregroundStyle(KIRIColor.Text.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 18)
                }
                .padding(.horizontal, 18)
                .padding(.top, 24)
                Spacer()
            }
            if isTimeModalPresented {
                timeSettingModal
            }
            if let settingsToastMessage {
                KIRIToast(message: settingsToastMessage, isError: settingsToastIsError)
                    .padding(.horizontal, 18)
                    .safeAreaPadding(.top, 8)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .zIndex(20)
            }
        }
        .task { await loadNotificationSettings() }
    }

    private func notificationToggleRow(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
                .font(KIRITypography.bodyMedium)
                .foregroundStyle(KIRIColor.Text.strong)
            Spacer(minLength: 0)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .toggleStyle(KIRIPushToggleStyle())
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: 58)
        .background(KIRIColor.Background.secondary)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .padding(.bottom, 10)
    }

    private var timeSettingModal: some View {
        ZStack {
            Color.black.opacity(0.62)
                .ignoresSafeArea()
                .onTapGesture { isTimeModalPresented = false }

            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    Text("설정한 시간에 알림을 보내드려요!")
                        .font(KIRITypography.headingSmall)
                        .foregroundStyle(KIRIColor.Text.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 12)
                    Button { isTimeModalPresented = false } label: {
                        Image("figma_input_clear")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 36, height: 36)
                    }
                    .buttonStyle(.plain)
                }

                Text(alarmTimeText(hour: draftHour, minute: draftMinute))
                    .kiriTextStyle(KIRITypography.headingMediumStyle)
                    .foregroundStyle(KIRIColor.Text.accent)
                    .padding(.top, 20)

                Text("설정 시간")
                    .font(KIRITypography.bodySmall)
                    .foregroundStyle(KIRIColor.Text.secondary)
                    .padding(.top, 28)

                HStack(spacing: 12) {
                    timePicker(selection: $draftHour, range: 9..<22, suffix: "시")
                    timePicker(selection: $draftMinute, range: 0..<60, suffix: "분")
                }
                .padding(.top, 8)

                HStack(spacing: 10) {
                    Button("취소") { isTimeModalPresented = false }
                        .buttonStyle(NotificationModalButtonStyle(isPrimary: false))
                    Button("저장") {
                        Task { await updateQuestionReminderTime() }
                    }
                    .buttonStyle(NotificationModalButtonStyle(isPrimary: true))
                    .disabled(isUpdatingSettings)
                }
                .padding(.top, 24)
            }
            .padding(22)
            .frame(maxWidth: 342)
            .background(KIRIColor.Background.secondary)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .shadow(color: .black.opacity(0.25), radius: 22, y: 8)
        }
        .zIndex(10)
    }

    private func timePicker(selection: Binding<Int>, range: Range<Int>, suffix: String) -> some View {
        HStack(spacing: 4) {
            Picker("", selection: selection) {
                ForEach(range, id: \.self) { value in
                    Text(String(format: "%02d", value))
                        .tag(value)
                }
            }
            .pickerStyle(.wheel)
            .frame(maxWidth: .infinity)
            .frame(height: 100)
            Text(suffix)
                .font(KIRITypography.bodySmall)
                .foregroundStyle(KIRIColor.Text.primary)
        }
        .frame(maxWidth: .infinity)
        .background(KIRIColor.Background.tertiary.opacity(0.55))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func alarmTimeText(hour: Int, minute: Int) -> String {
        let period = hour < 12 ? "오전" : "오후"
        let displayHour = hour % 12 == 0 ? 12 : hour % 12
        if minute == 0 { return "\(period) \(displayHour)시" }
        return "\(period) \(displayHour)시 \(String(format: "%02d", minute))분"
    }

    private func loadNotificationSettings() async {
        do {
            applyNotificationSettings(try await AuthService.shared.notificationSettings())
        } catch {
            showSettingsToast("알림 설정을 불러오지 못했어요. 저장된 설정을 표시합니다.", isError: true)
        }
    }

    private func updateAllNotificationsEnabled(_ isEnabled: Bool) async {
        guard !isUpdatingSettings, allEnabled != isEnabled else { return }
        let previousValue = allEnabled
        allEnabled = isEnabled
        isUpdatingSettings = true
        defer { isUpdatingSettings = false }
        do {
            let settings = try await AuthService.shared.updateNotificationSettings(
                UpdateNotificationSettingRequest(
                    allNotificationEnabled: isEnabled,
                    questionReminderTime: nil
                )
            )
            applyNotificationSettings(settings)
        } catch {
            allEnabled = previousValue
            showSettingsToast("알림 설정을 저장하지 못했어요. 다시 시도해 주세요.", isError: true)
        }
    }

    private func updateQuestionReminderTime() async {
        guard !isUpdatingSettings,
              (9..<22).contains(draftHour),
              (0..<60).contains(draftMinute)
        else { return }
        isUpdatingSettings = true
        defer { isUpdatingSettings = false }
        let selectedTime = String(format: "%02d:%02d", draftHour, draftMinute)
        do {
            let settings = try await AuthService.shared.updateNotificationSettings(
                UpdateNotificationSettingRequest(
                    allNotificationEnabled: nil,
                    questionReminderTime: selectedTime
                )
            )
            applyNotificationSettings(settings)
            isTimeModalPresented = false
        } catch {
            showSettingsToast("알림 시간을 저장하지 못했어요. 다시 시도해 주세요.", isError: true)
        }
    }

    private func applyNotificationSettings(_ settings: NotificationSettingResult) {
        allEnabled = settings.allNotificationEnabled
        let values = settings.questionReminderTime.split(separator: ":").compactMap { Int($0) }
        guard values.count == 2,
              (9..<22).contains(values[0]),
              (0..<60).contains(values[1])
        else { return }
        reminderHour = values[0]
        reminderMinute = values[1]
    }

    private func showSettingsToast(_ message: String, isError: Bool) {
        settingsToastMessage = message
        settingsToastIsError = isError
        Task {
            try? await Task.sleep(for: .seconds(2.4))
            guard settingsToastMessage == message else { return }
            settingsToastMessage = nil
        }
    }
}

private struct KIRIPushToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            Capsule(style: .continuous)
                .fill(configuration.isOn ? KIRIColor.Primary.default : KIRIColor.Background.tertiary)
                .frame(width: 52, height: 32)
                .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                    Circle()
                        .fill(configuration.isOn ? KIRIColor.Text.onGreen : KIRIColor.Text.secondary)
                        .frame(width: 26, height: 26)
                        .padding(3)
                }
                .animation(.easeOut(duration: 0.16), value: configuration.isOn)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(configuration.isOn ? "켜짐" : "꺼짐")
    }
}

private struct NotificationModalButtonStyle: ButtonStyle {
    let isPrimary: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(KIRITypography.bodyMedium)
            .foregroundStyle(isPrimary ? KIRIColor.Text.inverse : KIRIColor.Text.primary)
            .frame(maxWidth: .infinity)
            .frame(height: 48)
            .background(isPrimary ? KIRIColor.Primary.default : KIRIColor.Background.tertiary)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            .opacity(configuration.isPressed ? 0.74 : 1)
    }
}

private struct ToggleRow: View {
    let title: String
    @Binding var value: Bool
    var body: some View { HStack { Text(title).font(KIRITypography.bodyMedium).foregroundStyle(KIRIColor.Text.primary); Spacer(); Toggle("", isOn: $value).labelsHidden().tint(KIRIColor.Button.FilledAccent.backgroundDefault) }.padding(.horizontal, 16).frame(height: 56) }
}

struct AddressSettingsView: View {
    let familyId: Int?
    @Binding var savedAddress: FamilyAddressUpdateResult?
    @Environment(\.dismiss) private var dismiss
    @State private var address = ""
    @State private var postalCode = ""
    @State private var detailAddress = ""
    @State private var regionCode = ""
    @State private var latitude: Double?
    @State private var longitude: Double?
    @State private var isSearchPresented = false
    @State private var isEditing = false
    @State private var isSaving = false
    @State private var isResolvingCoordinates = false
    @State private var coordinateResolutionID = UUID()
    @State private var errorMessage: String?
    @State private var toastMessage: String?
    @State private var toastIsError = false

    init(familyId: Int?, savedAddress: Binding<FamilyAddressUpdateResult?>) {
        self.familyId = familyId
        self._savedAddress = savedAddress
    }

    var body: some View {
        ZStack {
            KIRIColor.Background.base.ignoresSafeArea()
            MyPageAppBar(title: "우리집 주소 설정") {
                if familyId == nil {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("가족공간에 참여하면 우리집 주소를 설정할 수 있어요")
                            .kiriTextStyle(KIRITypography.headingMediumStyle)
                            .foregroundStyle(KIRIColor.Text.strong)
                        Text("가족공간을 만들거나 초대 링크로 참여한 뒤 다시 시도해주세요.")
                            .font(KIRITypography.bodySmall)
                            .foregroundStyle(KIRIColor.Text.secondary)
                        Spacer()
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 28)
                } else if let savedAddress, !isEditing {
                    savedContent(savedAddress)
                } else {
                    formContent
                }
            }
            if let toastMessage {
                KIRIToast(message: toastMessage, isError: toastIsError)
                    .padding(.horizontal, 18)
                    .safeAreaPadding(.top, 8)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .zIndex(4)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $isSearchPresented) {
            AddressPostcodePicker(
                onSelected: { selection in
                    isSearchPresented = false
                    address = selection.address
                    postalCode = selection.zonecode
                    regionCode = selection.bcode
                    latitude = nil
                    longitude = nil
                    detailAddress = ""
                    let resolutionID = UUID()
                    coordinateResolutionID = resolutionID
                    Task { await resolveCoordinates(for: selection.address, postalCode: selection.zonecode, id: resolutionID) }
                },
                onFailure: { message in
                    isSearchPresented = false
                    showToast(message, isError: true)
                }
            )
            .presentationDetents([.large])
            .presentationDragIndicator(.visible)
        }
        .onAppear {
            if let savedAddress, !isEditing, address.isEmpty {
                address = savedAddress.address
                postalCode = savedAddress.postalCode
                detailAddress = savedAddress.detailAddress ?? ""
                regionCode = savedAddress.regionCode
                latitude = savedAddress.latitude
                longitude = savedAddress.longitude
            }
        }
        .task { await loadFamilyAddress() }
    }

    private func loadFamilyAddress() async {
        guard let familyId else { return }
        do {
            let result = try await AuthService.shared.familyAddress(familyId: familyId)
            guard let postalCode = result.postalCode,
                  let address = result.address,
                  let regionCode = result.regionCode,
                  let latitude = result.latitude,
                  let longitude = result.longitude,
                  !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            else {
                savedAddress = nil
                AppSessionStore().clearFamilyAddressConfigured(for: familyId)
                return
            }

            let value = FamilyAddressUpdateResult(
                familyId: result.familyId,
                postalCode: postalCode,
                address: address,
                detailAddress: result.detailAddress,
                regionCode: regionCode,
                latitude: latitude,
                longitude: longitude
            )
            savedAddress = value
            self.address = value.address
            self.postalCode = value.postalCode
            self.detailAddress = value.detailAddress ?? ""
            self.regionCode = value.regionCode
            self.latitude = value.latitude
            self.longitude = value.longitude
            AppSessionStore().markFamilyAddressConfigured(for: familyId)
        } catch {
            showToast("저장된 주소를 불러오지 못했어요. 다시 시도해 주세요.", isError: true)
        }
    }

    private func savedContent(_ value: FamilyAddressUpdateResult) -> some View {
        VStack(alignment: .leading, spacing: 24) {
            Text("우리 집 주소가 등록되었어요")
                .kiriTextStyle(KIRITypography.headingMediumStyle)
                .foregroundStyle(KIRIColor.Text.strong)
            VStack(alignment: .leading, spacing: 8) {
                Text("등록된 주소").font(KIRITypography.caption).foregroundStyle(KIRIColor.Text.tertiary)
                Text(value.displayAddress).font(KIRITypography.body).foregroundStyle(KIRIColor.Text.primary).fixedSize(horizontal: false, vertical: true)
                Text("우편번호 \(value.postalCode)").font(KIRITypography.caption).foregroundStyle(KIRIColor.Text.secondary)
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(KIRIColor.Background.secondary)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
            Button("수정") {
                isEditing = true
                address = value.address
                postalCode = value.postalCode
                detailAddress = value.detailAddress ?? ""
                regionCode = value.regionCode
                latitude = value.latitude
                longitude = value.longitude
            }
            .font(KIRITypography.button)
            .foregroundStyle(KIRIColor.Text.onGreen)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(KIRIColor.Primary.default)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            Spacer()
        }
        .padding(.horizontal, 18)
        .padding(.top, 28)
    }

    private var formContent: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text(isEditing ? "우리 집 주소를 수정해주세요" : "우리 집 주소 작성하기")
                    .kiriTextStyle(KIRITypography.headingMediumStyle)
                    .foregroundStyle(KIRIColor.Text.strong)
                Text("우편번호 찾기에서 기본 주소를 선택한 뒤 상세 주소를 입력해주세요.")
                    .font(KIRITypography.bodySmall)
                    .foregroundStyle(KIRIColor.Text.secondary)
                HStack(spacing: 8) {
                    KIRITextField(placeholder: "우편번호", text: $postalCode, state: .disabled)
                    Button("우편번호 찾기") { isSearchPresented = true }
                        .font(KIRITypography.button)
                        .foregroundStyle(KIRIColor.Text.primary)
                        .frame(width: 118, height: 54)
                        .background(KIRIColor.Background.elevated)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                KIRITextField(placeholder: "기본 주소", text: $address, state: .disabled)
                KIRITextField(placeholder: "상세 주소 (선택)", text: $detailAddress)
                if let errorMessage {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(errorMessage).font(KIRITypography.caption).foregroundStyle(KIRIColor.Status.error)
                        if !isResolvingCoordinates, !address.isEmpty {
                            Button("좌표 다시 확인") {
                                let resolutionID = UUID()
                                coordinateResolutionID = resolutionID
                                Task { await resolveCoordinates(for: address, postalCode: postalCode, id: resolutionID) }
                            }
                            .font(KIRITypography.captionMedium)
                            .foregroundStyle(KIRIColor.Text.accent)
                        }
                    }
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 28)
            .padding(.bottom, 110)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Button(isSaving ? "저장 중..." : "저장") { Task { await saveAddress() } }
                .font(KIRITypography.button)
                .foregroundStyle(isSaveEnabled ? KIRIColor.Text.onGreen : KIRIColor.Text.primary)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(isSaveEnabled ? KIRIColor.Primary.default : KIRIColor.Button.FilledAccent.backgroundDisabled)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .disabled(!isSaveEnabled)
                .padding(.horizontal, 18)
                .padding(.top, 12)
                .padding(.bottom, 10)
                .background(KIRIColor.Background.base)
        }
    }

    private var isSaveEnabled: Bool {
        guard familyId != nil, !isSaving, !isResolvingCoordinates,
              postalCode.range(of: "^[0-9]{5}$", options: .regularExpression) != nil,
              !address.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              regionCode.range(of: "^[0-9]{10}$", options: .regularExpression) != nil,
              let latitude, let longitude else { return false }
        return (-90...90).contains(latitude) && (-180...180).contains(longitude)
    }

    private func resolveCoordinates(for value: String, postalCode: String, id: UUID) async {
        await MainActor.run {
            isResolvingCoordinates = true
            latitude = nil
            longitude = nil
            errorMessage = nil
        }

        // 좌표 조회에는 카카오 우편번호에서 선택한 기본 주소만 사용한다.
        // 상세 주소는 서버 저장 요청에만 포함하며, 주소를 연달아 선택한 경우
        // 가장 마지막 요청의 UUID만 결과를 반영한다.
        let queries = [value]
        var lastFailure: CoordinateResolutionFailure = .noResult

        for query in queries {
            do {
                let coordinate = try await resolveCoordinate(address: query, postalCode: postalCode)
                if (-90...90).contains(coordinate.latitude),
                   (-180...180).contains(coordinate.longitude) {
                    await MainActor.run {
                        guard coordinateResolutionID == id else { return }
                        latitude = coordinate.latitude
                        longitude = coordinate.longitude
                        isResolvingCoordinates = false
                        errorMessage = nil
                    }
                    return
                }
                lastFailure = .noCoordinate
            } catch let failure as CoordinateResolutionFailure {
                lastFailure = failure
            } catch let failure as KakaoLocalGeocoderError {
                switch failure {
                case .missingAPIKey:
                    lastFailure = .missingAPIKey
                case .network:
                    lastFailure = .network
                case .noMatchingResult:
                    lastFailure = .noResult
                case .invalidCoordinate:
                    lastFailure = .noCoordinate
                case .invalidRequest:
                    lastFailure = .unknown
                }
            } catch let error as CLError {
                #if DEBUG
                print("[KIRI][Address] geocode failure domain=\((error as NSError).domain) code=\(error.code.rawValue)")
                #endif
                switch error.code {
                case .network:
                    lastFailure = .network
                case .geocodeCanceled:
                    lastFailure = .cancelled
                case .geocodeFoundNoResult:
                    lastFailure = .noResult
                default:
                    lastFailure = .unknown
                }
            } catch let error as NSError {
                // iOS 26 MKGeocodingRequest는 주소를 찾지 못한 경우
                // MKErrorDomain code 4 (MKErrorPlacemarkNotFound)를 반환한다.
                // 이는 네트워크 장애와 달리 "주소에 해당하는 좌표 없음"으로
                // 분류하고, 아래의 Core Location 대체 조회를 시도한다.
                #if DEBUG
                print("[KIRI][Address] geocode failure domain=\(error.domain) code=\(error.code)")
                #endif
                if error.domain == MKErrorDomain, error.code == 4 {
                    lastFailure = .noResult
                } else if error.domain == NSURLErrorDomain {
                    lastFailure = .network
                } else {
                    lastFailure = .unknown
                }
            } catch {
                #if DEBUG
                print("[KIRI][Address] geocode failure domain=\((error as NSError).domain) code=\((error as NSError).code)")
                #endif
                let nsError = error as NSError
                lastFailure = nsError.domain == NSURLErrorDomain ? .network : .unknown
            }
        }

        await MainActor.run {
            guard coordinateResolutionID == id else { return }
            isResolvingCoordinates = false
            latitude = nil
            longitude = nil
            errorMessage = lastFailure.message
        }
    }

    private struct ResolvedCoordinate {
        let coordinate: CLLocationCoordinate2D
    }

    private func resolveCoordinate(address: String, postalCode: String) async throws -> CLLocationCoordinate2D {
        do {
            return try await KakaoLocalGeocoder.shared.resolve(address: address, postalCode: postalCode)
        } catch KakaoLocalGeocoderError.missingAPIKey {
            // 로컬 키가 없는 환경에서도 앱은 실행되어야 하므로 기존 MapKit
            // 경로를 보조로 사용한다. 실제 운영 좌표 조회는 Kakao Local을 우선한다.
            let resolved = try await geocode(query: address, expectedAddress: address, expectedPostalCode: postalCode)
            return resolved.coordinate
        }
    }

    private func geocode(query: String, expectedAddress: String, expectedPostalCode: String) async throws -> ResolvedCoordinate {
        if #available(iOS 26.0, *) {
            do {
                guard let request = MKGeocodingRequest(addressString: query) else {
                    throw CoordinateResolutionFailure.noResult
                }
                let items = try await request.mapItems
                guard let item = items.first else {
                    throw CoordinateResolutionFailure.noResult
                }
                guard let coordinate = item.placemark.location?.coordinate else {
                    throw CoordinateResolutionFailure.noCoordinate
                }
                guard coordinateMatches(item.placemark, expectedAddress: expectedAddress, expectedPostalCode: expectedPostalCode) else {
                    throw CoordinateResolutionFailure.mismatchedAddress
                }
                return ResolvedCoordinate(coordinate: coordinate)
            } catch let error as CoordinateResolutionFailure {
                if case .noResult = error {
                    // MKGeocodingRequest가 실패해도 iOS의 기존 CLGeocoder를
                    // 대체 경로로 사용한다. 두 조회 모두 실패한 경우에만
                    // 저장을 막고 재시도를 안내한다.
                    return try await geocodeWithCoreLocation(query: query, expectedAddress: expectedAddress, expectedPostalCode: expectedPostalCode)
                }
                throw error
            } catch let error as NSError {
                if error.domain == MKErrorDomain, error.code == 4 {
                    return try await geocodeWithCoreLocation(query: query, expectedAddress: expectedAddress, expectedPostalCode: expectedPostalCode)
                }
                throw error
            }
        }

        return try await geocodeWithCoreLocation(query: query, expectedAddress: expectedAddress, expectedPostalCode: expectedPostalCode)
    }

    private func geocodeWithCoreLocation(query: String, expectedAddress: String, expectedPostalCode: String) async throws -> ResolvedCoordinate {
        let geocoder = CLGeocoder()
        let placemarks = try await geocoder.geocodeAddressString(query)
        guard let placemark = placemarks.first,
              let coordinate = placemark.location?.coordinate else {
            throw CoordinateResolutionFailure.noCoordinate
        }
        guard coordinateMatches(placemark, expectedAddress: expectedAddress, expectedPostalCode: expectedPostalCode) else {
            throw CoordinateResolutionFailure.mismatchedAddress
        }
        return ResolvedCoordinate(coordinate: coordinate)
    }

    private func coordinateMatches(_ placemark: CLPlacemark, expectedAddress: String, expectedPostalCode: String) -> Bool {
        if let returnedPostalCode = placemark.postalCode, !returnedPostalCode.isEmpty {
            return returnedPostalCode == expectedPostalCode
        }
        let candidate = [placemark.name, placemark.thoroughfare, placemark.locality, placemark.subLocality]
            .compactMap { $0?.replacingOccurrences(of: " ", with: "") }
            .joined()
        let normalizedAddress = expectedAddress.replacingOccurrences(of: " ", with: "")
        return !normalizedAddress.isEmpty && candidate.contains(normalizedAddress)
    }

    private func saveAddress() async {
        guard let familyId, isSaveEnabled, let latitude, let longitude else { return }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        let request = FamilyAddressUpdateRequest(
            postalCode: postalCode,
            address: address,
            detailAddress: detailAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : detailAddress,
            regionCode: regionCode,
            latitude: latitude,
            longitude: longitude
        )
        do {
            let result = try await AuthService.shared.updateFamilyAddress(familyId: familyId, request: request)
            savedAddress = result
            AppSessionStore().markFamilyAddressConfigured(for: familyId)
            isEditing = false
            showToast("주소를 저장했어요", isError: false)
        } catch {
            errorMessage = "주소를 저장하지 못했어요. 다시 시도해 주세요."
            showToast(errorMessage ?? "주소를 저장하지 못했어요. 다시 시도해 주세요.", isError: true)
        }
    }

    private func showToast(_ message: String, isError: Bool) {
        toastIsError = isError
        withAnimation(.easeOut(duration: 0.2)) { toastMessage = message }
        Task {
            try? await Task.sleep(for: .seconds(2))
            await MainActor.run { withAnimation(.easeOut(duration: 0.2)) { toastMessage = nil } }
        }
    }
}

private enum CoordinateResolutionFailure: Error {
    case network
    case noResult
    case noCoordinate
    case mismatchedAddress
    case missingAPIKey
    case cancelled
    case unknown

    var message: String {
        switch self {
        case .network: return "주소 위치 확인에 실패했어요. 네트워크를 확인하고 다시 시도해 주세요."
        case .noResult: return "선택한 주소의 위치를 찾지 못했어요. 다른 주소를 선택해 주세요."
        case .noCoordinate: return "주소 검색 결과에 좌표가 없어 다시 확인이 필요해요."
        case .mismatchedAddress: return "검색 결과가 선택한 주소와 일치하지 않아요. 다시 선택해 주세요."
        case .missingAPIKey: return "주소 위치 확인 설정이 없어 저장할 수 없어요. 다시 시도해 주세요."
        case .cancelled: return "주소 위치 확인이 취소됐어요. 다시 시도해 주세요."
        case .unknown: return "주소 위치를 확인하지 못했어요. 다시 시도해 주세요."
        }
    }
}

private struct PostcodeSelection: Equatable {
    let zonecode: String
    let address: String
    let bcode: String
}

private struct AddressPostcodePicker: View {
    @Environment(\.dismiss) private var dismiss
    let onSelected: (PostcodeSelection) -> Void
    let onFailure: (String) -> Void

    var body: some View {
        NavigationStack {
            AddressSearchWebView(onSelected: onSelected, onFailure: onFailure)
                .navigationTitle("주소 검색")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarLeading) { Button("닫기") { dismiss() } } }
        }
    }
}

private struct AddressSearchWebView: UIViewRepresentable {
    let onSelected: (PostcodeSelection) -> Void
    let onFailure: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onSelected: onSelected, onFailure: onFailure) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        let view = WKWebView(frame: .zero, configuration: configuration)
        view.navigationDelegate = context.coordinator
        view.backgroundColor = UIColor(KIRIColor.Background.base)
        view.loadHTMLString(Self.html, baseURL: URL(string: "https://postcode.map.kakao.com/")!)
        return view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        let onSelected: (PostcodeSelection) -> Void
        let onFailure: (String) -> Void
        init(onSelected: @escaping (PostcodeSelection) -> Void, onFailure: @escaping (String) -> Void) { self.onSelected = onSelected; self.onFailure = onFailure }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url else { decisionHandler(.cancel); return }
            if url.scheme == "kiri-address" {
                if url.host == "error" { onFailure("주소 검색을 불러오지 못했어요. 다시 시도해주세요.") }
                if url.host == "selected", let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
                   let zonecode = components.queryItems?.first(where: { $0.name == "zip" })?.value,
                   let address = components.queryItems?.first(where: { $0.name == "address" })?.value,
                   let bcode = components.queryItems?.first(where: { $0.name == "region" })?.value,
                   zonecode.range(of: "^[0-9]{5}$", options: .regularExpression) != nil,
                   bcode.range(of: "^[0-9]{10}$", options: .regularExpression) != nil,
                   !address.isEmpty {
                    onSelected(PostcodeSelection(zonecode: zonecode, address: address, bcode: bcode))
                } else if url.host == "selected" {
                    onFailure("선택한 주소를 확인하지 못했어요. 다른 주소를 선택해주세요.")
                }
                decisionHandler(.cancel); return
            }
            if navigationAction.targetFrame?.isMainFrame == true,
               let host = url.host,
               !["postcode.map.kakao.com", "postcode.map.daum.net", "t1.kakaocdn.net"].contains(host) {
                decisionHandler(.cancel); return
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { onFailure("주소 검색을 불러오지 못했어요. 다시 시도해주세요.") }
    }

    private static let html = """
    <!doctype html><html lang=\"ko\"><head><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\"></head>
    <body style=\"margin:0;background:#1A1A1A\"><div id=\"picker\" style=\"width:100%;height:100vh\"></div>
    <script>function fail(){location.href='kiri-address://error';}function openPicker(){try{var P=(window.kakao&&kakao.Postcode)||(window.daum&&daum.Postcode);if(!P){fail();return;}new P({oncomplete:function(d){var a=d.userSelectedType==='R'?(d.roadAddress||d.autoRoadAddress):(d.jibunAddress||d.autoJibunAddress);a=a||d.roadAddress||d.jibunAddress||'';location.href='kiri-address://selected?zip='+encodeURIComponent(d.zonecode||'')+'&address='+encodeURIComponent(a)+'&region='+encodeURIComponent(d.bcode||'');},width:'100%',height:'100%'}).embed(document.getElementById('picker'),{autoClose:false});}catch(e){fail();}}</script>
    <script src=\"https://t1.kakaocdn.net/mapjsapi/bundle/postcode/prod/postcode.v2.js\" onload=\"openPicker()\" onerror=\"fail()\"></script></body></html>
    """
}

struct InviteLinkView: View {
    let familyId: Int?
    @State private var invite: InviteResult?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var toastMessage: String?
    @State private var toastIsError = false
    @State private var toastGeneration = 0
    var body: some View {
        ZStack { KIRIColor.Background.base.ignoresSafeArea()
            MyPageAppBar(title: "공용초대링크 관리") {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .center, spacing: 0) {
                    Text("가족이 모이면 더 즐거워져요!")
                        .font(KIRITypography.title)
                        .foregroundStyle(KIRIColor.Text.strong)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 36)
                    if let invite {
                        // 6자리 영문 대문자·숫자는 링크가 아니라 가족 참여에
                        // 사용하는 초대 코드입니다.
                        inviteCard(label: "가족 초대 코드", value: invite.inviteCode)
                            .padding(.top, 38)
                        inviteCard(label: "가족 초대 링크", value: invite.inviteUrl)
                            .padding(.top, 16)
                        Text(expirationText(invite.inviteExpiresAt))
                            .font(KIRITypography.bodySmall)
                            .foregroundStyle(KIRIColor.Text.tertiary)
                            .padding(.top, 25)
                        Button("리셋하기") { Task { await reissue() } }
                            .font(KIRITypography.bodySmall)
                            .underline()
                            .foregroundStyle(KIRIColor.Text.tertiary)
                            .padding(.top, 4)
                    } else if isLoading { ProgressView().frame(maxWidth: .infinity) }
                    else {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(errorMessage ?? "초대 링크를 불러올 수 없어요.")
                                .font(KIRITypography.bodySmall)
                                .foregroundStyle(KIRIColor.Text.secondary)
                            Button("다시 시도") { Task { await loadInvite() } }
                                .font(KIRITypography.captionMedium)
                                .foregroundStyle(KIRIColor.Text.accent)
                            Button("새 초대 링크 발급") { Task { await reissue() } }
                                .font(KIRITypography.captionMedium)
                                .foregroundStyle(KIRIColor.Text.accent)
                        }
                    }
                    Color.clear.frame(height: 120)
                    }
                    .padding(.horizontal, 18)
                }
            }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let invite {
                ShareLink(item: invite.inviteUrl) {
                    Text("가족에게 초대보내기")
                        .font(KIRITypography.button)
                        .foregroundStyle(KIRIColor.Text.onGreen)
                        .frame(maxWidth: .infinity)
                        .frame(height: 54)
                        .background(KIRIColor.Primary.default)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                }
                .padding(.horizontal, 18)
                .padding(.top, 0)
                .padding(.bottom, 12)
                .background(KIRIColor.Background.base)
            }
        }
        .overlay(alignment: .top) {
            if let toastMessage {
                KIRIToast(message: toastMessage, isError: toastIsError)
                    .padding(.horizontal, 18)
                    .safeAreaPadding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { await loadInvite() }
    }
    private func loadInvite() async {
        guard let familyId, !isLoading else { return }
        isLoading = true; defer { isLoading = false }
        do { invite = try await AuthService.shared.familyInvite(familyId: familyId); errorMessage = nil }
        catch { errorMessage = "초대 링크를 불러오지 못했어요." }
    }
    private func reissue() async {
        guard let familyId, !isLoading else { return }
        isLoading = true; defer { isLoading = false }
        do { invite = try await AuthService.shared.reissueFamilyInvite(familyId: familyId); errorMessage = nil; showToast("초대 링크를 새로 발급했어요.") }
        catch { showToast("초대 링크를 재발급하지 못했어요. 다시 시도해 주세요.", isError: true) }
    }
    private func expirationText(_ rawValue: String?) -> String {
        guard let rawValue, !rawValue.isEmpty else { return "사용 기간을 확인할 수 없어요" }
        let formatter = ISO8601DateFormatter()
        if let date = formatter.date(from: rawValue) {
            let calendar = Calendar(identifier: .gregorian)
            return "\(calendar.component(.month, from: date))월 \(calendar.component(.day, from: date))일까지 사용 가능"
        }
        let dateFormatter = DateFormatter()
        dateFormatter.locale = Locale(identifier: "en_US_POSIX")
        dateFormatter.dateFormat = "yyyy-MM-dd"
        if let date = dateFormatter.date(from: String(rawValue.prefix(10))) {
            let calendar = Calendar(identifier: .gregorian)
            return "\(calendar.component(.month, from: date))월 \(calendar.component(.day, from: date))일까지 사용 가능"
        }
        return "사용 기간을 확인할 수 없어요"
    }
    private func showToast(_ message: String, isError: Bool = false) {
        toastGeneration += 1
        let generation = toastGeneration
        toastMessage = message
        toastIsError = isError
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            guard generation == toastGeneration else { return }
            withAnimation(.easeOut(duration: 0.2)) { toastMessage = nil }
        }
    }
    private func inviteCard(label: String, value: String) -> some View {
        Button {
            UIPasteboard.general.string = value
            showToast(label == "가족 초대 코드" ? "가족 초대 코드를 복사했어요." : "가족 초대 링크를 복사했어요.")
        } label: {
            VStack(spacing: 2) {
                Text(label).font(KIRITypography.caption).foregroundStyle(KIRIColor.Text.tertiary)
                HStack(spacing: 8) {
                    Text(value).font(label == "링크코드" ? KIRITypography.headingLarge : KIRITypography.bodyMedium).foregroundStyle(KIRIColor.Text.strong).lineLimit(1)
                    Image("family_code_copy")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                }
            }
            .frame(width: 311)
            .frame(height: 90)
            .frame(maxWidth: .infinity)
            .background(KIRIColor.Background.elevated)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

struct TasteTestView: View {
    private let activities = ["전시·문화", "팝업·행사", "공연", "맛집·카페", "산책·야외", "체험·놀거리"]
    private let spaces = ["실내", "야외", "상관없음"]
    private let amounts = ["가볍게", "적당히", "많이 움직여도 괜찮음"]
    private let costs = ["무료 위주", "부담 적게", "비용 상관없음"]
    private let durations = ["1시간 이내", "1~3시간", "반나절 이상", "상관없음"]
    @State private var selectedActivities: Set<String> = []
    @State private var space = ""
    @State private var amount = ""
    @State private var cost = ""
    @State private var duration = ""
    @State private var isLoading = false
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var toastMessage: String?
    @State private var toastIsError = false
    @State private var toastGeneration = 0

    // 다섯 선호 그룹 중 하나라도 선택하면 저장할 수 있습니다.
    // 선택하지 않은 그룹은 nil/빈 배열로 서버 계약에 맞춰 전달합니다.
    private var hasValidTasteSelection: Bool {
        !selectedActivities.isEmpty ||
        !space.isEmpty ||
        !amount.isEmpty ||
        !cost.isEmpty ||
        !duration.isEmpty
    }

    private var canSaveTaste: Bool {
        hasValidTasteSelection && !isSaving
    }

    private var currentNickname: String {
        AppSessionStore().nickname?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
            ? (AppSessionStore().nickname ?? "")
            : ""
    }

    var body: some View {
        ZStack { KIRIColor.Background.base.ignoresSafeArea()
            MyPageAppBar(title: "내 취향 설정") {
                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("\(currentNickname)님, 가족과 어떤 시간을\n함께하고 싶나요?")
                                .font(KIRITypography.title)
                                .fontWeight(.bold)
                                .foregroundStyle(KIRIColor.Text.strong)
                                .lineSpacing(0)
                            Text("내 취향을 바탕으로 우리 가족에게 어울리는 활동을 추천해드려요.")
                                .font(KIRITypography.bodySmall)
                                .foregroundStyle(KIRIColor.Text.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        preferenceSection("선호 활동 · 최대 3개", options: activities, selected: $selectedActivities, limit: 3)
                        preferenceSection("공간", options: spaces, selectedValue: $space)
                        preferenceSection("활동량", options: amounts, selectedValue: $amount)
                        preferenceSection("비용", options: costs, selectedValue: $cost)
                        preferenceSection("활동시간", options: durations, selectedValue: $duration)
                        if let errorMessage { Text(errorMessage).font(KIRITypography.caption).foregroundStyle(KIRIColor.Status.error) }
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 24)
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    VStack(spacing: 8) {
                        Button {
                            guard canSaveTaste else { return }
                            Task { await saveTaste() }
                        } label: {
                            Group {
                                if isSaving {
                                    ProgressView().tint(KIRIColor.Button.FilledAccent.contentDefault)
                                } else {
                                    Text("취향 저장하기")
                                }
                            }
                            .font(KIRITypography.button)
                            .fontWeight(.bold)
                            .foregroundStyle(canSaveTaste ? KIRIColor.Button.FilledAccent.contentDefault : KIRIColor.Button.FilledNeutral.contentDisabled)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(canSaveTaste ? KIRIColor.Button.FilledAccent.backgroundDefault : KIRIColor.Button.FilledAccent.backgroundDisabled)
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                        .disabled(!canSaveTaste)
                        .buttonStyle(.plain)

                        Text("다음 추천부터 반영돼요. 이미 제공된 주간 미션은 바뀌지 않아요.")
                            .font(KIRITypography.caption)
                            .foregroundStyle(KIRIColor.Text.tertiary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 12)
                    .padding(.bottom, 10)
                    .background(KIRIColor.Background.base)
                }
            }
        }
        .overlay(alignment: .top) {
            if let toastMessage {
                KIRIToast(message: toastMessage, isError: toastIsError)
                    .padding(.horizontal, 18)
                    .safeAreaPadding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .task { await loadTaste() }
    }

    private func preferenceSection(_ title: String, options: [String], selected: Binding<Set<String>>, limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(KIRITypography.bodyMedium).foregroundStyle(KIRIColor.Text.primary)
            TasteChipLayout {
                ForEach(options, id: \.self) { option in
                    Button {
                        if selected.wrappedValue.contains(option) { selected.wrappedValue.remove(option) }
                        else if selected.wrappedValue.count < limit { selected.wrappedValue.insert(option) }
                    } label: { chip(option, isSelected: selected.wrappedValue.contains(option)) }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func preferenceSection(_ title: String, options: [String], selectedValue: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(KIRITypography.bodyMedium).foregroundStyle(KIRIColor.Text.primary)
            TasteChipLayout {
                ForEach(options, id: \.self) { option in
                    Button {
                        // 단일 선택 그룹은 같은 항목을 다시 누르면 선택을 해제합니다.
                        selectedValue.wrappedValue = selectedValue.wrappedValue == option ? "" : option
                    } label: { chip(option, isSelected: selectedValue.wrappedValue == option) }.buttonStyle(.plain)
                }
            }
        }
    }

    private func chip(_ title: String, isSelected: Bool) -> some View {
        Text(title)
            .font(KIRITypography.bodySmallMedium)
            .fontWeight(.bold)
            .foregroundStyle(isSelected ? KIRIColor.Chip.contentSelected : KIRIColor.Chip.contentDefault)
            .padding(.horizontal, 16)
            .frame(height: 36)
            .background(isSelected ? KIRIColor.Chip.backgroundSelected : KIRIColor.Chip.backgroundDefault)
            .clipShape(Capsule())
    }

    private func loadTaste() async {
        guard !isLoading else { return }
        isLoading = true; defer { isLoading = false }
        do {
            let result = try await AuthService.shared.myTaste()
            guard result.isSet else { return }
            selectedActivities = Set((result.categories ?? []).compactMap { tasteCategoryLabel($0) })
            space = tasteSpaceLabel(result.indoorOutdoor)
            amount = tasteActivityLabel(result.activityLevel)
            cost = tastePriceLabel(result.priceLevel)
            duration = tasteDurationLabel(result.durationLevel)
        } catch { errorMessage = "취향을 불러오지 못했어요." }
    }

    private func saveTaste() async {
        guard canSaveTaste else { return }
        isSaving = true; defer { isSaving = false }
        do {
            _ = try await AuthService.shared.saveTaste(TasteRequest(
                categories: selectedActivities.compactMap(tasteCategoryRaw),
                indoorOutdoor: tasteSpaceRaw(space),
                activityLevel: tasteActivityRaw(amount),
                priceLevel: tastePriceRaw(cost),
                durationLevel: tasteDurationRaw(duration)
            ))
            errorMessage = nil
            showToast("취향을 저장했어요.")
        } catch {
            // 실패해도 현재 선택값은 유지해 즉시 재시도할 수 있습니다.
            errorMessage = nil
            showToast("취향을 저장하지 못했어요. 다시 시도해 주세요.", isError: true)
        }
    }

    private func showToast(_ message: String, isError: Bool = false) {
        toastGeneration += 1
        let generation = toastGeneration
        toastMessage = message
        toastIsError = isError
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            guard generation == toastGeneration else { return }
            withAnimation(.easeOut(duration: 0.2)) { toastMessage = nil }
        }
    }

    private func tasteCategoryLabel(_ raw: String) -> String? { ["EXHIBITION":"전시·문화", "POPUP":"팝업·행사", "PERFORMANCE":"공연", "FOOD_CAFE":"맛집·카페", "OUTDOOR":"산책·야외", "EXPERIENCE":"체험·놀거리"][raw] }
    private func tasteCategoryRaw(_ label: String) -> String? { ["전시·문화":"EXHIBITION", "팝업·행사":"POPUP", "공연":"PERFORMANCE", "맛집·카페":"FOOD_CAFE", "산책·야외":"OUTDOOR", "체험·놀거리":"EXPERIENCE"][label] }
    private func tasteSpaceLabel(_ raw: String?) -> String { ["INDOOR":"실내", "OUTDOOR":"야외"][raw ?? ""] ?? "상관없음" }
    private func tasteSpaceRaw(_ label: String) -> String? { ["실내":"INDOOR", "야외":"OUTDOOR"][label] }
    private func tasteActivityLabel(_ raw: String?) -> String { ["LIGHT":"가볍게", "MODERATE":"적당히", "ACTIVE":"많이 움직여도 괜찮음"][raw ?? ""] ?? "" }
    private func tasteActivityRaw(_ label: String) -> String? { ["가볍게":"LIGHT", "적당히":"MODERATE", "많이 움직여도 괜찮음":"ACTIVE"][label] }
    private func tastePriceLabel(_ raw: String?) -> String { ["FREE":"무료 위주", "LOW":"부담 적게"][raw ?? ""] ?? "비용 상관없음" }
    private func tastePriceRaw(_ label: String) -> String? { ["무료 위주":"FREE", "부담 적게":"LOW"][label] }
    private func tasteDurationLabel(_ raw: String?) -> String { ["WITHIN_1H":"1시간 이내", "H1_TO_3":"1~3시간", "HALF_DAY_PLUS":"반나절 이상"][raw ?? ""] ?? "상관없음" }
    private func tasteDurationRaw(_ label: String) -> String? { ["1시간 이내":"WITHIN_1H", "1~3시간":"H1_TO_3", "반나절 이상":"HALF_DAY_PLUS"][label] }
}

private struct TasteChipLayout: Layout {
    let spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        layout(proposal: proposal, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = layout(proposal: ProposedViewSize(width: bounds.width, height: bounds.height), subviews: subviews)
        for (index, origin) in result.origins.enumerated() {
            subviews[index].place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), anchor: .topLeading, proposal: ProposedViewSize(width: result.sizes[index].width, height: result.sizes[index].height))
        }
    }

    private func layout(proposal: ProposedViewSize, subviews: Subviews) -> (size: CGSize, origins: [CGPoint], sizes: [CGSize]) {
        let width = proposal.width ?? .infinity
        var origins: [CGPoint] = []
        var sizes: [CGSize] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0

        for subview in subviews {
            let size = subview.sizeThatFits(ProposedViewSize(width: nil, height: 36))
            if x > 0, x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            origins.append(CGPoint(x: x, y: y))
            sizes.append(size)
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
        }
        return (CGSize(width: width.isFinite ? width : x, height: y + rowHeight), origins, sizes)
    }
}

struct SuggestionView: View {
    @State private var text = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var photoImage: UIImage?
    @State private var isLoadingPhoto = false
    @State private var isSubmitting = false
    @State private var toastMessage: String?
    @State private var toastIsError = false
    @State private var toastGeneration = 0
    @FocusState private var isEditorFocused: Bool

    private var trimmedText: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var canSubmit: Bool {
        !trimmedText.isEmpty && text.count <= 500 && !isSubmitting && !isLoadingPhoto
    }

    var body: some View {
        ZStack {
            KIRIColor.Background.base.ignoresSafeArea()
            MyPageAppBar(title: "건의함") {
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("끼리가 더 발전할 수 있도록\n얘기해주세요!")
                            .font(KIRITypography.title)
                            .foregroundStyle(KIRIColor.Text.strong)
                            .padding(.top, 80)
                            .padding(.bottom, 32)

                        Text("내용")
                            .font(KIRITypography.headingSmall)
                            .foregroundStyle(KIRIColor.Text.strong)
                            .padding(.bottom, 8)
                        inputCard

                        Text("사진")
                            .font(KIRITypography.headingSmall)
                            .foregroundStyle(KIRIColor.Text.strong)
                            .padding(.top, 24)
                            .padding(.bottom, 8)
                        photoPicker

                        Text("관련 화면을 함께 보내주시면 도움이 돼요.")
                            .font(KIRITypography.caption)
                            .foregroundStyle(KIRIColor.Text.tertiary)
                            .padding(.horizontal, 18)
                            .padding(.top, 14)
                            .padding(.bottom, 24)
                    }
                    .padding(.horizontal, 18)
                }
                .scrollDismissesKeyboard(.interactively)
                .safeAreaInset(edge: .bottom, spacing: 0) { submitButton }
            }
            if let toastMessage {
                KIRIToast(message: toastMessage, isError: toastIsError)
                    .padding(.horizontal, 18)
                    .safeAreaPadding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
                    .zIndex(2)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: selectedPhoto) { _, item in
            guard let item else { return }
            Task { await loadPhoto(item) }
        }
    }

    private var inputCard: some View {
        ZStack(alignment: .topLeading) {
            TextEditor(text: $text)
                .focused($isEditorFocused)
                .font(KIRITypography.body)
                .foregroundStyle(KIRIColor.Text.strong)
                .scrollContentBackground(.hidden)
                .padding(.horizontal, 18)
                .padding(.top, 16)
                .padding(.bottom, 28)
                .frame(height: 149)
                .onChange(of: text) { _, value in
                    if value.count > 500 { text = String(value.prefix(500)) }
                }
            if text.isEmpty {
                Text("끼리를 사용하면서 말해주고 싶으셨던 점에 대해 자유롭게 얘기해주세요!")
                    .font(KIRITypography.body)
                    .foregroundStyle(KIRIColor.Text.tertiary)
                    .padding(.horizontal, 23)
                    .padding(.top, 24)
                    .allowsHitTesting(false)
            }
            Text("\(text.count)/500")
                .font(KIRITypography.caption)
                .foregroundStyle(text.count > 500 ? KIRIColor.Status.error : KIRIColor.Text.tertiary)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(.trailing, 23)
                .padding(.bottom, 14)
                .allowsHitTesting(false)
        }
        .background(KIRIColor.Background.secondary)
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }

    private var photoPicker: some View {
        Group {
            if let photoImage {
                ZStack(alignment: .topTrailing) {
                    Image(uiImage: photoImage)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 137, height: 137)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                    Button {
                        selectedPhoto = nil
                        photoData = nil
                        self.photoImage = nil
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 23))
                            .foregroundStyle(.white)
                            .padding(7)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("사진 삭제")
                }
                .frame(width: 137, height: 137)
            } else {
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    addPhotoTile
                }
                .disabled(isLoadingPhoto)
                .accessibilityLabel("사진 추가")
            }
        }
    }

    private var addPhotoTile: some View {
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(KIRIColor.Background.secondary)
                if isLoadingPhoto {
                    ProgressView().tint(KIRIColor.Primary.default)
                } else {
                    Image("figma_suggestion_add")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 24)
                }
            }
            .frame(width: 137, height: 137)
    }

    private var submitButton: some View {
        Button { submit() } label: {
            Text(isSubmitting ? "보내는 중…" : "의견 보내기")
                .font(KIRITypography.button)
                .foregroundStyle(canSubmit ? KIRIColor.Button.FilledAccent.contentDefault : KIRIColor.Button.FilledNeutral.contentDefault)
                .frame(maxWidth: .infinity)
                .frame(height: 54)
        }
        .buttonStyle(.plain)
        .disabled(!canSubmit)
        .background(canSubmit ? KIRIColor.Button.FilledAccent.backgroundDefault : KIRIColor.Button.FilledNeutral.backgroundDisabled)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .padding(.horizontal, 18)
        .padding(.top, 8)
        .padding(.bottom, 10)
        .background(KIRIColor.Background.base)
    }

    @MainActor
    private func loadPhoto(_ item: PhotosPickerItem) async {
        isLoadingPhoto = true
        defer { isLoadingPhoto = false }
        guard let data = try? await item.loadTransferable(type: Data.self),
              let image = UIImage(data: data) else {
            selectedPhoto = nil
            return
        }
        photoData = data
        photoImage = image
    }

    private func submit() {
        guard canSubmit else { return }
        isSubmitting = true
        Task { @MainActor in
            defer { isSubmitting = false }
            do {
                var imageKey: String?
                if let photoData {
                    guard let uploadData = UIImage(data: photoData)?.jpegData(compressionQuality: 0.85) else {
                        throw APIError.decodingFailed
                    }
                    let presigned = try await AuthService.shared.issuePresignedURL(contentType: "image/jpeg", contentLength: Int64(uploadData.count))
                    try await AuthService.shared.uploadImage(data: uploadData, to: presigned.presignedUrl, contentType: "image/jpeg")
                    imageKey = presigned.imageKey
                }
                _ = try await AuthService.shared.createSuggestion(content: trimmedText, imageKey: imageKey)
                text = ""
                selectedPhoto = nil
                photoData = nil
                photoImage = nil
                isEditorFocused = false
                showToast("의견을 보내주셔서 감사해요.")
            } catch {
                showToast("의견을 보내지 못했어요. 다시 시도해 주세요.", isError: true)
            }
        }
    }

    private func showToast(_ message: String, isError: Bool = false) {
        toastGeneration += 1
        let generation = toastGeneration
        toastMessage = message
        toastIsError = isError
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.2))
            guard generation == toastGeneration else { return }
            withAnimation(.easeOut(duration: 0.2)) { toastMessage = nil }
        }
    }
}
