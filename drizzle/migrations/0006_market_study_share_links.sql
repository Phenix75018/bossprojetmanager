CREATE TABLE public.market_study_share_links (id uuid PRIMARY KEY DEFAULT gen_random_uuid(), study_id uuid NOT NULL REFERENCES public.market_studies(id) ON DELETE CASCADE, user_id uuid NOT NULL, token uuid NOT NULL UNIQUE DEFAULT gen_random_uuid(), created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(study_id));
GRANT SELECT, INSERT, DELETE ON public.market_study_share_links TO authenticated;
GRANT ALL ON public.market_study_share_links TO service_role;
ALTER TABLE public.market_study_share_links ENABLE ROW LEVEL SECURITY;
CREATE INDEX market_study_share_links_user_idx ON public.market_study_share_links(user_id);
CREATE POLICY "Owner reads study link" ON public.market_study_share_links FOR SELECT TO authenticated USING (user_id=(select auth.uid()));
CREATE POLICY "Owner creates study link" ON public.market_study_share_links FOR INSERT TO authenticated WITH CHECK (user_id=(select auth.uid()) AND study_id IN (SELECT id FROM public.market_studies WHERE user_id=(select auth.uid())));
CREATE POLICY "Owner revokes study link" ON public.market_study_share_links FOR DELETE TO authenticated USING (user_id=(select auth.uid()));
ALTER TABLE public.market_study_shares ADD COLUMN share_link_id uuid REFERENCES public.market_study_share_links(id) ON DELETE CASCADE;
CREATE INDEX market_study_shares_link_idx ON public.market_study_shares(share_link_id);
CREATE FUNCTION public.read_shared_market_study(link_token uuid) RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path=public AS $$
 SELECT jsonb_build_object('id',s.id,'title',s.title,'description',s.description,'config',s.config,'sections',s.sections,
 'budget', (SELECT coalesce(sum((SELECT coalesce(sum(value::numeric),0) FROM jsonb_array_elements_text(l.monthly_values))),0) FROM public.budget_lines l JOIN public.budgets b ON b.id=l.budget_id WHERE b.project_id=s.project_id AND NOT l.is_total AND jsonb_typeof(l.monthly_values)='array'),
 'events',(SELECT coalesce(jsonb_agg(jsonb_build_object('start_time',e.start_time,'end_time',e.end_time) ORDER BY e.start_time),'[]'::jsonb) FROM public.calendar_events e WHERE e.project_id=s.project_id))
 FROM public.market_study_share_links sl JOIN public.market_studies s ON s.id=sl.study_id WHERE sl.token=link_token;
$$;
REVOKE ALL ON FUNCTION public.read_shared_market_study(uuid) FROM public;
GRANT EXECUTE ON FUNCTION public.read_shared_market_study(uuid) TO anon,authenticated,service_role;
CREATE FUNCTION public.accept_market_study_link(link_token uuid) RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE sl public.market_study_share_links; email text;
BEGIN
 IF (select auth.uid()) IS NULL THEN RAISE EXCEPTION 'Sign in required'; END IF;
 email := lower((select auth.jwt())->>'email');
 IF email IS NULL OR email='' THEN RAISE EXCEPTION 'Email required'; END IF;
 SELECT * INTO sl FROM public.market_study_share_links WHERE token=link_token;
 IF NOT FOUND THEN RAISE EXCEPTION 'Link unavailable'; END IF;
 IF sl.user_id <> (select auth.uid()) THEN
 INSERT INTO public.market_study_shares(study_id,user_id,recipient_email,share_link_id) VALUES(sl.study_id,sl.user_id,email,sl.id) ON CONFLICT(study_id,recipient_email) DO NOTHING;
 END IF;
 RETURN sl.study_id;
END; $$;
REVOKE ALL ON FUNCTION public.accept_market_study_link(uuid) FROM public,anon;
GRANT EXECUTE ON FUNCTION public.accept_market_study_link(uuid) TO authenticated,service_role;