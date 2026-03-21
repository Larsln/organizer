-- 1. Function that returns (user_id, email) pairs for all members of a
--    household. SECURITY DEFINER lets it read auth.users safely.
CREATE OR REPLACE FUNCTION public.get_household_member_emails(p_household_id uuid)
RETURNS TABLE(user_id uuid, email text)
LANGUAGE sql
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT hm.user_id, u.email
  FROM public.household_members hm
  JOIN auth.users u ON u.id = hm.user_id
  WHERE hm.household_id = p_household_id
    AND public.is_household_member(p_household_id);
$$;

GRANT EXECUTE ON FUNCTION public.get_household_member_emails(uuid) TO authenticated;

-- 2. Function that lets a member leave a household.
--    Blocks the last admin from leaving.
CREATE OR REPLACE FUNCTION public.leave_household(p_household_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_role text;
  v_admin_count int;
BEGIN
  SELECT role INTO v_role
  FROM public.household_members
  WHERE household_id = p_household_id AND user_id = auth.uid();

  IF NOT FOUND THEN
    RAISE EXCEPTION 'You are not a member of this household';
  END IF;

  IF v_role = 'admin' THEN
    SELECT COUNT(*) INTO v_admin_count
    FROM public.household_members
    WHERE household_id = p_household_id AND role = 'admin';

    IF v_admin_count <= 1 THEN
      RAISE EXCEPTION 'Cannot leave: you are the only admin. Delete the household or promote another member first.';
    END IF;
  END IF;

  DELETE FROM public.household_members
  WHERE household_id = p_household_id AND user_id = auth.uid();
END;
$$;

GRANT EXECUTE ON FUNCTION public.leave_household(uuid) TO authenticated;

-- 3. Allow admins to delete (revoke) pending invitations.
CREATE POLICY "delete_invitations_admin"
  ON public.household_invitations
  FOR DELETE
  USING (public.is_household_admin(household_id));
