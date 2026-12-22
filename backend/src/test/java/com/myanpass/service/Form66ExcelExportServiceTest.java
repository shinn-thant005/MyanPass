package com.myanpass.service;

import com.myanpass.domain.Household;
import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.RecordStatus;
import com.myanpass.repository.HouseholdMemberRepository;
import com.myanpass.repository.HouseholdRepository;
import org.apache.poi.ss.usermodel.PrintSetup;
import org.apache.poi.ss.usermodel.Sheet;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.transaction.annotation.Transactional;

import java.io.ByteArrayInputStream;
import java.lang.reflect.Method;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.contains;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class Form66ExcelExportServiceTest {

    @Mock
    private HouseholdRepository householdRepository;
    @Mock
    private HouseholdMemberRepository memberRepository;
    @Mock
    private AuditService auditService;

    @InjectMocks
    private Form66ExcelExportService service;

    @Test
    void exportHousehold_generatesExact17ColumnOfficialForm66_6Workbook() throws Exception {
        Household hh = new Household();
        ReflectionTestUtils.setField(hh, "id", 1L);
        hh.updateHeader(
                "တမန-၀၁၄၈၂၅", "သ.က.စ-၁၂/တမန-၀၄", "လဝ/တမန-၂၀၁၉/၁၀၈",
                LocalDate.of(2019, 3, 10), "၂၄", "တတိယထပ်", "၃၀၂", "တိုက် ၁၄ (အေ)",
                "ဗညားဒလလမ်း", "ကျောက်မြောင်းအရှေ့", null, null, "ရန်ကုန်", "တာမွေ",
                "တာမွေမြို့မရဲစခန်း", "ရန်ကုန်တိုင်းဒေသကြီး", 2, 1,
                LocalDate.of(2025, 11, 18), "ပုံစံ ၆၆/၆ (တတိယပုံစံ)",
                "မြို့နယ်ဦးစီးမှူး", LocalDate.of(2019, 3, 15), "စလ-019826"
        );

        HouseholdMember head = member(hh, 1, "ဦးအောင်မင်း", "U Aung Min", (short) 12, (short) 4, (short) 1958,
                "M", "ဦးဘရွှေ", "အိမ်ထောင်ဦးစီး", "အငြိမ်းစား အင်ဂျင်နီယာ", "12/TaMaNa", "(N)", "084211",
                "12/TaMaNa(N)084211", null, "ဗမာ", "မြန်မာ", "ဗုဒ္ဓ", "စလ-019826", RecordStatus.ACTIVE, null);
        HouseholdMember daughter = member(hh, 2, "မစုမြတ်နိုး", "Ma Su Myat Noe", (short) 5, (short) 7, (short) 1992,
                "F", "ဦးအောင်မင်း", "သမီး", "သူနာပြု", null, null, null,
                null, null, "ဗမာ/ရှမ်း", "မြန်မာ", "ဗုဒ္ဓ", "နေပြည်တော်သို့ ပြောင်းရွှေ့", RecordStatus.ACTIVE, null);
        HouseholdMember deceased = member(hh, 3, "ဒေါ်မြယဉ်", "Daw Mya Yin", (short) 14, (short) 2, (short) 1938,
                "F", "ဦးခင်မောင်", "ယောက္ခမ", "အိမ်ရှင်မ", "13/TaKaNa", "(N)", "011904",
                "13/TaKaNa(N)011904", null, "ရှမ်း", "မြန်မာ", "ဗုဒ္ဓ", null, RecordStatus.DECEASED,
                LocalDate.of(2021, 8, 19));

        when(householdRepository.findById(1L)).thenReturn(Optional.of(hh));
        when(memberRepository.findByHouseholdIdOrderBySrNoAsc(1L)).thenReturn(List.of(head, daughter, deceased));

        Form66ExcelExportService.ExcelExportPayload payload = service.exportHousehold(1L, "tester");
        assertThat(payload.serialNumber()).isEqualTo("တမန-၀၁၄၈၂၅");
        assertThat(payload.bytes()).isNotEmpty();
        verify(auditService).record(eq("tester"), eq("EXPORT_FORM66_EXCEL"), contains("members=3"));

        try (XSSFWorkbook wb = new XSSFWorkbook(new ByteArrayInputStream(payload.bytes()))) {
            Sheet sheet = wb.getSheetAt(0);
            PrintSetup ps = sheet.getPrintSetup();
            assertThat(ps.getLandscape()).isTrue();
            assertThat(ps.getPaperSize()).isEqualTo(PrintSetup.A4_PAPERSIZE);
            assertThat(ps.getFitWidth()).isEqualTo((short) 1);

            // Official title banners
            assertThat(sheet.getRow(0).getCell(0).getStringCellValue()).isEqualTo("ပြည်ထောင်စု သမ္မတမြန်မာနိုင်ငံတော်");
            assertThat(sheet.getRow(1).getCell(0).getStringCellValue()).isEqualTo("အမျိုးသားမှတ်ပုံတင်နှင့် နိုင်ငံသားဦးစီးဌာန");
            assertThat(sheet.getRow(2).getCell(0).getStringCellValue()).isEqualTo("အိမ်ထောင်စု လူဦးရေစာရင်း");
            assertThat(sheet.getRow(3).getCell(0).getStringCellValue()).isEqualTo("ပုံစံ ၆၆/၆ (တတိယပုံစံ)");

            // Exact 17 column numbering row 1..17 (row 11)
            assertThat(sheet.getRow(11).getCell(0).getStringCellValue()).isEqualTo("၁");
            assertThat(sheet.getRow(11).getCell(12).getStringCellValue()).isEqualTo("၁၃");
            assertThat(sheet.getRow(11).getCell(16).getStringCellValue()).isEqualTo("၁၇");

            // Member row checks
            assertThat(sheet.getRow(12).getCell(1).getStringCellValue()).isEqualTo("ဦးအောင်မင်း");
            assertThat(sheet.getRow(12).getCell(5).getStringCellValue()).isEqualTo("✓");
            assertThat(sheet.getRow(12).getCell(6).getStringCellValue()).isEmpty();
            assertThat(sheet.getRow(12).getCell(10).getStringCellValue()).isEqualTo("12/TaMaNa");
            assertThat(sheet.getRow(12).getCell(11).getStringCellValue()).isEqualTo("(N)084211");
            assertThat(sheet.getRow(12).getCell(12).getStringCellValue()).isEmpty();

            assertThat(sheet.getRow(13).getCell(6).getStringCellValue()).isEqualTo("✓");
            assertThat(sheet.getRow(13).getCell(13).getStringCellValue()).isEqualTo("ဗမာ/ရှမ်း");

            assertThat(sheet.getRow(14).getCell(16).getStringCellValue()).contains("ကွယ်လွန်");

            // Summary row (row 22 since MIN_DATA_ROWS = 10 -> 12 + 10)
            assertThat(sheet.getRow(22).getCell(5).getStringCellValue()).isEqualTo("၁");
            assertThat(sheet.getRow(22).getCell(6).getStringCellValue()).isEqualTo("၂");

            // Footer: ကျောဘက်သို့ + မြို့နယ်ဦးစီးမှူး
            assertThat(sheet.getRow(24).getCell(0).getStringCellValue()).contains("ကျောဘက်သို့");
            assertThat(sheet.getRow(24).getCell(12).getStringCellValue()).isEqualTo("မြို့နယ်ဦးစီးမှူး");
        }
    }

    @Test
    void exportHousehold_isWritableTransactionalAndHandlesEmptyNullableHousehold() throws Exception {
        Method method = Form66ExcelExportService.class.getMethod("exportHousehold", Long.class, String.class);
        Transactional tx = method.getAnnotation(Transactional.class);
        assertThat(tx).isNotNull();
        assertThat(tx.readOnly()).isFalse();

        Household sparse = new Household();
        ReflectionTestUtils.setField(sparse, "id", 99L);
        when(householdRepository.findById(99L)).thenReturn(Optional.of(sparse));
        when(memberRepository.findByHouseholdIdOrderBySrNoAsc(99L)).thenReturn(List.of());

        Form66ExcelExportService.ExcelExportPayload payload = service.exportHousehold(99L, "auditor");
        assertThat(payload.serialNumber()).isNull();
        assertThat(payload.bytes()).isNotEmpty();
        verify(auditService).record(eq("auditor"), eq("EXPORT_FORM66_EXCEL"), contains("householdId=99"));
        verify(auditService).record(eq("auditor"), eq("EXPORT_FORM66_EXCEL"), contains("members=0"));
    }

    private HouseholdMember member(
            Household hh, int srNo, String mm, String en, short d, short mo, short y,
            String sex, String father, String rel, String occ,
            String nrcTownship, String nrcSym, String nrcSer, String nrcFull, String frc,
            String race, String nat, String religion, String remark,
            RecordStatus status, LocalDate dod
    ) {
        HouseholdMember m = new HouseholdMember();
        m.assignHousehold(hh, srNo, rel);
        m.updateDetails(mm, en, null, d, mo, y, LocalDate.of(y, mo, d), sex,
                father, null, rel, occ, nrcTownship, nrcSym, nrcSer, nrcFull,
                race, nat, religion, remark, null, "ရန်ကုန်", "ရန်ကုန်", status);
        m.setNrcForeignerNo(frc);
        m.setDeathInfo(dod, null);
        return m;
    }
}
