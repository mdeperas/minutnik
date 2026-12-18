import { expect, test } from '@playwright/test';

test('strona pokazuje Minutnik, duży zestaw i wersję z datą wydania', async ({ page }) => {
	await page.goto('');
	await expect(page.getByRole('heading', { name: 'Minutnik' })).toBeVisible();
	const zestawy = page.getByRole('list', { name: 'Zestawy' }).getByRole('button');
	await expect(zestawy).toHaveCount(1);
	await expect(zestawy.nth(0)).toHaveAccessibleName(/^12 grup, \d+ min$/);
	for (const zestaw of await zestawy.all()) {
		const ramka = (await zestaw.boundingBox())!;
		expect(ramka.height).toBeGreaterThanOrEqual(44);
		expect(ramka.width).toBeGreaterThanOrEqual(44);
	}
	await expect(page.locator('.wersja')).toHaveText(/^Wersja \S+ · (\d\d\.\d\d\.\d{4} \d\d:\d\d|dev)$/);
});

test('start kasuje starą historię sesji, a ustawienia zostają', async ({ page }) => {
	await page.addInitScript(() => {
		if (sessionStorage.getItem('zasiane')) return;
		localStorage.setItem('minutnik.historia', '[{"setName":"PRM"}]');
		localStorage.setItem('minutnik.wyglad', 'swit');
		sessionStorage.setItem('zasiane', '1');
	});
	await page.goto('');
	await expect(page.getByRole('heading', { name: 'Minutnik' })).toBeVisible();
	expect(await page.evaluate(() => localStorage.getItem('minutnik.historia'))).toBeNull();
	expect(await page.evaluate(() => localStorage.getItem('minutnik.wyglad'))).toBe('swit');
});
