-- Atomic accept-invitation function that runs with elevated privileges,
-- bypassing the RLS complexity of a multi-step accept flow.

CREATE OR REPLACE FUNCTION public.accept_invitation(p_invitation_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_inv public.household_invitations;
BEGIN
  -- Verify the invitation belongs to the calling user and is still pending
  SELECT * INTO v_inv
  FROM public.household_invitations
  WHERE id = p_invitation_id
    AND invited_email = auth.email()
    AND status = 'pending';

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Invitation not found, already used, or does not belong to you';
  END IF;

  -- Mark as accepted
  UPDATE public.household_invitations
  SET status = 'accepted',
      responded_at = now()
  WHERE id = p_invitation_id;

  -- Add the user as a household member (ignore if already a member)
  INSERT INTO public.household_members (household_id, user_id, role)
  VALUES (v_inv.household_id, auth.uid(), v_inv.role)
  ON CONFLICT (household_id, user_id) DO NOTHING;
END;
$$;

-- Allow any authenticated user to call this function
GRANT EXECUTE ON FUNCTION public.accept_invitation(uuid) TO authenticated;
