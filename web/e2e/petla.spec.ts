import { expect, test, type Page } from '@playwright/test';
import { podrobGranice } from './podrobki';

const przycisk = (page: Page, nazwa: string) => page.locator('#sesja').getByRole('button', { name: nazwa, exact: true });

const zapisyWCzasie = (page: Page, ms: number) =>
	page.evaluate(
		(ms) =>
			new Promise<number>((gotowe) => {
				let zapisy = 0;
				const obserwator = new MutationObserver((zmiany) => void (zapisy += zmiany.length));
				obserwator.observe(document.querySelector('#sesja')!, { subtree: true, childList: true, attributes: true, characterData: true });
				setTimeout(() => {
					obserwator.disconnect();
					gotowe(zapisy);
				}, ms);
			}),
		ms
	);

async function otworz(page: Page, tempo: number) {
	await podrobGranice(page, tempo);
	await page.goto('');
	await page.getByRole('button', { name: /^12 grup/ }).click();
	await expect(przycisk(page, 'Start')).toBeVisible();
}

test('pętla nie pisze do DOM przed startem i w pauzie', async ({ page }) => {
	await otworz(page, 1);
	expect(await zapisyWCzasie(page, 500)).toBe(0);
	await przycisk(page, 'Start').click();
	await przycisk(page, 'Pauza').click();
	await page.waitForTimeout(100);
	expect(await zapisyWCzasie(page, 500)).toBe(0);
});

test('w trakcie sesji pętla pisze do DOM rzadziej niż co klatkę', async ({ page }) => {
	await otworz(page, 1);
	await przycisk(page, 'Start').click();
	expect(await zapisyWCzasie(page, 1000)).toBeLessThan(80);
});

test('ekran końca stoi bez zapisów', async ({ page }) => {
	await otworz(page, 3000);
	await przycisk(page, 'Start').click();
	await expect(page.locator('#sesja .cyfry')).toHaveText('Koniec');
	await page.waitForTimeout(100);
	expect(await zapisyWCzasie(page, 500)).toBe(0);
});
