-- Run this in your Supabase SQL Editor

-- 1. Create 'device_issue_options' table for per-device-type issue chips
CREATE TABLE IF NOT EXISTS device_issue_options (
  id UUID DEFAULT gen_random_uuid() PRIMARY KEY,
  device_type TEXT NOT NULL,
  label TEXT NOT NULL,
  icon_key TEXT NOT NULL DEFAULT 'build',
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TIMESTAMPTZ DEFAULT NOW(),
  updated_at TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE (device_type, label)
);

CREATE INDEX IF NOT EXISTS idx_device_issue_options_device_type
  ON device_issue_options (device_type, sort_order);

-- 2. Enable RLS
ALTER TABLE device_issue_options ENABLE ROW LEVEL SECURITY;

-- 3. Policies for authenticated users (matching service_centers)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE tablename = 'device_issue_options'
      AND policyname = 'Allow authenticated read'
  ) THEN
    CREATE POLICY "Allow authenticated read" ON device_issue_options
      FOR SELECT USING (auth.role() = 'authenticated');
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE tablename = 'device_issue_options'
      AND policyname = 'Allow authenticated insert'
  ) THEN
    CREATE POLICY "Allow authenticated insert" ON device_issue_options
      FOR INSERT WITH CHECK (auth.role() = 'authenticated');
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE tablename = 'device_issue_options'
      AND policyname = 'Allow authenticated update'
  ) THEN
    CREATE POLICY "Allow authenticated update" ON device_issue_options
      FOR UPDATE USING (auth.role() = 'authenticated')
      WITH CHECK (auth.role() = 'authenticated');
  END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_policies
    WHERE tablename = 'device_issue_options'
      AND policyname = 'Allow authenticated delete'
  ) THEN
    CREATE POLICY "Allow authenticated delete" ON device_issue_options
      FOR DELETE USING (auth.role() = 'authenticated');
  END IF;
END $$;

-- 4. Enable Realtime sync across devices/tabs
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_publication_tables
    WHERE pubname = 'supabase_realtime'
      AND tablename = 'device_issue_options'
  ) THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE device_issue_options;
  END IF;
END $$;

-- 5. Seed default per-device-type issue options
INSERT INTO device_issue_options (device_type, label, icon_key, sort_order) VALUES
  -- Laptop
  ('Laptop', 'Screen', 'screen', 0),
  ('Laptop', 'Battery', 'battery', 1),
  ('Laptop', 'Charging', 'charging', 2),
  ('Laptop', 'Software', 'software', 3),
  ('Laptop', 'Hinge', 'hinge', 4),
  ('Laptop', 'Keyboard', 'keyboard', 5),
  ('Laptop', 'Water', 'water', 6),
  ('Laptop', 'Dead', 'power_off', 7),
  -- Printer
  ('Printer', 'Paper Jam', 'paper_jam', 0),
  ('Printer', 'Cartridge', 'cartridge', 1),
  ('Printer', 'Print Quality', 'print', 2),
  ('Printer', 'Scanner', 'scanner', 3),
  ('Printer', 'Driver', 'software', 4),
  ('Printer', 'Power', 'charging', 5),
  ('Printer', 'Cable/USB', 'usb', 6),
  ('Printer', 'Dead', 'power_off', 7),
  -- Desktop
  ('Desktop', 'No Display', 'display', 0),
  ('Desktop', 'SMPS/Power', 'charging', 1),
  ('Desktop', 'RAM/Beep', 'memory', 2),
  ('Desktop', 'Hard Disk', 'storage', 3),
  ('Desktop', 'Motherboard', 'board', 4),
  ('Desktop', 'Software', 'software', 5),
  ('Desktop', 'Heating', 'heat', 6),
  ('Desktop', 'Dead', 'power_off', 7),
  -- TV
  ('TV', 'Screen', 'screen', 0),
  ('TV', 'Backlight', 'light', 1),
  ('TV', 'Sound', 'sound', 2),
  ('TV', 'Power', 'charging', 3),
  ('TV', 'Remote/IR', 'remote', 4),
  ('TV', 'Motherboard', 'board', 5),
  ('TV', 'Software', 'software', 6),
  ('TV', 'Dead', 'power_off', 7),
  -- CCTV
  ('CCTV', 'No Video', 'camera', 0),
  ('CCTV', 'DVR/NVR', 'dvr', 1),
  ('CCTV', 'Hard Disk', 'storage', 2),
  ('CCTV', 'Power', 'charging', 3),
  ('CCTV', 'Cable', 'cable', 4),
  ('CCTV', 'Network', 'wifi', 5),
  ('CCTV', 'Water', 'water', 6),
  ('CCTV', 'Dead', 'power_off', 7),
  -- Other
  ('Other', 'Power', 'charging', 0),
  ('Other', 'Physical', 'warning', 1),
  ('Other', 'Software', 'software', 2),
  ('Other', 'Water', 'water', 3),
  ('Other', 'Cable', 'cable', 4),
  ('Other', 'Sound', 'sound', 5),
  ('Other', 'Display', 'display', 6),
  ('Other', 'Dead', 'power_off', 7)
ON CONFLICT (device_type, label) DO NOTHING;
