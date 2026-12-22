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
    private static final Pattern DEGREE_1_PATTERN = Pattern.compile("\\b(1\\s*-?\\s*degree|degree\\s*1|one\\s+degree|direct)\\b|1\\s*°|၁\\s*-?\\s*ဆင့်", Pattern.CASE_INSENSITIVE);
    private static final Pattern DEGREE_2_PATTERN = Pattern.compile("\\b(2\\s*-?\\s*degree|degree\\s*2|two\\s+degree)\\b|2\\s*°|၂\\s*-?\\s*ဆင့်", Pattern.CASE_INSENSITIVE);
    private static final Pattern DEGREE_3_PATTERN = Pattern.compile("\\b(3\\s*-?\\s*degree|degree\\s*3|three\\s+degree|extended|full\\s+tree)\\b|3\\s*°|၃\\s*-?\\s*ဆင့်", Pattern.CASE_INSENSITIVE);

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
                ? "မှတ်တမ်း " + nodes.size() + " ခုအတွင်း အမည်၊ ဂုဏ်ထူးဝိသေသ၊ မိဘဆက်စပ်မှုနှင့် အသက်ကွာဟချက် ကွဲလွဲမှု မတွေ့ရှိပါ။"
                : "အိမ်ထောင်စု " + subgraph.householdCount() + " စုရှိ မှတ်တမ်း " + nodes.size()
                  + " ခုအတွင်း ဆက်စပ်မှု ကွဲလွဲချက် " + findings.size() + " ခု တွေ့ရှိပါသည်။";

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
        String childDisplay = displayName(child);
        String linkedNorm = normalizeWhitespace(targetParentName);
        if (linkedNorm.isEmpty() || recordedNorm.equalsIgnoreCase(linkedNorm)) {
            return;
        }

        String recordedCore = stripHonorific(recordedNorm);
        String linkedCore = stripHonorific(linkedNorm);
        int coreDistance = levenshteinDistance(recordedCore, linkedCore);

        String childHh = safeSerial(child);
        String parentHh = safeSerial(parent);
        String roleMm = roleLabelMm(roleLabel);

        if (recordedCore.equalsIgnoreCase(linkedCore) || coreDistance <= 2) {
            String recHon = extractHonorific(recordedNorm);
            String linkHon = extractHonorific(linkedNorm);
            String detailSuffix = (!recHon.isEmpty() && !linkHon.isEmpty() && !recHon.equalsIgnoreCase(linkHon))
                    ? " (" + linkHon + " နှင့် " + recHon + ")"
                    : "";

            findings.add(new CrossCheckFindingDto(
                    "HONORIFIC_VARIATION",
                    Severity.MEDIUM,
                    roleMm + "အမည် ဂုဏ်ထူးဝိသေသ / စာလုံးပေါင်း ကွဲလွဲမှု" + detailSuffix,
                    childDisplay + " (" + childHh + ") ၏ မှတ်တမ်းတွင် " + roleMm + "အမည်ကို '" + recordedParentName
                            + "' ဟု ဖော်ပြထားသော်လည်း ချိတ်ဆက်ထားသော " + roleMm + " #" + parent.id()
                            + " (" + parentHh + ") ၏ အမည်မှာ '" + targetParentName + "' ဖြစ်နေပါသည်။",
                    List.of(parent.id(), child.id()),
                    fieldName,
                    targetParentName,
                    recordedParentName,
                    "မူရင်း ပုံစံ ၆၆/၆ စာရွက်နှင့် တိုက်ဆိုင်၍ အမည်ရှေ့ဆက်နှင့် စာလုံးပေါင်း ကိုက်ညီမှုကို စစ်ဆေးပါ။"
            ));
        } else {
            String code = "father".equals(roleLabel) ? "FATHER_NAME_CONFLICT" : "MOTHER_NAME_CONFLICT";
            findings.add(new CrossCheckFindingDto(
                    code,
                    Severity.HIGH,
                    "ဆက်စပ်အိမ်ထောင်စုများအကြား " + roleMm + "အမည် မကိုက်ညီမှု",
                    childDisplay + " (" + childHh + ") ၏ မှတ်တမ်းတွင် " + roleMm + "အမည်ကို '" + recordedParentName
                            + "' ဟု ဖော်ပြထားပြီး ချိတ်ဆက်ထားသော " + roleMm + " #" + parent.id()
                            + " ('" + targetParentName + "', " + parentHh + ") နှင့် ကွဲလွဲနေပါသည်။",
                    List.of(parent.id(), child.id()),
                    fieldName,
                    targetParentName,
                    recordedParentName,
                    "မြို့နယ် လူဝင်မှုကြီးကြပ်ရေး တာဝန်ခံမှ ဆက်စပ်မိသားစုမှတ်တမ်းများနှင့် လူကိုယ်တိုင် တိုက်ဆိုင်စစ်ဆေးပါ။"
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
        String roleMm = roleLabelMm(roleLabel);
        String title = gapYears < 0
                ? "ဆက်စပ်" + roleMm + " မွေးဖွားချိန်ထက် သား/သမီး မွေးဖွားချိန် စောနေပါသည်"
                : "မဖြစ်နိုင်သော မိဘနှင့် သား/သမီး အသက်ကွာဟချက်";
        String relationClause = gapYears < 0
                ? " ထက် အသက် " + Math.abs(gapYears) + " နှစ် ကြီးနေပါသည်။"
                : " ထက် အသက် " + gapYears + " နှစ်သာ ငယ်နေပါသည်။";
        String description = displayName(child) + " (မွေးသက္ကရာဇ် " + childDob + ", " + safeSerial(child)
                + ") သည် ဆက်စပ်" + roleMm + " " + displayName(parent)
                + " (မွေးသက္ကရာဇ် " + parentDob + ", " + safeSerial(parent) + ")" + relationClause;

        findings.add(new CrossCheckFindingDto(
                "IMPOSSIBLE_PARENT_AGE_GAP",
                Severity.CRITICAL,
                title,
                description,
                List.of(parent.id(), child.id()),
                "dateOfBirth",
                "အနည်းဆုံး " + MIN_PLAUSIBLE_PARENT_AGE_GAP + " နှစ် ကွာဟရမည်",
                gapYears + " နှစ် ကွာဟမှု",
                "မူရင်း ပုံစံ ၆၆/၆ မွေးသက္ကရာဇ် အကွက်များတွင် OCR သို့မဟုတ် စာရင်းသွင်း မှားယွင်းမှု ရှိ/မရှိ စစ်ဆေးပါ (ဥပမာ - 1978 နှင့် 1998)။"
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
                    LocalDate latestAllowed = father.dateOfDeath().plusMonths(12);
                    findings.add(new CrossCheckFindingDto(
                            "POSTHUMOUS_BIRTH_ANOMALY",
                            Severity.HIGH,
                            "ဖခင် ကွယ်လွန်ပြီး ၁ နှစ်ကျော်မှ မွေးဖွားထားသည့် မှတ်တမ်း",
                            displayName(child) + " (မွေးသက္ကရာဇ် " + child.dateOfBirth()
                                    + ") သည် ဆက်စပ်ဖခင် " + displayName(father)
                                    + " ကွယ်လွန်သည့်ရက် (" + father.dateOfDeath()
                                    + ") ပြီးနောက် ၁၂ လကျော်မှ မွေးဖွားထားပါသည်။",
                            List.of(father.id(), child.id()),
                            "dateOfDeath",
                            "မွေးသက္ကရာဇ် " + latestAllowed + " သို့မဟုတ် ယင်းထက်စောရမည်",
                            child.dateOfBirth().toString(),
                            "မူရင်း ပုံစံ ၆၆/၆ ရှိ ကွယ်လွန်သည့်ရက် သို့မဟုတ် မိဘဆက်စပ်မှု ချိတ်ဆက်ချက်ကို စစ်ဆေးပါ။"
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
                            "မိခင် ကွယ်လွန်ပြီးမှ မွေးဖွားထားသည့် မှတ်တမ်း",
                            displayName(child) + " (မွေးသက္ကရာဇ် " + child.dateOfBirth()
                                    + ") သည် ဆက်စပ်မိခင် " + displayName(mother)
                                    + " ကွယ်လွန်သည့်ရက် (" + mother.dateOfDeath()
                                    + ") နောက်ပိုင်းမှ မွေးဖွားထားပါသည်။",
                            List.of(mother.id(), child.id()),
                            "dateOfDeath",
                            "မွေးသက္ကရာဇ် " + mother.dateOfDeath() + " သို့မဟုတ် ယင်းထက်စောရမည်",
                            child.dateOfBirth().toString(),
                            "မွေးသက္ကရာဇ်နှင့် ကွယ်လွန်သည့်ရက် စာရင်းသွင်းချက်များ မှားယွင်းမှု ရှိ/မရှိ စစ်ဆေးပါ။"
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
                        ? "အိမ်ထောင်စုချင်း အမည်ရှေ့ဆက် ကွဲလွဲသည့် တူညီနိုင်ချေမှတ်တမ်း (" + honA + " နှင့် " + honB + ")"
                        : "အိမ်ထောင်စုချင်း ထပ်နေနိုင်သည့် သို့မဟုတ် ပြောင်းရွှေ့မှတ်တမ်း";

                String description = displayName(a) + " (" + safeSerial(a) + ", " + recordStatusMm(a.recordStatus())
                        + ") နှင့် " + displayName(b) + " (" + safeSerial(b) + ", " + recordStatusMm(b.recordStatus())
                        + ") တို့သည် မွေးသက္ကရာဇ် (" + a.dateOfBirth() + ")၊ အမည်အရင်းနှင့် ဆက်စပ်မိဘများ တူညီနေပါသည်။";

                Severity sev = movedPair ? Severity.LOW : Severity.MEDIUM;
                findings.add(new CrossCheckFindingDto(
                        "CROSS_HOUSEHOLD_HONORIFIC_DRIFT",
                        sev,
                        title,
                        description,
                        List.of(a.id(), b.id()),
                        "fullNameEn",
                        displayName(b),
                        displayName(a),
                        movedPair
                                ? "ပြောင်းရွှေ့ထွက်ခွာမှတ်တမ်းဟောင်းအတွက် ဖြစ်နိုင်ပြီး နှစ်ဖက်စလုံး၏ e-ID UID ချိတ်ဆက်မှု မှန်ကန်ကြောင်း အတည်ပြုပါ။"
                                : "လက်ရှိအိမ်ထောင်စု စာရင်းနှစ်ခုစလုံးသည် နိုင်ငံသားတစ်ဦးတည်းအား ရည်ညွှန်းခြင်း ဟုတ်/မဟုတ် စစ်ဆေးပါ။"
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
        return "မသိရှိ";
    }

    private String displayName(MemberNodeDto node) {
        if (isNonBlank(node.fullNameMm())) {
            return normalizeWhitespace(node.fullNameMm());
        }
        if (isNonBlank(node.fullNameEn())) {
            return normalizeWhitespace(node.fullNameEn());
        }
        return "#" + node.id();
    }

    private String roleLabelMm(String roleLabel) {
        return "mother".equals(roleLabel) ? "မိခင်" : "ဖခင်";
    }

    private String recordStatusMm(RecordStatus status) {
        if (status == null) {
            return "မသိရှိ";
        }
        return switch (status) {
            case ACTIVE -> "လက်ရှိနေထိုင်";
            case MOVED_OUT -> "ပြောင်းရွှေ့ထွက်ခွာ";
            case DECEASED -> "ကွယ်လွန်";
        };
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
        if (lower.contains("race") || lower.contains("ethnicity") || lower.contains("ethnic")
                || prompt.contains("လူမျိုး")) {
            return ViewMode.RACE;
        }
        if (lower.contains("nationality") || lower.contains("citizenship")
                || prompt.contains("နိုင်ငံသား")) {
            return ViewMode.NATIONALITY;
        }
        if (lower.contains("religion") || lower.contains("faith")
                || prompt.contains("ဘာသာ")) {
            return ViewMode.RELIGION;
        }
        if (lower.contains("origin") || lower.contains("hometown") || lower.contains("birthplace")
                || lower.contains("birth city") || lower.contains("native")
                || prompt.contains("မူလ") || prompt.contains("ဇာတိ")) {
            return ViewMode.ORIGIN_CITY;
        }
        if (lower.contains("current city") || Pattern.compile("\\b(city|location|residence|living|town)\\b").matcher(lower).find()
                || prompt.contains("မြို့")) {
            return ViewMode.CITY;
        }
        if (lower.contains("profession") || lower.contains("occupation") || lower.contains("job")
                || lower.contains("career") || lower.contains("work") || lower.contains("employment")
                || prompt.contains("အလုပ်အကိုင်")) {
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
            case RACE -> List.of("race");
            case NATIONALITY -> List.of("nationality");
            case RELIGION -> List.of("religion");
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
