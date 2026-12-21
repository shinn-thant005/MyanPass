-- V7: Realistic Burmese Form 66/6 demo dataset (6 households, 28 citizens)
-- Replaces old V2/V5 synthetic English seed data for live demo presentation.
-- Do NOT modify V1-V6. All technical columns stay valid (ISO dates, M/F, ACTIVE/MOVED_OUT/DECEASED, unique NRC/UID).

TRUNCATE TABLE
    verification_history,
    marital_relationship_history,
    household_membership_history,
    household_members,
    households,
    audit_logs
RESTART IDENTITY CASCADE;

-- =========================================================================
-- 1. HOUSEHOLDS (4 linked multi-generation + 2 standalone unlinked)
--    Serial format: Burmese township abbreviation + dash + 6 Myanmar digits
-- =========================================================================
INSERT INTO households (
    id, serial_number, tha_ka_sa_block, la_wa_sheet_no, date_of_entry,
    house_no, floor_no, room_no, building_no, street, ward,
    village_tract, village, town, township, police_station, state_division,
    total_male_reported, total_female_reported, last_inspected_date, record_status
) VALUES
    -- HH 1: Root parents household (Yangon / Tamwe) — 3 generations
    (1, 'တမန-၀၁၄၈၂၅', 'သကဆ-၁၂/တမန-၀၄', 'လဝ/တမန-၂၀၁၉/၁၀၈', '2019-03-10',
     '၂၄', 'မြေညီထပ်', '၁', NULL, 'ဗညားဒလလမ်း', 'ကျောက်မြောင်းအရှေ့',
     NULL, NULL, 'ရန်ကုန်', 'တာမွေ', 'တာမွေမြို့မရဲစခန်း', 'ရန်ကုန်တိုင်းဒေသကြီး',
     2, 1, '2025-11-18', 'ACTIVE'),

    -- HH 2: Eldest son household (Mandalay / Mahaaungmye) — Anomaly A + 2 minors without NRC
    (2, 'မအမ-၀၁၂၃၀၄', 'သကဆ-၀၉/မအမ-၁၁', 'လဝ/မအမ-၂၀၂၂/၀၄၃', '2022-05-15',
     '၁၁၈', 'ဒုတိယထပ်', '၂၀၂', NULL, '၇၈ လမ်း', 'မဟာအောင်မြေအနောက်',
     NULL, NULL, 'မန္တလေး', 'မဟာအောင်မြေ', 'အမှတ်(၉) မြို့မရဲစခန်း', 'မန္တလေးတိုင်းဒေသကြီး',
     2, 3, '2025-12-02', 'ACTIVE'),

    -- HH 3: Married daughter household (Naypyitaw / Pyinmana) — Anomaly B + divorce & prev HH history
    (3, 'ပမန-၀၀၈၇၁၁', 'သကဆ-၁၅/ပမန-၀၂', 'လဝ/ပမန-၂၀၂၃/၀၇၇', '2023-07-01',
     '၄၅', NULL, NULL, NULL, 'ဘောဂသီရိလမ်း', 'ရွှေချီ',
     NULL, NULL, 'နေပြည်တော်', 'ပျဉ်းမနား', 'ပျဉ်းမနားမြို့မရဲစခန်း', 'နေပြည်တော်ပြည်ထောင်စုနယ်မြေ',
     1, 2, '2025-10-29', 'ACTIVE'),

    -- HH 4: Maternal aunt household (Taunggyi / Shan State) — Anomaly C (impossible age gap)
    (4, 'တကက-၀၀၃၂၉၀', 'သကဆ-၁၃/တကက-၀၆', 'လဝ/တကက-၂၀၂၀/၁၅၂', '2020-02-20',
     '၇၁', NULL, NULL, NULL, 'ဗိုလ်ချုပ်အောင်ဆန်းလမ်း', 'ကန်ရှေ့',
     NULL, NULL, 'တောင်ကြီး', 'တောင်ကြီး', 'တောင်ကြီးမြို့မရဲစခန်း', 'ရှမ်းပြည်နယ်',
     2, 2, '2025-09-14', 'ACTIVE'),

    -- HH 5: Standalone urban household (Bago) — NO kinship links to HH 1-4
    (5, 'ပခန-၀၀၆၁၄၅', 'သကဆ-၀၇/ပခန-၀၃', 'လဝ/ပခန-၂၀၂၄/၀၂၁', '2024-01-12',
     '၁၂', NULL, NULL, NULL, 'ရွှေမော်ဓောဘုရားလမ်း', 'ဟင်္သာကုန်း',
     NULL, NULL, 'ပဲခူး', 'ပဲခူး', 'ပဲခူးမြို့မရဲစခန်း', 'ပဲခူးတိုင်းဒေသကြီး',
     2, 2, '2025-11-05', 'ACTIVE'),

    -- HH 6: Standalone regional household (Mawlamyine / Mon State) — NO kinship links to HH 1-4
    (6, 'မလမ-၀၀၉၈၂၃', 'သကဆ-၁၀/မလမ-၀၈', 'လဝ/မလမ-၂၀၂၃/၀၈၉', '2023-09-08',
     '၈၈', NULL, NULL, NULL, 'ကမ်းနားလမ်း', 'မောင်ငံ',
     NULL, NULL, 'မော်လမြိုင်', 'မော်လမြိုင်', 'မော်လမြိုင်မြို့မရဲစခန်း', 'မွန်ပြည်နယ်',
     2, 2, '2025-12-01', 'ACTIVE');

-- =========================================================================
-- 2. HOUSEHOLD MEMBERS (28 citizens; self-FKs linked in step 3 below)
-- =========================================================================
INSERT INTO household_members (
    id, household_id, sr_no,
    full_name_mm, full_name_en, aliases,
    dob_day, dob_month, dob_year, date_of_birth, sex,
    father_name_raw, mother_name_raw, relationship_to_head, occupation,
    nrc_township_code, nrc_symbol, nrc_serial, nrc_number,
    race, nationality, religion, remark,
    uid_number, current_city, origin_city, record_status,
    date_of_death, death_remark
) VALUES
    -- ── Household 1: တမန-၀၁၄၈၂၅ (Root parents, Tamwe, Yangon) ──────────
    (1, 1, 1, 'ဦးအောင်မင်း', 'U Aung Min', NULL,
     12, 4, 1958, '1958-04-12', 'M',
     'ဦးဘရွှေ', 'ဒေါ်မြစိန်', 'အိမ်ထောင်ဦးစီး', 'အငြိမ်းစား အင်ဂျင်နီယာ',
     '12/TaMaNa', '(N)', '084211', '12/TaMaNa(N)084211',
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000101', 'ရန်ကုန်', 'ပဲခူး', 'ACTIVE', NULL, NULL),

    (2, 1, 2, 'ဒေါ်ခင်မာလာ', 'Daw Khin Marlar', NULL,
     3, 9, 1961, '1961-09-03', 'F',
     'ဦးစံထွန်း', 'ဒေါ်မြယဉ်', 'ဇနီး', 'အိမ်ရှင်မ',
     '12/TaMaNa', '(N)', '091422', '12/TaMaNa(N)091422',
     'ရှမ်း', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000102', 'ရန်ကုန်', 'တောင်ကြီး', 'ACTIVE', NULL, NULL),

    (3, 1, 3, 'ဒေါ်မြယဉ်', 'Daw Mya Yin', NULL,
     14, 2, 1938, '1938-02-14', 'F',
     'ဦးခင်မောင်', 'ဒေါ်နန်းအေး', 'ယောက္ခမ', 'အိမ်ရှင်မ',
     '13/TaKaNa', '(N)', '011904', '13/TaKaNa(N)011904',
     'ရှမ်း', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000103', 'ရန်ကုန်', 'တောင်ကြီး', 'DECEASED',
     '2021-08-19', 'လူကြီးရောဂါဖြင့် ကွယ်လွန်'),

    (4, 1, 4, 'ဦးစံထွန်း', 'U San Tun', NULL,
     21, 6, 1935, '1935-06-21', 'M',
     'ဦးစိုင်းမြ', 'ဒေါ်နန်းခင်', 'ယောက္ခမထီး', 'အငြိမ်းစား ကျောင်းဆရာ',
     '13/TaKaNa', '(N)', '009312', '13/TaKaNa(N)009312',
     'ရှမ်း', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000104', 'ရန်ကုန်', 'တောင်ကြီး', 'DECEASED',
     '2018-11-04', 'နှလုံးရောဂါဖြင့် ကွယ်လွန်'),

    (5, 1, 5, 'မောင်ကျော်ဇင်', 'Maung Kyaw Zin', 'ကိုဇင်',
     19, 1, 1988, '1988-01-19', 'M',
     'ဦးအောင်မင်း', 'ဒေါ်ခင်မာလာ', 'သား', 'လျှပ်စစ်အင်ဂျင်နီယာ',
     NULL, NULL, NULL, NULL,
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', 'မန္တလေးသို့ အိမ်ထောင်စုပြောင်းရွှေ့',
     NULL, 'မန္တလေး', 'ရန်ကုန်', 'MOVED_OUT', NULL, NULL),

    (6, 1, 6, 'မစုမြတ်နိုး', 'Ma Su Myat Noe', NULL,
     5, 7, 1992, '1992-07-05', 'F',
     'ဦးအောင်မင်း', 'ဒေါ်ခင်မာလာ', 'သမီး', 'သူနာပြု',
     NULL, NULL, NULL, NULL,
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', 'နေပြည်တော်သို့ အိမ်ထောင်ကျပြောင်းရွှေ့',
     NULL, 'နေပြည်တော်', 'ရန်ကုန်', 'MOVED_OUT', NULL, NULL),

    (7, 1, 7, 'မောင်ထက်အောင်', 'Maung Htet Aung', NULL,
     15, 11, 1999, '1999-11-15', 'M',
     'ဦးအောင်မင်း', 'ဒေါ်ခင်မာလာ', 'သား', 'တက္ကသိုလ်ကျောင်းသား',
     '12/TaMaNa', '(N)', '204815', '12/TaMaNa(N)204815',
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000107', 'ရန်ကုန်', 'ရန်ကုန်', 'ACTIVE', NULL, NULL),

    -- ── Household 2: မအမ-၀၁၂၃၀၄ (Eldest son, Mahaaungmye, Mandalay) ───────
    -- Anomaly A: father_name_raw uses 'မောင်အောင်မင်း' vs linked father 'ဦးအောင်မင်း'
    (8, 2, 1, 'ဦးကျော်ဇင်', 'U Kyaw Zin', 'ကိုဇင်',
     19, 1, 1988, '1988-01-19', 'M',
     'မောင်အောင်မင်း', 'ဒေါ်ခင်မာလာ', 'အိမ်ထောင်ဦးစီး', 'လျှပ်စစ်အင်ဂျင်နီယာ',
     '12/TaMaNa', '(N)', '142856', '12/TaMaNa(N)142856',
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', 'တမန-၀၁၄၈၂၅ မှ ပြောင်းရွှေ့ဝင်ရောက်',
     'EID-MM-2025-000201', 'မန္တလေး', 'ရန်ကုန်', 'ACTIVE', NULL, NULL),

    (9, 2, 2, 'ဒေါ်သီတာအေး', 'Daw Thida Aye', NULL,
     11, 5, 1990, '1990-05-11', 'F',
     'ဦးမြင့်ဆွေ', 'ဒေါ်အေးသန်း', 'ဇနီး', 'အထက်တန်းပြဆရာမ',
     '9/MaHaMa', '(N)', '118342', '9/MaHaMa(N)118342',
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000202', 'မန္တလေး', 'မန္တလေး', 'ACTIVE', NULL, NULL),

    (10, 2, 3, 'ဒေါ်အေးသန်း', 'Daw Aye Than', NULL,
     8, 12, 1966, '1966-12-08', 'F',
     'ဦးတင်လှ', 'ဒေါ်စန်းမြင့်', 'ယောက္ခမ', 'ကုန်သည်',
     '9/MaHaMa', '(N)', '054219', '9/MaHaMa(N)054219',
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000203', 'မန္တလေး', 'စစ်ကိုင်း', 'ACTIVE', NULL, NULL),

    (11, 2, 4, 'မောင်မင်းခန့်', 'Maung Min Khant', NULL,
     14, 8, 2016, '2016-08-14', 'M',
     'ဦးကျော်ဇင်', 'ဒေါ်သီတာအေး', 'သား', 'ကျောင်းသား',
     NULL, NULL, NULL, NULL,
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', 'အသက်မပြည့်သေး (မှတ်ပုံတင်မရှိ)',
     NULL, 'မန္တလေး', 'မန္တလေး', 'ACTIVE', NULL, NULL),

    (12, 2, 5, 'မနှင်းဝတ်ရည်', 'Ma Hnin Wutyi', NULL,
     27, 3, 2019, '2019-03-27', 'F',
     'ဦးကျော်ဇင်', 'ဒေါ်သီတာအေး', 'သမီး', 'ကျောင်းသူ',
     NULL, NULL, NULL, NULL,
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', 'အသက်မပြည့်သေး (မှတ်ပုံတင်မရှိ)',
     NULL, 'မန္တလေး', 'မန္တလေး', 'ACTIVE', NULL, NULL),

    -- ── Household 3: ပမန-၀၀၈၇၁၁ (Married daughter, Pyinmana, Naypyitaw) ───
    -- Anomaly B: father_name_raw uses conflicting 'ဦးတင့်လွင်' vs linked father 'ဦးအောင်မင်း'
    (13, 3, 1, 'ဒေါ်စုမြတ်နိုး', 'Daw Su Myat Noe', NULL,
     5, 7, 1992, '1992-07-05', 'F',
     'ဦးတင့်လွင်', 'ဒေါ်ခင်မာလာ', 'အိမ်ထောင်ဦးစီး', 'သူနာပြု',
     '12/TaMaNa', '(N)', '175304', '12/TaMaNa(N)175304',
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', 'ပြောင်းရွှေ့ဝင်ရောက် (ယခင် တမန-၀၁၄၈၂၅)',
     'EID-MM-2025-000301', 'နေပြည်တော်', 'ရန်ကုန်', 'ACTIVE', NULL, NULL),

    (14, 3, 2, 'ဦးရဲထွဋ်', 'U Ye Htut', NULL,
     22, 10, 1990, '1990-10-22', 'M',
     'ဦးဝင်းနိုင်', 'ဒေါ်နုနု', 'ခင်ပွန်း', 'မြို့ပြအင်ဂျင်နီယာ',
     '15/PaMaNa', '(N)', '132908', '15/PaMaNa(N)132908',
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000302', 'နေပြည်တော်', 'နေပြည်တော်', 'ACTIVE', NULL, NULL),

    (15, 3, 3, 'မေသက်ထား', 'May Thet Htar', NULL,
     16, 4, 2020, '2020-04-16', 'F',
     'ဦးရဲထွဋ်', 'ဒေါ်စုမြတ်နိုး', 'သမီး', 'ကျောင်းသူ',
     NULL, NULL, NULL, NULL,
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', 'အသက်မပြည့်သေး (မှတ်ပုံတင်မရှိ)',
     NULL, 'နေပြည်တော်', 'နေပြည်တော်', 'ACTIVE', NULL, NULL),

    (16, 3, 4, 'ဦးဇော်မျိုး', 'U Zaw Myo', NULL,
     10, 2, 1989, '1989-02-10', 'M',
     'ဦးလှမြင့်', 'ဒေါ်စိုးစိုး', 'အိမ်ထောင်ဖက်ဟောင်း', 'စာရင်းကိုင်',
     '15/PaMaNa', '(N)', '118765', '15/PaMaNa(N)118765',
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', 'ကွာရှင်းပြီး ပြောင်းရွှေ့',
     'EID-MM-2025-000304', 'နေပြည်တော်', 'မိတ္ထီလာ', 'MOVED_OUT', NULL, NULL),

    -- ── Household 4: တကက-၀၀၃၂၉၀ (Maternal aunt, Taunggyi, Shan State) ────
    (17, 4, 1, 'ဒေါ်နန်းဆိုင်', 'Daw Nang Seng', NULL,
     22, 8, 1970, '1970-08-22', 'F',
     'ဦးစံထွန်း', 'ဒေါ်မြယဉ်', 'အိမ်ထောင်ဦးစီး', 'အလယ်တန်းပြဆရာမ',
     '13/TaKaNa', '(N)', '078412', '13/TaKaNa(N)078412',
     'ရှမ်း', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000401', 'တောင်ကြီး', 'တောင်ကြီး', 'ACTIVE', NULL, NULL),

    (18, 4, 2, 'ဦးစိုင်းကျော်သူ', 'U Sai Kyaw Thu', NULL,
     1, 12, 1968, '1968-12-01', 'M',
     'ဦးစိုင်းလှ', 'ဒေါ်နန်းမွေ', 'ခင်ပွန်း', 'ကုန်သည်',
     '13/TaKaNa', '(N)', '065309', '13/TaKaNa(N)065309',
     'ရှမ်း', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000402', 'တောင်ကြီး', 'ကျောက်မဲ', 'ACTIVE', NULL, NULL),

    -- Anomaly C: OCR typo DOB 1978 instead of 1998 (< 14 yrs age gap from both parents)
    (19, 4, 3, 'မောင်စိုင်းလင်း', 'Maung Sai Lin', NULL,
     30, 11, 1978, '1978-11-30', 'M',
     'ဦးစိုင်းကျော်သူ', 'ဒေါ်နန်းဆိုင်', 'သား', 'ဆေးဝါးကျွမ်းကျင်သူ',
     '13/TaKaNa', '(N)', '192045', '13/TaKaNa(N)192045',
     'ရှမ်း', 'မြန်မာ', 'ဗုဒ္ဓ', 'မွေးနှစ် စစ်ဆေးရန် (၁၉၇၈/၁၉၉၈)',
     'EID-MM-2025-000403', 'တောင်ကြီး', 'တောင်ကြီး', 'ACTIVE', NULL, NULL),

    (20, 4, 4, 'မနန်းဖွေး', 'Ma Nang Phway', NULL,
     19, 5, 2001, '2001-05-19', 'F',
     'ဦးစိုင်းကျော်သူ', 'ဒေါ်နန်းဆိုင်', 'သမီး', 'တက္ကသိုလ်ကျောင်းသူ',
     '13/TaKaNa', '(N)', '214330', '13/TaKaNa(N)214330',
     'ရှမ်း', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000404', 'တောင်ကြီး', 'တောင်ကြီး', 'ACTIVE', NULL, NULL),

    -- ── Household 5: ပခန-၀၀၆၁၄၅ (Standalone urban household, Bago) ───────
    (21, 5, 1, 'ဦးထွန်းဝင်း', 'U Tun Win', NULL,
     14, 3, 1976, '1976-03-14', 'M',
     'ဦးမြင့်ဦး', 'ဒေါ်တင်မေ', 'အိမ်ထောင်ဦးစီး', 'ဆရာဝန်',
     '7/PaKhaNa', '(N)', '098114', '7/PaKhaNa(N)098114',
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000501', 'ပဲခူး', 'ပဲခူး', 'ACTIVE', NULL, NULL),

    (22, 5, 2, 'ဒေါ်စန္ဒာ', 'Daw Sandar', NULL,
     25, 11, 1979, '1979-11-25', 'F',
     'ဦးလှမိုး', 'ဒေါ်ခင်စန်း', 'ဇနီး', 'ဆေးဝါးကျွမ်းကျင်သူ',
     '7/PaKhaNa', '(N)', '105428', '7/PaKhaNa(N)105428',
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000502', 'ပဲခူး', 'ရန်ကုန်', 'ACTIVE', NULL, NULL),

    (23, 5, 3, 'မောင်ပြည့်ဖြိုး', 'Maung Pyae Phyo', NULL,
     9, 6, 2004, '2004-06-09', 'M',
     'ဦးထွန်းဝင်း', 'ဒေါ်စန္ဒာ', 'သား', 'ကျောင်းသား',
     '7/PaKhaNa', '(N)', '238190', '7/PaKhaNa(N)238190',
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', NULL,
     'EID-MM-2025-000503', 'ပဲခူး', 'ပဲခူး', 'ACTIVE', NULL, NULL),

    (24, 5, 4, 'မဆုရတီ', 'Ma Su Yati', NULL,
     18, 9, 2012, '2012-09-18', 'F',
     'ဦးထွန်းဝင်း', 'ဒေါ်စန္ဒာ', 'သမီး', 'ကျောင်းသူ',
     NULL, NULL, NULL, NULL,
     'ဗမာ', 'မြန်မာ', 'ဗုဒ္ဓ', 'အသက်မပြည့်သေး (မှတ်ပုံတင်မရှိ)',
     NULL, 'ပဲခူး', 'ပဲခူး', 'ACTIVE', NULL, NULL),

    -- ── Household 6: မလမ-၀၀၉၈၂၃ (Standalone regional household, Mawlamyine)
    (25, 6, 1, 'စောမင်းနိုင်', 'Saw Min Naing', NULL,
     2, 7, 1981, '1981-07-02', 'M',
     'စောထွန်းအောင်', 'နော်ဖောဝါး', 'အိမ်ထောင်ဦးစီး', 'ကုန်သည်',
     '10/MaLaMa', '(N)', '112640', '10/MaLaMa(N)112640',
     'ကရင်', 'မြန်မာ', 'ခရစ်ယာန်', NULL,
     'EID-MM-2025-000601', 'မော်လမြိုင်', 'ဘားအံ', 'ACTIVE', NULL, NULL),

    (26, 6, 2, 'နော်မေသူ', 'Naw May Thu', NULL,
     29, 1, 1984, '1984-01-29', 'F',
     'စောဒေးဗစ်', 'နော်အေးမူ', 'ဇနီး', 'အထက်တန်းပြဆရာမ',
     '10/MaLaMa', '(N)', '129044', '10/MaLaMa(N)129044',
     'ကရင်', 'မြန်မာ', 'ခရစ်ယာန်', NULL,
     'EID-MM-2025-000602', 'မော်လမြိုင်', 'မော်လမြိုင်', 'ACTIVE', NULL, NULL),

    (27, 6, 3, 'စောသန့်ဇင်', 'Saw Thant Zin', NULL,
     12, 10, 2007, '2007-10-12', 'M',
     'စောမင်းနိုင်', 'နော်မေသူ', 'သား', 'ကျောင်းသား',
     '10/MaLaMa', '(N)', '245811', '10/MaLaMa(N)245811',
     'ကရင်', 'မြန်မာ', 'ခရစ်ယာန်', NULL,
     'EID-MM-2025-000603', 'မော်လမြိုင်', 'မော်လမြိုင်', 'ACTIVE', NULL, NULL),

    (28, 6, 4, 'နော်နှင်းဆီ', 'Naw Hnin Si', NULL,
     4, 2, 2015, '2015-02-04', 'F',
     'စောမင်းနိုင်', 'နော်မေသူ', 'သမီး', 'ကျောင်းသူ',
     NULL, NULL, NULL, NULL,
     'ကရင်', 'မြန်မာ', 'ခရစ်ယာန်', 'အသက်မပြည့်သေး (မှတ်ပုံတင်မရှိ)',
     NULL, 'မော်လမြိုင်', 'မော်လမြိုင်', 'ACTIVE', NULL, NULL);

-- =========================================================================
-- 3. KINSHIP & SPOUSE SELF-FOREIGN-KEY LINKS
-- =========================================================================
-- HH 1 couples & lineage
UPDATE household_members SET spouse_id = 2 WHERE id = 1;
UPDATE household_members SET father_id = 4, mother_id = 3, spouse_id = 1 WHERE id = 2;
UPDATE household_members SET spouse_id = 4 WHERE id = 3;
UPDATE household_members SET spouse_id = 3 WHERE id = 4;
UPDATE household_members SET father_id = 1, mother_id = 2 WHERE id IN (5, 6, 7);

-- HH 2 couples & lineage (ID 8 linked across HH to parents 1 & 2)
UPDATE household_members SET father_id = 1, mother_id = 2, spouse_id = 9 WHERE id = 8;
UPDATE household_members SET mother_id = 10, spouse_id = 8 WHERE id = 9;
UPDATE household_members SET father_id = 8, mother_id = 9 WHERE id IN (11, 12);

-- HH 3 couples & lineage (ID 13 linked across HH to parents 1 & 2)
UPDATE household_members SET father_id = 1, mother_id = 2, spouse_id = 14 WHERE id = 13;
UPDATE household_members SET spouse_id = 13 WHERE id = 14;
UPDATE household_members SET father_id = 14, mother_id = 13 WHERE id = 15;

-- HH 4 couples & lineage (ID 17 linked across HH to grandparents 4 & 3)
UPDATE household_members SET father_id = 4, mother_id = 3, spouse_id = 18 WHERE id = 17;
UPDATE household_members SET spouse_id = 17 WHERE id = 18;
UPDATE household_members SET father_id = 18, mother_id = 17 WHERE id IN (19, 20);

-- HH 5 standalone (no links to HH 1-4)
UPDATE household_members SET spouse_id = 22 WHERE id = 21;
UPDATE household_members SET spouse_id = 21 WHERE id = 22;
UPDATE household_members SET father_id = 21, mother_id = 22 WHERE id IN (23, 24);

-- HH 6 standalone (no links to HH 1-4)
UPDATE household_members SET spouse_id = 26 WHERE id = 25;
UPDATE household_members SET spouse_id = 25 WHERE id = 26;
UPDATE household_members SET father_id = 25, mother_id = 26 WHERE id IN (27, 28);

-- =========================================================================
-- 4. HOUSEHOLD MEMBERSHIP HISTORY (CURRENT + PREVIOUS transfer rows)
-- =========================================================================
INSERT INTO household_membership_history (
    member_id, household_id, relationship_to_head, status, start_date, end_date, reason
)
SELECT m.id, m.household_id, m.relationship_to_head, 'CURRENT', h.date_of_entry, NULL, 'ပုံစံ ၆၆/၆ လက်ရှိစာရင်း'
FROM household_members m
JOIN households h ON h.id = m.household_id
WHERE m.record_status IN ('ACTIVE', 'DECEASED');

INSERT INTO household_membership_history (
    member_id, household_id, relationship_to_head, status, start_date, end_date, reason
) VALUES
    (5, 1, 'သား', 'PREVIOUS', '2019-03-10', '2022-05-12', 'မန္တလေးသို့ အိမ်ထောင်စုပြောင်းရွှေ့'),
    (6, 1, 'သမီး', 'PREVIOUS', '2019-03-10', '2023-06-25', 'အိမ်ထောင်ကျပြီး နေပြည်တော်သို့ ပြောင်းရွှေ့'),
    (8, 1, 'သား', 'PREVIOUS', '2019-03-10', '2022-05-12', 'မန္တလေးသို့ အိမ်ထောင်စုခွဲပြောင်းရွှေ့'),
    (13, 1, 'သမီး', 'PREVIOUS', '2019-03-10', '2023-06-25', 'အိမ်ထောင်ကျပြီး နေပြည်တော်သို့ ပြောင်းရွှေ့'),
    (16, 3, 'အိမ်ထောင်ဖက်ဟောင်း', 'PREVIOUS', '2015-02-14', '2018-05-10', 'ကွာရှင်းပြီး ပြောင်းရွှေ့');

-- =========================================================================
-- 5. MARITAL RELATIONSHIP HISTORY (CURRENT couples + 1 DIVORCED row)
-- =========================================================================
INSERT INTO marital_relationship_history (
    member_a_id, member_b_id, status, start_date, end_date, note
) VALUES
    (1, 2, 'CURRENT', '1986-01-12', NULL, 'လက်ရှိ အိမ်ထောင်ဖက်'),
    (3, 4, 'CURRENT', '1959-04-20', NULL, 'ကွယ်လွန်သူ မိဘစုံတွဲ'),
    (8, 9, 'CURRENT', '2014-11-08', NULL, 'လက်ရှိ အိမ်ထောင်ဖက်'),
    (13, 14, 'CURRENT', '2019-06-15', NULL, 'လက်ရှိ အိမ်ထောင်ဖက်'),
    (13, 16, 'DIVORCED', '2015-02-14', '2018-05-10', 'နှစ်ဦးသဘောတူ ကွာရှင်း'),
    (17, 18, 'CURRENT', '1996-03-02', NULL, 'လက်ရှိ အိမ်ထောင်ဖက်'),
    (21, 22, 'CURRENT', '2002-12-10', NULL, 'လက်ရှိ အိမ်ထောင်ဖက်'),
    (25, 26, 'CURRENT', '2005-05-21', NULL, 'လက်ရှိ အိမ်ထောင်ဖက်');

-- =========================================================================
-- 6. SYNCHRONIZE IDENTITY SEQUENCES
-- =========================================================================
SELECT setval(pg_get_serial_sequence('households', 'id'), (SELECT COALESCE(MAX(id), 1) FROM households));
SELECT setval(pg_get_serial_sequence('household_members', 'id'), (SELECT COALESCE(MAX(id), 1) FROM household_members));
SELECT setval(pg_get_serial_sequence('household_membership_history', 'id'), (SELECT COALESCE(MAX(id), 1) FROM household_membership_history));
SELECT setval(pg_get_serial_sequence('marital_relationship_history', 'id'), (SELECT COALESCE(MAX(id), 1) FROM marital_relationship_history));
