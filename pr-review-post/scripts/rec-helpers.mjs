// Helpers for recording a UI change as a short video with the change emphasised.
// Use with Playwright: const context = await browser.newContext({ viewport, recordVideo: { dir, size: viewport } })
// Then: await caption(page, "Now: 3 clicks"); await act(page, page.getByRole("button", { name: "Save" }), (l) => l.click())

/** A caption bar at the top of the page (or above the open dialog) naming the step. */
export async function caption(page, text) {
	await page.evaluate((t) => {
		let el = document.getElementById("rec-caption")
		if (!el) {
			el = document.createElement("div")
			el.id = "rec-caption"
			el.style.cssText =
				"position:fixed;top:8px;left:50%;transform:translateX(-50%);z-index:99999;background:#111827;color:#fff;font:600 17px system-ui;padding:6px 14px;border-radius:8px;white-space:nowrap;pointer-events:none"
			document.body.appendChild(el)
		}
		el.textContent = t
		const d = document.querySelector('[role="dialog"]')
		el.style.top = `${d ? Math.max(8, d.getBoundingClientRect().top - 46) : 8}px`
	}, text)
}

/** A visible cursor: Playwright videos don't record the real one. Call once after page load. */
export async function cursor(page) {
	await page.addStyleTag({
		content:
			"#rec-cursor{position:fixed;z-index:99999;width:14px;height:14px;margin:-7px 0 0 -7px;border-radius:50%;background:#111827;border:2px solid #fff;box-shadow:0 0 0 1px #111827;pointer-events:none;transition:transform .15s}#rec-cursor.down{transform:scale(1.8)}",
	})
	await page.evaluate(() => {
		const c = document.createElement("div")
		c.id = "rec-cursor"
		document.body.appendChild(c)
		addEventListener("mousemove", (e) => { c.style.left = `${e.clientX}px`; c.style.top = `${e.clientY}px` }, true)
		addEventListener("mousedown", () => c.classList.add("down"), true)
		addEventListener("mouseup", () => c.classList.remove("down"), true)
	})
}

/** Outline the element, pause so the eye finds it, run the action, pause, remove the outline. */
export async function act(page, locator, fn, { before = 500, after = 900 } = {}) {
	await locator.scrollIntoViewIfNeeded()
	await locator.evaluate((el) => { el.style.outline = "3px solid #f59e0b"; el.style.outlineOffset = "2px" })
	await page.waitForTimeout(before)
	await fn(locator)
	await page.waitForTimeout(after)
	// A submit that closes its form removes the element: don't wait the default timeout for it.
	await locator.evaluate((el) => { el.style.outline = ""; el.style.outlineOffset = "" }, null, { timeout: 300 }).catch(() => {})
}
