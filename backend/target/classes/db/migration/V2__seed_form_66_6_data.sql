-- Synthetic Myanmar Form 66/6 + e-ID Seed Data
-- 4 linked households, 18 citizens, NO real citizen data.
-- Includes 3 intentional anomaly cases for cross-check demonstration:
--   (a) Honorific/spelling variation ('U' vs 'Maung'):
--       - Member #6 (U Kyaw Zin, HH-102) lists father_name_raw='Maung Aung Min' while father #1 is 'U Aung Min'
--       - Legacy HH-101 line #3 (Maung Kyaw Zin, MOVED_OUT) vs HH-102 head #6 (U Kyaw Zin, ACTIVE)
--   (b) Conflicting father's name across two linked households:
--       - Member #12 (Daw Su Myat Noe, HH-103) lists father_name_raw='U Tint Lwin' while linked father #1 is 'U Aung Min'
--       - Legacy HH-101 line #4 (Ma Su Myat Noe, MOVED_OUT) lists father_name_raw='U Aung Min'
--   (c) Impossible parent-child age difference:
--       - Member #18 (Maung Sai Lin, HH-104, DOB 1978-11-30 — likely OCR typo for 1998)
--         is only 8 years younger than mother #16 (Daw Nang Seng, DOB 1970-08-22)
--         and 13 years younger than father #15 (U Sai Kyaw Thu, DOB 1965-03-10).

INSERT INTO households (
    id, serial_number, tha_ka_sa_block, la_wa_sheet_no, date_of_entry,
    house_no, floor_no, room_no, building_no, street, ward,
    village_tract, village, town, township, police_station, state_division,
    total_male_reported, total_female_reported, last_inspected_date
) VALUES
(
    1, 'HH-101', 'TKS-YGN-14', 'LWK-2021-0842', '2021-03-15',
    '42', '3B', '302', 'A', 'Kyaikkasan Road', 'Pathein Nyunt',
    NULL, NULL, 'Yangon', 'Tamwe', 'Tamwe Police Station', 'Yangon Region',
    2, 3, '2025-11-12'
),
(
    2, 'HH-102', 'TKS-MDY-07', 'LWK-2023-1190', '2023-06-20',
    '18', '1', '101', 'B', '73rd Street', 'Yadanarbon',
    NULL, NULL, 'Mandalay', 'Mahaaungmye', 'No. 9 Police Station', 'Mandalay Region',
    2, 3, '2025-10-04'
),
(
    3, 'HH-103', 'TKS-NPT-03', 'LWK-2024-0517', '2024-01-10',
    '104', '1', '1', NULL, 'Pyinmana Road', 'Shwe Kyar Pin',
    NULL, NULL, 'Naypyitaw', 'Zabuthiri', 'Zabuthiri Police Station', 'Naypyitaw Union Territory',
    2, 2, '2025-12-01'
),
(
    4, 'HH-104', 'TKS-SHN-21', 'LWK-2022-0304', '2022-08-05',
    '77', '1', '1', NULL, 'Bogyoke Aung San Road', 'Myoma',
    NULL, NULL, 'Taunggyi', 'Taunggyi', 'Taunggyi No. 1 Police Station', 'Shan State',
    2, 2, '2025-09-18'
);

-- Insert members first with self-FKs set where referenced rows already exist.
INSERT INTO household_members (
    id, household_id, sr_no,
    full_name_mm, full_name_en, aliases,
    dob_day, dob_month, dob_year, date_of_birth, sex,
    father_name_raw, father_id, mother_name_raw, mother_id, spouse_id,
    relationship_to_head, occupation,
    nrc_township_code, nrc_symbol, nrc_serial, nrc_number,
    race, nationality, religion, remark,
    uid_number, current_city, origin_city, record_status, raw_source_json
) VALUES
-- ==================== HH-101 (Yangon / Tamwe) ====================
(
    1, 1, 1,
    'ဦးအောင်မင်း', 'U Aung Min', 'Ko Aung @ Aung Min Gyi',
    12, 4, 1958, '1958-04-12', 'M',
    'U Ba Shwe', NULL, 'Daw Hla May', NULL, NULL,
    'Head', 'Retired Civil Engineer',
    '12/TaMaNa', 'Naing', '041208', '12/TaMaNa(N)041208',
    'Bamar', 'Myanmar', 'Buddhism', NULL,
    'EID-MM-2025-001001', 'Yangon', 'Naypyitaw', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","nrcMm":"၁၂/တမန(နိုင်)၀၄၁၂၀၈"}'::jsonb
),
(
    5, 1, 5,
    'ဒေါ်မြယဉ်', 'Daw Mya Yin', 'Amay Mya',
    14, 2, 1940, '1940-02-14', 'F',
    'U Po Sein', NULL, 'Daw Nu', NULL, NULL,
    'Mother-in-law', 'Housewife',
    '13/TaKaNa', 'Naing', '019284', '13/TaKaNa(N)019284',
    'Shan', 'Myanmar', 'Buddhism', 'Add',
    'EID-MM-2025-001005', 'Yangon', 'Taunggyi', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","nrcMm":"၁၃/တကန(နိုင်)၀၁၉၂၈၄"}'::jsonb
),
(
    2, 1, 2,
    'ဒေါ်ခင်မာလာ', 'Daw Khin Marlar', 'Ma Marlar',
    23, 9, 1962, '1962-09-23', 'F',
    'U Than Tun', NULL, 'Daw Mya Yin', 5, 1,
    'Wife', 'High School Teacher',
    '12/TaMaNa', 'Naing', '052911', '12/TaMaNa(N)052911',
    'Bamar / Shan', 'Myanmar', 'Buddhism', NULL,
    'EID-MM-2025-001002', 'Yangon', 'Taunggyi', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","nrcMm":"၁၂/တမန(နိုင်)၀၅၂၉၁၁"}'::jsonb
),
(
    3, 1, 3,
    'မောင်ကျော်ဇင်', 'Maung Kyaw Zin', 'Kyaw Kyaw @ Ko Kyaw Zin',
    19, 1, 1988, '1988-01-19', 'M',
    'U Aung Min', 1, 'Daw Khin Marlar', 2, NULL,
    'Son', 'Electrical Engineer',
    NULL, NULL, NULL, NULL,
    'Bamar / Shan', 'Myanmar', 'Buddhism', 'Moved - transferred to HH-102 (legacy line retained)',
    NULL, 'Mandalay', 'Yangon', 'MOVED_OUT',
    '{"formType":"66/6","source":"synthetic_seed","anomalyTag":"A_HONORIFIC_DRIFT_LEGACY","transferredTo":"HH-102"}'::jsonb
),
(
    4, 1, 4,
    'မစုမြတ်နိုး', 'Ma Su Myat Noe', 'Su Su',
    5, 7, 1992, '1992-07-05', 'F',
    'U Aung Min', 1, 'Daw Khin Marlar', 2, NULL,
    'Daughter', 'Registered Nurse',
    NULL, NULL, NULL, NULL,
    'Bamar / Shan', 'Myanmar', 'Buddhism', 'Moved - married into HH-103 (legacy line retained)',
    NULL, 'Naypyitaw', 'Yangon', 'MOVED_OUT',
    '{"formType":"66/6","source":"synthetic_seed","anomalyTag":"B_FATHER_NAME_REFERENCE","transferredTo":"HH-103"}'::jsonb
),

-- ==================== HH-102 (Mandalay / Mahaaungmye) ====================
(
    10, 2, 5,
    'ဒေါ်နွယ်နွယ်', 'Daw Nwe Nwe', 'Amay Nwe',
    3, 5, 1966, '1966-05-03', 'F',
    'U Sein Win', NULL, 'Daw Tin', NULL, NULL,
    'Mother-in-law', 'Textile Merchant',
    '9/MaHaMa', 'Naing', '088312', '9/MaHaMa(N)088312',
    'Bamar', 'Myanmar', 'Buddhism', NULL,
    'EID-MM-2025-001010', 'Mandalay', 'Mandalay', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","nrcMm":"၉/မဟမ(နိုင်)၀၈၈၃၁၂"}'::jsonb
),
(
    6, 2, 1,
    'ဦးကျော်ဇင်', 'U Kyaw Zin', 'Maung Kyaw Zin @ Ko Kyaw',
    19, 1, 1988, '1988-01-19', 'M',
    'Maung Aung Min', 1, 'Daw Khin Marlar', 2, NULL,
    'Head', 'Electrical Engineer',
    '12/TaMaNa', 'Naing', '142856', '12/TaMaNa(N)142856',
    'Bamar / Shan', 'Myanmar', 'Buddhism', 'Add',
    'EID-MM-2025-001006', 'Mandalay', 'Yangon', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","anomalyTag":"A_HONORIFIC_VARIATION_U_VS_MAUNG","nrcMm":"၁၂/တမန(နိုင်)၁၄၂၈၅၆"}'::jsonb
),
(
    7, 2, 2,
    'ဒေါ်အိဖြူ', 'Daw Ei Phyu', 'Ma Ei Phyu',
    8, 11, 1990, '1990-11-08', 'F',
    'U Soe Lwin', NULL, 'Daw Nwe Nwe', 10, 6,
    'Wife', 'Pharmacist',
    '9/MaHaMa', 'Naing', '203418', '9/MaHaMa(N)203418',
    'Bamar', 'Myanmar', 'Buddhism', NULL,
    'EID-MM-2025-001007', 'Mandalay', 'Mandalay', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","nrcMm":"၉/မဟမ(နိုင်)၂၀၃၄၁၈"}'::jsonb
),
(
    8, 2, 3,
    'မောင်မင်းခန့်', 'Maung Min Khant', 'Phoo Nge',
    14, 8, 2018, '2018-08-14', 'M',
    'U Kyaw Zin', 6, 'Daw Ei Phyu', 7, NULL,
    'Son', 'Student',
    NULL, NULL, NULL, NULL,
    'Bamar / Shan', 'Myanmar', 'Buddhism', 'Minor - NRC not yet issued',
    NULL, 'Mandalay', 'Mandalay', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","minorWithoutNrc":true}'::jsonb
),
(
    9, 2, 4,
    'မနှင်းဝတ်ရည်', 'Ma Hnin Wutyi', 'Wutyi',
    27, 3, 2015, '2015-03-27', 'F',
    'U Kyaw Zin', 6, 'Daw Ei Phyu', 7, NULL,
    'Daughter', 'Student',
    NULL, NULL, NULL, NULL,
    'Bamar / Shan', 'Myanmar', 'Buddhism', 'Add - Minor',
    'EID-MM-2025-001009', 'Mandalay', 'Mandalay', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","minorWithoutNrc":true}'::jsonb
),

-- ==================== HH-103 (Naypyitaw / Zabuthiri) ====================
(
    14, 3, 4,
    'ဒေါ်နော်အေး', 'Daw Naw Eh', 'Eh Eh',
    2, 12, 1964, '1964-12-02', 'F',
    'U Saw Tun', NULL, 'Daw Naw Mu', NULL, NULL,
    'Mother', 'Retired Midwife',
    '14/PaThaNa', 'Naing', '064319', '14/PaThaNa(N)064319',
    'Karen', 'Myanmar', 'Christianity', NULL,
    'EID-MM-2025-001014', 'Naypyitaw', 'Pathein', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","nrcMm":"၁၄/ပသန(နိုင်)၀၆၄၃၁၉"}'::jsonb
),
(
    11, 3, 1,
    'ဦးထက်နိုင်', 'U Htet Naing', 'Ko Htet',
    15, 6, 1990, '1990-06-15', 'M',
    'U Saw Hla', NULL, 'Daw Naw Eh', 14, NULL,
    'Head', 'Civil Servant (Ministry of Construction)',
    '9/ZaBuTha', 'Naing', '117640', '9/ZaBuTha(N)117640',
    'Karen', 'Myanmar', 'Christianity', NULL,
    'EID-MM-2025-001011', 'Naypyitaw', 'Pathein', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","nrcMm":"၉/ဇဗသ(နိုင်)၁၁၇၆၄၀"}'::jsonb
),
(
    12, 3, 2,
    'ဒေါ်စုမြတ်နိုး', 'Daw Su Myat Noe', 'Ma Su Myat Noe @ Su Su',
    5, 7, 1992, '1992-07-05', 'F',
    'U Tint Lwin', 1, 'Daw Khin Marlar', 2, 11,
    'Wife', 'Registered Nurse',
    '12/TaMaNa', 'Naing', '189432', '12/TaMaNa(N)189432',
    'Bamar / Shan', 'Myanmar', 'Buddhism', 'Add - Married in from HH-101',
    'EID-MM-2025-001012', 'Naypyitaw', 'Yangon', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","anomalyTag":"B_FATHER_NAME_CONFLICT","nrcMm":"၁၂/တမန(နိုင်)၁၈၉၄၃၂"}'::jsonb
),
(
    13, 3, 3,
    'မောင်အာကာထက်', 'Maung Arkar Htet', 'Arkar',
    11, 10, 2021, '2021-10-11', 'M',
    'U Htet Naing', 11, 'Daw Su Myat Noe', 12, NULL,
    'Son', 'Pre-schooler',
    NULL, NULL, NULL, NULL,
    'Bamar / Shan / Karen', 'Myanmar', 'Buddhism', 'Minor - birth registered',
    NULL, 'Naypyitaw', 'Naypyitaw', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","minorWithoutNrc":true}'::jsonb
),

-- ==================== HH-104 (Taunggyi / Shan State) ====================
(
    15, 4, 1,
    'ဦးစိုင်းကျော်သူ', 'U Sai Kyaw Thu', 'Sai Thu',
    10, 3, 1965, '1965-03-10', 'M',
    'U Than Tun', NULL, 'Daw Mya Yin', 5, NULL,
    'Head', 'Agricultural Trader',
    '13/TaKaNa', 'Naing', '102445', '13/TaKaNa(N)102445',
    'Shan', 'Myanmar', 'Buddhism', NULL,
    'EID-MM-2025-001015', 'Taunggyi', 'Taunggyi', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","nrcMm":"၁၃/တကန(နိုင်)၁၀၂၄၄၅"}'::jsonb
),
(
    16, 4, 2,
    'ဒေါ်နန်းဆိုင်', 'Daw Nang Seng', 'Ma Seng',
    22, 8, 1970, '1970-08-22', 'F',
    'U Sai Hla', NULL, 'Daw Nang Kham Htwe', NULL, 15,
    'Wife', 'Primary School Teacher',
    '13/TaKaNa', 'Naing', '129801', '13/TaKaNa(N)129801',
    'Shan', 'Myanmar', 'Buddhism', NULL,
    'EID-MM-2025-001016', 'Taunggyi', 'Lashio', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","nrcMm":"၁၃/တကန(နိုင်)၁၂၉၈၀၁"}'::jsonb
),
(
    17, 4, 3,
    'မနန်းခမ်း', 'Ma Nang Kham', 'Kham Kham',
    9, 4, 1995, '1995-04-09', 'F',
    'U Sai Kyaw Thu', 15, 'Daw Nang Seng', 16, NULL,
    'Daughter', 'Software Developer',
    '13/TaKaNa', 'Naing', '318904', '13/TaKaNa(N)318904',
    'Shan', 'Myanmar', 'Buddhism', NULL,
    'EID-MM-2025-001017', 'Yangon', 'Taunggyi', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","nrcMm":"၁၃/တကန(နိုင်)၃၁၈၉၀၄"}'::jsonb
),
(
    18, 4, 4,
    'မောင်စိုင်းလင်း', 'Maung Sai Lin', 'Sai Lin',
    30, 11, 1978, '1978-11-30', 'M',
    'U Sai Kyaw Thu', 15, 'Daw Nang Seng', 16, NULL,
    'Son', 'Civil Engineer',
    '13/TaKaNa', 'Naing', '284110', '13/TaKaNa(N)284110',
    'Shan', 'Myanmar', 'Buddhism', 'Add',
    'EID-MM-2025-001018', 'Naypyitaw', 'Taunggyi', 'ACTIVE',
    '{"formType":"66/6","source":"synthetic_seed","anomalyTag":"C_IMPOSSIBLE_PARENT_AGE_GAP","suspectedBirthYear":1998,"nrcMm":"၁၃/တကန(နိုင်)၂၈၄၁၁၀"}'::jsonb
);

-- Complete reciprocal spouse links
UPDATE household_members SET spouse_id = 2  WHERE id = 1;
UPDATE household_members SET spouse_id = 7  WHERE id = 6;
UPDATE household_members SET spouse_id = 12 WHERE id = 11;
UPDATE household_members SET spouse_id = 16 WHERE id = 15;

-- Sync identity sequences past seeded max IDs
SELECT setval(pg_get_serial_sequence('households', 'id'), (SELECT COALESCE(MAX(id), 1) FROM households));
SELECT setval(pg_get_serial_sequence('household_members', 'id'), (SELECT COALESCE(MAX(id), 1) FROM household_members));

INSERT INTO audit_logs (actor, action, target_ref) VALUES
('system-seed', 'SEED_INITIALIZED', 'households=4,members=18'),
('system-seed', 'DEMO_ANOMALIES_READY', 'HH-101..HH-104');
