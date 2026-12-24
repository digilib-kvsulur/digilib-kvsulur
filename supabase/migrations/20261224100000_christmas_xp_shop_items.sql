-- Seasonal XP shop cosmetics. These use the existing purchase and equip RPCs.
INSERT INTO public.xp_shop_items
  (key, category, name, description, cost_xp, sort_order, req_type, req_value, req_label)
VALUES
  ('frame_santa_cap', 'frame', 'Santa Cap Avatar', 'A festive Santa hat appears above your avatar.', 900, 40, 'none', 0, NULL),
  ('title_santas_helper', 'title', 'Santa’s Helper', 'Wear a cheerful holiday title beside your name.', 650, 41, 'none', 0, NULL),
  ('name_christmas', 'name_style', 'Christmas Lights Name', 'Give your leaderboard name a red and evergreen glow.', 800, 42, 'none', 0, NULL)
ON CONFLICT (key) DO UPDATE SET
  category = EXCLUDED.category,
  name = EXCLUDED.name,
  description = EXCLUDED.description,
  cost_xp = EXCLUDED.cost_xp,
  sort_order = EXCLUDED.sort_order,
  req_type = EXCLUDED.req_type,
  req_value = EXCLUDED.req_value,
  req_label = EXCLUDED.req_label;
