import { expect, test, type Page } from '@playwright/test';
import { podrobGranice } from './podrobki';

const ekrany = [
	{ width: 375, height: 667 },
	{ width: 393, height: 852 }
];

const bezPrzewijania = (page: Page) =>
	page.evaluate(() => {
		const ekran = document.querySelector('.ekran:not([hidden])')!;
		return { wysokosc: Math.max(document.scrollingElement!.scrollHeight, ekran.scrollHeight), okno: window.innerHeight };
	});

const pole = (page: Page, selektor: string) =>
	page.locator(selektor).evaluate((e) => {
		const r = e.getBoundingClientRect();
		return { gora: r.top, dol: r.bottom, lewo: r.left, prawo: r.right };
	});

type Pole = Awaited<ReturnType<typeof pole>>;
const nachodza = (a: Pole, b: Pole) => a.gora < b.dol && b.gora < a.dol && a.lewo < b.prawo && b.lewo < a.prawo;

for (const rozmiar of ekrany) {
	test(`${rozmiar.width}×${rozmiar.height}: ekran startowy i sesja mieszczą się bez przewijania`, async ({ page }) => {
		await page.setViewportSize(rozmiar);
		await podrobGranice(page, 1);
		await page.goto('');
		let wymiary = await bezPrzewijania(page);
		expect(wymiary.wysokosc).toBeLessThanOrEqual(wymiary.okno);
		await page.getByRole('button', { name: /^12 grup/ }).click();
		const sesja = page.locator('#sesja');
		await expect(sesja.locator('.opis dt').first()).toHaveText('Jak');
		const kroki = [() => sesja.getByRole('button', { name: 'Start', exact: true }).click(), () => page.keyboard.press('ArrowRight'), () => page.keyboard.press('ArrowRight')];
		for (const [krok, zrob] of kroki.entries()) {
			await zrob();
			await expect(sesja.locator('.tasma')).not.toHaveAttribute('style', /translate/);
			wymiary = await bezPrzewijania(page);
			expect(wymiary.wysokosc).toBeLessThanOrEqual(wymiary.okno);
			const dol = await sesja.locator('.sterowanie').boundingBox();
			expect(dol!.y + dol!.height).toBeLessThanOrEqual(rozmiar.height);
			const pierscien = await sesja.locator('.pierscien').boundingBox();
			expect(pierscien!.height).toBeGreaterThan(100);
			const zrzuty = process.env.MINUTNIK_ZRZUTY;
			if (zrzuty && rozmiar.width === 393 && krok < 2) {
				const nazwa = (await sesja.getAttribute('data-oddech')) === 'true' ? 'rozluznienie' : 'napinanie';
				await page.waitForTimeout(700);
				await page.screenshot({ path: `${zrzuty}/minutnik-porownanie-${nazwa}-pwa.png` });
			}
		}
	});
}

test('393×852: zrzut ekranu startowego', async ({ page }) => {
	await page.setViewportSize(ekrany[1]);
	await page.goto('');
	await expect(page.getByRole('list', { name: 'Zestawy' }).getByRole('button')).toHaveCount(1);
	await page.screenshot({ path: process.env.MINUTNIK_ZRZUT ?? 'test-results/minutnik-start.png' });
});

test('320×568 i tekst 200%: lista przewija się, instrukcje widać, przyciski nie zasłaniają pierścienia', async ({ page }) => {
	await page.setViewportSize({ width: 320, height: 568 });
	await podrobGranice(page, 1);
	await page.goto('');
	await page.addStyleTag({ content: 'html { font-size: 200%; }' });
	const zrzuty = process.env.MINUTNIK_ZRZUTY_DUZEGO_TEKSTU;
	const lista = page.locator('#lista-ekran');
	await expect(page.locator('.ladowanie')).toHaveCount(0);
	if (zrzuty) await page.screenshot({ path: `${zrzuty}/duzy-tekst-lista.png` });
	const wersja = lista.locator('.start-stopka p').last();
	await wersja.scrollIntoViewIfNeeded();
	await expect(wersja).toBeInViewport();
	expect(await lista.evaluate((e) => e.scrollWidth <= e.clientWidth)).toBe(true);
	if (zrzuty) await page.screenshot({ path: `${zrzuty}/duzy-tekst-lista-dol.png` });

	await page.getByRole('button', { name: /^12 grup/ }).click();
	const sesja = page.locator('#sesja');
	const kroki = [() => sesja.getByRole('button', { name: 'Start', exact: true }).click(), () => page.keyboard.press('ArrowRight')];
	for (const [krok, zrob] of kroki.entries()) {
		await zrob();
		await expect(sesja.getByRole('button', { name: 'Pauza', exact: true })).toBeVisible();
		await expect(sesja.locator('.tasma')).not.toHaveAttribute('style', /translate/);
		const opis = await sesja.locator('.opis').evaluate((e) => ({ widac: e.clientHeight, tresc: e.scrollHeight }));
		expect(opis.widac).toBeGreaterThan(0);
		expect(opis.widac).toBeGreaterThanOrEqual(opis.tresc);
		const pierscien = await pole(page, '#sesja .pierscien');
		const wiersz = await pole(page, '#sesja .wiersz');
		const przyciski = await pole(page, '#sesja .sterowanie');
		expect(nachodza(przyciski, pierscien)).toBe(false);
		expect(nachodza(przyciski, wiersz)).toBe(false);
		await sesja.evaluate((e) => e.scrollTo(0, 0));
		await expect(sesja.locator('.pierscien')).toBeInViewport({ ratio: 0.5 });
		if (zrzuty) await page.screenshot({ path: `${zrzuty}/duzy-tekst-sesja-${krok}.png` });
		const koniecOpisu = sesja.locator('.opis dd').last();
		await koniecOpisu.evaluate((e) => e.scrollIntoView({ block: 'end' }));
		await expect(koniecOpisu).toBeInViewport();
		if (zrzuty) await page.screenshot({ path: `${zrzuty}/duzy-tekst-sesja-${krok}-dol.png` });
	}
});
