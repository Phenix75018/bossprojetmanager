CREATE TABLE public.market_study_shares (
 id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
 study_id uuid NOT NULL REFERENCES public.market_studies(id) ON DELETE CASCADE,
 user_id uuid NOT NULL,
 recipient_email text NOT NULL CHECK (recipient_email = lower(trim(recipient_email)) AND recipient_email ~ '^[^[:space:]@]+@[^[:space:]@]+\.[^[:space:]@]+$'),
 created_at timestamptz NOT NULL DEFAULT now(),
 UNIQUE(study_id, recipient_email)
);
GRANT SELECT, INSERT, DELETE ON public.market_study_shares TO authenticated;
GRANT ALL ON public.market_study_shares TO service_role;
ALTER TABLE public.market_study_shares ENABLE ROW LEVEL SECURITY;
CREATE INDEX market_study_shares_user_idx ON public.market_study_shares(user_id);
CREATE INDEX market_study_shares_recipient_idx ON public.market_study_shares(recipient_email, study_id);
CREATE POLICY "Read own or received study shares" ON public.market_study_shares FOR SELECT TO authenticated USING (user_id = (select auth.uid()) OR recipient_email = lower((select auth.jwt())->>'email'));
CREATE POLICY "Owner grants study read access" ON public.market_study_shares FOR INSERT TO authenticated WITH CHECK (user_id = (select auth.uid()) AND study_id IN (SELECT id FROM public.market_studies WHERE user_id = (select auth.uid())));
CREATE POLICY "Owner revokes study read access" ON public.market_study_shares FOR DELETE TO authenticated USING (user_id = (select auth.uid()));
ALTER POLICY "own select" ON public.market_studies USING (user_id = (select auth.uid()) OR id IN (SELECT study_id FROM public.market_study_shares WHERE recipient_email = lower((select auth.jwt())->>'email')));
CREATE FUNCTION public.shared_market_study_tracking() RETURNS jsonb LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
 SELECT coalesce(jsonb_agg(jsonb_build_object(
 'study_id', s.id, 'study_title', s.title,
 'project', jsonb_build_object('id',p.id,'title',p.title,'user_id',p.user_id,'deadline',p.deadline,'completion_percent',p.completion_percent,'created_at',p.created_at,'hours_per_week',p.hours_per_week,'days_per_week',p.days_per_week,'time_slots',p.time_slots),
 'phases', (SELECT coalesce(jsonb_agg(to_jsonb(ph) ORDER BY ph.sort_order),'[]'::jsonb) FROM public.phases ph WHERE ph.project_id=p.id),
 'tasks', (SELECT coalesce(jsonb_agg(jsonb_build_object('id',t.id,'phase_id',t.phase_id,'title',t.title,'status',t.status,'priority',t.priority,'duration_hours',t.duration_hours,'dependencies',t.dependencies,'sort_order',t.sort_order) ORDER BY t.sort_order),'[]'::jsonb) FROM public.tasks t JOIN public.phases ph ON ph.id=t.phase_id WHERE ph.project_id=p.id),
 'subtasks', (SELECT coalesce(jsonb_agg(jsonb_build_object('id',st.id,'task_id',st.task_id,'status',st.status,'title',st.title,'duration_hours',st.duration_hours,'sort_order',st.sort_order)),'[]'::jsonb) FROM public.subtasks st JOIN public.tasks t ON t.id=st.task_id JOIN public.phases ph ON ph.id=t.phase_id WHERE ph.project_id=p.id),
 'events', (SELECT coalesce(jsonb_agg(jsonb_build_object('id',e.id,'task_id',e.task_id,'project_id',e.project_id,'start_time',e.start_time,'end_time',e.end_time) ORDER BY e.start_time),'[]'::jsonb) FROM public.calendar_events e WHERE e.project_id=p.id),
 'lines', (SELECT coalesce(jsonb_agg(jsonb_build_object('budget_id',l.budget_id,'label',l.label,'category',l.category,'monthly_values',l.monthly_values,'is_total',l.is_total)),'[]'::jsonb) FROM public.budget_lines l JOIN public.budgets b ON b.id=l.budget_id WHERE b.project_id=p.id)
 )), '[]'::jsonb) FROM public.market_studies s JOIN public.projects p ON p.id=s.project_id AND p.user_id=s.user_id
 WHERE s.user_id <> (select auth.uid()) AND EXISTS (SELECT 1 FROM public.market_study_shares sh WHERE sh.study_id=s.id AND sh.recipient_email=lower((select auth.jwt())->>'email')) AND (select auth.uid()) IS NOT NULL;
$$;
REVOKE ALL ON FUNCTION public.shared_market_study_tracking() FROM public, anon;
GRANT EXECUTE ON FUNCTION public.shared_market_study_tracking() TO authenticated, service_role;