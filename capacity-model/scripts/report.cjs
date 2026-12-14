// Check a report page and optionally print it to PDF.
//   node report.cjs page.html                      page errors, sideways scroll at 390 px, cut equations
//   node report.cjs page.html out.pdf "Footer"     same checks, then an A4 PDF with "Footer · n/N"
// Needs Playwright: run where node_modules has @playwright/test, or set PW=/path/to/@playwright/test.
const { chromium } = require(process.env.PW || "@playwright/test");
const path = require("path");
const [page, pdf, footer = ""] = process.argv.slice(2);
const url = "file://" + path.resolve(page);
(async () => {
  const b = await chromium.launch(); let bad = 0;
  const m = await b.newPage({ viewport: { width: 390, height: 800 } });
  m.on("pageerror", (e) => { bad++; console.log("page error:", e.message); });
  await m.goto(url, { waitUntil: "networkidle" }); await m.waitForTimeout(1000);
  const side = await m.evaluate(() => document.documentElement.scrollWidth - innerWidth);
  console.log("sideways scroll at 390 px:", side); if (side > 0) bad++;
  const p = await b.newPage({ viewport: { width: 720, height: 1000 } });
  await p.emulateMedia({ media: "print", colorScheme: "light" });
  await p.goto(url, { waitUntil: "networkidle" }); await p.evaluate(() => document.fonts.ready); await p.waitForTimeout(1500);
  const cut = await p.evaluate(() => [...document.querySelectorAll(".eq .tex, [data-tex]")].filter((e) => e.scrollWidth > e.clientWidth + 1).length);
  console.log("equations cut in print:", cut); if (cut) bad++;
  if (pdf) await p.pdf({ path: pdf, format: "A4", printBackground: true, preferCSSPageSize: true, displayHeaderFooter: true, headerTemplate: "<span></span>",
    footerTemplate: `<div style="font-size:8px;width:100%;text-align:center;color:#666">${footer} · <span class="pageNumber"></span>/<span class="totalPages"></span></div>` });
  await b.close(); process.exit(bad ? 1 : 0);
})();
