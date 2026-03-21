-- Update get_household_member_emails to also return the user's display_name
-- from auth.users.raw_user_meta_data (set during sign-up).
-- Must DROP first because the return type changes (adds display_name column).

DROP FUNCTION IF EXISTS public.get_household_member_emails(uuid);

CREATE OR REPLACE FUNCTION public.get_household_member_emails(p_household_id uuid)
RETURNS TABLE(user_id uuid, email text, display_name text)
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT
    hm.user_id,
    u.email,
    u.raw_user_meta_data->>'display_name' AS display_name
  FROM public.household_members hm
  JOIN auth.users u ON u.id = hm.user_id
  WHERE hm.household_id = p_household_id
    AND public.is_household_member(p_household_id);
$$;

GRANT EXECUTE ON FUNCTION public.get_household_member_emails(uuid) TO authenticated;
