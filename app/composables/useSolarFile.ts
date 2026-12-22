// Making the PDF of a saved offer and filing it on its deal (quote section of the deal's files).
export function useSolarFile() {
  const supabase = useSupabaseClient<any>();

  const fileName = (refNo: string, client: string) => `${refNo} - ${client}.pdf`;

  // draws the pages under `root`; when `offer` has no file yet it is uploaded to the deal and linked to the offer
  async function make(root: HTMLElement, offer: { id: string; dealId: string; refNo: string; client: string; hasFile: boolean }) {
    const blob = await solarPdf(root);
    const name = fileName(offer.refNo, offer.client);
    let filed = offer.hasFile;
    let problem: string | null = null;
    if (!offer.hasFile) {
      const path = `${offer.dealId}/${Date.now()}-${storageSafeName(name)}`;
      const { error: uploadError } = await supabase.storage.from("deal-attachments").upload(path, blob, { contentType: "application/pdf" });
      if (uploadError) {
        problem = uploadError.message;
      } else {
        const { data: row, error: rowError } = await supabase.from("deal_attachments").insert({ deal_id: offer.dealId, file_name: name, storage_path: path, kind: "quote" }).select("id").single();
        if (rowError || !row) {
          problem = rowError?.message ?? "";
        } else {
          const { error: linkError } = await supabase.rpc("solar_quotation_set_file", { p_id: offer.id, p_attachment_id: row.id });
          if (linkError) problem = linkError.message;
          filed = true;
        }
      }
    }
    return { blob, name, filed, problem };
  }

  // a tender in two files: the technical PDF (linked as the offer's file) and the financial PDF (linked next to it)
  async function makeTender(roots: { technical: HTMLElement; financial: HTMLElement }, offer: { id: string; dealId: string; refNo: string; client: string; lang: "en" | "ar"; hasFile: boolean; hasFinancial: boolean }) {
    const word = offer.lang === "ar" ? { t: "العرض الفني", f: "العرض المالي" } : { t: "Technical offer", f: "Financial offer" };
    const technical = await make(roots.technical, { id: offer.id, dealId: offer.dealId, refNo: offer.refNo, client: `${offer.client} - ${word.t}`, hasFile: offer.hasFile });
    const blob = await solarPdf(roots.financial);
    const name = fileName(offer.refNo, `${offer.client} - ${word.f}`);
    let problem = technical.problem;
    if (!offer.hasFinancial) {
      const path = `${offer.dealId}/${Date.now()}-${storageSafeName(name)}`;
      const { error: uploadError } = await supabase.storage.from("deal-attachments").upload(path, blob, { contentType: "application/pdf" });
      if (uploadError) problem = problem ?? uploadError.message;
      else {
        const { data: row, error: rowError } = await supabase.from("deal_attachments").insert({ deal_id: offer.dealId, file_name: name, storage_path: path, kind: "quote" }).select("id").single();
        if (rowError || !row) problem = problem ?? rowError?.message ?? "";
        else {
          const { error: linkError } = await supabase.rpc("solar_quotation_set_financial_file", { p_id: offer.id, p_attachment_id: row.id });
          if (linkError) problem = problem ?? linkError.message;
        }
      }
    }
    return { technical, financial: { blob, name }, problem };
  }

  return { make, makeTender, fileName };
}
