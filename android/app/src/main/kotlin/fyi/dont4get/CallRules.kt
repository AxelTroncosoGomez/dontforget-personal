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

    fun defaultRules(): List<BlockRule> =
        listOf(BlockRule(RuleType.PREFIX, "+56 600 723"))

    fun normalize(raw: String?): String {
        var digits = raw.orEmpty().filter { it.isDigit() }
        if (digits.startsWith("0056")) {
            digits = digits.removePrefix("00")
        }
        return digits
    }

    fun shouldBlock(raw: String?, rules: List<BlockRule>): Boolean =
        firstMatch(raw, rules) != null

    fun firstMatch(raw: String?, rules: List<BlockRule>): BlockRule? {
        val digits = normalize(raw)
        if (digits.isEmpty()) {
            return null
        }
        return rules.firstOrNull { matches(digits, it) }
    }

    fun matches(numberDigits: String, rule: BlockRule): Boolean {
        if (numberDigits.isEmpty()) {
            return false
        }
        val incoming = numberVariants(numberDigits)
        return when (rule.type) {
            RuleType.EXACT -> {
                val patterns = digitPatternVariants(rule.pattern)
                patterns.any { pattern -> incoming.any { it == pattern } }
            }
            RuleType.PREFIX -> {
                val patterns = digitPatternVariants(rule.pattern)
                patterns.any { pattern ->
                    pattern.isNotEmpty() && incoming.any { it.startsWith(pattern) }
                }
            }
            RuleType.WILDCARD -> {
                val patterns = wildcardPatternVariants(rule.pattern)
                patterns.any { pattern ->
                    pattern.any { it.isDigit() } && incoming.any { globMatches(pattern, it) }
                }
            }
        }
    }

    private fun digitPatternVariants(raw: String?): Set<String> {
        val digits = normalize(raw)
        if (digits.isEmpty()) {
            return emptySet()
        }
        return numberVariants(digits)
    }

    private fun wildcardPatternVariants(raw: String?): Set<String> {
        val cleaned = buildString {
            for (ch in raw.orEmpty()) {
                if (ch.isDigit() || ch == '*' || ch == '?') {
                    append(ch)
                }
            }
        }
        if (cleaned.isEmpty()) {
            return emptySet()
        }
        val normalized = if (cleaned.startsWith("0056")) cleaned.removePrefix("00") else cleaned
        val variants = linkedSetOf(normalized)
        if (normalized.startsWith(CHILE_COUNTRY_CODE) && normalized.length > 2) {
            val stripped = normalized.substring(2)
            if (stripped.any { it.isDigit() }) {
                variants.add(stripped)
            }
        } else if (normalized.startsWith("9")) {
            variants.add(CHILE_COUNTRY_CODE + normalized)
        }
        return variants
    }

    private fun numberVariants(digits: String): Set<String> {
        val variants = linkedSetOf(digits)
        if (digits.startsWith(CHILE_COUNTRY_CODE) && digits.length > 2) {
            variants.add(digits.substring(2))
        } else if (digits.length == 9) {
            variants.add(CHILE_COUNTRY_CODE + digits)
        }
        return variants
    }

    private fun globMatches(pattern: String, value: String): Boolean {
        val regex = StringBuilder("^")
        for (ch in pattern) {
            when (ch) {
                '*' -> regex.append(".*")
                '?' -> regex.append('.')
                '.', '\\', '+', '(', ')', '[', ']', '{', '}', '^', '$', '|' ->
                    regex.append('\\').append(ch)
                else -> regex.append(ch)
            }
        }
        regex.append('$')
        return Regex(regex.toString()).matches(value)
    }
}
