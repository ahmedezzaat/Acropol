// An amount in words, as tenders write it: "ten thousand pounds only", "عشرة آلاف جنيه مصري فقط لا غير".
const arOnes = ["", "واحد", "اثنان", "ثلاثة", "أربعة", "خمسة", "ستة", "سبعة", "ثمانية", "تسعة", "عشرة", "أحد عشر", "اثنا عشر", "ثلاثة عشر", "أربعة عشر", "خمسة عشر", "ستة عشر", "سبعة عشر", "ثمانية عشر", "تسعة عشر"];
const arTens = ["", "", "عشرون", "ثلاثون", "أربعون", "خمسون", "ستون", "سبعون", "ثمانون", "تسعون"];
const arHundreds = ["", "مائة", "مائتان", "ثلاثمائة", "أربعمائة", "خمسمائة", "ستمائة", "سبعمائة", "ثمانمائة", "تسعمائة"];

function arBelowThousand(n: number): string {
  const parts: string[] = [];
  const h = Math.floor(n / 100);
  const r = n % 100;
  if (h) parts.push(arHundreds[h]!);
  if (r) {
    if (r < 20) parts.push(arOnes[r]!);
    else {
      const o = r % 10;
      parts.push(o ? `${arOnes[o]} و${arTens[Math.floor(r / 10)]}` : arTens[Math.floor(r / 10)]!);
    }
  }
  return parts.join(" و");
}

// the scale word that follows a count: ألف / ألفان / آلاف / ألفًا
function arScale(count: number, one: string, two: string, few: string, many: string): string {
  const last = count % 100;
  if (count === 1) return one;
  if (count === 2) return two;
  if (last >= 3 && last <= 10) return `${arBelowThousand(count)} ${few}`;
  if (last >= 11) return `${arBelowThousand(count)} ${many}`;
  return `${arBelowThousand(count)} ${one}`;
}

export function arabicWords(n: number): string {
  n = Math.floor(Math.abs(n));
  if (n === 0) return "صفر";
  const parts: string[] = [];
  const billions = Math.floor(n / 1e9);
  const millions = Math.floor((n % 1e9) / 1e6);
  const thousands = Math.floor((n % 1e6) / 1e3);
  const rest = n % 1000;
  if (billions) parts.push(arScale(billions, "مليار", "ملياران", "مليارات", "مليارًا"));
  if (millions) parts.push(arScale(millions, "مليون", "مليونان", "ملايين", "مليونًا"));
  if (thousands) parts.push(arScale(thousands, "ألف", "ألفان", "آلاف", "ألفًا"));
  if (rest) parts.push(arBelowThousand(rest));
  return parts.join(" و");
}

const enOnes = ["", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen", "seventeen", "eighteen", "nineteen"];
const enTens = ["", "", "twenty", "thirty", "forty", "fifty", "sixty", "seventy", "eighty", "ninety"];

function enBelowThousand(n: number): string {
  const parts: string[] = [];
  if (n >= 100) parts.push(`${enOnes[Math.floor(n / 100)]} hundred`);
  const r = n % 100;
  if (r) parts.push(r < 20 ? enOnes[r]! : `${enTens[Math.floor(r / 10)]}${r % 10 ? `-${enOnes[r % 10]}` : ""}`);
  return parts.join(" and ");
}

export function englishWords(n: number): string {
  n = Math.floor(Math.abs(n));
  if (n === 0) return "zero";
  const scales: [number, string][] = [[1e9, "billion"], [1e6, "million"], [1e3, "thousand"]];
  const parts: string[] = [];
  let rest = n;
  for (const [size, name] of scales) {
    const c = Math.floor(rest / size);
    if (c) parts.push(`${enBelowThousand(c)} ${name}`);
    rest %= size;
  }
  if (rest) parts.push(enBelowThousand(rest));
  return parts.join(" ");
}

export function amountInWords(n: number, lang: "en" | "ar"): string {
  const v = Math.round(n);
  if (lang === "en") return `${englishWords(v)} Egyptian pounds only`.replace(/^./, (c) => c.toUpperCase());
  const last = v % 100;
  const unit = last >= 3 && last <= 10 ? "جنيهات مصرية" : last >= 11 ? "جنيهًا مصريًا" : "جنيه مصري";
  return `${arabicWords(v)} ${unit} فقط لا غير`;
}
