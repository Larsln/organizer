-- Fix: migration 003 policy also used auth.users directly → permission denied.
-- Replace with auth.email().

DROP POLICY IF EXISTS "insert_self_via_accepted_invitation" ON public.household_members;

CREATE POLICY "insert_self_via_accepted_invitation"
  ON public.household_members
  FOR INSERT
  WITH CHECK (
    user_id = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.household_invitations
      WHERE household_id = household_members.household_id
        AND invited_email = auth.email()
        AND status = 'accepted'
    )
  );
