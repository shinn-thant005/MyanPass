-- V8: Align households and household_members with official Form 66/6 (17-column) sheet
-- Additive migration ONLY — V1-V7 remain untouched.
-- Preserves all linked parent/child IDs, DOBs, and conflicting father_name_raw values
-- required for the 3 seeded Cross-Check anomalies (မအမ-၀၁၂၃၀၄, ပမန-၀၀၈၇၁၁, တကက-၀၀၃၂၉၀).

ALTER TABLE households
    ADD COLUMN IF NOT EXISTS form_edition VARCHAR(64) DEFAULT 'ပုံစံ ၆၆/၆ (တတိယပုံစံ)',
    ADD COLUMN IF NOT EXISTS officer_title VARCHAR(128),
    ADD COLUMN IF NOT EXISTS officer_signed_date DATE,
    ADD COLUMN IF NOT EXISTS form_slip_no VARCHAR(64);

ALTER TABLE household_members
    ADD COLUMN IF NOT EXISTS nrc_foreigner_no VARCHAR(64);

-- Ensure any existing rows have the official form edition populated.
UPDATE households
SET form_edition = 'ပုံစံ ၆၆/၆ (တတိယပုံစံ)'
WHERE form_edition IS NULL OR TRIM(form_edition) = '';

-- Enrich the 6 demo households with varied, realistic Myanmar address formats:
--   HH 1 (တမန-၀၁၄၈၂၅): Urban apartment (Yangon / Tamwe)
--   HH 2 (မအမ-၀၁၂၃၀၄): Urban multi-storey apartment (Mandalay / Mahaaungmye)
--   HH 3 (ပမန-၀၀၈၇၁၁): Naypyitaw township house (Pyinmana / Naypyitaw)
--   HH 4 (တကက-၀၀၃၂၉၀): Standalone town house (Taunggyi / Shan State)
--   HH 5 (ပခန-၀၀၆၁၄၅): Standalone town house (Bago)
--   HH 6 (မလမ-၀၀၉၈၂၃): Regional village-tract style (Mawlamyine / Mon State)

UPDATE households
SET tha_ka_sa_block     = 'သ.က.စ-၁၂/တမန-၀၄',
    la_wa_sheet_no      = 'လဝ/တမန-၂၀၁၉/၁၀၈',
    date_of_entry       = '2019-03-10',
    building_no         = 'တိုက် ၁၄ (အေ)',
    floor_no            = 'တတိယထပ်',
    room_no             = '၃၀၂',
    house_no            = '၂၄',
    street              = 'ဗညားဒလလမ်း',
    ward                = 'ကျောက်မြောင်းအရှေ့',
    village_tract       = NULL,
    village             = NULL,
    town                = 'ရန်ကုန်',
    township            = 'တာမွေ',
    police_station      = 'တာမွေမြို့မရဲစခန်း',
    state_division      = 'ရန်ကုန်တိုင်းဒေသကြီး',
    form_edition        = 'ပုံစံ ၆၆/၆ (တတိယပုံစံ)',
    officer_title       = 'မြို့နယ်ဦးစီးမှူး',
    officer_signed_date = '2019-03-15',
    form_slip_no        = 'စလ-019826'
WHERE id = 1 AND serial_number = 'တမန-၀၁၄၈၂၅';

UPDATE households
SET tha_ka_sa_block     = 'သ.က.စ-၀၉/မအမ-၁၁',
    la_wa_sheet_no      = 'လဝ/မအမ-၂၀၂၂/၀၄၃',
    date_of_entry       = '2022-05-15',
    building_no         = 'တိုက် ဘီ-၈',
    floor_no            = 'ဒုတိယထပ်',
    room_no             = '၂၀၂',
    house_no            = '၁၁၈',
    street              = '၇၈ လမ်း',
    ward                = 'မဟာအောင်မြေအနောက်',
    village_tract       = NULL,
    village             = NULL,
    town                = 'မန္တလေး',
    township            = 'မဟာအောင်မြေ',
    police_station      = 'အမှတ်(၉) မြို့မရဲစခန်း',
    state_division      = 'မန္တလေးတိုင်းဒေသကြီး',
    form_edition        = 'ပုံစံ ၆၆/၆ (တတိယပုံစံ)',
    officer_title       = 'မြို့နယ်ဦးစီးမှူး',
    officer_signed_date = '2022-05-20',
    form_slip_no        = 'စလ-024118'
WHERE id = 2 AND serial_number = 'မအမ-၀၁၂၃၀၄';

UPDATE households
SET tha_ka_sa_block     = 'သ.က.စ-၁၅/ပမန-၀၂',
    la_wa_sheet_no      = 'လဝ/ပမန-၂၀၂၃/၀၇၇',
    date_of_entry       = '2023-07-01',
    building_no         = NULL,
    floor_no            = NULL,
    room_no             = NULL,
    house_no            = '၄၅',
    street              = 'ဘောဂသီရိလမ်း',
    ward                = 'ရွှေချီ',
    village_tract       = NULL,
    village             = NULL,
    town                = 'နေပြည်တော်',
    township            = 'ပျဉ်းမနား',
    police_station      = 'ပျဉ်းမနားမြို့မရဲစခန်း',
    state_division      = 'နေပြည်တော်ပြည်ထောင်စုနယ်မြေ',
    form_edition        = 'ပုံစံ ၆၆/၆ (တတိယပုံစံ)',
    officer_title       = 'မြို့နယ်ဦးစီးမှူး',
    officer_signed_date = '2023-07-06',
    form_slip_no        = 'စလ-031704'
WHERE id = 3 AND serial_number = 'ပမန-၀၀၈၇၁၁';

UPDATE households
SET tha_ka_sa_block     = 'သ.က.စ-၁၃/တကက-၀၆',
    la_wa_sheet_no      = 'လဝ/တကက-၂၀၂၀/၁၅၂',
    date_of_entry       = '2020-02-20',
    building_no         = NULL,
    floor_no            = NULL,
    room_no             = NULL,
    house_no            = '၇၁',
    street              = 'ဗိုလ်ချုပ်အောင်ဆန်းလမ်း',
    ward                = 'ကန်ရှေ့',
    village_tract       = NULL,
    village             = NULL,
    town                = 'တောင်ကြီး',
    township            = 'တောင်ကြီး',
    police_station      = 'တောင်ကြီးမြို့မရဲစခန်း',
    state_division      = 'ရှမ်းပြည်နယ်',
    form_edition        = 'ပုံစံ ၆၆/၆ (တတိယပုံစံ)',
    officer_title       = 'မြို့နယ်ဦးစီးမှူး',
    officer_signed_date = '2020-02-25',
    form_slip_no        = 'စလ-015492'
WHERE id = 4 AND serial_number = 'တကက-၀၀၃၂၉၀';

UPDATE households
SET tha_ka_sa_block     = 'သ.က.စ-၀၇/ပခန-၀၃',
    la_wa_sheet_no      = 'လဝ/ပခန-၂၀၂၄/၀၂၁',
    date_of_entry       = '2024-01-12',
    building_no         = NULL,
    floor_no            = NULL,
    room_no             = NULL,
    house_no            = '၁၂',
    street              = 'ရွှေမော်ဓောဘုရားလမ်း',
    ward                = 'ဟင်္သာကုန်း',
    village_tract       = NULL,
    village             = NULL,
    town                = 'ပဲခူး',
    township            = 'ပဲခူး',
    police_station      = 'ပဲခူးမြို့မရဲစခန်း',
    state_division      = 'ပဲခူးတိုင်းဒေသကြီး',
    form_edition        = 'ပုံစံ ၆၆/၆ (တတိယပုံစံ)',
    officer_title       = 'မြို့နယ်ဦးစီးမှူး',
    officer_signed_date = '2024-01-18',
    form_slip_no        = 'စလ-040219'
WHERE id = 5 AND serial_number = 'ပခန-၀၀၆၁၄၅';

UPDATE households
SET tha_ka_sa_block     = 'သ.က.စ-၁၀/မလမ-၀၈',
    la_wa_sheet_no      = 'လဝ/မလမ-၂၀၂၃/၀၈၉',
    date_of_entry       = '2023-09-08',
    building_no         = NULL,
    floor_no            = NULL,
    room_no             = NULL,
    house_no            = '၈၈',
    street              = 'ရွာလယ်လမ်း',
    ward                = NULL,
    village_tract       = 'ကွမ်းရိုက်ကျေးရွာအုပ်စု',
    village             = 'ကွမ်းရိုက်ရွာ',
    town                = 'မော်လမြိုင်',
    township            = 'မော်လမြိုင်',
    police_station      = 'မော်လမြိုင်နယ်မြေရဲစခန်း',
    state_division      = 'မွန်ပြည်နယ်',
    form_edition        = 'ပုံစံ ၆၆/၆ (တတိယပုံစံ)',
    officer_title       = 'မြို့နယ်ဦးစီးမှူး',
    officer_signed_date = '2023-09-14',
    form_slip_no        = 'စလ-036510'
WHERE id = 6 AND serial_number = 'မလမ-၀၀၉၈၂၃';

-- Add realistic mixed-heritage ethnicity values matching lineage without touching
-- any parent/child IDs, DOBs, or father_name_raw values.
UPDATE household_members
SET race = 'ဗမာ/ရှမ်း'
WHERE id IN (5, 6, 7, 8, 11, 12, 13, 15);

UPDATE household_members
SET race = 'ဗမာ/တရုတ်'
WHERE id IN (22, 23, 24);

-- Add realistic Form 66/6 slip codes to remarks where appropriate (non-destructive).
UPDATE household_members
SET remark = 'စလ-019826'
WHERE id = 1 AND (remark IS NULL OR TRIM(remark) = '');

UPDATE household_members
SET remark = 'တမန-၀၁၄၈၂၅ မှ ပြောင်းရွှေ့ဝင်ရောက် (စလ-024118)'
WHERE id = 8;

UPDATE household_members
SET remark = 'ပြောင်းရွှေ့ဝင်ရောက် (ယခင် တမန-၀၁၄၈၂၅ · စလ-031704)'
WHERE id = 13;

UPDATE household_members
SET remark = 'စလ-040219'
WHERE id = 22 AND (remark IS NULL OR TRIM(remark) = '');
