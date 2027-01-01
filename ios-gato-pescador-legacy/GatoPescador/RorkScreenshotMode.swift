// LEGACY_DISABLED: original SwiftUI/iOS18 implementation kept for reference. Not compiled in iOS 9 legacy target.
#if false
import SwiftUI
#if os(watchOS)
import WatchKit
#endif

enum RorkScreenshotMode {
    #if DEBUG && targetEnvironment(simulator)
    static let scenario = UserDefaults.standard.string(forKey: "RORK_SCREENSHOT_SCENARIO")
    static let target = UserDefaults.standard.string(forKey: "RORK_SCREENSHOT_TARGET")
    #else
    static let scenario: String? = nil
    static let target: String? = nil
    #endif
}

extension View {
    func screenshotScreen(_ target: String, scenario: String) -> some View {
        #if DEBUG && targetEnvironment(simulator)
        overlay(alignment: .topLeading) {
            if RorkScreenshotMode.scenario == scenario {
                #if os(watchOS)
                GeometryReader { proxy in
                    let frame = proxy.frame(in: .global)
                    let screen = WKInterfaceDevice.current().screenBounds
                    if !frame.intersection(screen).isEmpty {
                        VStack(spacing: 0) {
                            Color.clear.frame(width: 4, height: 4)
                                .accessibilityElement()
                                .accessibilityIdentifier("rork.screenshot.ready.\(scenario)")
                            if RorkScreenshotMode.target == target {
                                Color.clear.frame(width: 4, height: 4)
                                    .accessibilityElement()
                                    .accessibilityLabel("rork.screenshot.target.\(target)")
                            }
                        }
                        .offset(x: -frame.minX, y: screen.height - frame.minY - 8)
                    }
                }
                .allowsHitTesting(false)
                .environment(\.layoutDirection, .leftToRight)
                #else
                VStack(spacing: 0) {
                    Color.clear.frame(width: 2, height: 2)
                        .accessibilityElement()
                        .accessibilityIdentifier("rork.screenshot.ready.\(scenario)")
                    if RorkScreenshotMode.target == target {
                        Color.clear.frame(width: 2, height: 2)
                            .accessibilityElement()
                            .accessibilityLabel("rork.screenshot.target.\(target)")
                    }
                }
                #endif
            }
        }
        #else
        self
        #endif
    }
}

#endif
