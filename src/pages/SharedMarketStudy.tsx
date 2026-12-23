import { isStudyShareToken } from "@/lib/studyAccess";
import { useState } from "react";
import { Link, useParams } from "react-router-dom";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import ReactMarkdown from "react-markdown";
import remarkGfm from "remark-gfm";
import { useAuth } from "@/hooks/useAuth";
import { supabase } from "@/integrations/supabase/client";
import { DEFAULT_CONFIG, orderedSections, type MarketStudySection } from "@/lib/marketStudy";
import { auditMarketStudy } from "@/lib/marketStudyAudit";
import MarketStudyAuditPanel from "@/components/MarketStudyAuditPanel";
import { Button } from "@/components/ui/button";
import { Tabs, TabsContent, TabsList, TabsTrigger } from "@/components/ui/tabs";
import { toast } from "sonner";

export default function SharedMarketStudy() {
  const { token } = useParams();
  const [tab, setTab] = useState("report");
  const { user } = useAuth();
  const qc = useQueryClient();
  const valid = isStudyShareToken(token);
  const study = useQuery({ queryKey: ["public-study", token], enabled: valid, refetchInterval: 15000, queryFn: async () => {
    const { data, error } = await supabase.rpc("read_shared_market_study", { link_token: token! });
    if (error) throw error;
    return data as any;
  }});
  const accept = useMutation({ mutationFn: async () => {
    const { data, error } = await supabase.rpc("accept_market_study_link", { link_token: token! });
    if (error) throw error;
    return data;
  }, onSuccess: () => { qc.invalidateQueries(); toast.success("Étude ajoutée à Comparer les études et Suivi live"); }, onError: () => toast.error("Impossible d’ajouter cette étude. Le lien a peut-être été révoqué.") });
  if (!valid || study.isError || (!study.isLoading && !study.data)) return <main className="container py-16"><h1 className="text-2xl font-display">Lien indisponible ou révoqué</h1><p>Demandez un nouveau lien au propriétaire de l’étude.</p></main>;
  if (study.isLoading) return <main className="container py-16">Chargement de l’étude…</main>;
  const s = study.data;
  const config = { ...DEFAULT_CONFIG, ...s.config };
  const sections = (s.sections ?? []) as MarketStudySection[];
  const audit = auditMarketStudy(config, sections);
  return <main className="container max-w-5xl py-12 space-y-6">
    <div><p className="text-sm text-muted-foreground">Étude partagée · Lecture seule</p><h1 className="font-display text-3xl">{s.title}</h1><p>{config.sector} · {config.geography}</p></div>
    <div className="rounded-xl border p-4 flex flex-wrap gap-6"><p>Budget prévu : <b>{Number(s.budget ?? 0).toLocaleString("fr-FR")} {config.currency}</b></p><p>{s.events?.length ?? 0} créneaux calendrier</p>{s.events?.length > 0 && <p>Dates : {new Date(s.events[0].start_time).toLocaleDateString("fr-FR")} → {new Date(s.events[s.events.length - 1].end_time).toLocaleDateString("fr-FR")}</p>}</div>
    {user ? <div className="flex flex-wrap gap-2"><Button disabled={accept.isPending} onClick={() => accept.mutate()}>Ajouter à mes études</Button>{accept.isSuccess && <><Button asChild variant="outline"><Link to="/market-studies/compare">Comparer les études</Link></Button><Button asChild variant="outline"><Link to={`/market-study/${accept.data}?tab=audit`}>Vérification et Suivi live</Link></Button></>}</div> : <p className="text-sm">Pour retrouver cette étude dans Comparer les études et Suivi live, <Link className="underline" to="/auth">connectez-vous</Link>, puis rouvrez ce lien.</p>}
    <Tabs value={tab} onValueChange={setTab}><TabsList><TabsTrigger value="report">Rapport</TabsTrigger><TabsTrigger value="audit">Vérification ({audit.score}/100)</TabsTrigger></TabsList>
      <TabsContent value="audit"><MarketStudyAuditPanel audit={audit} onOpen={(key) => { setTab("report"); requestAnimationFrame(() => document.getElementById(key)?.scrollIntoView()); }} /></TabsContent>
      <TabsContent value="report" className="space-y-6">{orderedSections(config.sections).map((meta) => {
        const section = sections.find((x) => x.key === meta.key);
        return <section id={meta.key} key={meta.key} className="border rounded-xl p-6"><h2 className="font-display text-xl mb-4">{meta.title}</h2><div className="prose prose-sm dark:prose-invert max-w-none overflow-x-auto"><ReactMarkdown remarkPlugins={[remarkGfm]}>{section?.content || "Pas encore rédigée."}</ReactMarkdown></div></section>;
      })}</TabsContent>
    </Tabs>
  </main>;
}
