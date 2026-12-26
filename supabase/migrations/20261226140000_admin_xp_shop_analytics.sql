CREATE OR REPLACE FUNCTION public.admin_xp_shop_analytics()
RETURNS jsonb
LANGUAGE plpgsql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_result jsonb;
BEGIN
  IF NOT EXISTS (SELECT 1 FROM public.profiles WHERE id = auth.uid() AND role = 'admin') THEN
    RAISE EXCEPTION 'Admin access required';
  END IF;

  SELECT jsonb_build_object(
    'purchase_count', (SELECT COUNT(*) FROM public.user_xp_purchases),
    'xp_spent', (SELECT COALESCE(SUM(cost_xp), 0) FROM public.user_xp_purchases),
    'buyers', (SELECT COUNT(DISTINCT user_id) FROM public.user_xp_purchases),
    'active_items', (SELECT COUNT(*) FROM public.xp_shop_items WHERE is_shop_active),
    'items', COALESCE((
      SELECT jsonb_agg(jsonb_build_object('name', name, 'category', category, 'purchases', purchases, 'xp_spent', xp_spent) ORDER BY purchases DESC, name)
      FROM (
        SELECT i.name, i.category, COUNT(p.id)::integer AS purchases, COALESCE(SUM(p.cost_xp), 0)::bigint AS xp_spent
        FROM public.xp_shop_items i
        JOIN public.user_xp_purchases p ON p.item_key = i.key
        GROUP BY i.key, i.name, i.category
        ORDER BY COUNT(p.id) DESC, i.name
        LIMIT 10
      ) popular
    ), '[]'::jsonb)
  ) INTO v_result;
  RETURN v_result;
END;
$$;

REVOKE ALL ON FUNCTION public.admin_xp_shop_analytics() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_xp_shop_analytics() TO authenticated;
