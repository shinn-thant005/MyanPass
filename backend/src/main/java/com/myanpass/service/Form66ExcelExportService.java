package com.myanpass.service;

import com.myanpass.ai.IdentifierNormalizer;
import com.myanpass.domain.Household;
import com.myanpass.domain.HouseholdMember;
import com.myanpass.domain.RecordStatus;
import com.myanpass.exception.ResourceNotFoundException;
import com.myanpass.repository.HouseholdMemberRepository;
import com.myanpass.repository.HouseholdRepository;
import org.apache.poi.ss.usermodel.BorderStyle;
import org.apache.poi.ss.usermodel.Cell;
import org.apache.poi.ss.usermodel.CellStyle;
import org.apache.poi.ss.usermodel.FillPatternType;
import org.apache.poi.ss.usermodel.Font;
import org.apache.poi.ss.usermodel.HorizontalAlignment;
import org.apache.poi.ss.usermodel.PageMargin;
import org.apache.poi.ss.usermodel.PrintSetup;
import org.apache.poi.ss.usermodel.Row;
import org.apache.poi.ss.usermodel.Sheet;
import org.apache.poi.ss.usermodel.VerticalAlignment;
import org.apache.poi.ss.util.CellRangeAddress;
import org.apache.poi.ss.util.RegionUtil;
import org.apache.poi.xssf.usermodel.XSSFCellStyle;
import org.apache.poi.xssf.usermodel.XSSFColor;
import org.apache.poi.xssf.usermodel.XSSFFont;
import org.apache.poi.xssf.usermodel.XSSFWorkbook;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.List;

/**
 * Generates an official 17-column landscape Myanmar Form 66/6
 * ({@code ပုံစံ ၆၆/၆ (တတိယပုံစံ)}) Excel workbook (.xlsx) for a single household.
 */
@Service
public class Form66ExcelExportService {

    private static final String MYANMAR_FONT = "Pyidaungsu";
    private static final DateTimeFormatter DATE_FMT = DateTimeFormatter.ofPattern("dd-MM-yyyy");
    private static final int MIN_DATA_ROWS = 10;
    private static final int LAST_COL = 16; // 17 columns: 0..16

    // Tuned widths (1/256th char units) for landscape A4 fit-to-1-page-wide
    private static final int[] COLUMN_WIDTHS = {
            6 * 256,   // 1  စဉ်
            22 * 256,  // 2  အမည်
            6 * 256,   // 3  ရက်
            6 * 256,   // 4  လ
            8 * 256,   // 5  နှစ်
            6 * 256,   // 6  ကျား
            6 * 256,   // 7  မ
            20 * 256,  // 8  အဘအမည်
            18 * 256,  // 9  အိမ်ထောင်ဦးစီးနှင့် တော်စပ်ပုံ
            18 * 256,  // 10 အလုပ်အကိုင်
            14 * 256,  // 11 မြို့နယ်သင်္ကေတ
            15 * 256,  // 12 နိုင်ငံသား (NRC)
            14 * 256,  // 13 နိုင်ငံခြားသား (FRC)
            13 * 256,  // 14 လူမျိုး
            11 * 256,  // 15 နိုင်ငံသား
            11 * 256,  // 16 ဘာသာ
            24 * 256   // 17 မှတ်ချက်
    };

    private static final String[] COLUMN_NUMBERS_MM = {
            "၁", "၂", "၃", "၄", "၅", "၆", "၇", "၈", "၉",
            "၁၀", "၁၁", "၁၂", "၁၃", "၁၄", "၁၅", "၁၆", "၁၇"
    };

    private final HouseholdRepository householdRepository;
    private final HouseholdMemberRepository memberRepository;
    private final AuditService auditService;

    public Form66ExcelExportService(
            HouseholdRepository householdRepository,
            HouseholdMemberRepository memberRepository,
            AuditService auditService
    ) {
        this.householdRepository = householdRepository;
        this.memberRepository = memberRepository;
        this.auditService = auditService;
    }

    public record ExcelExportPayload(String serialNumber, byte[] bytes) {
    }

    @Transactional
    public ExcelExportPayload exportHousehold(Long householdId, String actor) {
        Household household = householdRepository.findById(householdId)
                .orElseThrow(() -> new ResourceNotFoundException("No household found with id " + householdId + "."));
        List<HouseholdMember> members = memberRepository.findByHouseholdIdOrderBySrNoAsc(householdId);

        byte[] xlsxBytes = buildWorkbook(household, members);
        auditService.record(actor, "EXPORT_FORM66_EXCEL",
                "householdId=" + household.getId()
                        + ",serial=" + (household.getSerialNumber() == null ? "none" : household.getSerialNumber())
                        + ",members=" + members.size());
        return new ExcelExportPayload(household.getSerialNumber(), xlsxBytes);
    }

    byte[] buildWorkbook(Household household, List<HouseholdMember> members) {
        List<HouseholdMember> safeMembers = members == null ? List.of() : members;
        try (XSSFWorkbook workbook = new XSSFWorkbook();
             ByteArrayOutputStream out = new ByteArrayOutputStream()) {

            Sheet sheet = workbook.createSheet("ပုံစံ ၆၆-၆");
            configureSheetLayout(sheet);

            Styles styles = new Styles(workbook);

            // 1. Official Title Rows (0..3)
            writeMergedBanner(sheet, 0, "ပြည်ထောင်စု သမ္မတမြန်မာနိုင်ငံတော်", styles.titleMain, 24f);
            writeMergedBanner(sheet, 1, "အမျိုးသားမှတ်ပုံတင်နှင့် နိုင်ငံသားဦးစီးဌာန", styles.titleSub, 21f);
            writeMergedBanner(sheet, 2, "အိမ်ထောင်စု လူဦးရေစာရင်း", styles.titleHero, 26f);
            String edition = nonBlankOr(household.getFormEdition(), Household.DEFAULT_FORM_EDITION);
            writeMergedBanner(sheet, 3, edition, styles.edition, 19f);

            // Spacer row 4
            sheet.createRow(4).setHeightInPoints(8f);

            // 2. Top Metadata Block (rows 5..7)
            Row meta1 = sheet.createRow(5);
            meta1.setHeightInPoints(24f);
            writeLabeledMerged(sheet, meta1, 0, 2,
                    "သ.က.စ အကွက်အမှတ် : " + dashOr(household.getThaKaSaBlock()), styles.meta);
            writeLabeledMerged(sheet, meta1, 3, 6,
                    "လဝက စာရွက်အမှတ် : " + dashOr(household.getLaWaSheetNo()), styles.meta);
            writeLabeledMerged(sheet, meta1, 7, 10,
                    "အိမ်ထောင်စုအမှတ်စဉ် : " + dashOr(household.getSerialNumber()), styles.metaBold);
            writeLabeledMerged(sheet, meta1, 11, 13,
                    "စလ / မှတ်တမ်းအမှတ် : " + dashOr(household.getFormSlipNo()), styles.meta);
            writeLabeledMerged(sheet, meta1, 14, 16,
                    "ဤပုံစံကိုဖွင့်သည့်ရက်စွဲ : " + formatDateMm(household.getDateOfEntry()), styles.meta);

            Row meta2 = sheet.createRow(6);
            meta2.setHeightInPoints(24f);
            writeLabeledMerged(sheet, meta2, 0, 2,
                    "တိုင်းဒေသကြီး / ပြည်နယ် : " + dashOr(household.getStateDivision()), styles.meta);
            writeLabeledMerged(sheet, meta2, 3, 5,
                    "မြို့ : " + dashOr(household.getTown()), styles.meta);
            writeLabeledMerged(sheet, meta2, 6, 8,
                    "မြို့နယ် : " + dashOr(household.getTownship()), styles.meta);
            writeLabeledMerged(sheet, meta2, 9, 11,
                    "ရဲစခန်း : " + dashOr(household.getPoliceStation()), styles.meta);
            writeLabeledMerged(sheet, meta2, 12, 14,
                    "ရပ်ကွက် : " + dashOr(household.getWard()), styles.meta);
            writeLabeledMerged(sheet, meta2, 15, 16,
                    "ကျေးရွာအုပ်စု : " + dashOr(household.getVillageTract()), styles.meta);

            Row meta3 = sheet.createRow(7);
            meta3.setHeightInPoints(24f);
            writeLabeledMerged(sheet, meta3, 0, 2,
                    "ကျေးရွာ : " + dashOr(household.getVillage()), styles.meta);
            writeLabeledMerged(sheet, meta3, 3, 6,
                    "လမ်း : " + dashOr(household.getStreet()), styles.meta);
            writeLabeledMerged(sheet, meta3, 7, 9,
                    "အိမ်အမှတ် : " + dashOr(household.getHouseNo()), styles.meta);
            writeLabeledMerged(sheet, meta3, 10, 12,
                    "လူနေအဆောက်အအုံအမှတ် : " + dashOr(household.getBuildingNo()), styles.meta);
            writeLabeledMerged(sheet, meta3, 13, 14,
                    "အလွှာ : " + dashOr(household.getFloorNo()), styles.meta);
            writeLabeledMerged(sheet, meta3, 15, 16,
                    "အခန်းအမှတ် : " + dashOr(household.getRoomNo()), styles.meta);

            // Spacer row 8
            sheet.createRow(8).setHeightInPoints(8f);

            // 3. Official 17-Column Merged Header (rows 9..10) + Numbering Row (row 11)
            writeTableHeader(sheet, styles);

            // 4. Member Data Rows (starting row 12)
            int startDataRow = 12;
            int totalDataRows = Math.max(safeMembers.size(), MIN_DATA_ROWS);
            int maleCount = 0;
            int femaleCount = 0;

            for (int i = 0; i < totalDataRows; i++) {
                Row row = sheet.createRow(startDataRow + i);
                if (i < safeMembers.size()) {
                    HouseholdMember m = safeMembers.get(i);
                    boolean isMale = "M".equalsIgnoreCase(m.getSex());
                    if (isMale) {
                        maleCount++;
                    } else if ("F".equalsIgnoreCase(m.getSex())) {
                        femaleCount++;
                    }

                    String displayName = nonBlankOr(m.getFullNameMm(), nonBlankOr(m.getFullNameEn(), ""));
                    String day = resolveDobPart(m.getDobDay(), m.getDateOfBirth(), DobPart.DAY);
                    String month = resolveDobPart(m.getDobMonth(), m.getDateOfBirth(), DobPart.MONTH);
                    String year = resolveDobPart(m.getDobYear(), m.getDateOfBirth(), DobPart.YEAR);
                    String nrcTownship = resolveNrcTownshipCode(m);
                    String nrcCitizen = resolveNrcCitizenPart(m);
                    String remark = formatRemark(m);

                    row.setHeightInPoints(estimateRowHeight(displayName, m.getFatherNameRaw(),
                            m.getRelationshipToHead(), m.getOccupation(), remark));

                    setCell(row, 0, toMmNumber(m.getSrNo() != null ? m.getSrNo() : (i + 1)), styles.cellCenter);
                    setCell(row, 1, displayName, styles.cellLeft);
                    setCell(row, 2, day, styles.cellCenter);
                    setCell(row, 3, month, styles.cellCenter);
                    setCell(row, 4, year, styles.cellCenter);
                    setCell(row, 5, isMale ? "✓" : "", styles.cellCheck);
                    setCell(row, 6, "F".equalsIgnoreCase(m.getSex()) ? "✓" : "", styles.cellCheck);
                    setCell(row, 7, emptyOr(m.getFatherNameRaw()), styles.cellLeft);
                    setCell(row, 8, emptyOr(m.getRelationshipToHead()), styles.cellCenter);
                    setCell(row, 9, emptyOr(m.getOccupation()), styles.cellLeft);
                    setCell(row, 10, nrcTownship, styles.cellCenter);
                    setCell(row, 11, nrcCitizen, styles.cellCenter);
                    setCell(row, 12, emptyOr(m.getNrcForeignerNo()), styles.cellCenter);
                    setCell(row, 13, emptyOr(m.getRace()), styles.cellCenter);
                    setCell(row, 14, emptyOr(m.getNationality()), styles.cellCenter);
                    setCell(row, 15, emptyOr(m.getReligion()), styles.cellCenter);
                    setCell(row, 16, remark, styles.cellLeft);
                } else {
                    row.setHeightInPoints(24f);
                    for (int c = 0; c <= LAST_COL; c++) {
                        setCell(row, c, "", c == 0 || (c >= 2 && c <= 6) ? styles.cellCenter : styles.cellLeft);
                    }
                }
            }

            // 5. Summary Row
            int summaryRowIdx = startDataRow + totalDataRows;
            Row summaryRow = sheet.createRow(summaryRowIdx);
            summaryRow.setHeightInPoints(26f);
            mergeAndStyle(sheet, summaryRowIdx, summaryRowIdx, 0, 4,
                    "စုစုပေါင်း (စာရင်းရှိ လူဦးရေ)", styles.summaryLabel);
            setCell(summaryRow, 5, toMmNumber(maleCount), styles.summaryCount);
            setCell(summaryRow, 6, toMmNumber(femaleCount), styles.summaryCount);

            int totalCount = maleCount + femaleCount;
            String summaryText = "ကျား - " + toMmNumber(maleCount) + " ဦး   |   "
                    + "မ - " + toMmNumber(femaleCount) + " ဦး   |   "
                    + "စုစုပေါင်း - " + toMmNumber(totalCount) + " ဦး";
            if (household.getLastInspectedDate() != null) {
                summaryText += "      (နောက်ဆုံးစစ်ဆေးရက် : " + formatDateMm(household.getLastInspectedDate()) + ")";
            }
            mergeAndStyle(sheet, summaryRowIdx, summaryRowIdx, 7, LAST_COL, summaryText, styles.summaryDetail);

            // Spacer row
            sheet.createRow(summaryRowIdx + 1).setHeightInPoints(18f);

            // 6. Footer: ကျောဘက်သို့ + Officer Signature Block
            int footerRow1Idx = summaryRowIdx + 2;
            Row footer1 = sheet.createRow(footerRow1Idx);
            footer1.setHeightInPoints(24f);
            Cell backNote = footer1.createCell(0);
            backNote.setCellValue("ကျောဘက်သို့ ➔");
            backNote.setCellStyle(styles.footerNote);
            sheet.addMergedRegion(new CellRangeAddress(footerRow1Idx, footerRow1Idx, 0, 4));

            String officerTitle = nonBlankOr(household.getOfficerTitle(), "မြို့နယ်ဦးစီးမှူး");
            Cell officerLabel = footer1.createCell(12);
            officerLabel.setCellValue(officerTitle);
            officerLabel.setCellStyle(styles.officerTitle);
            sheet.addMergedRegion(new CellRangeAddress(footerRow1Idx, footerRow1Idx, 12, LAST_COL));

            int footerRow2Idx = footerRow1Idx + 1;
            Row footer2 = sheet.createRow(footerRow2Idx);
            footer2.setHeightInPoints(26f);
            Cell sigLine = footer2.createCell(12);
            sigLine.setCellValue("လက်မှတ် ........................................");
            sigLine.setCellStyle(styles.officerDetail);
            sheet.addMergedRegion(new CellRangeAddress(footerRow2Idx, footerRow2Idx, 12, LAST_COL));

            int footerRow3Idx = footerRow2Idx + 1;
            Row footer3 = sheet.createRow(footerRow3Idx);
            footer3.setHeightInPoints(22f);
            Cell signedDate = footer3.createCell(12);
            signedDate.setCellValue("ရက်စွဲ : " + formatDateMm(household.getOfficerSignedDate()));
            signedDate.setCellStyle(styles.officerDetail);
            sheet.addMergedRegion(new CellRangeAddress(footerRow3Idx, footerRow3Idx, 12, LAST_COL));

            workbook.write(out);
            return out.toByteArray();
        } catch (IOException ex) {
            throw new UncheckedIOException("Failed to generate Form 66/6 Excel export.", ex);
        }
    }

    private void configureSheetLayout(Sheet sheet) {
        for (int c = 0; c <= LAST_COL; c++) {
            sheet.setColumnWidth(c, COLUMN_WIDTHS[c]);
        }
        sheet.setDisplayGridlines(true);
        sheet.setFitToPage(true);
        sheet.setAutobreaks(true);
        PrintSetup ps = sheet.getPrintSetup();
        ps.setLandscape(true);
        ps.setPaperSize(PrintSetup.A4_PAPERSIZE);
        ps.setFitWidth((short) 1);
        ps.setFitHeight((short) 0);
        sheet.setMargin(PageMargin.LEFT, 0.25);
        sheet.setMargin(PageMargin.RIGHT, 0.25);
        sheet.setMargin(PageMargin.TOP, 0.35);
        sheet.setMargin(PageMargin.BOTTOM, 0.35);
        sheet.setHorizontallyCenter(true);
    }

    private void writeMergedBanner(Sheet sheet, int rowIdx, String text, CellStyle style, float heightPt) {
        Row row = sheet.createRow(rowIdx);
        row.setHeightInPoints(heightPt);
        Cell cell = row.createCell(0);
        cell.setCellValue(text);
        cell.setCellStyle(style);
        sheet.addMergedRegion(new CellRangeAddress(rowIdx, rowIdx, 0, LAST_COL));
    }

    private void writeLabeledMerged(Sheet sheet, Row row, int startCol, int endCol, String value, CellStyle style) {
        int r = row.getRowNum();
        for (int c = startCol; c <= endCol; c++) {
            Cell cell = row.createCell(c);
            if (c == startCol) {
                cell.setCellValue(value);
            }
            cell.setCellStyle(style);
        }
        if (endCol > startCol) {
            CellRangeAddress region = new CellRangeAddress(r, r, startCol, endCol);
            sheet.addMergedRegion(region);
            applyThinBorder(region, sheet);
        }
    }

    private void writeTableHeader(Sheet sheet, Styles styles) {
        Row h1 = sheet.createRow(9);
        h1.setHeightInPoints(26f);
        Row h2 = sheet.createRow(10);
        h2.setHeightInPoints(28f);

        // Single columns merged vertically across rows 9..10
        mergeAndStyle(sheet, 9, 10, 0, 0, "စဉ်", styles.header);
        mergeAndStyle(sheet, 9, 10, 1, 1, "အမည်", styles.header);
        mergeAndStyle(sheet, 9, 10, 7, 7, "အဘအမည်", styles.header);
        mergeAndStyle(sheet, 9, 10, 8, 8, "အိမ်ထောင်ဦးစီးနှင့်\nမည်သို့တော်စပ်သည်", styles.header);
        mergeAndStyle(sheet, 9, 10, 9, 9, "အလုပ်အကိုင်", styles.header);
        mergeAndStyle(sheet, 9, 10, 13, 13, "လူမျိုး", styles.header);
        mergeAndStyle(sheet, 9, 10, 14, 14, "နိုင်ငံသား", styles.header);
        mergeAndStyle(sheet, 9, 10, 15, 15, "ဘာသာ", styles.header);
        mergeAndStyle(sheet, 9, 10, 16, 16, "မှတ်ချက်", styles.header);

        // Grouped column 3..5: မွေးဖွားသည်
        mergeAndStyle(sheet, 9, 9, 2, 4, "မွေးဖွားသည်", styles.header);
        setCell(h2, 2, "ရက်", styles.header);
        setCell(h2, 3, "လ", styles.header);
        setCell(h2, 4, "ခုနှစ်", styles.header);

        // Grouped column 6..7: လိင်
        mergeAndStyle(sheet, 9, 9, 5, 6, "လိင်", styles.header);
        setCell(h2, 5, "ကျား", styles.header);
        setCell(h2, 6, "မ", styles.header);

        // Grouped column 11..13: မှတ်ပုံတင်အမှတ်စဉ်
        mergeAndStyle(sheet, 9, 9, 10, 12, "မှတ်ပုံတင်အမှတ်စဉ်", styles.header);
        setCell(h2, 10, "မြို့နယ်သင်္ကေတ", styles.header);
        setCell(h2, 11, "နိုင်ငံသား", styles.header);
        setCell(h2, 12, "နိုင်ငံခြားသား", styles.header);

        // Numbering row 11: ၁..၁၇
        Row numRow = sheet.createRow(11);
        numRow.setHeightInPoints(20f);
        for (int c = 0; c <= LAST_COL; c++) {
            setCell(numRow, c, COLUMN_NUMBERS_MM[c], styles.colNumber);
        }
    }

    private void mergeAndStyle(
            Sheet sheet, int r1, int r2, int c1, int c2, String text, CellStyle style
    ) {
        for (int r = r1; r <= r2; r++) {
            Row row = sheet.getRow(r);
            if (row == null) {
                row = sheet.createRow(r);
            }
            for (int c = c1; c <= c2; c++) {
                Cell cell = row.getCell(c);
                if (cell == null) {
                    cell = row.createCell(c);
                }
                if (r == r1 && c == c1) {
                    cell.setCellValue(text);
                }
                cell.setCellStyle(style);
            }
        }
        if (r2 > r1 || c2 > c1) {
            CellRangeAddress region = new CellRangeAddress(r1, r2, c1, c2);
            sheet.addMergedRegion(region);
            applyThinBorder(region, sheet);
        }
    }

    private void applyThinBorder(CellRangeAddress region, Sheet sheet) {
        RegionUtil.setBorderTop(BorderStyle.THIN, region, sheet);
        RegionUtil.setBorderBottom(BorderStyle.THIN, region, sheet);
        RegionUtil.setBorderLeft(BorderStyle.THIN, region, sheet);
        RegionUtil.setBorderRight(BorderStyle.THIN, region, sheet);
    }

    private void setCell(Row row, int col, String value, CellStyle style) {
        Cell cell = row.getCell(col);
        if (cell == null) {
            cell = row.createCell(col);
        }
        cell.setCellValue(value);
        cell.setCellStyle(style);
    }

    private enum DobPart { DAY, MONTH, YEAR }

    private String resolveDobPart(Short discrete, LocalDate dob, DobPart part) {
        if (discrete != null) {
            return toMmNumber(discrete);
        }
        if (dob != null) {
            return switch (part) {
                case DAY -> toMmNumber(dob.getDayOfMonth());
                case MONTH -> toMmNumber(dob.getMonthValue());
                case YEAR -> toMmNumber(dob.getYear());
            };
        }
        return "";
    }

    private String resolveNrcTownshipCode(HouseholdMember m) {
        if (m.getNrcTownshipCode() != null && !m.getNrcTownshipCode().isBlank()) {
            return m.getNrcTownshipCode().trim();
        }
        if (m.getNrcNumber() != null) {
            int paren = m.getNrcNumber().indexOf('(');
            if (paren > 0) {
                return m.getNrcNumber().substring(0, paren).trim();
            }
        }
        return "";
    }

    private String resolveNrcCitizenPart(HouseholdMember m) {
        String sym = m.getNrcSymbol() == null ? "" : m.getNrcSymbol().trim();
        String ser = m.getNrcSerial() == null ? "" : m.getNrcSerial().trim();
        if (!sym.isEmpty() || !ser.isEmpty()) {
            if (!sym.isEmpty() && !sym.startsWith("(") && !sym.endsWith(")")) {
                sym = "(" + sym + ")";
            }
            return (sym + ser).trim();
        }
        if (m.getNrcNumber() != null && !m.getNrcNumber().isBlank()) {
            int paren = m.getNrcNumber().indexOf('(');
            if (paren >= 0) {
                return m.getNrcNumber().substring(paren).trim();
            }
            return m.getNrcNumber().trim();
        }
        return "";
    }

    private String formatRemark(HouseholdMember m) {
        String base = emptyOr(m.getRemark());
        if (m.getRecordStatus() == RecordStatus.DECEASED) {
            String deathTag = m.getDateOfDeath() != null
                    ? "ကွယ်လွန် (" + formatDateMm(m.getDateOfDeath()) + ")"
                    : "ကွယ်လွန်";
            if (base.isEmpty()) {
                return deathTag;
            }
            if (!base.contains("ကွယ်လွန်")) {
                return base + " · " + deathTag;
            }
        }
        return base;
    }

    private float estimateRowHeight(String... values) {
        int maxLines = 1;
        for (String v : values) {
            if (v == null || v.isEmpty()) {
                continue;
            }
            int len = v.length();
            int explicit = v.split("\\R").length;
            int wrapped = Math.max(explicit, (int) Math.ceil(len / 20.0));
            if (wrapped > maxLines) {
                maxLines = wrapped;
            }
        }
        return Math.max(25f, Math.min(64f, 14f + maxLines * 14f));
    }

    private String toMmNumber(int value) {
        return IdentifierNormalizer.toMyanmarDigits(String.valueOf(value));
    }

    private String formatDateMm(LocalDate date) {
        if (date == null) {
            return "—";
        }
        return IdentifierNormalizer.toMyanmarDigits(date.format(DATE_FMT));
    }

    private String nonBlankOr(String value, String fallback) {
        return (value != null && !value.isBlank()) ? value.trim() : fallback;
    }

    private String dashOr(String value) {
        return (value != null && !value.isBlank()) ? value.trim() : "—";
    }

    private String emptyOr(String value) {
        return (value != null && !value.isBlank()) ? value.trim() : "";
    }

    private static final class Styles {
        final XSSFCellStyle titleMain;
        final XSSFCellStyle titleSub;
        final XSSFCellStyle titleHero;
        final XSSFCellStyle edition;
        final XSSFCellStyle meta;
        final XSSFCellStyle metaBold;
        final XSSFCellStyle header;
        final XSSFCellStyle colNumber;
        final XSSFCellStyle cellLeft;
        final XSSFCellStyle cellCenter;
        final XSSFCellStyle cellCheck;
        final XSSFCellStyle summaryLabel;
        final XSSFCellStyle summaryCount;
        final XSSFCellStyle summaryDetail;
        final XSSFCellStyle footerNote;
        final XSSFCellStyle officerTitle;
        final XSSFCellStyle officerDetail;

        Styles(XSSFWorkbook wb) {
            XSSFColor headerFill = new XSSFColor(new byte[]{(byte) 0xE2, (byte) 0xE8, (byte) 0xF0}, null);
            XSSFColor numberFill = new XSSFColor(new byte[]{(byte) 0xF1, (byte) 0xF5, (byte) 0xF9}, null);
            XSSFColor metaFill = new XSSFColor(new byte[]{(byte) 0xF8, (byte) 0xFA, (byte) 0xFC}, null);

            titleMain = baseStyle(wb, 12, true, HorizontalAlignment.CENTER, false, null);
            titleSub = baseStyle(wb, 11, true, HorizontalAlignment.CENTER, false, null);
            titleHero = baseStyle(wb, 14, true, HorizontalAlignment.CENTER, false, null);
            edition = baseStyle(wb, 10, false, HorizontalAlignment.CENTER, false, null);

            meta = baseStyle(wb, 9, false, HorizontalAlignment.LEFT, true, metaFill);
            metaBold = baseStyle(wb, 9, true, HorizontalAlignment.LEFT, true, metaFill);

            header = baseStyle(wb, 9, true, HorizontalAlignment.CENTER, true, headerFill);
            colNumber = baseStyle(wb, 9, true, HorizontalAlignment.CENTER, true, numberFill);

            cellLeft = baseStyle(wb, 9, false, HorizontalAlignment.LEFT, true, null);
            cellCenter = baseStyle(wb, 9, false, HorizontalAlignment.CENTER, true, null);
            cellCheck = baseStyle(wb, 11, true, HorizontalAlignment.CENTER, true, null);

            summaryLabel = baseStyle(wb, 9, true, HorizontalAlignment.RIGHT, true, headerFill);
            summaryCount = baseStyle(wb, 10, true, HorizontalAlignment.CENTER, true, headerFill);
            summaryDetail = baseStyle(wb, 9, true, HorizontalAlignment.LEFT, true, headerFill);

            footerNote = baseStyle(wb, 9, true, HorizontalAlignment.LEFT, false, null);
            officerTitle = baseStyle(wb, 10, true, HorizontalAlignment.CENTER, false, null);
            officerDetail = baseStyle(wb, 9, false, HorizontalAlignment.CENTER, false, null);
        }

        private XSSFCellStyle baseStyle(
                XSSFWorkbook wb,
                int sizePt,
                boolean bold,
                HorizontalAlignment align,
                boolean bordered,
                XSSFColor fill
        ) {
            XSSFFont font = wb.createFont();
            font.setFontName(MYANMAR_FONT);
            font.setFontHeightInPoints((short) sizePt);
            font.setBold(bold);

            XSSFCellStyle style = wb.createCellStyle();
            style.setFont(font);
            style.setAlignment(align);
            style.setVerticalAlignment(VerticalAlignment.CENTER);
            style.setWrapText(true);
            if (bordered) {
                style.setBorderTop(BorderStyle.THIN);
                style.setBorderBottom(BorderStyle.THIN);
                style.setBorderLeft(BorderStyle.THIN);
                style.setBorderRight(BorderStyle.THIN);
            }
            if (fill != null) {
                style.setFillForegroundColor(fill);
                style.setFillPattern(FillPatternType.SOLID_FOREGROUND);
            }
            return style;
        }
    }
}
