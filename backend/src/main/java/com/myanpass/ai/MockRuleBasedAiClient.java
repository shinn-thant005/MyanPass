package com.myanpass.ai;

import com.myanpass.domain.AiStatus;
import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.Severity;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CrossCheckFindingDto;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.dto.ParsedIntentDto;
import com.myanpass.dto.QueryFilterDto;

import java.time.Instant;
import java.time.LocalDate;
import java.time.Period;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Deterministic rule-based implementation active by default ({@code app.ai.mode=mock})
 * and used as automatic degraded fallback when FastAPI is unreachable.
 */
public class MockRuleBasedAiClient implements AiClientPort {

    private static final Pattern NRC_PATTERN = Pattern.compile(
            "\\b(\\d{1,2}\\s*/\\s*[A-Za-z]{3,10}\\s*\\(\\s*(?:Naing|Ei|Pye|Tha|N|E|P|T)\\s*\\)\\s*\\d{6})\\b",
            Pattern.CASE_INSENSITIVE
    );
    private static final Pattern UID_PATTERN = Pattern.compile("\\b(EID-MM-\\d{4}-\\d{4,8})\\b", Pattern.CASE_INSENSITIVE);
    private static final Pattern SERIAL_PATTERN = Pattern.compile("\\b(HH-\\d{2,6})\\b", Pattern.CASE_INSENSITIVE);
    private static final Pattern SLASH_SERIAL_PATTERN = Pattern.compile("\\b(\\d{1,2}/[A-Za-z]{2,6}-[0-9၀-၉]{3,10})\\b");
    private static final Pattern MM_FORM66_SERIAL_PATTERN = Pattern.compile("([\\u1000-\\u109F]{2,6}\\s*-\\s*[0-9၀-၉]{4,10})");
    private static final Pattern MM_SERIAL_PATTERN = Pattern.compile("အိမ်ထောင်စုအမှတ်\\s*([0-9၀-၉]{2,6})");
    private static final Pattern QUOTED_PROFESSION_PATTERN = Pattern.compile(
            "(?:profession|occupation|job)\\s*(?:is|=|:)?\\s*['\"]([^'\"]+)['\"]",
            Pattern.CASE_INSENSITIVE
    );
    private static final Pattern LIVING_IN_PATTERN = Pattern.compile(
            "\\b(?:living\\s+in|lives\\s+in|residing\\s+in|current\\s+city(?:\\s+is|\\s*[:=])?)\\s+([A-Za-z][A-Za-z\\s]{1,30}?)(?=\\s+(?:for|in|with|from|and|of)\\b|[.,?!]|$)",
            Pattern.CASE_INSENSITIVE
    );
    private static final Pattern ORIGIN_CITY_PATTERN = Pattern.compile(
            "\\b(?:origin\\s+city(?:\\s+is|\\s*[:=])?|hometown(?:\\s+is|\\s*[:=])?|originally\\s+from|from)\\s+([A-Za-z][A-Za-z\\s]{1,30}?)(?=\\s+(?:for|in|with|and|of)\\b|[.,?!]|$)",
            Pattern.CASE_INSENSITIVE
    );
    private static final List<String> KNOWN_PROFESSIONS = List.of(
            "electrical engineer", "civil engineer", "software engineer",
            "school teacher", "teacher", "engineer", "nurse", "doctor",
            "housewife", "student", "merchant", "driver", "farmer",
            "clerk", "lawyer", "pharmacist"
    );
    private static final Pattern DEGREE_1_PATTERN = Pattern.compile("\\b(1\\s*-?\\s*degree|degree\\s*1|one\\s+degree|direct)\\b|1\\s*°", Pattern.CASE_INSENSITIVE);
    private static final Pattern DEGREE_2_PATTERN = Pattern.compile("\\b(2\\s*-?\\s*degree|degree\\s*2|two\\s+degree)\\b|2\\s*°", Pattern.CASE_INSENSITIVE);
    private static final Pattern DEGREE_3_PATTERN = Pattern.compile("\\b(3\\s*-?\\s*degree|degree\\s*3|three\\s+degree|extended|full\\s+tree)\\b|3\\s*°", Pattern.CASE_INSENSITIVE);

    private static final List<String> BURMESE_HONORIFIC_PREFIXES = List.of(
            "ဆရာမ", "ဆရာ", "မောင်", "စိုင်း", "နန်း", "ဦး", "ဒေါ်", "ကို", "စော", "နော်", "မ"
    );

    private static final int MIN_PLAUSIBLE_PARENT_AGE_GAP = 14;

    @Override
    public ParsedIntentDto parseIntent(String prompt) {
        String safePrompt = prompt == null ? "" : prompt.trim();
        String nrc = extractFirstNormalizedNrc(safePrompt);
        String uid = extractGroup(UID_PATTERN, safePrompt);
        if (uid != null) {
            uid = uid.toUpperCase(Locale.ROOT);
        }
        String serial = extractGroup(MM_FORM66_SERIAL_PATTERN, safePrompt);
        if (serial != null) {
            serial = IdentifierNormalizer.normalizeHouseholdSerial(serial);
        } else {
            serial = extractGroup(SLASH_SERIAL_PATTERN, safePrompt);
            if (serial != null) {
                serial = IdentifierNormalizer.normalizeHouseholdSerial(serial);
            } else {
                serial = extractGroup(SERIAL_PATTERN, safePrompt);
                if (serial != null) {
                    serial = IdentifierNormalizer.normalizeHouseholdSerial(serial);
                } else {
                    String mmSerial = extractGroup(MM_SERIAL_PATTERN, safePrompt);
                    if (mmSerial != null) {
                        serial = IdentifierNormalizer.normalizeHouseholdSerial(mmSerial);
                    }
                }
            }
        }

        String action = detectAction(safePrompt);
        int degree = detectDegree(safePrompt);
        QueryFilterDto filters = extractFilters(safePrompt);
        ViewMode viewMode = detectViewMode(safePrompt);
        if (viewMode == ViewMode.STANDARD && filters != null) {
            if (isNonBlank(filters.profession())) {
                viewMode = ViewMode.PROFESSION;
            } else if (isNonBlank(filters.originCity())) {
                viewMode = ViewMode.ORIGIN_CITY;
            } else if (isNonBlank(filters.currentCity())) {
                viewMode = ViewMode.CITY;
            }
        }
        List<String> displayFields = deriveDisplayFields(viewMode);

        List<String> notes = new ArrayList<>();
        if (nrc != null) {
            notes.add("NRC " + nrc);
        } else if (uid != null) {
            notes.add("UID " + uid);
        } else if (serial != null) {
            notes.add("household " + serial);
        } else {
            notes.add("no target NRC/UID/serial detected");
        }
        if ("cross_check".equals(action)) {
            notes.add("cross-check requested");
        }
        notes.add(degree + "-degree traversal");
        notes.add("view mode " + viewMode.name());
        if (filters != null && filters.hasAnyFilter()) {
            notes.add("filter [" + filters.describe() + "]");
        }

        boolean hasTarget = nrc != null || uid != null || serial != null;
        double confidence = hasTarget ? 0.90 : 0.35;
        String explanation = "Local rule engine parsed: " + String.join(", ", notes) + ".";

        return new ParsedIntentDto(
                nrc,
                uid,
                serial,
                degree,
                viewMode,
                explanation,
                confidence,
                AiStatus.LOCAL_RULE_ENGINE,
                filters,
                action,
                displayFields
        );
    }

    @Override
    public CrossCheckResponseDto crossCheck(GraphResponseDto subgraph) {
        List<MemberNodeDto> nodes = subgraph.nodes() == null ? List.of() : subgraph.nodes();
        Map<Long, MemberNodeDto> byId = new HashMap<>();
        for (MemberNodeDto node : nodes) {
            byId.put(node.id(), node);
        }

        List<CrossCheckFindingDto> findings = new ArrayList<>();
        checkParentNameConsistency(nodes, byId, findings);
        checkParentChildAgeGaps(nodes, byId, findings);
        checkDeceasedParentBirthDates(nodes, byId, findings);
        checkCrossHouseholdDuplicates(nodes, findings);

        findings.sort(Comparator.comparingInt((CrossCheckFindingDto f) -> severityRank(f.severity())).reversed()
                .thenComparing(CrossCheckFindingDto::code));

        int riskScore = calculateRiskScore(findings);
        Severity overallSeverity = calculateOverallSeverity(findings, riskScore);
        String summary = findings.isEmpty()
                ? "No identity, honorific, lineage, or age-gap anomalies detected across " + nodes.size() + " records."
                : "Detected " + findings.size() + " linkage finding(s) across " + nodes.size()
                  + " record(s) in " + subgraph.householdCount() + " household(s).";

        return new CrossCheckResponseDto(
                subgraph.rootRef(),
                riskScore,
                overallSeverity,
                summary,
                findings,
                AiStatus.LOCAL_RULE_ENGINE,
                nodes.size(),
                Instant.now()
        );
    }

    private void checkParentNameConsistency(
            List<MemberNodeDto> nodes,
            Map<Long, MemberNodeDto> byId,
            List<CrossCheckFindingDto> findings
    ) {
        for (MemberNodeDto child : nodes) {
            if (child.fatherId() != null && isNonBlank(child.fatherNameRaw())) {
                MemberNodeDto father = byId.get(child.fatherId());
                if (father != null) {
                    compareParentName(child, father, child.fatherNameRaw(), "fatherNameRaw", "father", findings);
                }
            }
            if (child.motherId() != null && isNonBlank(child.motherNameRaw())) {
                MemberNodeDto mother = byId.get(child.motherId());
                if (mother != null) {
                    compareParentName(child, mother, child.motherNameRaw(), "motherNameRaw", "mother", findings);
                }
            }
        }
    }

    private void compareParentName(
            MemberNodeDto child,
            MemberNodeDto parent,
            String recordedParentName,
            String fieldName,
            String roleLabel,
            List<CrossCheckFindingDto> findings
    ) {
        String recordedNorm = normalizeWhitespace(recordedParentName);
        boolean useMyanmar = hasMyanmarScript(recordedNorm) && isNonBlank(parent.fullNameMm());
        String targetParentName = useMyanmar ? parent.fullNameMm() : parent.fullNameEn();
        String childDisplay = useMyanmar && isNonBlank(child.fullNameMm()) ? child.fullNameMm() : child.fullNameEn();
        String linkedNorm = normalizeWhitespace(targetParentName);
        if (linkedNorm.isEmpty() || recordedNorm.equalsIgnoreCase(linkedNorm)) {
            return;
        }

        String recordedCore = stripHonorific(recordedNorm);
        String linkedCore = stripHonorific(linkedNorm);
        int coreDistance = levenshteinDistance(recordedCore, linkedCore);

        String childHh = safeSerial(child);
        String parentHh = safeSerial(parent);
        String roleCap = Character.toUpperCase(roleLabel.charAt(0)) + roleLabel.substring(1);

        if (recordedCore.equalsIgnoreCase(linkedCore) || coreDistance <= 2) {
            String recHon = extractHonorific(recordedNorm);
            String linkHon = extractHonorific(linkedNorm);
            String detailSuffix = (!recHon.isEmpty() && !linkHon.isEmpty() && !recHon.equalsIgnoreCase(linkHon))
                    ? " (" + linkHon + " vs " + recHon + ")"
                    : "";

            findings.add(new CrossCheckFindingDto(
                    "HONORIFIC_VARIATION",
                    Severity.MEDIUM,
                    roleCap + " name honorific/spelling variation" + detailSuffix,
                    childDisplay + " (" + childHh + ") records " + roleLabel + " as '" + recordedParentName
                            + "', while linked " + roleLabel + " #" + parent.id() + " (" + parentHh + ") is '"
                            + targetParentName + "'.",
                    List.of(parent.id(), child.id()),
                    fieldName,
                    targetParentName,
                    recordedParentName,
                    "Verify honorific/romanization consistency against the physical Form 66/6 sheet."
            ));
        } else {
            String code = "father".equals(roleLabel) ? "FATHER_NAME_CONFLICT" : "MOTHER_NAME_CONFLICT";
            findings.add(new CrossCheckFindingDto(
                    code,
                    Severity.HIGH,
                    "Conflicting " + roleLabel + "'s name across linked households",
                    childDisplay + " (" + childHh + ") lists " + roleLabel + " as '" + recordedParentName
                            + "', which conflicts with linked " + roleLabel + " #" + parent.id() + " ('"
                            + targetParentName + "', " + parentHh + ").",
                    List.of(parent.id(), child.id()),
                    fieldName,
                    targetParentName,
                    recordedParentName,
                    "Escalate for manual township immigration verification and inspect supporting lineage records."
            ));
        }
    }

    private void checkParentChildAgeGaps(
            List<MemberNodeDto> nodes,
            Map<Long, MemberNodeDto> byId,
            List<CrossCheckFindingDto> findings
    ) {
        for (MemberNodeDto child : nodes) {
            if (child.fatherId() != null) {
                MemberNodeDto father = byId.get(child.fatherId());
                if (father != null) {
                    evaluateAgeGap(child, father, "father", findings);
                }
            }
            if (child.motherId() != null) {
                MemberNodeDto mother = byId.get(child.motherId());
                if (mother != null) {
                    evaluateAgeGap(child, mother, "mother", findings);
                }
            }
        }
    }

    private void evaluateAgeGap(
            MemberNodeDto child,
            MemberNodeDto parent,
            String roleLabel,
            List<CrossCheckFindingDto> findings
    ) {
        Integer gapYears = computeYearGap(parent, child);
        if (gapYears == null || gapYears >= MIN_PLAUSIBLE_PARENT_AGE_GAP) {
            return;
        }
        String parentDob = formatDob(parent);
        String childDob = formatDob(child);
        String title = gapYears < 0
                ? "Child born before linked " + roleLabel
                : "Impossible parent-child age difference";
        String description = child.fullNameEn() + " (DOB " + childDob + ", " + safeSerial(child) + ") is "
                + (gapYears < 0 ? Math.abs(gapYears) + " year(s) older" : "only " + gapYears + " year(s) younger")
                + " than linked " + roleLabel + " " + parent.fullNameEn() + " (DOB " + parentDob + ", "
                + safeSerial(parent) + ").";

        findings.add(new CrossCheckFindingDto(
                "IMPOSSIBLE_PARENT_AGE_GAP",
                Severity.CRITICAL,
                title,
                description,
                List.of(parent.id(), child.id()),
                "dateOfBirth",
                ">= " + MIN_PLAUSIBLE_PARENT_AGE_GAP + " years gap",
                gapYears + " years gap",
                "Inspect original Form 66/6 DOB boxes for OCR/transcription errors (e.g., 1978 vs 1998)."
        ));
    }

    private void checkDeceasedParentBirthDates(
            List<MemberNodeDto> nodes,
            Map<Long, MemberNodeDto> byId,
            List<CrossCheckFindingDto> findings
    ) {
        for (MemberNodeDto child : nodes) {
            if (child.dateOfBirth() == null) {
                continue;
            }
            if (child.fatherId() != null) {
                MemberNodeDto father = byId.get(child.fatherId());
                if (father != null && father.dateOfDeath() != null
                        && child.dateOfBirth().isAfter(father.dateOfDeath().plusMonths(12))) {
                    findings.add(new CrossCheckFindingDto(
                            "POSTHUMOUS_BIRTH_ANOMALY",
                            Severity.HIGH,
                            "Child born over 1 year after father's recorded death",
                            child.fullNameEn() + " (DOB " + child.dateOfBirth() + ") was born more than 12 months after linked father "
                                    + father.fullNameEn() + "'s date of death (" + father.dateOfDeath() + ").",
                            List.of(father.id(), child.id()),
                            "dateOfDeath",
                            "Child DOB <= " + father.dateOfDeath().plusMonths(12),
                            child.dateOfBirth().toString(),
                            "Verify date of death or lineage link on physical Form 66/6."
                    ));
                }
            }
            if (child.motherId() != null) {
                MemberNodeDto mother = byId.get(child.motherId());
                if (mother != null && mother.dateOfDeath() != null
                        && child.dateOfBirth().isAfter(mother.dateOfDeath())) {
                    findings.add(new CrossCheckFindingDto(
                            "POSTHUMOUS_BIRTH_ANOMALY",
                            Severity.CRITICAL,
                            "Child born after mother's recorded death",
                            child.fullNameEn() + " (DOB " + child.dateOfBirth() + ") was born after linked mother "
                                    + mother.fullNameEn() + "'s date of death (" + mother.dateOfDeath() + ").",
                            List.of(mother.id(), child.id()),
                            "dateOfDeath",
                            "Child DOB <= " + mother.dateOfDeath(),
                            child.dateOfBirth().toString(),
                            "Inspect date of birth and date of death entries for transcription error."
                    ));
                }
            }
        }
    }

    private void checkCrossHouseholdDuplicates(
            List<MemberNodeDto> nodes,
            List<CrossCheckFindingDto> findings
    ) {
        for (int i = 0; i < nodes.size(); i++) {
            MemberNodeDto a = nodes.get(i);
            for (int j = i + 1; j < nodes.size(); j++) {
                MemberNodeDto b = nodes.get(j);
                if (Objects.equals(a.householdId(), b.householdId())) {
                    continue;
                }
                if (!Objects.equals(a.sex(), b.sex())) {
                    continue;
                }
                if (a.dateOfBirth() == null || !a.dateOfBirth().equals(b.dateOfBirth())) {
                    continue;
                }
                boolean sharesParent = (a.fatherId() != null && a.fatherId().equals(b.fatherId()))
                        || (a.motherId() != null && a.motherId().equals(b.motherId()));
                if (!sharesParent) {
                    continue;
                }
                String coreA = stripHonorific(normalizeWhitespace(a.fullNameEn()));
                String coreB = stripHonorific(normalizeWhitespace(b.fullNameEn()));
                if (!coreA.equalsIgnoreCase(coreB)) {
                    continue;
                }

                String honA = extractHonorific(normalizeWhitespace(a.fullNameEn()));
                String honB = extractHonorific(normalizeWhitespace(b.fullNameEn()));
                boolean movedPair = a.recordStatus() == RecordStatus.MOVED_OUT || b.recordStatus() == RecordStatus.MOVED_OUT;
                String title = !honA.equalsIgnoreCase(honB)
                        ? "Cross-household identity match with honorific drift (" + honA + " vs " + honB + ")"
                        : "Potential cross-household duplicate/transfer record";

                String description = a.fullNameEn() + " (" + safeSerial(a) + ", " + a.recordStatus()
                        + ") and " + b.fullNameEn() + " (" + safeSerial(b) + ", " + b.recordStatus()
                        + ") share the same DOB (" + a.dateOfBirth() + "), core name, and linked parent(s).";

                Severity sev = movedPair ? Severity.LOW : Severity.MEDIUM;
                findings.add(new CrossCheckFindingDto(
                        "CROSS_HOUSEHOLD_HONORIFIC_DRIFT",
                        sev,
                        title,
                        description,
                        List.of(a.id(), b.id()),
                        "fullNameEn",
                        b.fullNameEn(),
                        a.fullNameEn(),
                        movedPair
                                ? "Expected for historical MOVED_OUT line; confirm e-ID UID links both records cleanly."
                                : "Verify whether both active Form 66/6 entries refer to the same citizen."
                ));
            }
        }
    }

    private Integer computeYearGap(MemberNodeDto parent, MemberNodeDto child) {
        if (parent.dateOfBirth() != null && child.dateOfBirth() != null) {
            return Period.between(parent.dateOfBirth(), child.dateOfBirth()).getYears();
        }
        if (parent.dobYear() != null && child.dobYear() != null) {
            return child.dobYear() - parent.dobYear();
        }
        return null;
    }

    private String formatDob(MemberNodeDto node) {
        if (node.dateOfBirth() != null) {
            return node.dateOfBirth().toString();
        }
        if (node.dobYear() != null) {
            return String.valueOf(node.dobYear());
        }
        return "Unknown";
    }

    private int calculateRiskScore(List<CrossCheckFindingDto> findings) {
        int score = 0;
        for (CrossCheckFindingDto f : findings) {
            score += switch (f.severity()) {
                case CRITICAL -> 32;
                case HIGH -> 24;
                case MEDIUM -> 12;
                case LOW -> 6;
            };
        }
        return Math.min(100, score);
    }

    private Severity calculateOverallSeverity(List<CrossCheckFindingDto> findings, int riskScore) {
        boolean hasCritical = findings.stream().anyMatch(f -> f.severity() == Severity.CRITICAL);
        boolean hasHigh = findings.stream().anyMatch(f -> f.severity() == Severity.HIGH);
        boolean hasMedium = findings.stream().anyMatch(f -> f.severity() == Severity.MEDIUM);
        if (hasCritical || riskScore >= 85) {
            return Severity.CRITICAL;
        }
        if (hasHigh || riskScore >= 60) {
            return Severity.HIGH;
        }
        if (hasMedium || riskScore >= 25) {
            return Severity.MEDIUM;
        }
        return Severity.LOW;
    }

    private int severityRank(Severity severity) {
        return switch (severity) {
            case CRITICAL -> 4;
            case HIGH -> 3;
            case MEDIUM -> 2;
            case LOW -> 1;
        };
    }

    private int detectDegree(String prompt) {
        if (DEGREE_3_PATTERN.matcher(prompt).find()) {
            return 3;
        }
        if (DEGREE_1_PATTERN.matcher(prompt).find()) {
            return 1;
        }
        if (DEGREE_2_PATTERN.matcher(prompt).find()) {
            return 2;
        }
        return 2;
    }

    private ViewMode detectViewMode(String prompt) {
        String lower = prompt.toLowerCase(Locale.ROOT);
        if (lower.contains("origin") || lower.contains("hometown") || lower.contains("birthplace")
                || lower.contains("birth city") || lower.contains("native")) {
            return ViewMode.ORIGIN_CITY;
        }
        if (lower.contains("current city") || lower.contains("city") || lower.contains("location")
                || lower.contains("residence") || lower.contains("living") || lower.contains("town")) {
            return ViewMode.CITY;
        }
        if (lower.contains("profession") || lower.contains("occupation") || lower.contains("job")
                || lower.contains("career") || lower.contains("work") || lower.contains("employment")) {
            return ViewMode.PROFESSION;
        }
        return ViewMode.STANDARD;
    }

    private String detectAction(String prompt) {
        String lower = prompt.toLowerCase(Locale.ROOT);
        if (lower.contains("cross-check")
                || lower.contains("cross check")
                || lower.contains("verify")
                || lower.contains("anomaly")
                || prompt.contains("ကွဲလွဲ")) {
            return "cross_check";
        }
        return "family_tree";
    }

    private List<String> deriveDisplayFields(ViewMode viewMode) {
        return switch (viewMode) {
            case PROFESSION -> List.of("profession");
            case CITY -> List.of("city");
            case ORIGIN_CITY -> List.of("origin_city");
            case STANDARD -> List.of();
        };
    }

    private String extractFirstNormalizedNrc(String text) {
        String raw = extractGroup(NRC_PATTERN, text);
        return IdentifierNormalizer.normalizeNrc(raw);
    }

    private String extractGroup(Pattern pattern, String text) {
        Matcher matcher = pattern.matcher(text);
        return matcher.find() ? matcher.group(1) : null;
    }

    private QueryFilterDto extractFilters(String prompt) {
        String lower = prompt.toLowerCase(Locale.ROOT);
        String profession = null;
        String currentCity = null;
        String originCity = null;
        String sex = null;
        String recordStatus = null;

        String quotedProf = extractGroup(QUOTED_PROFESSION_PATTERN, prompt);
        if (quotedProf != null && !quotedProf.isBlank()) {
            profession = quotedProf.trim().toLowerCase(Locale.ROOT);
        } else {
            for (String known : KNOWN_PROFESSIONS) {
                if (Pattern.compile("\\b" + Pattern.quote(known) + "s?\\b", Pattern.CASE_INSENSITIVE)
                        .matcher(lower).find()) {
                    profession = known;
                    break;
                }
            }
            if (profession == null) {
                if (prompt.contains("ဆရာမ") || prompt.contains("ဆရာ")) {
                    profession = "teacher";
                } else if (prompt.contains("အင်ဂျင်နီယာ")) {
                    profession = "engineer";
                } else if (prompt.contains("သူနာပြု")) {
                    profession = "nurse";
                } else if (prompt.contains("ဆရာဝန်")) {
                    profession = "doctor";
                } else if (prompt.contains("ကျောင်းသား") || prompt.contains("ကျောင်းသူ")) {
                    profession = "student";
                }
            }
        }

        String living = extractGroup(LIVING_IN_PATTERN, prompt);
        if (living != null && !living.isBlank()) {
            currentCity = living.trim();
        }
        String origin = extractGroup(ORIGIN_CITY_PATTERN, prompt);
        if (origin != null && !origin.isBlank() && !origin.trim().toLowerCase(Locale.ROOT).startsWith("hh")) {
            originCity = origin.trim();
        }

        if (Pattern.compile("\\b(female|women|woman|daughters?|sisters?|wives|wife)\\b", Pattern.CASE_INSENSITIVE)
                .matcher(lower).find()) {
            sex = "F";
        } else if (Pattern.compile("\\b(male|men|man|sons?|brothers?|husbands?|husband)\\b", Pattern.CASE_INSENSITIVE)
                .matcher(lower).find()) {
            sex = "M";
        }

        if (lower.contains("deceased") || lower.contains("passed away") || prompt.contains("ကွယ်လွန်")) {
            recordStatus = "DECEASED";
        } else if (lower.contains("moved out") || lower.contains("moved_out")) {
            recordStatus = "MOVED_OUT";
        } else if (Pattern.compile("\\balive\\b", Pattern.CASE_INSENSITIVE).matcher(lower).find()) {
            recordStatus = "ACTIVE";
        }

        QueryFilterDto dto = new QueryFilterDto(profession, currentCity, originCity, sex, recordStatus);
        return dto.hasAnyFilter() ? dto : null;
    }

    private static final Set<String> HONORIFICS = Set.of(
            "u", "daw", "maung", "mg", "ko", "ma", "saya", "sayama",
            "salai", "mai", "nang", "sai", "ဦး", "ဒေါ်", "မောင်", "ကို", "မ"
    );

    private boolean hasMyanmarScript(String text) {
        if (text == null) {
            return false;
        }
        for (int i = 0; i < text.length(); i++) {
            char c = text.charAt(i);
            if (c >= '\u1000' && c <= '\u109F') {
                return true;
            }
        }
        return false;
    }

    private String extractHonorific(String name) {
        String[] parts = name.split(" ");
        if (parts.length > 1 && HONORIFICS.contains(parts[0].toLowerCase(Locale.ROOT))) {
            return parts[0];
        }
        if (hasMyanmarScript(name)) {
            for (String prefix : BURMESE_HONORIFIC_PREFIXES) {
                if (name.startsWith(prefix) && name.length() > prefix.length() + 1) {
                    return prefix;
                }
            }
        }
        return "";
    }

    private String stripHonorific(String name) {
        String[] parts = name.split(" ");
        if (parts.length > 1 && HONORIFICS.contains(parts[0].toLowerCase(Locale.ROOT))) {
            StringBuilder sb = new StringBuilder();
            for (int i = 1; i < parts.length; i++) {
                if (i > 1) {
                    sb.append(' ');
                }
                sb.append(parts[i]);
            }
            return sb.toString().toLowerCase(Locale.ROOT);
        }
        if (hasMyanmarScript(name)) {
            for (String prefix : BURMESE_HONORIFIC_PREFIXES) {
                if (name.startsWith(prefix) && name.length() > prefix.length() + 1) {
                    return name.substring(prefix.length()).trim();
                }
            }
        }
        return name.toLowerCase(Locale.ROOT);
    }

    private String normalizeWhitespace(String input) {
        return input == null ? "" : input.trim().replaceAll("\\s+", " ");
    }

    private boolean isNonBlank(String value) {
        return value != null && !value.isBlank();
    }

    private String safeSerial(MemberNodeDto node) {
        return isNonBlank(node.serialNumber()) ? node.serialNumber() : "HH#" + node.householdId();
    }

    private int levenshteinDistance(String a, String b) {
        String s1 = a.toLowerCase(Locale.ROOT);
        String s2 = b.toLowerCase(Locale.ROOT);
        int[][] dp = new int[s1.length() + 1][s2.length() + 1];
        for (int i = 0; i <= s1.length(); i++) {
            dp[i][0] = i;
        }
        for (int j = 0; j <= s2.length(); j++) {
            dp[0][j] = j;
        }
        for (int i = 1; i <= s1.length(); i++) {
            for (int j = 1; j <= s2.length(); j++) {
                int cost = s1.charAt(i - 1) == s2.charAt(j - 1) ? 0 : 1;
                dp[i][j] = Math.min(
                        Math.min(dp[i - 1][j] + 1, dp[i][j - 1] + 1),
                        dp[i - 1][j - 1] + cost
                );
            }
        }
        return dp[s1.length()][s2.length()];
    }
}
