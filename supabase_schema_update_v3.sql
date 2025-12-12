-- Run this in your Supabase SQL Editor

-- Add 'serial_number' column to entries table
ALTER TABLE entries 
ADD COLUMN serial_number TEXT DEFAULT NULL;
