// The offer on screen, saved as a real A4 PDF file: each page is drawn as the browser shows it (so Arabic names come
// out right) and placed on its own sheet. The libraries are loaded only when a PDF is actually made.
export async function solarPdf(root: HTMLElement): Promise<Blob> {
  const [{ default: html2canvas }, { jsPDF }] = await Promise.all([import("html2canvas-pro"), import("jspdf")]);
  await document.fonts?.ready;
  await Promise.all([...root.querySelectorAll("img")].map((img) => img.decode().catch(() => undefined)));
  const pages = [...root.querySelectorAll<HTMLElement>(".sq-page")];
  const pdf = new jsPDF({ unit: "mm", format: "a4", compress: true });
  for (const [i, page] of pages.entries()) {
    const canvas = await html2canvas(page, { scale: 2, backgroundColor: "#ffffff", logging: false });
    if (i) pdf.addPage();
    pdf.addImage(canvas.toDataURL("image/jpeg", 0.92), "JPEG", 0, 0, 210, 297);
  }
  return pdf.output("blob");
}

export function saveBlob(blob: Blob, name: string) {
  const url = URL.createObjectURL(blob);
  const a = document.createElement("a");
  a.href = url;
  a.download = name;
  a.click();
  setTimeout(() => URL.revokeObjectURL(url), 30_000);
}
