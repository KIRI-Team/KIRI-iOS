//
// MARK: - 파일 가이드
// 파일: Core/DesignSystem/KIRIColor.swift
// 담당 영역: 공통 컴포넌트·디자인 시스템·네트워크·저장소
// 주요 책임: 이 파일의 View·상태·서비스 연결을 담당합니다.
// UI 수정: 이 파일의 body와 private computed view의 frame, padding, spacing, font, color를 확인하세요.
// 데이터 흐름: 상위 라우터/화면에서 상태를 받고 하위 컴포넌트에 전달합니다.
// 주의: 공통 컴포넌트·네트워크·저장소 변경은 여러 화면에 영향을 줄 수 있습니다.
//

import SwiftUI
import UIKit

enum KIRIColor {

    // MARK: - Primitive Colors
    //
    // Source of Truth:
    // Figma → KIRI / Foundations → KIRI / Primitive
    //
    // Feature/View에서는 Primitive를 직접 사용하지 않고
    // Semantic 또는 Component Token을 사용한다.

    enum Primitive {

        // MARK: Neutral

        static let neutral0 = Color(hex: 0xFFFFFF)
        static let neutral50 = Color(hex: 0xF7F7F7)
        static let neutral100 = Color(hex: 0xEEEEEE)
        static let neutral200 = Color(hex: 0xD9D9D9)
        static let neutral300 = Color(hex: 0xB3B3B3)
        static let neutral400 = Color(hex: 0x8C8C8C)
        static let neutral500 = Color(hex: 0x737373)
        static let neutral600 = Color(hex: 0x595959)
        static let neutral700 = Color(hex: 0x404040)
        static let neutral800 = Color(hex: 0x333333)
        static let neutral850 = Color(hex: 0x2B2B2B)
        static let neutral900 = Color(hex: 0x242424)
        static let neutral950 = Color(hex: 0x1A1A1A)
        static let neutral1000 = Color(hex: 0x000000)

        // MARK: Green

        static let green50 = Color(hex: 0xF3FDE9)
        static let green100 = Color(hex: 0xE4FACB)
        static let green200 = Color(hex: 0xCDF6A5)
        static let green300 = Color(hex: 0xB6F17C)
        static let green400 = Color(hex: 0xA6ED62)
        static let green500 = Color(hex: 0x9BEA51)
        static let green600 = Color(hex: 0x85D641)
        static let green700 = Color(hex: 0x6DB530)
        static let green800 = Color(hex: 0x568F27)
        static let green900 = Color(hex: 0x3C641C)

        // MARK: Blue

        static let blue500 = Color(hex: 0x6BAAF2)
        static let blue900 = Color(hex: 0x20364F)

        // MARK: Red

        static let red500 = Color(hex: 0xF36B6B)
        static let red900 = Color(hex: 0x4A2424)

        // MARK: Yellow

        static let yellow500 = Color(hex: 0xF1C75B)
        static let yellow900 = Color(hex: 0x463A1D)

        // MARK: Alpha

        // Figma alpha/black-60의 실제 opacity는 0.70
        static let alphaBlack60 = neutral1000.opacity(0.70)

        // Figma 변수 이름은 white-05지만 실제 값은 10%
        static let alphaWhite05 = neutral0.opacity(0.10)

        static let alphaWhite08 = neutral0.opacity(0.08)
        static let alphaWhite12 = neutral0.opacity(0.12)

        static let alphaGreen10 = green500.opacity(0.10)

        // Figma 변수 이름은 green-16이지만 실제 값은 20%
        static let alphaGreen16 = green500.opacity(0.20)

        // Figma alpha/transparent 실제 값
        static let alphaTransparent = neutral1000.opacity(0.10)
    }

    // MARK: - Semantic Colors
    //
    // Source of Truth:
    // Figma → KIRI / Semantic → Dark

    enum Background {
        // Figma Semantic: kiri/bg/* (Handoff Light and Dark component modes).
        static let base = themed(light: 0xFFFFFE, dark: 0x252524)
        static let primary = themed(light: 0xF7F7F6, dark: 0x252524)
        static let secondary = themed(light: 0xEEEEED, dark: 0x2C2C2B)
        static let tertiary = themed(light: 0xD9D9D8, dark: 0x343433)
        static let elevated = themed(light: 0xFFFFFE, dark: 0x404140)

        static let green = themed(light: 0xF3FDE9, dark: 0x3C641C)
        static let greenSoft = themed(light: 0x9BEA51, dark: 0x9BEA51).opacity(0.20)

        static let transparent = Primitive.alphaTransparent
    }

    enum Border {
        static let subtle = themed(light: 0xEEEEED, dark: 0x343433)
        static let `default` = themed(light: 0xD9D9D8, dark: 0x404140)
        static let strong = themed(light: 0xB3B3B3, dark: 0x595A59)
        static let transparent = Primitive.alphaTransparent
    }

    enum Divider {
        static let `default` = themed(light: 0xEEEEED, dark: 0x343433)
    }

    enum Focus {
        static let ring = Primitive.green300
    }

    enum Icon {
        static let primary = themed(light: 0x1A1A1A, dark: 0xD9D9D8)
        static let secondary = themed(light: 0x737473, dark: 0x8C8C8C)
        static let disabled = themed(light: 0xB3B3B3, dark: 0x737473)

        static let accent = themed(light: 0x559A27, dark: 0x9BEA51)
        static let strong = themed(light: 0x000000, dark: 0xF7F7F6)
        static let onGreen = Primitive.neutral950
    }

    enum Primary {
        static let `default` = themed(light: 0x94DF4C, dark: 0x9BEA51)
        static let pressed = Primitive.green600
        static let disabled = Primitive.green800
        static let container = Background.greenSoft
    }

    enum State {
        static let overlay = Primitive.alphaBlack60
        static let pressed = themed(light: 0x000000, dark: 0xFFFFFF).opacity(20.0 / 255.0)
        static let selected = Primitive.alphaWhite12
        static let greenPressed = Background.greenSoft
    }

    enum Status {
        static let success = Primitive.green500
        static let successBackground = Primitive.alphaGreen10

        static let warning = Primitive.yellow500
        static let warningBackground = Primitive.yellow900

        static let error = Primitive.red500
        static let errorBackground = Primitive.red900

        static let info = Primitive.blue500
        static let infoBackground = Primitive.blue900
    }

    enum Text {
        static let strong = themed(light: 0x000000, dark: 0xF7F7F6)
        static let primary = themed(light: 0x1A1A1A, dark: 0xEEEEED)
        static let secondary = themed(light: 0x404140, dark: 0xD9D9D8)
        static let tertiary = themed(light: 0x595A59, dark: 0xB3B3B3)
        static let disabled = themed(light: 0x8C8C8C, dark: 0x8C8C8C)

        static let accent = themed(light: 0x38741C, dark: 0x9BEA51)

        static let onGreen = Primitive.neutral950
        static let inverse = Primitive.neutral950
    }

    // MARK: - Component Colors
    //
    // Source of Truth:
    // Figma → KIRI / Component → Dark

    enum Button {

        enum FilledAccent {
            static let backgroundDefault = Primary.default
            // Figma KIRI/Button disabled dark mode: #343433 / #8C8C8C.
            // Keep the disabled state opaque so the accent green is never
            // visible through the button.
            static let backgroundDisabled = themed(light: 0xD9D9D8, dark: 0x343433)
            static let backgroundPressed = Primary.pressed

            static let contentDefault = Text.onGreen
            static let contentDisabled = Text.disabled
            static let contentPressed = Text.onGreen
        }

        enum FilledNeutral {
            static let backgroundDefault = Background.elevated
            static let backgroundDisabled = Background.secondary
            static let backgroundPressed = State.pressed

            static let contentDefault = Text.primary
            static let contentDisabled = Text.disabled
            static let contentPressed = Text.primary
        }

        enum Ghost {
            static let backgroundDefault = Background.transparent
            static let backgroundDisabled = Background.transparent
            static let backgroundPressed = State.greenPressed

            static let contentDefault = Text.accent
            static let contentDisabled = Text.disabled
            static let contentPressed = Text.accent
        }
    }

    enum Card {
        static let backgroundDefault = Background.primary
        static let backgroundDisabled = Background.primary
        static let backgroundPressed = State.pressed
        static let backgroundSelected = Background.primary

        static let borderDefault = Border.default
        static let borderDisabled = Border.subtle
        static let borderPressed = Border.strong
        static let borderSelected = Primary.default
    }

    enum Chip {
        static let backgroundDefault = Background.tertiary
        static let backgroundDisabled = Background.primary
        static let backgroundPressed = State.pressed
        static let backgroundSelected = themed(
            light: 0xE4FACB,
            dark: 0x9BEA51,
            alpha: 0.20
        )

        static let borderDefault = Border.default
        static let borderDisabled = Border.subtle
        static let borderPressed = Border.strong
        static let borderSelected = Primary.default

        static let contentDefault = Text.secondary
        static let contentDisabled = Text.disabled
        static let contentPressed = Text.strong
        static let contentSelected = Text.accent
    }

    enum Input {
        static let backgroundDefault = Background.secondary
        static let backgroundDisabled = Background.primary
        static let backgroundError = Background.secondary
        static let backgroundFilled = Background.secondary
        static let backgroundFocus = Background.secondary

        static let borderDefault = themed(light: 0xD9D9D8, dark: 0x737473)
        static let borderDisabled = Border.subtle
        static let borderError = Status.error
        static let borderFilled = themed(light: 0xD9D9D8, dark: 0x737473)
        static let borderFocus = Primary.default

        static let contentDefault = Text.primary
        static let contentDisabled = Text.disabled
        static let contentError = Text.primary
        static let contentFilled = Text.primary
        static let contentFocus = Text.primary

        static let helperDefault = Text.tertiary
        static let helperDisabled = Text.disabled
        static let helperError = Status.error
        static let helperFilled = Text.tertiary
        static let helperFocus = Text.tertiary

        static let placeholderDefault = Text.secondary
        static let placeholderDisabled = Text.disabled
        static let placeholderError = Text.secondary
        static let placeholderFocus = Text.secondary
    }

    enum Navigation {

        enum Bar {
            // Figma KIRI/Bottom Navigation Light: #FFFFFE.
            // Figma dark semantic token: #404140. The component has no stroke.
            static let background = themed(light: 0xFFFFFE, dark: 0x404140)
            static let shadow = Primitive.neutral1000.opacity(0.12156862745)
        }

        enum Item {
            // Figma Light selected pill and semantic icon/label colors.
            // Figma uses the same selected pill in both themes.
            static let backgroundActive = themed(light: 0xF7F7F7, dark: 0xF7F7F7)
            static let backgroundDefault = Background.transparent
            static let backgroundDisabled = Background.transparent
            static let backgroundPressed = State.pressed

            static let contentActive = themed(light: 0x38741C, dark: 0x9BEA51)
            static let contentDefault = themed(light: 0x595A59, dark: 0xB3B3B3)
            static let contentDisabled = Text.disabled
            static let contentPressed = Text.primary

            static let iconActive = themed(light: 0x559A27, dark: 0x9BEA51)
            static let iconDefault = themed(light: 0x737473, dark: 0x8C8C8C)
        }
    }

    enum Tab {
        static let contentActive = Text.strong
        static let contentDefault = Text.tertiary
        static let contentDisabled = Text.disabled
        static let contentPressed = Text.primary

        static let indicatorActive = Text.strong
        static let indicatorDefault = Background.transparent
        static let indicatorDisabled = Background.transparent
        static let indicatorPressed = State.pressed
    }

    // MARK: - Legacy Compatibility
    //
    // 기존 화면 마이그레이션용.
    // 신규 화면에서는 Semantic / Component Token을 사용한다.

    static let background = Background.base
    static let surface = Input.backgroundDefault
    static let disabled = Button.FilledNeutral.backgroundDisabled

    static let textPrimary = Text.primary
    static let textSecondary = Text.secondary
    static let textTertiary = Text.tertiary

    static let selectedBackground = Primitive.neutral50
    static let selectedText = Primitive.neutral900

    static let white = Primitive.neutral0
    static let black = Primitive.neutral1000
}

private func themed(light: UInt32, dark: UInt32) -> Color {
    themed(light: light, dark: dark, alpha: 1)
}

private func themed(light: UInt32, dark: UInt32, alpha: CGFloat) -> Color {
    Color(uiColor: UIColor { traits in
        let value = traits.userInterfaceStyle == .dark ? dark : light
        return UIColor(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: alpha
        )
    })
}

// MARK: - Hex Color

private extension Color {

    init(hex: UInt32, opacity: Double = 1.0) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: opacity
        )
    }
}
