-- Fix: policies that read from auth.users directly get "permission denied 42501".
-- Replace with auth.email() which Supabase exposes safely.

DROP POLICY IF EXISTS "select_invitations_user" ON public.household_invitations;
DROP POLICY IF EXISTS "update_invitations_user" ON public.household_invitations;

CREATE POLICY "select_invitations_user"
  ON public.household_invitations FOR SELECT
  USING (invited_email = auth.email());

CREATE POLICY "update_invitations_user"
  ON public.household_invitations FOR UPDATE
  USING (invited_email = auth.email() AND status = 'pending');
