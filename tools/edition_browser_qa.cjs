// Requires the same synthetic fixtures and web release as story_expression_browser_qa.
const { launch, open } = require("./story_expression_browser_qa.cjs");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const out = "build/story-expression-qa";
async function main() {
  const browser = await launch();
  try {
    const { page, button, capture, errors, requests } = await open(browser, {
      width: 390, height: 844, caseName: "edition", shelfOnly: true,
    });
    page.setDefaultTimeout(6500);
    const tap = async (label) => {
      const role = button(label);
      const target = role.or(page.getByRole("tab", { name: label, exact: true }));
      await target.first().click();
      await page.waitForTimeout(480);
    };
    try {
      await capture("shelf");
      await tap("人物与收藏");
      await capture("people");
      await tap("票根");
      await tap("为当前故事收官");
      await capture("ending");
      for (const [name, value] of [["结局名称","灯火不熄"],["寄语","留给下一场重逢。"]]) {
        await page.getByRole("textbox", { name }).click();
        await page.waitForTimeout(280);
        await page.keyboard.insertText(value);
        await page.waitForTimeout(280);
      }
      const chooser = page.waitForEvent("filechooser");
      await tap("选取封面");
      await (await chooser).setFiles("assets/edition/sakura-2.webp");
      await tap("使用图片");
      await tap("确认收官");
      await capture("poster");
      assert.match(await page.locator("body").ariaSnapshot(), /留给下一场重逢/);
      const [download] = await Promise.all([page.waitForEvent("download"), tap("保存图片")]);
      const file = out + "/ticket.png";
      await download.saveAs(file);
      assert.ok(fs.statSync(file).size > 30000);
      await tap("关闭");
      await capture("tickets");
      await page.reload();
      await page.locator("flt-semantics-placeholder").evaluate(el => el.click());
      await button("打开未完剧场").click();
      await button("继续阅读").waitFor();
      await page.waitForTimeout(950);
      await tap("人物与收藏");
      await tap("票根");
      assert.match(await page.locator("body").ariaSnapshot(), /灯火不熄/);
      await capture("restored");
      assert.deepEqual(errors, []);
      assert.equal(requests.length, 0);
      console.log("PASS: shelf, local image, ticket PNG, reload, no model calls");
    } catch (e) {
      await capture("failure");
      console.log((await page.locator("body").ariaSnapshot()).slice(-750), errors);
      throw e;
    }
  } finally {
    await browser.close();
  }
}
main().catch(e => { console.error(e); process.exitCode = 1; });
