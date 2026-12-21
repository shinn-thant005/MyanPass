package com.myanpass.ai;

import java.util.Locale;
import java.util.regex.Pattern;

/**
 * Shared normalization helper for Myanmar NRC identifiers and household serial numbers
 * used across both {@link FastApiHttpAiClient} and {@link MockRuleBasedAiClient}.
 */
public final class IdentifierNormalizer {

    private static final Pattern NRC_PATTERN = Pattern.compile(
            "^\\d{1,2}/[A-Za-z]{3,10}\\((?:Naing|Ei|Pye|Tha|N|E|P|T)\\)\\d{5,7}$",
            Pattern.CASE_INSENSITIVE
    );

    private IdentifierNormalizer() {
    }

    /**
     * Returns {@code true} when the whitespace-stripped string matches standard Myanmar NRC format
     * (e.g. {@code 12/TaMaNa(N)142856} or {@code 12/TaMaNa(Naing)142856}) case-insensitively.
     */
    public static boolean isNrcLike(String raw) {
        if (raw == null || raw.isBlank()) {
            return false;
        }
        String compact = raw.replaceAll("\\s+", "");
        return NRC_PATTERN.matcher(compact).matches();
    }

    /**
     * Strips all whitespace from an NRC string and normalizes citizenship tokens
     * ({@code (Naing)}→{@code (N)}, {@code (Ei)}→{@code (E)}, {@code (Pye)}→{@code (P)},
     * {@code (Tha)}→{@code (T)}) case-insensitively.
     */
    public static String normalizeNrc(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String compact = raw.replaceAll("\\s+", "");
        return compact
                .replaceAll("(?i)\\(Naing\\)", "(N)")
                .replaceAll("(?i)\\(Ei\\)", "(E)")
                .replaceAll("(?i)\\(Pye\\)", "(P)")
                .replaceAll("(?i)\\(Tha\\)", "(T)")
                .replaceAll("(?i)\\(n\\)", "(N)")
                .replaceAll("(?i)\\(e\\)", "(E)")
                .replaceAll("(?i)\\(p\\)", "(P)")
                .replaceAll("(?i)\\(t\\)", "(T)");
    }

    /**
     * Translates Myanmar digits ({@code ၀}–{@code ၉}) to ASCII digits ({@code 0}–{@code 9}).
     */
    public static String translateMyanmarDigits(String input) {
        if (input == null) {
            return null;
        }
        StringBuilder sb = new StringBuilder(input.length());
        for (int i = 0; i < input.length(); i++) {
            char c = input.charAt(i);
            if (c >= '၀' && c <= '၉') {
                sb.append((char) ('0' + (c - '၀')));
            } else {
                sb.append(c);
            }
        }
        return sb.toString();
    }

    /**
     * Translates ASCII digits ({@code 0}–{@code 9}) to Myanmar digits ({@code ၀}–{@code ၉}).
     */
    public static String toMyanmarDigits(String input) {
        if (input == null) {
            return null;
        }
        StringBuilder sb = new StringBuilder(input.length());
        for (int i = 0; i < input.length(); i++) {
            char c = input.charAt(i);
            if (c >= '0' && c <= '9') {
                sb.append((char) ('၀' + (c - '0')));
            } else {
                sb.append(c);
            }
        }
        return sb.toString();
    }

    /**
     * Returns {@code true} when {@code raw} matches any supported household serial format:
     * legacy {@code HH-101}, Form 66/6 Burmese prefix {@code တမန-၀၁၄၈၂၅} / {@code တမန-014825},
     * or slash-prefix {@code 12/TMN-004512}.
     */
    public static boolean isHouseholdSerialLike(String raw) {
        if (raw == null || raw.isBlank()) {
            return false;
        }
        String trimmed = raw.trim().replaceAll("\\s*-\\s*", "-");
        if (trimmed.matches("^[\\u1000-\\u109F]{2,6}-[0-9၀-၉]{3,10}$")) {
            return true;
        }
        String ascii = translateMyanmarDigits(trimmed).toUpperCase(Locale.ROOT);
        return ascii.matches("^HH[-\\s]?\\d{2,10}$")
                || ascii.matches("^\\d{1,2}/[A-Z]{2,6}-\\d{3,10}$")
                || ascii.matches("^\\d+$");
    }

    /**
     * Normalizes supported household serial formats without breaking legacy {@code HH-101}:
     * <ul>
     *   <li>{@code "101"}, {@code "HH101"}, {@code "HH 101"}, {@code "၁၀၁"} → {@code "HH-101"}</li>
     *   <li>{@code "တမန-၀၁၄၈၂၅"} / {@code "တမန - 014825"} → {@code "တမန-၀၁၄၈၂၅"}</li>
     *   <li>{@code "12/TMN-004512"} / {@code "12/tmn-၀၀၄၅၁၂"} → {@code "12/TMN-004512"}</li>
     * </ul>
     */
    public static String normalizeHouseholdSerial(String raw) {
        if (raw == null || raw.isBlank()) {
            return null;
        }
        String compactDash = raw.trim().replaceAll("\\s*-\\s*", "-");
        if (compactDash.matches("^[\\u1000-\\u109F]{2,6}-[0-9၀-၉]{3,10}$")) {
            int dash = compactDash.indexOf('-');
            return compactDash.substring(0, dash + 1) + toMyanmarDigits(compactDash.substring(dash + 1));
        }
        String translated = translateMyanmarDigits(compactDash).trim().toUpperCase(Locale.ROOT);
        if (translated.isEmpty()) {
            return null;
        }
        if (translated.matches("^\\d{1,2}/[A-Z]{2,6}-\\d{3,10}$")) {
            return translated;
        }
        if (translated.startsWith("HH-")) {
            String suffix = translated.substring(3).replaceAll("\\s+", "");
            return suffix.isEmpty() ? translated : "HH-" + suffix;
        }
        if (translated.matches("^HH\\s+\\d+$")) {
            return "HH-" + translated.substring(2).trim();
        }
        if (translated.startsWith("HH") && translated.length() > 2 && Character.isDigit(translated.charAt(2))) {
            return "HH-" + translated.substring(2);
        }
        if (translated.matches("\\d+")) {
            return "HH-" + translated;
        }
        return compactDash;
    }
}
