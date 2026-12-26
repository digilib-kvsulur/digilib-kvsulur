-- Expand the cosmetics catalog and retire old unowned cosmetics from sale without deleting purchases.
ALTER TABLE public.xp_shop_items
  ADD COLUMN IF NOT EXISTS rarity text NOT NULL DEFAULT 'common',
  ADD COLUMN IF NOT EXISTS cosmetic_slot text,
  ADD COLUMN IF NOT EXISTS is_shop_active boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS seasonal_note text;

ALTER TABLE public.xp_shop_items DROP CONSTRAINT IF EXISTS xp_shop_items_category_check;
ALTER TABLE public.xp_shop_items ADD CONSTRAINT xp_shop_items_category_check CHECK (category IN (
  'perk', 'xp_boost', 'frame', 'title', 'name_style', 'avatar', 'banner', 'theme',
  'card_background', 'entry_effect', 'companion', 'bookmark', 'highlighter',
  'progress_bar', 'streak_icon', 'bookshelf', 'stats_card', 'subject_icon', 'showcase_slot'
));
ALTER TABLE public.xp_shop_items DROP CONSTRAINT IF EXISTS xp_shop_items_rarity_check;
ALTER TABLE public.xp_shop_items ADD CONSTRAINT xp_shop_items_rarity_check CHECK (rarity IN ('common','rare','epic','legendary','legacy'));

-- Existing cosmetic ownership stays in user_xp_purchases and remains in inventory.
UPDATE public.xp_shop_items SET is_shop_active = false, rarity = 'legacy'
WHERE category IN ('frame','title','name_style');
UPDATE public.xp_shop_items SET cosmetic_slot = category WHERE cosmetic_slot IS NULL AND category IN ('frame','title','name_style');
UPDATE public.xp_shop_items SET rarity = 'epic' WHERE category = 'xp_boost';
UPDATE public.xp_shop_items SET rarity = 'rare' WHERE key IN ('streak_freeze', 'streak_renew');

CREATE UNIQUE INDEX IF NOT EXISTS xp_shop_items_key_unique_idx ON public.xp_shop_items (key);

ALTER TABLE public.profiles
  ADD COLUMN IF NOT EXISTS active_cosmetics jsonb NOT NULL DEFAULT '{}'::jsonb;

INSERT INTO public.xp_shop_items (key, category, cosmetic_slot, name, description, cost_xp, sort_order, rarity, seasonal_note, is_shop_active) VALUES
  ('catalog_avatar_owl', 'avatar', 'avatar', 'Owl', 'Common avatar cosmetic.', 100, 2, 'common', NULL, true),
  ('catalog_avatar_cat', 'avatar', 'avatar', 'Cat', 'Common avatar cosmetic.', 100, 3, 'common', NULL, true),
  ('catalog_avatar_panda', 'avatar', 'avatar', 'Panda', 'Common avatar cosmetic.', 120, 4, 'common', NULL, true),
  ('catalog_avatar_parrot', 'avatar', 'avatar', 'Parrot', 'Common avatar cosmetic.', 120, 5, 'common', NULL, true),
  ('catalog_avatar_rabbit', 'avatar', 'avatar', 'Rabbit', 'Common avatar cosmetic.', 120, 6, 'common', NULL, true),
  ('catalog_avatar_deer', 'avatar', 'avatar', 'Deer', 'Common avatar cosmetic.', 140, 7, 'common', NULL, true),
  ('catalog_avatar_turtle', 'avatar', 'avatar', 'Turtle', 'Common avatar cosmetic.', 140, 8, 'common', NULL, true),
  ('catalog_avatar_penguin', 'avatar', 'avatar', 'Penguin', 'Common avatar cosmetic.', 150, 9, 'common', NULL, true),
  ('catalog_avatar_koala', 'avatar', 'avatar', 'Koala', 'Common avatar cosmetic.', 150, 10, 'common', NULL, true),
  ('catalog_avatar_fox', 'avatar', 'avatar', 'Fox', 'Common avatar cosmetic.', 160, 11, 'common', NULL, true),
  ('catalog_avatar_tiger_cub', 'avatar', 'avatar', 'Tiger Cub', 'Common avatar cosmetic.', 180, 12, 'common', NULL, true),
  ('catalog_avatar_dolphin', 'avatar', 'avatar', 'Dolphin', 'Common avatar cosmetic.', 180, 13, 'common', NULL, true),
  ('catalog_avatar_scientist', 'avatar', 'avatar', 'Scientist', 'Rare avatar cosmetic.', 350, 14, 'rare', NULL, true),
  ('catalog_avatar_astronaut', 'avatar', 'avatar', 'Astronaut', 'Rare avatar cosmetic.', 450, 15, 'rare', NULL, true),
  ('catalog_avatar_explorer', 'avatar', 'avatar', 'Explorer', 'Rare avatar cosmetic.', 350, 16, 'rare', NULL, true),
  ('catalog_avatar_painter', 'avatar', 'avatar', 'Painter', 'Rare avatar cosmetic.', 350, 17, 'rare', NULL, true),
  ('catalog_avatar_musician', 'avatar', 'avatar', 'Musician', 'Rare avatar cosmetic.', 350, 18, 'rare', NULL, true),
  ('catalog_avatar_athlete', 'avatar', 'avatar', 'Athlete', 'Rare avatar cosmetic.', 350, 19, 'rare', NULL, true),
  ('catalog_avatar_coder', 'avatar', 'avatar', 'Coder', 'Rare avatar cosmetic.', 400, 20, 'rare', NULL, true),
  ('catalog_avatar_chef', 'avatar', 'avatar', 'Chef', 'Rare avatar cosmetic.', 300, 21, 'rare', NULL, true),
  ('catalog_avatar_doctor', 'avatar', 'avatar', 'Doctor', 'Rare avatar cosmetic.', 400, 22, 'rare', NULL, true),
  ('catalog_avatar_pilot', 'avatar', 'avatar', 'Pilot', 'Rare avatar cosmetic.', 450, 23, 'rare', NULL, true),
  ('catalog_avatar_robot', 'avatar', 'avatar', 'Robot', 'Epic avatar cosmetic.', 900, 24, 'epic', NULL, true),
  ('catalog_avatar_phoenix', 'avatar', 'avatar', 'Phoenix', 'Epic avatar cosmetic.', 1400, 25, 'epic', NULL, true),
  ('catalog_avatar_wizard_scholar', 'avatar', 'avatar', 'Wizard Scholar', 'Epic avatar cosmetic.', 1100, 26, 'epic', NULL, true),
  ('catalog_avatar_cyber_ninja', 'avatar', 'avatar', 'Cyber Ninja', 'Epic avatar cosmetic.', 1200, 27, 'epic', NULL, true),
  ('catalog_avatar_golden_owl', 'avatar', 'avatar', 'Golden Owl', 'Legendary avatar cosmetic.', 2800, 28, 'legendary', NULL, true),
  ('catalog_avatar_snow_leopard', 'avatar', 'avatar', 'Snow Leopard', 'Legendary avatar cosmetic.', 3000, 29, 'legendary', NULL, true),
  ('catalog_frame_pencil_ring', 'frame', 'frame', 'Pencil Ring', 'Common frame cosmetic.', 100, 30, 'common', NULL, true),
  ('catalog_frame_leaf_wreath', 'frame', 'frame', 'Leaf Wreath', 'Common frame cosmetic.', 120, 31, 'common', NULL, true),
  ('catalog_frame_chalk_circle', 'frame', 'frame', 'Chalk Circle', 'Common frame cosmetic.', 100, 32, 'common', NULL, true),
  ('catalog_frame_notebook_spiral', 'frame', 'frame', 'Notebook Spiral', 'Common frame cosmetic.', 120, 33, 'common', NULL, true),
  ('catalog_frame_rope_knot', 'frame', 'frame', 'Rope Knot', 'Common frame cosmetic.', 140, 34, 'common', NULL, true),
  ('catalog_frame_polka_dots', 'frame', 'frame', 'Polka Dots', 'Common frame cosmetic.', 140, 35, 'common', NULL, true),
  ('catalog_frame_wooden_ring', 'frame', 'frame', 'Wooden Ring', 'Common frame cosmetic.', 160, 36, 'common', NULL, true),
  ('catalog_frame_kolam_border', 'frame', 'frame', 'Kolam Border', 'Common frame cosmetic.', 180, 37, 'common', NULL, true),
  ('catalog_frame_circuit_board', 'frame', 'frame', 'Circuit Board', 'Rare frame cosmetic.', 400, 38, 'rare', NULL, true),
  ('catalog_frame_periodic_table', 'frame', 'frame', 'Periodic Table', 'Rare frame cosmetic.', 450, 39, 'rare', NULL, true),
  ('catalog_frame_protractor_arc', 'frame', 'frame', 'Protractor Arc', 'Rare frame cosmetic.', 350, 40, 'rare', NULL, true),
  ('catalog_frame_neon_pulse', 'frame', 'frame', 'Neon Pulse', 'Rare frame cosmetic.', 500, 41, 'rare', NULL, true),
  ('catalog_frame_music_notes', 'frame', 'frame', 'Music Notes', 'Rare frame cosmetic.', 400, 42, 'rare', NULL, true),
  ('catalog_frame_ocean_ripple', 'frame', 'frame', 'Ocean Ripple', 'Rare frame cosmetic.', 450, 43, 'rare', NULL, true),
  ('catalog_frame_peacock_feather_ring', 'frame', 'frame', 'Peacock Feather Ring', 'Rare frame cosmetic.', 600, 44, 'rare', NULL, true),
  ('catalog_frame_gear_wheel', 'frame', 'frame', 'Gear Wheel', 'Rare frame cosmetic.', 400, 45, 'rare', NULL, true),
  ('catalog_frame_dna_helix_animated', 'frame', 'frame', 'DNA Helix (animated)', 'Epic frame cosmetic.', 1000, 46, 'epic', NULL, true),
  ('catalog_frame_orbiting_planets_animated', 'frame', 'frame', 'Orbiting Planets (animated)', 'Epic frame cosmetic.', 1200, 47, 'epic', NULL, true),
  ('catalog_frame_lightning_animated', 'frame', 'frame', 'Lightning (animated)', 'Epic frame cosmetic.', 1100, 48, 'epic', NULL, true),
  ('catalog_frame_lotus_bloom_animated', 'frame', 'frame', 'Lotus Bloom (animated)', 'Epic frame cosmetic.', 900, 49, 'epic', NULL, true),
  ('catalog_frame_fire_ring_animated', 'frame', 'frame', 'Fire Ring (animated)', 'Epic frame cosmetic.', 1300, 50, 'epic', NULL, true),
  ('catalog_frame_aurora_halo_animated', 'frame', 'frame', 'Aurora Halo (animated)', 'Epic frame cosmetic.', 1500, 51, 'epic', NULL, true),
  ('catalog_frame_golden_banyan', 'frame', 'frame', 'Golden Banyan', 'Legendary frame cosmetic.', 3000, 52, 'legendary', NULL, true),
  ('catalog_frame_crystal_prism', 'frame', 'frame', 'Crystal Prism', 'Legendary frame cosmetic.', 2600, 53, 'legendary', NULL, true),
  ('catalog_banner_ruled_page', 'banner', 'banner', 'Ruled Page', 'Common banner cosmetic.', 100, 54, 'common', NULL, true),
  ('catalog_banner_graph_paper', 'banner', 'banner', 'Graph Paper', 'Common banner cosmetic.', 100, 55, 'common', NULL, true),
  ('catalog_banner_blackboard', 'banner', 'banner', 'Blackboard', 'Common banner cosmetic.', 120, 56, 'common', NULL, true),
  ('catalog_banner_whiteboard_doodles', 'banner', 'banner', 'Whiteboard Doodles', 'Common banner cosmetic.', 140, 57, 'common', NULL, true),
  ('catalog_banner_blue_sky', 'banner', 'banner', 'Blue Sky', 'Common banner cosmetic.', 150, 58, 'common', NULL, true),
  ('catalog_banner_green_field', 'banner', 'banner', 'Green Field', 'Common banner cosmetic.', 150, 59, 'common', NULL, true),
  ('catalog_banner_library_shelves', 'banner', 'banner', 'Library Shelves', 'Rare banner cosmetic.', 400, 60, 'rare', NULL, true),
  ('catalog_banner_nilgiri_hills', 'banner', 'banner', 'Nilgiri Hills', 'Rare banner cosmetic.', 500, 61, 'rare', NULL, true),
  ('catalog_banner_monsoon_window', 'banner', 'banner', 'Monsoon Window', 'Rare banner cosmetic.', 500, 62, 'rare', NULL, true),
  ('catalog_banner_coral_reef', 'banner', 'banner', 'Coral Reef', 'Rare banner cosmetic.', 450, 63, 'rare', NULL, true),
  ('catalog_banner_western_ghats', 'banner', 'banner', 'Western Ghats', 'Rare banner cosmetic.', 450, 64, 'rare', NULL, true),
  ('catalog_banner_desert_dunes', 'banner', 'banner', 'Desert Dunes', 'Rare banner cosmetic.', 350, 65, 'rare', NULL, true),
  ('catalog_banner_city_lights', 'banner', 'banner', 'City Lights', 'Rare banner cosmetic.', 500, 66, 'rare', NULL, true),
  ('catalog_banner_science_lab', 'banner', 'banner', 'Science Lab', 'Rare banner cosmetic.', 450, 67, 'rare', NULL, true),
  ('catalog_banner_chandrayaan_night_sky', 'banner', 'banner', 'Chandrayaan Night Sky', 'Epic banner cosmetic.', 1200, 68, 'epic', NULL, true),
  ('catalog_banner_gopuram_at_dusk', 'banner', 'banner', 'Gopuram at Dusk', 'Epic banner cosmetic.', 1000, 69, 'epic', NULL, true),
  ('catalog_banner_himalayan_sunrise', 'banner', 'banner', 'Himalayan Sunrise', 'Epic banner cosmetic.', 1000, 70, 'epic', NULL, true),
  ('catalog_banner_deep_sea_glow', 'banner', 'banner', 'Deep Sea Glow', 'Epic banner cosmetic.', 900, 71, 'epic', NULL, true),
  ('catalog_banner_ancient_university', 'banner', 'banner', 'Ancient University', 'Epic banner cosmetic.', 1100, 72, 'epic', NULL, true),
  ('catalog_banner_mars_colony', 'banner', 'banner', 'Mars Colony', 'Epic banner cosmetic.', 1300, 73, 'epic', NULL, true),
  ('catalog_banner_day_to_night_sky_live', 'banner', 'banner', 'Day to Night Sky (live)', 'Legendary banner cosmetic.', 3000, 74, 'legendary', NULL, true),
  ('catalog_banner_changing_seasons_live', 'banner', 'banner', 'Changing Seasons (live)', 'Legendary banner cosmetic.', 2800, 75, 'legendary', NULL, true),
  ('catalog_theme_mint', 'theme', 'theme', 'Mint', 'Common theme cosmetic.', 150, 76, 'common', NULL, true),
  ('catalog_theme_lavender', 'theme', 'theme', 'Lavender', 'Common theme cosmetic.', 150, 77, 'common', NULL, true),
  ('catalog_theme_sunset', 'theme', 'theme', 'Sunset', 'Common theme cosmetic.', 180, 78, 'common', NULL, true),
  ('catalog_theme_sky', 'theme', 'theme', 'Sky', 'Common theme cosmetic.', 150, 79, 'common', NULL, true),
  ('catalog_theme_sandalwood', 'theme', 'theme', 'Sandalwood', 'Common theme cosmetic.', 180, 80, 'common', NULL, true),
  ('catalog_theme_sepia_reader', 'theme', 'theme', 'Sepia Reader', 'Rare theme cosmetic.', 350, 81, 'rare', NULL, true),
  ('catalog_theme_forest', 'theme', 'theme', 'Forest', 'Rare theme cosmetic.', 400, 82, 'rare', NULL, true),
  ('catalog_theme_ocean', 'theme', 'theme', 'Ocean', 'Rare theme cosmetic.', 400, 83, 'rare', NULL, true),
  ('catalog_theme_midnight', 'theme', 'theme', 'Midnight', 'Rare theme cosmetic.', 500, 84, 'rare', NULL, true),
  ('catalog_theme_cherry_blossom', 'theme', 'theme', 'Cherry Blossom', 'Rare theme cosmetic.', 550, 85, 'rare', NULL, true),
  ('catalog_theme_blueprint', 'theme', 'theme', 'Blueprint', 'Epic theme cosmetic.', 900, 86, 'epic', NULL, true),
  ('catalog_theme_retro_terminal', 'theme', 'theme', 'Retro Terminal', 'Epic theme cosmetic.', 1000, 87, 'epic', NULL, true),
  ('catalog_theme_deep_space', 'theme', 'theme', 'Deep Space', 'Epic theme cosmetic.', 1200, 88, 'epic', NULL, true),
  ('catalog_theme_comic_pop', 'theme', 'theme', 'Comic Pop', 'Epic theme cosmetic.', 1100, 89, 'epic', NULL, true),
  ('catalog_theme_royal_gold', 'theme', 'theme', 'Royal Gold', 'Legendary theme cosmetic.', 2500, 90, 'legendary', NULL, true),
  ('catalog_name_style_teal', 'name_style', 'name_style', 'Teal', 'Common name colour cosmetic.', 100, 91, 'common', NULL, true),
  ('catalog_name_style_plum', 'name_style', 'name_style', 'Plum', 'Common name colour cosmetic.', 100, 92, 'common', NULL, true),
  ('catalog_name_style_coral', 'name_style', 'name_style', 'Coral', 'Common name colour cosmetic.', 100, 93, 'common', NULL, true),
  ('catalog_name_style_emerald', 'name_style', 'name_style', 'Emerald', 'Common name colour cosmetic.', 120, 94, 'common', NULL, true),
  ('catalog_name_style_indigo', 'name_style', 'name_style', 'Indigo', 'Common name colour cosmetic.', 120, 95, 'common', NULL, true),
  ('catalog_name_style_ocean_gradient', 'name_style', 'name_style', 'Ocean Gradient', 'Rare name colour cosmetic.', 400, 96, 'rare', NULL, true),
  ('catalog_name_style_sunset_gradient', 'name_style', 'name_style', 'Sunset Gradient', 'Rare name colour cosmetic.', 400, 97, 'rare', NULL, true),
  ('catalog_name_style_forest_gradient', 'name_style', 'name_style', 'Forest Gradient', 'Rare name colour cosmetic.', 400, 98, 'rare', NULL, true),
  ('catalog_name_style_candy_gradient', 'name_style', 'name_style', 'Candy Gradient', 'Rare name colour cosmetic.', 450, 99, 'rare', NULL, true),
  ('catalog_name_style_aurora_shimmer', 'name_style', 'name_style', 'Aurora Shimmer', 'Epic name colour cosmetic.', 1000, 100, 'epic', NULL, true),
  ('catalog_name_style_ember_shimmer', 'name_style', 'name_style', 'Ember Shimmer', 'Epic name colour cosmetic.', 1000, 101, 'epic', NULL, true),
  ('catalog_name_style_gold_shimmer', 'name_style', 'name_style', 'Gold Shimmer', 'Legendary name colour cosmetic.', 2500, 102, 'legendary', NULL, true),
  ('catalog_title_page_turner', 'title', 'title', 'Page Turner', 'Common title cosmetic.', 100, 103, 'common', NULL, true),
  ('catalog_title_early_bird', 'title', 'title', 'Early Bird', 'Common title cosmetic.', 100, 104, 'common', NULL, true),
  ('catalog_title_curious_mind', 'title', 'title', 'Curious Mind', 'Common title cosmetic.', 100, 105, 'common', NULL, true),
  ('catalog_title_bookworm', 'title', 'title', 'Bookworm', 'Common title cosmetic.', 120, 106, 'common', NULL, true),
  ('catalog_title_note_taker', 'title', 'title', 'Note Taker', 'Common title cosmetic.', 120, 107, 'common', NULL, true),
  ('catalog_title_deep_thinker', 'title', 'title', 'Deep Thinker', 'Common title cosmetic.', 150, 108, 'common', NULL, true),
  ('catalog_title_night_owl', 'title', 'title', 'Night Owl', 'Rare title cosmetic.', 350, 109, 'rare', NULL, true),
  ('catalog_title_word_smith', 'title', 'title', 'Word Smith', 'Rare title cosmetic.', 350, 110, 'rare', NULL, true),
  ('catalog_title_formula_hunter', 'title', 'title', 'Formula Hunter', 'Rare title cosmetic.', 400, 111, 'rare', NULL, true),
  ('catalog_title_history_buff', 'title', 'title', 'History Buff', 'Rare title cosmetic.', 350, 112, 'rare', NULL, true),
  ('catalog_title_nature_explorer', 'title', 'title', 'Nature Explorer', 'Rare title cosmetic.', 350, 113, 'rare', NULL, true),
  ('catalog_title_code_crafter', 'title', 'title', 'Code Crafter', 'Rare title cosmetic.', 450, 114, 'rare', NULL, true),
  ('catalog_title_story_seeker', 'title', 'title', 'Story Seeker', 'Rare title cosmetic.', 350, 115, 'rare', NULL, true),
  ('catalog_title_lab_genius', 'title', 'title', 'Lab Genius', 'Rare title cosmetic.', 450, 116, 'rare', NULL, true),
  ('catalog_title_quiz_master', 'title', 'title', 'Quiz Master', 'Epic title cosmetic.', 900, 117, 'epic', NULL, true),
  ('catalog_title_shelf_explorer', 'title', 'title', 'Shelf Explorer', 'Epic title cosmetic.', 900, 118, 'epic', NULL, true),
  ('catalog_title_knowledge_knight', 'title', 'title', 'Knowledge Knight', 'Epic title cosmetic.', 1100, 119, 'epic', NULL, true),
  ('catalog_title_scholar_supreme', 'title', 'title', 'Scholar Supreme', 'Epic title cosmetic.', 1400, 120, 'epic', NULL, true),
  ('catalog_title_living_library', 'title', 'title', 'Living Library', 'Legendary title cosmetic.', 3000, 121, 'legendary', NULL, true),
  ('catalog_card_background_dots', 'card_background', 'card_background', 'Dots', 'Common card background cosmetic.', 100, 122, 'common', NULL, true),
  ('catalog_card_background_waves', 'card_background', 'card_background', 'Waves', 'Common card background cosmetic.', 100, 123, 'common', NULL, true),
  ('catalog_card_background_stripes', 'card_background', 'card_background', 'Stripes', 'Common card background cosmetic.', 100, 124, 'common', NULL, true),
  ('catalog_card_background_grid', 'card_background', 'card_background', 'Grid', 'Common card background cosmetic.', 100, 125, 'common', NULL, true),
  ('catalog_card_background_doodles', 'card_background', 'card_background', 'Doodles', 'Rare card background cosmetic.', 300, 126, 'rare', NULL, true),
  ('catalog_card_background_constellations', 'card_background', 'card_background', 'Constellations', 'Rare card background cosmetic.', 450, 127, 'rare', NULL, true),
  ('catalog_card_background_math_symbols', 'card_background', 'card_background', 'Math Symbols', 'Rare card background cosmetic.', 350, 128, 'rare', NULL, true),
  ('catalog_card_background_world_map', 'card_background', 'card_background', 'World Map', 'Rare card background cosmetic.', 400, 129, 'rare', NULL, true),
  ('catalog_card_background_rain_drops', 'card_background', 'card_background', 'Rain Drops', 'Rare card background cosmetic.', 500, 130, 'rare', NULL, true),
  ('catalog_card_background_falling_leaves_animated', 'card_background', 'card_background', 'Falling Leaves (animated)', 'Epic card background cosmetic.', 900, 131, 'epic', NULL, true),
  ('catalog_card_background_fireflies_animated', 'card_background', 'card_background', 'Fireflies (animated)', 'Epic card background cosmetic.', 1000, 132, 'epic', NULL, true),
  ('catalog_card_background_snowfall_animated', 'card_background', 'card_background', 'Snowfall (animated)', 'Epic card background cosmetic.', 900, 133, 'epic', NULL, true),
  ('catalog_card_background_galaxy_animated', 'card_background', 'card_background', 'Galaxy (animated)', 'Legendary card background cosmetic.', 2700, 134, 'legendary', NULL, true),
  ('catalog_entry_effect_fade_in', 'entry_effect', 'entry_effect', 'Fade In', 'Common entry effect cosmetic.', 100, 135, 'common', NULL, true),
  ('catalog_entry_effect_slide_in', 'entry_effect', 'entry_effect', 'Slide In', 'Common entry effect cosmetic.', 100, 136, 'common', NULL, true),
  ('catalog_entry_effect_pop_in', 'entry_effect', 'entry_effect', 'Pop In', 'Common entry effect cosmetic.', 120, 137, 'common', NULL, true),
  ('catalog_entry_effect_paper_planes', 'entry_effect', 'entry_effect', 'Paper Planes', 'Rare entry effect cosmetic.', 400, 138, 'rare', NULL, true),
  ('catalog_entry_effect_marigold_petals', 'entry_effect', 'entry_effect', 'Marigold Petals', 'Rare entry effect cosmetic.', 500, 139, 'rare', NULL, true),
  ('catalog_entry_effect_bubbles', 'entry_effect', 'entry_effect', 'Bubbles', 'Rare entry effect cosmetic.', 350, 140, 'rare', NULL, true),
  ('catalog_entry_effect_star_shower', 'entry_effect', 'entry_effect', 'Star Shower', 'Rare entry effect cosmetic.', 550, 141, 'rare', NULL, true),
  ('catalog_entry_effect_book_burst', 'entry_effect', 'entry_effect', 'Book Burst', 'Epic entry effect cosmetic.', 1000, 142, 'epic', NULL, true),
  ('catalog_entry_effect_fireworks', 'entry_effect', 'entry_effect', 'Fireworks', 'Epic entry effect cosmetic.', 1200, 143, 'epic', NULL, true),
  ('catalog_entry_effect_ink_splash', 'entry_effect', 'entry_effect', 'Ink Splash', 'Epic entry effect cosmetic.', 900, 144, 'epic', NULL, true),
  ('catalog_entry_effect_comet_trail', 'entry_effect', 'entry_effect', 'Comet Trail', 'Legendary entry effect cosmetic.', 2500, 145, 'legendary', NULL, true),
  ('catalog_companion_bookworm_buddy', 'companion', 'companion', 'Bookworm Buddy', 'Common companion cosmetic.', 150, 146, 'common', NULL, true),
  ('catalog_companion_snail', 'companion', 'companion', 'Snail', 'Common companion cosmetic.', 150, 147, 'common', NULL, true),
  ('catalog_companion_butterfly', 'companion', 'companion', 'Butterfly', 'Common companion cosmetic.', 180, 148, 'common', NULL, true),
  ('catalog_companion_frog', 'companion', 'companion', 'Frog', 'Common companion cosmetic.', 180, 149, 'common', NULL, true),
  ('catalog_companion_squirrel', 'companion', 'companion', 'Squirrel', 'Rare companion cosmetic.', 400, 150, 'rare', NULL, true),
  ('catalog_companion_sparrow', 'companion', 'companion', 'Sparrow', 'Rare companion cosmetic.', 400, 151, 'rare', NULL, true),
  ('catalog_companion_puppy', 'companion', 'companion', 'Puppy', 'Rare companion cosmetic.', 500, 152, 'rare', NULL, true),
  ('catalog_companion_kitten', 'companion', 'companion', 'Kitten', 'Rare companion cosmetic.', 500, 153, 'rare', NULL, true),
  ('catalog_companion_baby_elephant', 'companion', 'companion', 'Baby Elephant', 'Epic companion cosmetic.', 1200, 154, 'epic', NULL, true),
  ('catalog_companion_red_panda', 'companion', 'companion', 'Red Panda', 'Epic companion cosmetic.', 1100, 155, 'epic', NULL, true),
  ('catalog_companion_mini_robot', 'companion', 'companion', 'Mini Robot', 'Epic companion cosmetic.', 1000, 156, 'epic', NULL, true),
  ('catalog_companion_peacock', 'companion', 'companion', 'Peacock', 'Legendary companion cosmetic.', 2800, 157, 'legendary', NULL, true),
  ('catalog_companion_baby_dragon', 'companion', 'companion', 'Baby Dragon', 'Legendary companion cosmetic.', 3500, 158, 'legendary', NULL, true),
  ('catalog_bookmark_ribbon', 'bookmark', 'bookmark', 'Ribbon', 'Common bookmark cosmetic.', 100, 159, 'common', NULL, true),
  ('catalog_bookmark_leaf', 'bookmark', 'bookmark', 'Leaf', 'Common bookmark cosmetic.', 100, 160, 'common', NULL, true),
  ('catalog_bookmark_paper_crane', 'bookmark', 'bookmark', 'Paper Crane', 'Rare bookmark cosmetic.', 300, 161, 'rare', NULL, true),
  ('catalog_bookmark_peacock_feather', 'bookmark', 'bookmark', 'Peacock Feather', 'Rare bookmark cosmetic.', 450, 162, 'rare', NULL, true),
  ('catalog_bookmark_rocket', 'bookmark', 'bookmark', 'Rocket', 'Rare bookmark cosmetic.', 350, 163, 'rare', NULL, true),
  ('catalog_bookmark_glowing_quill', 'bookmark', 'bookmark', 'Glowing Quill', 'Epic bookmark cosmetic.', 900, 164, 'epic', NULL, true),
  ('catalog_highlighter_pastel_pack', 'highlighter', 'highlighter', 'Pastel Pack', 'Common highlighter cosmetic.', 150, 165, 'common', NULL, true),
  ('catalog_highlighter_earth_pack', 'highlighter', 'highlighter', 'Earth Pack', 'Common highlighter cosmetic.', 150, 166, 'common', NULL, true),
  ('catalog_highlighter_neon_pack', 'highlighter', 'highlighter', 'Neon Pack', 'Rare highlighter cosmetic.', 350, 167, 'rare', NULL, true),
  ('catalog_highlighter_gradient_pack', 'highlighter', 'highlighter', 'Gradient Pack', 'Rare highlighter cosmetic.', 500, 168, 'rare', NULL, true),
  ('catalog_progress_bar_caterpillar', 'progress_bar', 'progress_bar', 'Caterpillar', 'Common progress bar cosmetic.', 180, 169, 'common', NULL, true),
  ('catalog_progress_bar_train_track', 'progress_bar', 'progress_bar', 'Train Track', 'Rare progress bar cosmetic.', 350, 170, 'rare', NULL, true),
  ('catalog_progress_bar_river_flow', 'progress_bar', 'progress_bar', 'River Flow', 'Rare progress bar cosmetic.', 400, 171, 'rare', NULL, true),
  ('catalog_progress_bar_rocket_launch', 'progress_bar', 'progress_bar', 'Rocket Launch', 'Epic progress bar cosmetic.', 900, 172, 'epic', NULL, true),
  ('catalog_streak_icon_spark', 'streak_icon', 'streak_icon', 'Spark', 'Common streak icon cosmetic.', 100, 173, 'common', NULL, true),
  ('catalog_streak_icon_diya', 'streak_icon', 'streak_icon', 'Diya', 'Rare streak icon cosmetic.', 300, 174, 'rare', NULL, true),
  ('catalog_streak_icon_comet', 'streak_icon', 'streak_icon', 'Comet', 'Rare streak icon cosmetic.', 450, 175, 'rare', NULL, true),
  ('catalog_streak_icon_blue_flame', 'streak_icon', 'streak_icon', 'Blue Flame', 'Epic streak icon cosmetic.', 800, 176, 'epic', NULL, true),
  ('catalog_bookshelf_wooden_shelf', 'bookshelf', 'bookshelf', 'Wooden Shelf', 'Common book shelf cosmetic.', 150, 177, 'common', NULL, true),
  ('catalog_bookshelf_metal_shelf', 'bookshelf', 'bookshelf', 'Metal Shelf', 'Common book shelf cosmetic.', 150, 178, 'common', NULL, true),
  ('catalog_bookshelf_glass_shelf', 'bookshelf', 'bookshelf', 'Glass Shelf', 'Rare book shelf cosmetic.', 400, 179, 'rare', NULL, true),
  ('catalog_bookshelf_tree_shelf', 'bookshelf', 'bookshelf', 'Tree Shelf', 'Rare book shelf cosmetic.', 550, 180, 'rare', NULL, true),
  ('catalog_bookshelf_floating_shelf', 'bookshelf', 'bookshelf', 'Floating Shelf', 'Epic book shelf cosmetic.', 900, 181, 'epic', NULL, true),
  ('catalog_bookshelf_treasure_chest', 'bookshelf', 'bookshelf', 'Treasure Chest', 'Epic book shelf cosmetic.', 1200, 182, 'epic', NULL, true),
  ('catalog_stats_card_plain_paper', 'stats_card', 'stats_card', 'Plain Paper', 'Common stats card cosmetic.', 100, 183, 'common', NULL, true),
  ('catalog_stats_card_sticky_note', 'stats_card', 'stats_card', 'Sticky Note', 'Common stats card cosmetic.', 140, 184, 'common', NULL, true),
  ('catalog_stats_card_scoreboard', 'stats_card', 'stats_card', 'Scoreboard', 'Rare stats card cosmetic.', 400, 185, 'rare', NULL, true),
  ('catalog_stats_card_library_card', 'stats_card', 'stats_card', 'Library Card', 'Rare stats card cosmetic.', 450, 186, 'rare', NULL, true),
  ('catalog_stats_card_holographic', 'stats_card', 'stats_card', 'Holographic', 'Epic stats card cosmetic.', 1300, 187, 'epic', NULL, true),
  ('catalog_subject_icon_atom_physics', 'subject_icon', 'subject_icon', 'Atom (Physics)', 'Common subject icon cosmetic.', 120, 188, 'common', NULL, true),
  ('catalog_subject_icon_flask_chemistry', 'subject_icon', 'subject_icon', 'Flask (Chemistry)', 'Common subject icon cosmetic.', 120, 189, 'common', NULL, true),
  ('catalog_subject_icon_leaf_biology', 'subject_icon', 'subject_icon', 'Leaf (Biology)', 'Common subject icon cosmetic.', 120, 190, 'common', NULL, true),
  ('catalog_subject_icon_pi_maths', 'subject_icon', 'subject_icon', 'Pi (Maths)', 'Common subject icon cosmetic.', 120, 191, 'common', NULL, true),
  ('catalog_subject_icon_terminal_computer_science', 'subject_icon', 'subject_icon', 'Terminal (Computer Science)', 'Common subject icon cosmetic.', 120, 192, 'common', NULL, true),
  ('catalog_subject_icon_quill_english', 'subject_icon', 'subject_icon', 'Quill (English)', 'Common subject icon cosmetic.', 120, 193, 'common', NULL, true),
  ('catalog_subject_icon_lamp_hindi', 'subject_icon', 'subject_icon', 'Lamp (Hindi)', 'Common subject icon cosmetic.', 120, 194, 'common', NULL, true),
  ('catalog_subject_icon_globe_social_science', 'subject_icon', 'subject_icon', 'Globe (Social Science)', 'Common subject icon cosmetic.', 120, 195, 'common', NULL, true),
  ('catalog_showcase_slot_third_badge_pin', 'showcase_slot', 'showcase_slot', 'Third Badge Pin', 'Common showcase slot cosmetic.', 200, 196, 'common', NULL, true),
  ('catalog_showcase_slot_fourth_badge_pin', 'showcase_slot', 'showcase_slot', 'Fourth Badge Pin', 'Rare showcase slot cosmetic.', 400, 197, 'rare', NULL, true),
  ('catalog_showcase_slot_fifth_badge_pin', 'showcase_slot', 'showcase_slot', 'Fifth Badge Pin', 'Rare showcase slot cosmetic.', 600, 198, 'rare', NULL, true),
  ('catalog_showcase_slot_sixth_badge_pin', 'showcase_slot', 'showcase_slot', 'Sixth Badge Pin', 'Epic showcase slot cosmetic.', 800, 199, 'epic', NULL, true),
  ('catalog_frame_kite_frame', 'frame', 'frame', 'Kite Frame', 'Rare frame cosmetic.', 400, 200, 'rare', 'Pongal season', true),
  ('catalog_banner_sugarcane_banner', 'banner', 'banner', 'Sugarcane Banner', 'Rare banner cosmetic.', 450, 201, 'rare', 'Pongal season', true),
  ('catalog_frame_tricolour_frame', 'frame', 'frame', 'Tricolour Frame', 'Rare frame cosmetic.', 350, 202, 'rare', 'Republic Day week', true),
  ('catalog_banner_freedom_kites_banner', 'banner', 'banner', 'Freedom Kites Banner', 'Rare banner cosmetic.', 450, 203, 'rare', 'Independence Day week', true),
  ('catalog_companion_lantern_companion', 'companion', 'companion', 'Lantern Companion', 'Epic companion cosmetic.', 900, 204, 'epic', 'Diwali season', true),
  ('catalog_card_background_diya_card', 'card_background', 'card_background', 'Diya Card', 'Rare card background cosmetic.', 400, 205, 'rare', 'Diwali season', true),
  ('catalog_entry_effect_star_snow_effect', 'entry_effect', 'entry_effect', 'Star Snow Effect', 'Rare entry effect cosmetic.', 450, 206, 'rare', 'December', true),
  ('catalog_frame_spotlight_frame', 'frame', 'frame', 'Spotlight Frame', 'Epic frame cosmetic.', 1000, 207, 'epic', 'Annual Day month', true),
  ('catalog_banner_book_week_banner', 'banner', 'banner', 'Book Week Banner', 'Rare banner cosmetic.', 400, 208, 'rare', 'National Library Week', true),
  ('catalog_title_guru_s_fan', 'title', 'title', 'Guru''s Fan', 'Common title cosmetic.', 150, 209, 'common', 'Teachers'' Day week', true),
  ('catalog_companion_rain_umbrella', 'companion', 'companion', 'Rain Umbrella', 'Rare companion cosmetic.', 500, 210, 'rare', 'monsoon months', true),
  ('catalog_avatar_space_week_helmet', 'avatar', 'avatar', 'Space Week Helmet', 'Epic avatar cosmetic.', 900, 211, 'epic', 'World Space Week', true),
  ('catalog_avatar_science_day_goggles', 'avatar', 'avatar', 'Science Day Goggles', 'Rare avatar cosmetic.', 400, 212, 'rare', 'National Science Day week', true),
  ('catalog_frame_maths_day_infinity_frame', 'frame', 'frame', 'Maths Day Infinity Frame', 'Epic frame cosmetic.', 900, 213, 'epic', 'National Mathematics Day week', true)
ON CONFLICT (key) DO UPDATE SET category=EXCLUDED.category, cosmetic_slot=EXCLUDED.cosmetic_slot, name=EXCLUDED.name, description=EXCLUDED.description, cost_xp=EXCLUDED.cost_xp, sort_order=EXCLUDED.sort_order, rarity=EXCLUDED.rarity, seasonal_note=EXCLUDED.seasonal_note, is_shop_active=true;

INSERT INTO public.xp_shop_items
  (key, category, name, description, cost_xp, sort_order, rarity, is_shop_active)
VALUES
  ('streak_renew', 'perk', 'Streak Renew', 'Restore a streak that broke after a missed day. Available for 24 hours after the break; once every 30 days.', 1000, 2, 'rare', true)
ON CONFLICT (key) DO UPDATE SET
  name = EXCLUDED.name,
  description = EXCLUDED.description,
  cost_xp = EXCLUDED.cost_xp,
  rarity = EXCLUDED.rarity,
  is_shop_active = true;

ALTER TABLE public.login_streaks
  ADD COLUMN IF NOT EXISTS last_broken_streak integer NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS broken_at timestamptz,
  ADD COLUMN IF NOT EXISTS last_renewed_at timestamptz;

-- A freeze protects one missed day automatically. A renewal can restore a
-- streak lost by a longer gap, within one day of the next login.
CREATE OR REPLACE FUNCTION public.record_login_streak(p_user_id uuid)
RETURNS TABLE(current_streak integer, longest_streak integer, total_login_days integer)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_today date := CURRENT_DATE;
  v_last_login date;
  v_current integer;
  v_longest integer;
  v_total integer;
  v_freezes integer := 0;
BEGIN
  IF auth.uid() IS NOT NULL AND auth.uid() <> p_user_id THEN
    RAISE EXCEPTION 'Cannot update another student''s streak';
  END IF;
  SELECT ls.last_login_date, ls.current_streak, ls.longest_streak, ls.total_login_days
  INTO v_last_login, v_current, v_longest, v_total
  FROM public.login_streaks ls
  WHERE ls.user_id = p_user_id
  FOR UPDATE;

  IF NOT FOUND THEN
    INSERT INTO public.login_streaks (user_id, current_streak, longest_streak, last_login_date, total_login_days)
    VALUES (p_user_id, 1, 1, v_today, 1);
    RETURN QUERY SELECT 1, 1, 1;
    RETURN;
  END IF;

  IF v_last_login = v_today THEN
    RETURN QUERY SELECT v_current, v_longest, v_total;
    RETURN;
  END IF;

  IF v_last_login = v_today - 1 THEN
    v_current := v_current + 1;
  ELSIF v_last_login = v_today - 2 THEN
    SELECT COALESCE(p.streak_freezes, 0) INTO v_freezes
    FROM public.profiles p WHERE p.id = p_user_id FOR UPDATE;
    IF v_freezes > 0 THEN
      UPDATE public.profiles SET streak_freezes = streak_freezes - 1 WHERE id = p_user_id;
      v_current := v_current + 1;
    ELSE
      UPDATE public.login_streaks
      SET last_broken_streak = v_current,
          broken_at = now()
      WHERE user_id = p_user_id;
      v_current := 1;
    END IF;
  ELSE
    IF v_current > 1 THEN
      UPDATE public.login_streaks
      SET last_broken_streak = v_current,
          broken_at = now()
      WHERE user_id = p_user_id;
    END IF;
    v_current := 1;
  END IF;

  v_longest := GREATEST(COALESCE(v_longest, 0), v_current);
  v_total := COALESCE(v_total, 0) + 1;
  UPDATE public.login_streaks
  SET current_streak = v_current,
      longest_streak = v_longest,
      last_login_date = v_today,
      total_login_days = v_total,
      updated_at = now()
  WHERE user_id = p_user_id;
  RETURN QUERY SELECT v_current, v_longest, v_total;
END;
$$;
REVOKE ALL ON FUNCTION public.record_login_streak(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.record_login_streak(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.xp_shop_state()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_points integer;
  v_freezes integer;
  v_frame text;
  v_title text;
  v_name_style text;
  v_cosmetics jsonb;
  v_stats jsonb;
  v_items jsonb;
  v_boost_until timestamptz;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT COALESCE(p.points, 0), COALESCE(p.streak_freezes, 0), p.active_frame,
         p.active_title, p.active_name_style, COALESCE(p.active_cosmetics, '{}'::jsonb)
  INTO v_points, v_freezes, v_frame, v_title, v_name_style, v_cosmetics
  FROM public.profiles p WHERE p.id = v_user;
  SELECT MAX(b.expires_at) INTO v_boost_until FROM public.user_xp_boosts b
  WHERE b.user_id = v_user AND b.starts_at <= now() AND b.expires_at > now();
  v_stats := public._xp_shop_user_stats(v_user);

  SELECT COALESCE(jsonb_agg(jsonb_build_object(
    'key', i.key,
    'category', i.category,
    'cosmetic_slot', i.cosmetic_slot,
    'name', i.name,
    'description', i.description,
    'cost_xp', i.cost_xp,
    'rarity', i.rarity,
    'seasonal_note', i.seasonal_note,
    'xp_multiplier', i.xp_multiplier,
    'duration_hours', i.duration_hours,
    'req_type', i.req_type,
    'req_value', i.req_value,
    'req_label', i.req_label,
    'req_current', CASE i.req_type
      WHEN 'quizzes' THEN COALESCE((v_stats->>'quizzes')::integer, 0)
      WHEN 'books' THEN COALESCE((v_stats->>'books')::integer, 0)
      WHEN 'reviews' THEN COALESCE((v_stats->>'reviews')::integer, 0)
      WHEN 'chapters' THEN COALESCE((v_stats->>'chapters')::integer, 0)
      WHEN 'streak' THEN COALESCE((v_stats->>'streak')::integer, 0)
      ELSE 0 END,
    'req_met', CASE i.req_type
      WHEN 'none' THEN true
      WHEN 'quizzes' THEN COALESCE((v_stats->>'quizzes')::integer, 0) >= i.req_value
      WHEN 'books' THEN COALESCE((v_stats->>'books')::integer, 0) >= i.req_value
      WHEN 'reviews' THEN COALESCE((v_stats->>'reviews')::integer, 0) >= i.req_value
      WHEN 'chapters' THEN COALESCE((v_stats->>'chapters')::integer, 0) >= i.req_value
      WHEN 'streak' THEN COALESCE((v_stats->>'streak')::integer, 0) >= i.req_value
      ELSE true END,
    'owned', CASE WHEN i.category IN ('perk', 'xp_boost') THEN false
      ELSE EXISTS (SELECT 1 FROM public.user_xp_purchases p WHERE p.user_id = v_user AND p.item_key = i.key) END,
    'equipped', (i.key = v_frame OR i.key = v_title OR i.key = v_name_style
      OR v_cosmetics->>COALESCE(i.cosmetic_slot, i.category) = i.key),
    'is_shop_active', i.is_shop_active
  ) ORDER BY i.sort_order), '[]'::jsonb)
  INTO v_items
  FROM public.xp_shop_items i
  WHERE i.is_shop_active OR EXISTS (
    SELECT 1 FROM public.user_xp_purchases p WHERE p.user_id = v_user AND p.item_key = i.key
  );

  RETURN jsonb_build_object(
    'points', v_points,
    'streak_freezes', v_freezes,
    'active_frame', v_frame,
    'active_title', v_title,
    'active_name_style', v_name_style,
    'active_cosmetics', v_cosmetics,
    'active_xp_2x_until', v_boost_until,
    'items', v_items
  );
END;
$$;
REVOKE ALL ON FUNCTION public.xp_shop_state() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.xp_shop_state() TO authenticated;

CREATE OR REPLACE FUNCTION public.buy_xp_shop_item(p_item_key text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_item public.xp_shop_items%ROWTYPE;
  v_points integer;
  v_freezes integer;
  v_stats jsonb;
  v_current_req integer := 0;
  v_active_end timestamptz;
  v_boost_end timestamptz;
  v_streak public.login_streaks%ROWTYPE;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended('shop:' || v_user::text, 301));
  SELECT * INTO v_item FROM public.xp_shop_items WHERE key = p_item_key AND is_shop_active;
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'error', 'This item is not currently available in the shop.'); END IF;

  IF v_item.req_type <> 'none' AND v_item.req_value > 0 THEN
    v_stats := public._xp_shop_user_stats(v_user);
    v_current_req := COALESCE((v_stats->>v_item.req_type)::integer, 0);
    IF v_current_req < v_item.req_value THEN
      RETURN jsonb_build_object('ok', false, 'error', 'Unlock requirement not met.');
    END IF;
  END IF;

  SELECT COALESCE(p.points, 0), COALESCE(p.streak_freezes, 0)
  INTO v_points, v_freezes FROM public.profiles p WHERE p.id = v_user FOR UPDATE;
  IF v_points < v_item.cost_xp THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Not enough XP.');
  END IF;

  IF v_item.category = 'xp_boost' THEN
    SELECT GREATEST(COALESCE(MAX(b.expires_at), now()), now()) INTO v_active_end
    FROM public.user_xp_boosts b WHERE b.user_id = v_user;
    v_boost_end := v_active_end + make_interval(hours => v_item.duration_hours);
    UPDATE public.profiles SET points = points - v_item.cost_xp WHERE id = v_user;
    INSERT INTO public.user_xp_purchases (user_id, item_key, cost_xp) VALUES (v_user, v_item.key, v_item.cost_xp);
    INSERT INTO public.user_xp_boosts (user_id, item_key, multiplier, starts_at, expires_at, cost_xp)
    VALUES (v_user, v_item.key, v_item.xp_multiplier, now(), v_boost_end, v_item.cost_xp);
    RETURN jsonb_build_object('ok', true, 'item_key', v_item.key, 'cost_xp', v_item.cost_xp, 'boost_ends_at', v_boost_end);
  END IF;

  IF v_item.key = 'streak_freeze' THEN
    IF v_freezes >= 2 THEN RETURN jsonb_build_object('ok', false, 'error', 'You already hold the maximum of 2 Streak Freezes.'); END IF;
    UPDATE public.profiles SET points = points - v_item.cost_xp, streak_freezes = streak_freezes + 1 WHERE id = v_user;
    RETURN jsonb_build_object('ok', true, 'item_key', v_item.key, 'cost_xp', v_item.cost_xp);
  END IF;

  IF v_item.key = 'streak_renew' THEN
    SELECT * INTO v_streak FROM public.login_streaks WHERE user_id = v_user FOR UPDATE;
    IF NOT FOUND OR v_streak.broken_at IS NULL OR v_streak.broken_at < now() - interval '24 hours'
       OR v_streak.last_broken_streak < 2
       OR (v_streak.last_renewed_at IS NOT NULL AND v_streak.last_renewed_at > now() - interval '30 days') THEN
      RETURN jsonb_build_object('ok', false, 'error', 'No recently broken streak is eligible for renewal. Renewals are available for 24 hours after a break and once every 30 days.');
    END IF;
    UPDATE public.profiles SET points = points - v_item.cost_xp WHERE id = v_user;
    UPDATE public.login_streaks
    SET current_streak = last_broken_streak + 1,
        longest_streak = GREATEST(longest_streak, last_broken_streak + 1),
        last_login_date = CURRENT_DATE,
        last_renewed_at = now(),
        broken_at = NULL,
        last_broken_streak = 0,
        updated_at = now()
    WHERE user_id = v_user;
    RETURN jsonb_build_object('ok', true, 'item_key', v_item.key, 'cost_xp', v_item.cost_xp);
  END IF;

  IF v_item.category IN ('perk', 'xp_boost') THEN
    RETURN jsonb_build_object('ok', false, 'error', 'This perk is not configured.');
  END IF;
  IF EXISTS (SELECT 1 FROM public.user_xp_purchases p WHERE p.user_id = v_user AND p.item_key = v_item.key) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'You already own this item.');
  END IF;
  UPDATE public.profiles SET points = points - v_item.cost_xp WHERE id = v_user;
  INSERT INTO public.user_xp_purchases (user_id, item_key, cost_xp) VALUES (v_user, v_item.key, v_item.cost_xp);
  UPDATE public.profiles
  SET active_frame = CASE WHEN v_item.category = 'frame' THEN v_item.key ELSE active_frame END,
      active_title = CASE WHEN v_item.category = 'title' THEN v_item.key ELSE active_title END,
      active_name_style = CASE WHEN v_item.category = 'name_style' THEN v_item.key ELSE active_name_style END,
      active_cosmetics = COALESCE(active_cosmetics, '{}'::jsonb) || jsonb_build_object(COALESCE(v_item.cosmetic_slot, v_item.category), v_item.key)
  WHERE id = v_user;
  RETURN jsonb_build_object('ok', true, 'item_key', v_item.key, 'cost_xp', v_item.cost_xp);
END;
$$;
REVOKE ALL ON FUNCTION public.buy_xp_shop_item(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.buy_xp_shop_item(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.equip_xp_cosmetic(p_item_key text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_user uuid := auth.uid();
  v_item public.xp_shop_items%ROWTYPE;
  v_slot text;
  v_active boolean;
BEGIN
  IF v_user IS NULL THEN RAISE EXCEPTION 'Authentication required'; END IF;
  SELECT * INTO v_item FROM public.xp_shop_items
  WHERE key = p_item_key AND category NOT IN ('perk', 'xp_boost');
  IF NOT FOUND THEN RETURN jsonb_build_object('ok', false, 'error', 'Invalid cosmetic item.'); END IF;
  IF NOT EXISTS (SELECT 1 FROM public.user_xp_purchases p WHERE p.user_id = v_user AND p.item_key = p_item_key) THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Purchase this item first.');
  END IF;
  v_slot := COALESCE(v_item.cosmetic_slot, v_item.category);
  SELECT (active_cosmetics->>v_slot = p_item_key)
      OR (v_item.category = 'frame' AND active_frame = p_item_key)
      OR (v_item.category = 'title' AND active_title = p_item_key)
      OR (v_item.category = 'name_style' AND active_name_style = p_item_key)
  INTO v_active FROM public.profiles WHERE id = v_user;
  UPDATE public.profiles
  SET active_cosmetics = CASE WHEN v_active
        THEN COALESCE(active_cosmetics, '{}'::jsonb) - v_slot
        ELSE COALESCE(active_cosmetics, '{}'::jsonb) || jsonb_build_object(v_slot, p_item_key) END,
      active_frame = CASE WHEN v_item.category = 'frame' THEN CASE WHEN v_active THEN NULL ELSE p_item_key END ELSE active_frame END,
      active_title = CASE WHEN v_item.category = 'title' THEN CASE WHEN v_active THEN NULL ELSE p_item_key END ELSE active_title END,
      active_name_style = CASE WHEN v_item.category = 'name_style' THEN CASE WHEN v_active THEN NULL ELSE p_item_key END ELSE active_name_style END
  WHERE id = v_user;
  RETURN jsonb_build_object('ok', true, 'toggled', p_item_key, 'equipped', NOT v_active);
END;
$$;
REVOKE ALL ON FUNCTION public.equip_xp_cosmetic(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.equip_xp_cosmetic(text) TO authenticated;

DROP FUNCTION IF EXISTS public.get_profiles_cosmetics(uuid[]);
CREATE FUNCTION public.get_profiles_cosmetics(p_user_ids uuid[])
RETURNS TABLE(id uuid, active_frame text, active_title text, active_name_style text, active_cosmetics jsonb)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT p.id, p.active_frame, p.active_title, p.active_name_style, COALESCE(p.active_cosmetics, '{}'::jsonb)
  FROM public.profiles p WHERE p.id = ANY(p_user_ids);
$$;
REVOKE ALL ON FUNCTION public.get_profiles_cosmetics(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_profiles_cosmetics(uuid[]) TO authenticated;
