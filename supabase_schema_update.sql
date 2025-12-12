-- Run this in your Supabase SQL Editor

ALTER TABLE entries 
ADD COLUMN repair_stage TEXT DEFAULT 'in_shop', -- 'in_shop', 'at_center'
ADD COLUMN center_name TEXT,                  -- 'Nagpur', 'Dell Center', etc.
ADD COLUMN warranty_outcome TEXT,             -- 'replaced', 'repaired', 'rejected'
ADD COLUMN sent_date TIMESTAMPTZ,
ADD COLUMN received_date TIMESTAMPTZ;

-- Policy to allow updates to these columns is already covered by the bulk update policy we set earlier.
