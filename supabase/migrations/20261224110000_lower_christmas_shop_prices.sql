-- Make the seasonal cosmetics easier for students to afford.
UPDATE public.xp_shop_items
SET cost_xp = CASE key
  WHEN 'frame_santa_cap' THEN 300
  WHEN 'title_santas_helper' THEN 200
  WHEN 'name_christmas' THEN 250
END
WHERE key IN ('frame_santa_cap', 'title_santas_helper', 'name_christmas');
