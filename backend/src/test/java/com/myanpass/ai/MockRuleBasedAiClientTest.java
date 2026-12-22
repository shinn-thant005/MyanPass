package com.myanpass.ai;

import com.myanpass.domain.AiStatus;
import com.myanpass.domain.EdgeType;
import com.myanpass.domain.RecordStatus;
import com.myanpass.domain.Severity;
import com.myanpass.domain.ViewMode;
import com.myanpass.dto.CrossCheckResponseDto;
import com.myanpass.dto.GraphEdgeDto;
import com.myanpass.dto.GraphResponseDto;
import com.myanpass.dto.HouseholdHeaderDto;
import com.myanpass.dto.MemberNodeDto;
import com.myanpass.dto.ParsedIntentDto;
import org.junit.jupiter.api.Test;

import java.time.LocalDate;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

class MockRuleBasedAiClientTest {

    private final MockRuleBasedAiClient client = new MockRuleBasedAiClient();

    @Test
    void parseIntent_extractsSerialProfessionAndDegree() {
        ParsedIntentDto result = client.parseIntent("Show 1-degree profession hierarchy for HH-101");

        assertThat(result.serialNumber()).isEqualTo("HH-101");
        assertThat(result.nrcNumber()).isNull();
        assertThat(result.degree()).isEqualTo(1);
        assertThat(result.viewMode()).isEqualTo(ViewMode.PROFESSION);
        assertThat(result.aiStatus()).isEqualTo(AiStatus.LOCAL_RULE_ENGINE);
        assertThat(result.confidence()).isGreaterThan(0.8);
    }

    @Test
    void parseIntent_extractsAndNormalizesNrcAndOriginCity() {
        ParsedIntentDto result = client.parseIntent("Show origin city 3° tree for 12/TaMaNa (Naing) 142856");

        assertThat(result.nrcNumber()).isEqualTo("12/TaMaNa(N)142856");
        assertThat(result.degree()).isEqualTo(3);
        assertThat(result.viewMode()).isEqualTo(ViewMode.ORIGIN_CITY);
        assertThat(result.aiStatus()).isEqualTo(AiStatus.LOCAL_RULE_ENGINE);
    }

    @Test
    void parseIntent_extractsUidAndCurrentCity() {
        ParsedIntentDto result = client.parseIntent("Current city for eid-mm-2025-001001");

        assertThat(result.uidNumber()).isEqualTo("EID-MM-2025-001001");
        assertThat(result.degree()).isEqualTo(2);
        assertThat(result.viewMode()).isEqualTo(ViewMode.CITY);
    }

    @Test
    void parseIntent_normalizesMyanmarDigitSerialAndDetectsCrossCheckAction() {
        ParsedIntentDto mmResult = client.parseIntent("အိမ်ထောင်စုအမှတ် ၁၀၁ ကွဲလွဲချက် စစ်ပေးပါ");
        assertThat(mmResult.serialNumber()).isEqualTo("HH-101");
        assertThat(mmResult.action()).isEqualTo("cross_check");

        ParsedIntentDto enResult = client.parseIntent("Please verify anomaly for 12/TaMaNa (Ei) 142856");
        assertThat(enResult.nrcNumber()).isEqualTo("12/TaMaNa(E)142856");
        assertThat(enResult.action()).isEqualTo("cross_check");

        ParsedIntentDto spaceCrossCheck = client.parseIntent("Run cross check for HH-102");
        assertThat(spaceCrossCheck.serialNumber()).isEqualTo("HH-102");
        assertThat(spaceCrossCheck.action()).isEqualTo("cross_check");
    }

    @Test
    void parseIntent_acceptsBurmeseAndSlashForm66Serials() {
        ParsedIntentDto mmSerial = client.parseIntent("တမန-014825 မိသားစုဇယား ပြပါ");
        assertThat(mmSerial.serialNumber()).isEqualTo("တမန-၀၁၄၈၂၅");

        ParsedIntentDto mmNativeDigits = client.parseIntent("တမန-၀၁၄၈၂၅ ကွဲလွဲချက် စစ်ပေးပါ");
        assertThat(mmNativeDigits.serialNumber()).isEqualTo("တမန-၀၁၄၈၂၅");
        assertThat(mmNativeDigits.action()).isEqualTo("cross_check");

        ParsedIntentDto slashSerial = client.parseIntent("Show tree for 12/TMN-004512");
        assertThat(slashSerial.serialNumber()).isEqualTo("12/TMN-004512");
    }

    @Test
    void parseIntent_detectsRaceNationalityReligionAndBurmeseDegrees() {
        ParsedIntentDto raceMm = client.parseIntent("တမန-၀၁၄၈၂၅ ၁-ဆင့် လူမျိုး ဇယားပြပါ");
        assertThat(raceMm.serialNumber()).isEqualTo("တမန-၀၁၄၈၂၅");
        assertThat(raceMm.degree()).isEqualTo(1);
        assertThat(raceMm.viewMode()).isEqualTo(ViewMode.RACE);
        assertThat(raceMm.displayFields()).containsExactly("race");

        ParsedIntentDto natMm = client.parseIntent("မအမ-၀၁၂၃၀၄ ၂-ဆင့် နိုင်ငံသား ပြပါ");
        assertThat(natMm.degree()).isEqualTo(2);
        assertThat(natMm.viewMode()).isEqualTo(ViewMode.NATIONALITY);
        assertThat(natMm.displayFields()).containsExactly("nationality");

        ParsedIntentDto relMm = client.parseIntent("ပမန-၀၀၈၇၁၁ ၃-ဆင့် ဘာသာ ဇယားပြပါ");
        assertThat(relMm.degree()).isEqualTo(3);
        assertThat(relMm.viewMode()).isEqualTo(ViewMode.RELIGION);
        assertThat(relMm.displayFields()).containsExactly("religion");

        ParsedIntentDto occMm = client.parseIntent("HH-101 အလုပ်အကိုင် ပြပါ");
        assertThat(occMm.viewMode()).isEqualTo(ViewMode.PROFESSION);

        ParsedIntentDto cityMm = client.parseIntent("HH-101 မြို့ ပြပါ");
        assertThat(cityMm.viewMode()).isEqualTo(ViewMode.CITY);

        ParsedIntentDto originMm = client.parseIntent("HH-101 မူလ မြို့ ပြပါ");
        assertThat(originMm.viewMode()).isEqualTo(ViewMode.ORIGIN_CITY);

        ParsedIntentDto raceEn = client.parseIntent("Show ethnicity hierarchy for HH-101");
        assertThat(raceEn.viewMode()).isEqualTo(ViewMode.RACE);

        ParsedIntentDto natEn = client.parseIntent("Show citizenship hierarchy for HH-101");
        assertThat(natEn.viewMode()).isEqualTo(ViewMode.NATIONALITY);

        ParsedIntentDto relEn = client.parseIntent("Show religion tree for HH-101");
        assertThat(relEn.viewMode()).isEqualTo(ViewMode.RELIGION);
    }

    @Test
    void crossCheck_detectsBurmeseHonorificVariationAndFatherConflict() {
        HouseholdHeaderDto hh1 = header(1L, "တမန-၀၁၄၈၂၅");
        HouseholdHeaderDto hh2 = header(2L, "မအမ-၀၁၂၃၀၄");
        HouseholdHeaderDto hh3 = header(3L, "ပမန-၀၀၈၇၁၁");

        MemberNodeDto father = new MemberNodeDto(
                1L, 1L, "တမန-၀၁၄၈၂၅", 1, 0, "ဦးအောင်မင်း", "U Aung Min", "ဦးအောင်မင်း", "U Aung Min", null,
                (short) 12, (short) 4, (short) 1958, LocalDate.of(1958, 4, 12), "M",
                "ဦးဘရွှေ", null, null, null, null, "အိမ်ထောင်ဦးစီး", "အင်ဂျင်နီယာ",
                null, null, null, null, "ဗမာ", "မြန်မာ", "ဗုဒ္ဓ", null,
                null, "ရန်ကုန်", "ပဲခူး", RecordStatus.ACTIVE, null, hh1
        );
        MemberNodeDto sonHonorific = new MemberNodeDto(
                8L, 2L, "မအမ-၀၁၂၃၀၄", 1, 1, "ဦးကျော်ဇင်", "U Kyaw Zin", "ဦးကျော်ဇင်", "U Kyaw Zin", null,
                (short) 19, (short) 1, (short) 1988, LocalDate.of(1988, 1, 19), "M",
                "မောင်အောင်မင်း", 1L, null, null, null, "အိမ်ထောင်ဦးစီး", "လျှပ်စစ်အင်ဂျင်နီယာ",
                null, null, null, null, "ဗမာ", "မြန်မာ", "ဗုဒ္ဓ", null,
                null, "မန္တလေး", "ရန်ကုန်", RecordStatus.ACTIVE, null, hh2
        );
        MemberNodeDto daughterConflict = new MemberNodeDto(
                13L, 3L, "ပမန-၀၀၈၇၁၁", 1, 1, "ဒေါ်စုမြတ်နိုး", "Daw Su Myat Noe", "ဒေါ်စုမြတ်နိုး", "Daw Su Myat Noe", null,
                (short) 5, (short) 7, (short) 1992, LocalDate.of(1992, 7, 5), "F",
                "ဦးတင့်လွင်", 1L, null, null, null, "အိမ်ထောင်ဦးစီး", "သူနာပြု",
                null, null, null, null, "ဗမာ", "မြန်မာ", "ဗုဒ္ဓ", null,
                null, "နေပြည်တော်", "ရန်ကုန်", RecordStatus.ACTIVE, null, hh3
        );

        GraphResponseDto graph = new GraphResponseDto(
                "serial=တမန-၀၁၄၈၂၅", ViewMode.STANDARD, 2, 3,
                List.of(father, sonHonorific, daughterConflict), List.of()
        );
        CrossCheckResponseDto report = client.crossCheck(graph);

        assertThat(report.findings()).extracting("code").contains(
                "HONORIFIC_VARIATION",
                "FATHER_NAME_CONFLICT"
        );
    }

    @Test
    void crossCheck_detectsAllThreeSeededAnomalyTypes() {
        HouseholdHeaderDto hh101 = header(1L, "HH-101");
        HouseholdHeaderDto hh102 = header(2L, "HH-102");
        HouseholdHeaderDto hh103 = header(3L, "HH-103");
        HouseholdHeaderDto hh104 = header(4L, "HH-104");

        MemberNodeDto father = node(1L, hh101, "U Aung Min", LocalDate.of(1958, 4, 12), "M",
                "U Ba Shwe", null, null, null, RecordStatus.ACTIVE);
        MemberNodeDto movedSonLegacy = node(3L, hh101, "Maung Kyaw Zin", LocalDate.of(1988, 1, 19), "M",
                "U Aung Min", 1L, null, null, RecordStatus.MOVED_OUT);
        MemberNodeDto sonHonorificMismatch = node(6L, hh102, "U Kyaw Zin", LocalDate.of(1988, 1, 19), "M",
                "Maung Aung Min", 1L, null, null, RecordStatus.ACTIVE);
        MemberNodeDto daughterConflict = node(12L, hh103, "Daw Su Myat Noe", LocalDate.of(1992, 7, 5), "F",
                "U Tint Lwin", 1L, null, null, RecordStatus.ACTIVE);
        MemberNodeDto mother104 = node(16L, hh104, "Daw Nang Seng", LocalDate.of(1970, 8, 22), "F",
                "U Sai Hla", null, null, null, RecordStatus.ACTIVE);
        MemberNodeDto impossibleAgeSon = node(18L, hh104, "Maung Sai Lin", LocalDate.of(1978, 11, 30), "M",
                "U Sai Kyaw Thu", null, "Daw Nang Seng", 16L, RecordStatus.ACTIVE);

        GraphResponseDto graph = new GraphResponseDto(
                "serial=HH-101",
                ViewMode.STANDARD,
                2,
                4,
                List.of(father, movedSonLegacy, sonHonorificMismatch, daughterConflict, mother104, impossibleAgeSon),
                List.of(new GraphEdgeDto(1L, 6L, EdgeType.FATHER_OF, "Father", true))
        );

        CrossCheckResponseDto report = client.crossCheck(graph);

        assertThat(report.aiStatus()).isEqualTo(AiStatus.LOCAL_RULE_ENGINE);
        assertThat(report.severity()).isEqualTo(Severity.CRITICAL);
        assertThat(report.riskScore()).isGreaterThanOrEqualTo(60);
        assertThat(report.findings()).extracting("code").contains(
                "HONORIFIC_VARIATION",
                "FATHER_NAME_CONFLICT",
                "IMPOSSIBLE_PARENT_AGE_GAP",
                "CROSS_HOUSEHOLD_HONORIFIC_DRIFT"
        );
        assertThat(report.summary()).containsPattern("[\\u1000-\\u109F]");
        assertThat(report.findings()).allSatisfy(f -> {
            assertThat(f.title()).containsPattern("[\\u1000-\\u109F]");
            assertThat(f.description()).containsPattern("[\\u1000-\\u109F]");
            assertThat(f.recommendation()).containsPattern("[\\u1000-\\u109F]");
        });
    }

    @Test
    void crossCheck_flagsChildBornLongAfterDeceasedFather() {
        HouseholdHeaderDto hh = header(1L, "HH-101");
        MemberNodeDto deadFather = new MemberNodeDto(
                1L, 1L, "HH-101", 1, 0, "U Ba", "U Ba", null, "U Ba", null,
                (short) 1, (short) 1, (short) 1960, LocalDate.of(1960, 1, 1), "M",
                null, null, null, null, null, "Head", "Farmer",
                null, null, null, null, "Bamar", "Myanmar", "Buddhism", null,
                null, "Yangon", "Yangon", RecordStatus.DECEASED, null, hh,
                LocalDate.of(2010, 1, 1), "Natural causes", true, 50, "Age 50 (1960–2010)"
        );
        MemberNodeDto child = node(2L, hh, "Maung Min", LocalDate.of(2013, 5, 10), "M",
                "U Ba", 1L, null, null, RecordStatus.ACTIVE);

        GraphResponseDto graph = new GraphResponseDto(
                "serial=HH-101", ViewMode.STANDARD, 1, 1, List.of(deadFather, child), List.of()
        );
        CrossCheckResponseDto report = client.crossCheck(graph);
        assertThat(report.findings()).extracting("code").contains("POSTHUMOUS_BIRTH_ANOMALY");
    }

    private HouseholdHeaderDto header(long id, String serial) {
        return new HouseholdHeaderDto(id, serial, "TKS", "LWK", LocalDate.of(2021, 1, 1),
                "1", "1", "1", null, "Street", "Ward", null, null, "Yangon",
                "Tamwe", "PS", "Yangon Region", 1, 1, LocalDate.of(2025, 1, 1));
    }

    private MemberNodeDto node(
            long id,
            HouseholdHeaderDto hh,
            String name,
            LocalDate dob,
            String sex,
            String fatherNameRaw,
            Long fatherId,
            String motherNameRaw,
            Long motherId,
            RecordStatus status
    ) {
        return new MemberNodeDto(
                id, hh.id(), hh.serialNumber(), 1, 0,
                name, name, null, name, null,
                (short) dob.getDayOfMonth(), (short) dob.getMonthValue(), (short) dob.getYear(), dob, sex,
                fatherNameRaw, fatherId, motherNameRaw, motherId, null,
                "Head", "Engineer", null, null, null, null,
                "Bamar", "Myanmar", "Buddhism", null,
                null, "Yangon", "Taunggyi", status, null, hh
        );
    }
}
