-- Lab reports in the usual Sri Lankan layout: each test has its own list of parameters
-- (e.g. Full Blood Count: WBC, Haemoglobin, Platelets ...) with units and reference ranges,
-- and each result stores one value per parameter.
ALTER TABLE lab_tests ADD COLUMN parameters TEXT NULL;
ALTER TABLE lab_order_items ADD COLUMN results TEXT NULL;