package fyi.dont4get

enum class RuleType(val wire: String) {
    EXACT("exact"),
    PREFIX("prefix"),
    WILDCARD("wildcard");

    companion object {
        fun fromWire(value: String?): RuleType? = entries.firstOrNull { it.wire == value }
    }
}

data class BlockRule(val type: RuleType, val pattern: String)

object CallRules {
    private const val CHILE_COUNTRY_CODE = "56"
    private const val CHILE_FULL_LENGTH = 11
    private const val NATIONAL_LENGTH = 9
    private const val MIN_LOOSE_DIGITS = 6

    fun defaultRules(): List<BlockRule> =
        listOf(BlockRule(RuleType.PREFIX, "+56 600 723"))

    fun normalize(raw: String?): String {
        val digits = raw.orEmpty().filter { it.isDigit() }
        return if (digits.startsWith("0056")) digits.removePrefix("00") else digits
    }

    fun shouldBlock(raw: String?, rules: List<BlockRule>): Boolean =
        firstMatch(raw, rules) != null

    fun firstMatch(raw: String?, rules: List<BlockRule>): BlockRule? {
        if (normalize(raw).isEmpty()) {
            return null
        }
        return rules.firstOrNull { matches(raw, it) }
    }

    fun matches(raw: String?, rule: BlockRule): Boolean {
        val incoming = canonicalNumber(raw)
        if (incoming.isEmpty()) {
            return false
        }
        return patternVariants(rule).any { pattern ->
            when (rule.type) {
                RuleType.EXACT -> incoming == pattern
                RuleType.PREFIX -> incoming.startsWith(pattern)
                RuleType.WILDCARD -> globMatches(pattern, incoming)
            }
        }
    }

    // Full number with country code. Numbers without one are treated as Chilean.
    private fun canonicalNumber(raw: String?): String {
        val digits = raw.orEmpty().filter { it.isDigit() }
        return when {
            digits.isEmpty() -> ""
            digits.startsWith("00") -> digits.removePrefix("00")
            raw.orEmpty().trim().startsWith("+") -> digits
            digits.startsWith(CHILE_COUNTRY_CODE) && digits.length >= CHILE_FULL_LENGTH -> digits
            else -> CHILE_COUNTRY_CODE + digits
        }
    }

    private fun patternVariants(rule: BlockRule): Set<String> {
        val wildcard = rule.type == RuleType.WILDCARD
        val cleaned = rule.pattern.filter { it.isDigit() || (wildcard && (it == '*' || it == '?')) }
        if (cleaned.none { it.isDigit() }) {
            return emptySet()
        }
        val international = rule.pattern.trim().startsWith("+") || cleaned.startsWith("00")
        val body = if (cleaned.startsWith("00")) cleaned.removePrefix("00") else cleaned
        val variants = linkedSetOf<String>()
        if (international || body.startsWith("*") || body.startsWith(CHILE_COUNTRY_CODE)) {
            variants.add(body)
        }
        if (!international) {
            variants.add(CHILE_COUNTRY_CODE + body)
            if (body.length > NATIONAL_LENGTH) {
                variants.add(body)
            }
        }
        // Some carriers send "+600..." without the country code. Short patterns are
        // left out because "+56 9" would then match foreign numbers such as "+91...".
        val national = if (international) body.removePrefix(CHILE_COUNTRY_CODE) else body
        val isChilean = !international || body.startsWith(CHILE_COUNTRY_CODE)
        if (isChilean && national.takeWhile { it.isDigit() }.length >= MIN_LOOSE_DIGITS) {
            variants.add(national)
        }
        return variants.filterTo(linkedSetOf()) { variant -> variant.any { it.isDigit() } }
    }

    private fun globMatches(pattern: String, value: String): Boolean {
        val regex = pattern.map { ch ->
            when (ch) {
                '*' -> ".*"
                '?' -> "."
                else -> ch.toString()
            }
        }.joinToString("")
        return Regex(regex).matches(value)
    }
}
