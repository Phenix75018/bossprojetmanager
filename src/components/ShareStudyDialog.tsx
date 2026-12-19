import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { Share2, Copy } from "lucide-react";
import { supabase } from "@/integrations/supabase/client";
import { useAuth } from "@/hooks/useAuth";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Dialog, DialogContent, DialogHeader, DialogTitle } from "@/components/ui/dialog";
import { toast } from "sonner";

export default function ShareStudyDialog({ studyId }: { studyId: string }) {
  const { user } = useAuth();
  const [open, setOpen] = useState(false);
  const qc = useQueryClient();
  const key = ["study-share-link", studyId];
  const link = useQuery({ queryKey: key, enabled: open, queryFn: async () => {
    const { data, error } = await supabase.from("market_study_share_links").select("id,token").eq("study_id", studyId).maybeSingle();
    if (error) throw error;
    return data;
  }});
  const create = useMutation({ mutationFn: async () => {
    const { error } = await supabase.from("market_study_share_links").insert({ study_id: studyId, user_id: user!.id });
    if (error) throw error;
  }, onSuccess: () => { qc.invalidateQueries({ queryKey: key }); toast.success("Lien de lecture créé"); }, onError: () => toast.error("Création du lien impossible") });
  const revoke = useMutation({ mutationFn: async () => {
    const { error } = await supabase.from("market_study_share_links").delete().eq("id", link.data!.id);
    if (error) throw error;
  }, onSuccess: () => { qc.invalidateQueries({ queryKey: key }); toast.success("Lien et accès associés révoqués"); }, onError: () => toast.error("Révocation impossible") });
  const url = link.data ? `${window.location.origin}/market-study/share/${link.data.token}` : "";
  return <Dialog open={open} onOpenChange={setOpen}>
    <Button variant="outline" onClick={() => setOpen(true)}><Share2 className="w-4 h-4" /> Partager l’étude</Button>
    <DialogContent><DialogHeader><DialogTitle>Partager l’étude en lecture</DialogTitle></DialogHeader>
      <p className="text-sm text-muted-foreground">Toute personne possédant ce lien peut lire le rapport, ses dates et son budget, sans les modifier. Les collègues connectés peuvent l’ajouter à Comparer les études et Suivi live.</p>
      {link.isLoading ? <p>Chargement du lien…</p> : link.isError ? <p role="alert">Impossible de charger le lien.</p> : link.data ? <div className="space-y-3">
        <Input aria-label="Lien de lecture" readOnly value={url} />
        <div className="flex gap-2"><Button onClick={async () => { try { await navigator.clipboard.writeText(url); toast.success("Lien copié"); } catch { toast.error("Copiez le lien affiché manuellement"); } }}><Copy className="w-4 h-4" /> Copier le lien</Button>
        <Button variant="destructive" disabled={revoke.isPending} onClick={() => revoke.mutate()}>Révoquer le lien</Button></div>
        <p className="text-xs text-muted-foreground">Révoquer le lien retire aussi les accès ajoutés avec ce lien. Les copies déjà téléchargées ne peuvent pas être retirées.</p>
      </div> : <Button disabled={create.isPending} onClick={() => create.mutate()}>Créer un lien de lecture</Button>}
    </DialogContent>
  </Dialog>;
}
