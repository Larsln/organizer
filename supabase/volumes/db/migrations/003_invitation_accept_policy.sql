-- Allow an invited user to add themselves as a member when accepting an invitation.
-- The invitation must have been set to 'accepted' in the same flow.
CREATE POLICY "insert_self_via_accepted_invitation"
  ON public.household_members
  FOR INSERT
  WITH CHECK (
    user_id = auth.uid()
    AND EXISTS (
      SELECT 1 FROM public.household_invitations
      WHERE household_id = household_members.household_id
        AND invited_email = (SELECT email FROM auth.users WHERE id = auth.uid())
        AND status = 'accepted'
    )
  );
