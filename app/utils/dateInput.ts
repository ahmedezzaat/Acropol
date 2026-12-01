// What is typed in a date box (DD/MM/YY) <-> the value kept ("YYYY-MM-DD").
const pad2 = (n: number) => String(n).padStart(2, "0");
const arabicDigits = (s: string) => s.replace(/[٠-٩]/g, (d) => String(d.charCodeAt(0) - 0x0660)).replace(/[۰-۹]/g, (d) => String(d.charCodeAt(0) - 0x06f0));

// "5/3/26", "05/03/2026", "050326", "05-03-26" -> "2026-03-05"; null when it is not a real date
export function parseTypedDate(text: string): string | null {
  const s = arabicDigits(text).trim();
  const m = /^(\d{1,2})\s*[/\-. ]\s*(\d{1,2})\s*[/\-. ]\s*(\d{2}|\d{4})$/.exec(s) ?? /^(\d{2})(\d{2})(\d{2}|\d{4})$/.exec(s);
  if (!m) return null;
  const day = Number(m[1]);
  const month = Number(m[2]);
  const year = m[3]!.length === 2 ? 2000 + Number(m[3]) : Number(m[3]);
  if (year < 1900 || year > 2200 || month < 1 || month > 12 || day < 1) return null;
  if (day > new Date(Date.UTC(year, month, 0)).getUTCDate()) return null;
  return `${year}-${pad2(month)}-${pad2(day)}`;
}

// the slash is added by itself after the day and after the month while typing
export function addSlashes(text: string, before: string): string {
  const s = arabicDigits(text);
  if (s.length > before.length && (/^\d{2}$/.test(s) || /^\d{1,2}\/\d{2}$/.test(s))) return `${s}/`;
  return s;
}
