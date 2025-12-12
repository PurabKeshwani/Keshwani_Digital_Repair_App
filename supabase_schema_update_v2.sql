-- Run this in your Supabase SQL Editor

-- 1. Add 'is_warranty' flag to entries
ALTER TABLE entries 
ADD COLUMN is_warranty BOOLEAN DEFAULT FALSE;

-- 2. Create 'service_centers' table
CREATE TABLE service_centers (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  name TEXT NOT NULL UNIQUE,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  user_id UUID REFERENCES auth.users(id)
);

-- 3. Enable RLS
ALTER TABLE service_centers ENABLE ROW LEVEL SECURITY;

-- 4. Policies for service_centers
CREATE POLICY "Allow authenticated read" ON service_centers
FOR SELECT USING (auth.role() = 'authenticated');

CREATE POLICY "Allow authenticated insert" ON service_centers
FOR INSERT WITH CHECK (auth.role() = 'authenticated');

CREATE POLICY "Allow authenticated delete" ON service_centers
FOR DELETE USING (auth.role() = 'authenticated');
