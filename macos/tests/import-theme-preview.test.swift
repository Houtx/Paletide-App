import Foundation

@main
struct ImportThemePreviewTest {
  static func main() {
    let safeAreaDetails = ThemeSafeArea.allCases.map(\.detail)
    precondition(safeAreaDetails.allSatisfy { !$0.isEmpty }, "Every content position needs help text.")
    precondition(Set(safeAreaDetails).count == ThemeSafeArea.allCases.count, "Content position help must be specific.")
    precondition(ThemeSafeArea.left.previewPlacement == .leading)
    precondition(ThemeSafeArea.right.previewPlacement == .trailing)
    precondition(ThemeSafeArea.center.previewPlacement == .center)
    precondition(ThemeSafeArea.none.previewPlacement == .unreserved)
    precondition(ThemeSafeArea.auto.previewPlacement == .automatic)
    precondition(ThemeSafeArea.auto.resolved(using: .left) == .left)
    precondition(ThemeSafeArea.auto.resolved(using: .right) == .right)
    precondition(ThemeSafeArea.auto.resolved(using: nil) == .center)

    let automaticLeftFocus = ThemeSafeArea.auto.previewFocus(
      automaticFocus: true,
      manualX: 0.2,
      manualY: 0.3,
      inferredSafeArea: .left,
      inferredX: 0.7,
      inferredY: 0.6
    )
    precondition(automaticLeftFocus == ThemePreviewFocus(x: 1, y: 0.6))
    let manualFocus = ThemeSafeArea.none.previewFocus(
      automaticFocus: false,
      manualX: 0.2,
      manualY: 0.8,
      inferredSafeArea: .right,
      inferredX: 0.3,
      inferredY: 0.4
    )
    precondition(manualFocus == ThemePreviewFocus(x: 0.2, y: 0.8))

    let appearanceDetails = ThemeAppearance.allCases.map(\.detail)
    precondition(appearanceDetails.allSatisfy { !$0.isEmpty })
    precondition(Set(appearanceDetails).count == ThemeAppearance.allCases.count)

    let portraitRatio = 0.8
    let ordinaryRatio = 1.6
    let wideRatio = 1.8
    let ultraWideRatio = 2.3
    precondition(ThemeTaskMode.auto.resolved(forAspectRatio: ordinaryRatio) == .ambient)
    precondition(ThemeTaskMode.auto.resolved(forAspectRatio: ultraWideRatio) == .banner)
    precondition(ThemeTaskMode.ambient.previewStyle(forAspectRatio: ordinaryRatio) == .taskBackground)
    precondition(ThemeTaskMode.ambient.previewStyle(forAspectRatio: wideRatio) == .windowBackground)
    precondition(ThemeTaskMode.banner.previewStyle(forAspectRatio: portraitRatio) == .topBanner)
    precondition(ThemeTaskMode.banner.previewStyle(forAspectRatio: ordinaryRatio) == .topBanner)
    precondition(ThemeTaskMode.banner.previewStyle(forAspectRatio: wideRatio) == .topBanner)
    precondition(ThemeTaskMode.auto.previewStyle(forAspectRatio: ultraWideRatio) == .topBanner)
    precondition(ThemeTaskMode.off.previewStyle(forAspectRatio: ordinaryRatio) == .hidden)

    let taskDetails = ThemeTaskMode.allCases.map { $0.detail(forAspectRatio: wideRatio) }
    precondition(taskDetails.allSatisfy { !$0.isEmpty }, "Every task background mode needs help text.")
    precondition(Set(taskDetails).count == ThemeTaskMode.allCases.count, "Task background help must be specific.")
    precondition(ThemeTaskMode.banner.detail(forAspectRatio: wideRatio).contains("只显示在任务页顶部"))
    precondition(ThemeTaskMode.off.detail(forAspectRatio: wideRatio).contains("首页仍会显示"))

    print("PASS: import theme preview semantics match runtime layout modes.")
  }
}
