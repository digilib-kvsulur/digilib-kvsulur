-- Replace category-only placeholder copy with clear, honest item descriptions.
-- All active_cosmetics besides frame/title/name_style render as collectible
-- labels on leaderboard profiles, so descriptions must not promise an
-- unimplemented avatar, theme, animation, or dashboard effect.
UPDATE public.xp_shop_items
SET description = CASE category
  WHEN 'avatar' THEN format('A collectible %s identity badge for your leaderboard profile.', name)
  WHEN 'frame' THEN format('A %s ring for your avatar on leaderboard cards.', name)
  WHEN 'title' THEN format('Display “%s” beside your name on leaderboard cards.', name)
  WHEN 'name_style' THEN format('A %s name colour for your leaderboard profile.', name)
  WHEN 'banner' THEN format('A collectible %s profile badge shown on the leaderboard.', name)
  WHEN 'theme' THEN format('A collectible %s style badge shown on the leaderboard.', name)
  WHEN 'card_background' THEN format('A collectible %s card-art badge shown on the leaderboard.', name)
  WHEN 'entry_effect' THEN format('A collectible %s effect badge shown on the leaderboard.', name)
  WHEN 'companion' THEN format('A collectible %s companion badge shown on the leaderboard.', name)
  WHEN 'bookmark' THEN format('A collectible %s bookmark badge shown on the leaderboard.', name)
  WHEN 'highlighter' THEN format('A collectible %s highlighter badge shown on the leaderboard.', name)
  WHEN 'progress_bar' THEN format('A collectible %s progress badge shown on the leaderboard.', name)
  WHEN 'streak_icon' THEN format('A collectible %s streak badge shown on the leaderboard.', name)
  WHEN 'bookshelf' THEN format('A collectible %s bookshelf badge shown on the leaderboard.', name)
  WHEN 'stats_card' THEN format('A collectible %s stats-card badge shown on the leaderboard.', name)
  WHEN 'subject_icon' THEN format('A collectible %s subject badge shown on the leaderboard.', name)
  WHEN 'showcase_slot' THEN format('A collectible %s badge shown on the leaderboard.', name)
  WHEN 'xp_boost' THEN format('Earn %s× XP from eligible activities for %s.', xp_multiplier, CASE WHEN duration_hours >= 24 THEN format('%s day%s', duration_hours / 24, CASE WHEN duration_hours = 24 THEN '' ELSE 's' END) ELSE format('%s hour%s', duration_hours, CASE WHEN duration_hours = 1 THEN '' ELSE 's' END) END)
  WHEN 'perk' THEN CASE key
    WHEN 'streak_freeze' THEN 'Protect one day of your current streak if you miss a day. You can hold up to 2 freezes.'
    WHEN 'streak_renew' THEN 'Restore an eligible streak within 24 hours after it breaks. Available once every 30 days.'
    ELSE description
  END
  ELSE description
END
WHERE is_shop_active;
