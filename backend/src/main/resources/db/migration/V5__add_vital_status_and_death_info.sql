-- Note: V3__allow_unassigned_members.sql and V4__add_relationship_and_household_history.sql
-- already exist, so this additive vital-status migration is versioned V5.

ALTER TABLE household_members
    ADD COLUMN date_of_death DATE,
    ADD COLUMN death_remark  TEXT;

ALTER TABLE household_members
    ADD CONSTRAINT chk_dod_after_dob
    CHECK (date_of_death IS NULL OR date_of_birth IS NULL OR date_of_death >= date_of_birth);

CREATE INDEX idx_members_date_of_death
    ON household_members (date_of_death)
    WHERE date_of_death IS NOT NULL;

-- Mark 1 older synthetic ancestor (Daw Mya Yin, HH-101, born 1940-02-14) as DECEASED
-- so vital-status badges, age-at-death, and genogram 'X' markers are visible immediately on demo load.
-- Leaves all 3 intentional seeded anomaly cases untouched.
UPDATE household_members
SET record_status = 'DECEASED',
    date_of_death = '2021-08-19',
    death_remark  = 'Natural causes (synthetic ancestor record)'
WHERE id = 5;
