-- Allow standalone citizen creation before assigning to a Form 66/6 household.
-- Also supports moving/re-assigning members cleanly.
ALTER TABLE household_members
    ALTER COLUMN household_id DROP NOT NULL;

-- Partial index for quick lookups of unassigned citizens (optional UI convenience).
CREATE INDEX IF NOT EXISTS idx_members_unassigned
    ON household_members (id)
    WHERE household_id IS NULL;
