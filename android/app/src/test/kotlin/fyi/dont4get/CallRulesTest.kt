package fyi.dont4get

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class CallRulesTest {
    private val defaultRules = CallRules.defaultRules()

    @Test
    fun defaultRuleBlocksE164Number() {
        assertTrue(CallRules.shouldBlock("+56600723123", defaultRules))
    }

    @Test
    fun defaultRuleBlocksNumberWithoutCountryCode() {
        assertTrue(CallRules.shouldBlock("600723123", defaultRules))
    }

    @Test
    fun defaultRuleBlocksFormattedNumber() {
        assertTrue(CallRules.shouldBlock("+56 600 723 123", defaultRules))
    }

    @Test
    fun defaultRuleBlocksInternationalPrefix() {
        assertTrue(CallRules.shouldBlock("0056600723123", defaultRules))
    }

    @Test
    fun defaultRuleAllowsRegularMobileNumber() {
        assertFalse(CallRules.shouldBlock("+56912345678", defaultRules))
    }

    @Test
    fun defaultRuleAllowsSimilarPrefixWithDifferentLastDigit() {
        assertFalse(CallRules.shouldBlock("56600724123", defaultRules))
        assertFalse(CallRules.shouldBlock("600724123", defaultRules))
    }

    @Test
    fun allowsEmptyAndNullNumbers() {
        assertFalse(CallRules.shouldBlock(null, defaultRules))
        assertFalse(CallRules.shouldBlock("", defaultRules))
    }

    @Test
    fun exactRuleMatchesCountryCodeAndNationalFormats() {
        val rules = listOf(BlockRule(RuleType.EXACT, "+56 9 1234 5678"))
        assertTrue(CallRules.shouldBlock("+56912345678", rules))
        assertTrue(CallRules.shouldBlock("912345678", rules))
        assertTrue(CallRules.shouldBlock("0056 9 1234 5678", rules))
        assertFalse(CallRules.shouldBlock("+56912345679", rules))
        assertFalse(CallRules.shouldBlock("+5691234567", rules))
    }

    @Test
    fun exactRuleDoesNotMatchPartialNumber() {
        val rules = listOf(BlockRule(RuleType.EXACT, "600723123"))
        assertTrue(CallRules.shouldBlock("+56600723123", rules))
        assertFalse(CallRules.shouldBlock("+566007231234", rules))
    }

    @Test
    fun prefixRuleMatchesNationalAndInternationalNumbers() {
        val rules = listOf(BlockRule(RuleType.PREFIX, "600723"))
        assertTrue(CallRules.shouldBlock("600723999", rules))
        assertTrue(CallRules.shouldBlock("+56600723999", rules))
        assertFalse(CallRules.shouldBlock("+56960072399", rules))
    }

    @Test
    fun wildcardRuleMatchesPatternWithStar() {
        val rules = listOf(BlockRule(RuleType.WILDCARD, "+56 600 723 *"))
        assertTrue(CallRules.shouldBlock("+56600723123", rules))
        assertTrue(CallRules.shouldBlock("600723123", rules))
        assertFalse(CallRules.shouldBlock("+56600724123", rules))
    }

    @Test
    fun wildcardRuleSupportsQuestionMark() {
        val rules = listOf(BlockRule(RuleType.WILDCARD, "600723???"))
        assertTrue(CallRules.shouldBlock("600723123", rules))
        assertFalse(CallRules.shouldBlock("6007231234", rules))
    }

    @Test
    fun emptyRulesBlockNothing() {
        assertFalse(CallRules.shouldBlock("+56600723123", emptyList()))
    }

    @Test
    fun firstMatchReturnsTheMatchingRule() {
        val rules = listOf(
            BlockRule(RuleType.PREFIX, "+56 600 723"),
            BlockRule(RuleType.EXACT, "+56 9 3374 2562")
        )
        val matched = CallRules.firstMatch("933742562", rules)
        assertEquals(RuleType.EXACT, matched?.type)
        assertEquals("+56 9 3374 2562", matched?.pattern)
        assertNull(CallRules.firstMatch("+56900000000", rules))
    }

    @Test
    fun shortChileanPrefixDoesNotMatchForeignNumbers() {
        val mobiles = listOf(BlockRule(RuleType.PREFIX, "+56 9"))
        assertTrue(CallRules.shouldBlock("+56912345678", mobiles))
        assertTrue(CallRules.shouldBlock("912345678", mobiles))
        assertFalse(CallRules.shouldBlock("+919876543210", mobiles))
        assertFalse(CallRules.shouldBlock("00919876543210", mobiles))
        val santiago = listOf(BlockRule(RuleType.PREFIX, "2"))
        assertTrue(CallRules.shouldBlock("+56223456789", santiago))
        assertFalse(CallRules.shouldBlock("+27821234567", santiago))
    }

    @Test
    fun defaultRuleBlocksNumberWithPlusButNoCountryCode() {
        assertTrue(CallRules.shouldBlock("+600723123", defaultRules))
    }

    @Test
    fun foreignRulesMatchOnlyTheirCountry() {
        val rules = listOf(BlockRule(RuleType.PREFIX, "+1 800"))
        assertTrue(CallRules.shouldBlock("+18005551234", rules))
        assertFalse(CallRules.shouldBlock("+56180055512", rules))
    }

    @Test
    fun wildcardRuleMatchesEnding() {
        val rules = listOf(BlockRule(RuleType.WILDCARD, "*1234"))
        assertTrue(CallRules.shouldBlock("+56955551234", rules))
        assertTrue(CallRules.shouldBlock("+34955551234", rules))
        assertFalse(CallRules.shouldBlock("+56955551235", rules))
    }
}
