import { expect, test, type Page } from '@playwright/test';
import { podrobGranice, ustawWidocznosc } from './podrobki';

const zrzuty = process.env.MINUTNIK_ZRZUTY_WYGLADU;
const opoznijSkryptApki = (page: Page) =>
	page.route('**/assets/*.js', async (trasa) => {
		await new Promise((r) => setTimeout(r, 2500));
		await trasa.continue();
	});
const sesja = (page: Page) => page.locator('#sesja');
const przycisk = (page: Page, nazwa: string) => sesja(page).getByRole('button', { name: nazwa, exact: true });
const wyborWygladu = (page: Page) => page.getByRole('group', { name: 'Wygląd' });
const kolorTekstu = (page: Page) => page.evaluate(() => getComputedStyle(document.body).color);

test('Wygląd: Noc domyślnie, Świt zapamiętany po ponownym wejściu, powrót do Nocy', async ({ page }) => {
	await page.goto('');
	await expect(wyborWygladu(page).getByRole('button', { name: 'Noc' })).toHaveAttribute('aria-pressed', 'true');
	await expect(page.locator('html')).toHaveAttribute('data-paleta', 'noc');
	expect(await kolorTekstu(page)).toBe('rgb(255, 255, 255)');

	await wyborWygladu(page).getByRole('button', { name: 'Świt' }).click();
	await expect(page.locator('html')).toHaveAttribute('data-paleta', 'swit');
	expect(await kolorTekstu(page)).toBe('rgb(43, 35, 80)');
	await expect(page.locator('meta[name="theme-color"]')).toHaveAttribute('content', '#ffd9c4');

	await page.reload();
	await expect(wyborWygladu(page).getByRole('button', { name: 'Świt' })).toHaveAttribute('aria-pressed', 'true');
	await expect(wyborWygladu(page).getByRole('button', { name: 'Noc' })).toHaveAttribute('aria-pressed', 'false');
	await expect(page.locator('html')).toHaveAttribute('data-paleta', 'swit');

	await wyborWygladu(page).getByRole('button', { name: 'Noc' }).click();
	await page.reload();
	await expect(page.locator('html')).toHaveAttribute('data-paleta', 'noc');
});

test('Świt jest od pierwszej klatki, zanim ruszy skrypt apki', async ({ page }) => {
	await page.addInitScript(() => localStorage.setItem('minutnik.wyglad', 'swit'));
	await opoznijSkryptApki(page);
	await page.goto('', { waitUntil: 'commit' });
	await expect(page.locator('.ladowanie')).toBeVisible();
	await expect(page.locator('html')).toHaveAttribute('data-paleta', 'swit');
	await page.waitForTimeout(900);
	if (zrzuty) await page.screenshot({ path: `${zrzuty}/pwa-swit-ladowanie.png` });
	await expect(page.locator('.ladowanie')).toHaveCount(0);
});

test('ładowanie: gwiazdozbiór do pierwszego renderu, potem znika', async ({ page }) => {
	await opoznijSkryptApki(page);
	await page.goto('', { waitUntil: 'commit' });
	await expect(page.locator('.ladowanie .konstelacja')).toBeVisible();
	await page.waitForTimeout(900);
	if (zrzuty) await page.screenshot({ path: `${zrzuty}/pwa-noc-ladowanie.png` });
	await expect(page.locator('.ladowanie')).toHaveCount(0);
	await expect(page.getByRole('heading', { name: 'Minutnik' })).toBeVisible();
});

for (const paleta of ['noc', 'swit'] as const) {
	test(`${paleta}: kolor pola idzie za etapem oddechu, wstrzymanie z obrysem i świecącą ćwiartką`, async ({ page }) => {
		await podrobGranice(page, 2);
		await page.addInitScript((p) => localStorage.setItem('minutnik.wyglad', p), paleta);
		await page.goto('');
		await expect(page.locator('.ladowanie')).toHaveCount(0);
		if (zrzuty) await page.screenshot({ path: `${zrzuty}/pwa-${paleta}-start.png` });
		await page.getByRole('button', { name: /^12 grup/ }).click();
		await przycisk(page, 'Start').click();
		await page.keyboard.press('ArrowRight');
		await expect(sesja(page).locator('.faza')).toHaveText('Napinanie', { timeout: 10_000 });
		await expect(sesja(page)).toHaveAttribute('data-kolor', 'napinanie');
		const kolorEtapu = () => sesja(page).locator('.oddech-etap').evaluate((e) => getComputedStyle(e).color);
		const kolory: string[] = [];
		const etapy = [
			{ napis: 'Napinanie', kolor: 'napinanie', obrys: 'false', cwiartka: '' },
			{ napis: 'Wdech', kolor: 'wdech', obrys: 'false', cwiartka: '0' },
			{ napis: 'Trzymaj', kolor: 'trzymaj', obrys: 'true', cwiartka: '1' },
			{ napis: 'Wydech', kolor: 'wydech', obrys: 'false', cwiartka: '2' }
		];
		for (const etap of etapy) {
			await expect(sesja(page)).toHaveAttribute('data-kolor', etap.kolor, { timeout: 10_000 });
			await przycisk(page, 'Pauza').click();
			if (etap.kolor !== 'napinanie') await expect(sesja(page).locator('.oddech-etap')).toHaveText(etap.napis);
			await expect(sesja(page)).toHaveAttribute('data-obrys', etap.obrys);
			await expect(sesja(page)).toHaveAttribute('data-cwiartka', etap.cwiartka);
			await page.waitForTimeout(1300);
			if (etap.kolor !== 'napinanie') kolory.push(await kolorEtapu());
			if (zrzuty) await page.screenshot({ path: `${zrzuty}/pwa-${paleta}-${etap.kolor}.png` });
			await przycisk(page, 'Wznów').click();
		}
		expect(new Set(kolory).size).toBe(3);
		const obrys = await sesja(page).locator('.obrys-trzymania').evaluate((e) => getComputedStyle(e).opacity);
		expect(obrys).toBe('0');
	});
}

test('prefers-reduced-motion: gwiazdy stoją, widoczne', async ({ page }) => {
	await page.emulateMedia({ reducedMotion: 'reduce' });
	await page.goto('');
	const gwiazda = page.locator('.migotanie span').first();
	expect(await gwiazda.evaluate((e) => [getComputedStyle(e).animationName, getComputedStyle(e).opacity])).toEqual(['none', '0.6']);
	await page.emulateMedia({ reducedMotion: 'no-preference' });
	expect(await gwiazda.evaluate((e) => getComputedStyle(e).animationName)).toBe('migotanie');
});

test('ukryta karta usypia niebo, po powrocie gwiazdy migoczą dalej', async ({ page }) => {
	await podrobGranice(page, 1);
	await page.goto('');
	const stanAnimacji = () => page.locator('.migotanie span').first().evaluate((e) => getComputedStyle(e).animationPlayState);
	expect(await stanAnimacji()).toBe('running');
	await ustawWidocznosc(page, false);
	expect(await stanAnimacji()).toBe('paused');
	await ustawWidocznosc(page, true);
	expect(await stanAnimacji()).toBe('running');
});
