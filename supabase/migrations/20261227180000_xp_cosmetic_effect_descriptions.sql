-- Describe the actual UI surfaces used by every equipped XP Shop cosmetic.
UPDATE public.xp_shop_items
SET description = CASE category
  WHEN 'avatar' THEN format('Use the %s artwork as your profile and leaderboard avatar.', name)
  WHEN 'frame' THEN format('Show the %s artwork as a ring around your avatar.', name)
  WHEN 'banner' THEN format('Display the %s picture across the top of your public profile.', name)
  WHEN 'title' THEN format('Show “%s” under your name on your profile and leaderboard.', name)
  WHEN 'companion' THEN format('Place the %s buddy beside your avatar on your profile and leaderboard.', name)
  WHEN 'theme' THEN format('Change the student dashboard primary colour to the %s theme.', name)
  WHEN 'card_background' THEN format('Add the %s pattern behind your public profile.', name)
  WHEN 'entry_effect' THEN format('Use the %s transition when your public profile opens.', name)
  WHEN 'name_style' THEN format('Use the %s colour style for your name on your profile and leaderboard.', name)
  WHEN 'bookmark' THEN format('Use the %s artwork on your Study Resources bookmark controls.', name)
  WHEN 'bookshelf' THEN format('Show the %s shelf beside your books-read total on your profile.', name)
  WHEN 'stats_card' THEN format('Use the %s artwork as the background of your profile stats card.', name)
  WHEN 'highlighter' THEN format('Use the %s colours when selecting text in Study Resources.', name)
  WHEN 'progress_bar' THEN format('Use the %s artwork and colours on chapter progress bars.', name)
  WHEN 'streak_icon' THEN format('Use the %s artwork in your daily streak card and profile stats.', name)
  WHEN 'subject_icon' THEN format('Use the %s artwork for its subject tab in Study Resources.', name)
  WHEN 'showcase_slot' THEN format('Show up to %s earned badges in your profile badge cabinet.', CASE WHEN name ILIKE '%sixth%' THEN 6 WHEN name ILIKE '%fifth%' THEN 5 WHEN name ILIKE '%fourth%' THEN 4 ELSE 3 END)
  WHEN 'xp_boost' THEN format('Earn %s× XP from eligible activities for %s.', xp_multiplier, CASE WHEN duration_hours >= 24 THEN format('%s day%s', duration_hours / 24, CASE WHEN duration_hours = 24 THEN '' ELSE 's' END) ELSE format('%s hour%s', duration_hours, CASE WHEN duration_hours = 1 THEN '' ELSE 's' END) END)
  WHEN 'perk' THEN CASE key
    WHEN 'streak_freeze' THEN 'Protect one day of your current streak if you miss a day. You can hold up to 2 freezes.'
    WHEN 'streak_renew' THEN 'Restore an eligible streak within 24 hours after it breaks. Available once every 30 days.'
    ELSE description
  END
  ELSE description
END
WHERE is_shop_active;
