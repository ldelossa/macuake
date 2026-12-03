import Testing
import CoreGraphics
@testable import Macuake

@Suite(.serialized)
struct TabStripLayoutTests {

    // MARK: - tabWidth

    @Test func tabWidth_betweenMinAndMax_usesIdeal() {
        // 5 tabs in a 600pt viewport: (600 - 4 - 4) / 5 == 118.4
        let width = TabStripLayout.tabWidth(viewportWidth: 600, tabCount: 5)
        #expect(abs(width - 118.4) < 0.01)
    }

    @Test func tabWidth_manyTabs_clampsToMin() {
        let width = TabStripLayout.tabWidth(viewportWidth: 300, tabCount: 10)
        #expect(width == TabStripLayout.minTabWidth)
    }

    @Test func tabWidth_fewTabs_clampsToMax() {
        let width = TabStripLayout.tabWidth(viewportWidth: 1000, tabCount: 2)
        #expect(width == TabStripLayout.maxTabWidth)
    }

    @Test func tabWidth_zeroTabs_isZero() {
        #expect(TabStripLayout.tabWidth(viewportWidth: 600, tabCount: 0) == 0)
    }

    @Test func tabWidth_nonPositiveViewport_isZero() {
        #expect(TabStripLayout.tabWidth(viewportWidth: 0, tabCount: 3) == 0)
        #expect(TabStripLayout.tabWidth(viewportWidth: -50, tabCount: 3) == 0)
    }

    // MARK: - contentWidth

    @Test func contentWidth_sumsTabsSpacingAndPadding() {
        let width = TabStripLayout.contentWidth(tabCount: 5, tabWidth: 100)
        // 4 leading + 5*100 + 4*1 spacing
        #expect(width == 508)
    }

    @Test func contentWidth_zeroTabs_isZero() {
        #expect(TabStripLayout.contentWidth(tabCount: 0, tabWidth: 100) == 0)
    }

    // MARK: - overflows

    @Test func overflows_whenMinWidthCannotFit() {
        #expect(TabStripLayout.overflows(viewportWidth: 300, tabCount: 10))
    }

    @Test func doesNotOverflow_whenTabsFit() {
        #expect(!TabStripLayout.overflows(viewportWidth: 1000, tabCount: 2))
    }

    @Test func doesNotOverflow_whenIdealIsExactlyMin() {
        // ideal == min (108): (108 * 3) + 4 leading + 2 spacing == 330
        #expect(!TabStripLayout.overflows(viewportWidth: 330, tabCount: 3))
    }

    @Test func overflows_whenIdealJustBelowMin() {
        #expect(TabStripLayout.overflows(viewportWidth: 329, tabCount: 3))
    }

    @Test func overflows_zeroTabs_isFalse() {
        #expect(!TabStripLayout.overflows(viewportWidth: 300, tabCount: 0))
    }

    // MARK: - maxScrollOffset

    @Test func maxScrollOffset_isContentMinusViewport() {
        // 10 tabs at 108: content = 4 + 1080 + 9 = 1093; viewport 300 -> 793
        let offset = TabStripLayout.maxScrollOffset(tabCount: 10, tabWidth: 108, viewportWidth: 300)
        #expect(abs(offset - 793) < 0.01)
    }

    @Test func maxScrollOffset_isZeroWhenContentFits() {
        #expect(TabStripLayout.maxScrollOffset(tabCount: 2, tabWidth: 170, viewportWidth: 1000) == 0)
    }

    // MARK: - clampedOffset

    @Test func clampedOffset_clampsToRange() {
        #expect(TabStripLayout.clampedOffset(proposed: -20, tabCount: 10, tabWidth: 108, viewportWidth: 300) == 0)
        let max = TabStripLayout.maxScrollOffset(tabCount: 10, tabWidth: 108, viewportWidth: 300)
        #expect(TabStripLayout.clampedOffset(proposed: 100_000, tabCount: 10, tabWidth: 108, viewportWidth: 300) == max)
    }

    // MARK: - reveal

    @Test func reveal_rightHiddenTab_scrollsToTrailingEdge() {
        // 10 tabs at 108, viewport 300. Tab 5 leading = 4 + 5*109 = 549, trailing = 657.
        let offset = TabStripLayout.offset(toRevealTabAt: 5, tabCount: 10, tabWidth: 108, viewportWidth: 300, currentOffset: 0)
        #expect(abs(offset - 357) < 0.01)
    }

    @Test func reveal_leftHiddenTab_scrollsToLeadingEdge() {
        // Tab 0 leading = 4, trailing = 112. Current offset 500 hides it on the left.
        let offset = TabStripLayout.offset(toRevealTabAt: 0, tabCount: 10, tabWidth: 108, viewportWidth: 300, currentOffset: 500)
        #expect(abs(offset - 4) < 0.01)
    }

    @Test func reveal_visibleTab_keepsOffset() {
        let offset = TabStripLayout.offset(toRevealTabAt: 5, tabCount: 10, tabWidth: 108, viewportWidth: 300, currentOffset: 400)
        #expect(offset == 400)
    }

    @Test func reveal_invalidIndex_keepsOffset() {
        #expect(TabStripLayout.offset(toRevealTabAt: 99, tabCount: 10, tabWidth: 108, viewportWidth: 300, currentOffset: 40) == 40)
    }

    @Test func reveal_neverExceedsMaxOffset() {
        let offset = TabStripLayout.offset(toRevealTabAt: 9, tabCount: 10, tabWidth: 108, viewportWidth: 300, currentOffset: 0)
        let max = TabStripLayout.maxScrollOffset(tabCount: 10, tabWidth: 108, viewportWidth: 300)
        #expect(offset <= max)
    }
}
