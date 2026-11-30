import { expect, test, type Page } from '@playwright/test';
import { podrobGranice } from './podrobki';

const sesja = (page: Page) => page.locator('#sesja');
const przycisk = (page: Page, nazwa: string) => sesja(page).getByRole('button', { name: nazwa, exact: true });
const grupa = (page: Page) => sesja(page).locator('.grupa');
const faza = (page: Page) => sesja(page).locator('.faza');

async function otworz(page: Page) {
	await podrobGranice(page, 1);
	await page.goto('');
	await page.getByRole('button', { name: /^12 grup/ }).click();
	await przycisk(page, 'Start').click();
}

async function przeciagnij(page: Page, dx: number, msNaKrok = 0) {
	const pole = (await sesja(page).locator('.scena').boundingBox())!;
	const x = pole.x + pole.width / 2;
	const y = pole.y + pole.height / 2;
	await page.mouse.move(x, y);
	await page.mouse.down();
	for (let krok = 1; krok <= 10; krok++) {
		await page.mouse.move(x + (dx * krok) / 10, y + 4);
		if (msNaKrok) await page.waitForTimeout(msNaKrok);
	}
	await page.mouse.up();
}

test('przeciągnięcie w lewo: następna grupa od podglądu, w prawo: poprzednia', async ({ page }) => {
	await otworz(page);
	await expect(grupa(page)).toHaveText('Wstęp');
	await przeciagnij(page, -220);
	await expect(grupa(page)).toHaveText('Przedramiona');
	await expect(faza(page)).toHaveText('Następne');
	await przeciagnij(page, -220);
	await expect(grupa(page)).toHaveText('Górne ramiona');
	await expect(sesja(page).locator('.pozycja')).toHaveText('Grupa 2 z 12');
	await przeciagnij(page, 220);
	await expect(grupa(page)).toHaveText('Przedramiona');
	await expect(przycisk(page, 'Pauza')).toBeVisible();
	await expect(sesja(page).locator('.tasma')).not.toHaveAttribute('style', /translate/);
});

test('krótkie, wolne przeciągnięcie wraca na miejsce i nie wstrzymuje podglądu', async ({ page }) => {
	await otworz(page);
	await przeciagnij(page, -220);
	await expect(faza(page)).toHaveText('Następne');
	await przeciagnij(page, -40, 30);
	await page.waitForTimeout(400);
	await expect(grupa(page)).toHaveText('Przedramiona');
	await expect(przycisk(page, 'Pauza')).toBeVisible();
	await expect(sesja(page).locator('.tasma')).not.toHaveAttribute('style', /translate/);
});

test('na pierwszej grupie nie ma drogi wstecz, na ostatniej naprzód', async ({ page }) => {
	await otworz(page);
	await expect(przycisk(page, 'Poprzednie ćwiczenie')).toBeHidden();
	await expect(sesja(page).locator('.slajd-sasiad[data-strona="poprzednia"]')).toBeHidden();
	await przeciagnij(page, 220);
	await expect(grupa(page)).toHaveText('Wstęp');
	await expect(faza(page)).toHaveText('Wstęp');
	for (let i = 0; i < 14; i++) await page.keyboard.press('ArrowRight');
	await expect(grupa(page)).toHaveText('Powrót');
	await expect(przycisk(page, 'Następne ćwiczenie')).toBeHidden();
	await page.keyboard.press('ArrowRight');
	await expect(grupa(page)).toHaveText('Powrót');
	await expect(przycisk(page, 'Poprzednie ćwiczenie')).toBeVisible();
	const odjezdza = await page.evaluate(() => {
		document.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowLeft' }));
		return document.querySelector('#sesja .tasma')!.getAnimations().length;
	});
	expect(odjezdza).toBe(1);
	await expect(grupa(page)).toHaveText('Pełny relaks');
});

test('klawisze ← → i przyciski dla czytnika prowadzą po grupach, kropki pokazują miejsce', async ({ page }) => {
	await otworz(page);
	const kropki = sesja(page).locator('.kropki span');
	await expect(kropki).toHaveCount(15);
	await expect(kropki.nth(0)).toHaveClass('biezaca');
	await page.keyboard.press('ArrowRight');
	await page.keyboard.press('ArrowRight');
	await expect(grupa(page)).toHaveText('Górne ramiona');
	await expect(kropki.nth(2)).toHaveClass('biezaca');
	await expect(sesja(page).getByRole('img', { name: 'Ćwiczenie 3 z 15' })).toBeVisible();
	await page.keyboard.press('ArrowLeft');
	await expect(grupa(page)).toHaveText('Przedramiona');
	await przycisk(page, 'Następne ćwiczenie').click();
	await expect(grupa(page)).toHaveText('Górne ramiona');
	await przycisk(page, 'Poprzednie ćwiczenie').click();
	await expect(grupa(page)).toHaveText('Przedramiona');
	await expect(przycisk(page, 'Pomiń')).toHaveCount(0);
});

test('w pauzie przejście zdejmuje pauzę, a przed startem karuzela stoi', async ({ page }) => {
	await podrobGranice(page, 1);
	await page.goto('');
	await page.getByRole('button', { name: /^12 grup/ }).click();
	await page.keyboard.press('ArrowRight');
	await expect(grupa(page)).toHaveText('Wstęp');
	await expect(przycisk(page, 'Następne ćwiczenie')).toBeHidden();
	await przycisk(page, 'Start').click();
	await przycisk(page, 'Pauza').click();
	await page.keyboard.press('ArrowRight');
	await expect(grupa(page)).toHaveText('Przedramiona');
	await expect(przycisk(page, 'Pauza')).toBeVisible();
});

test('z prefers-reduced-motion przejście bez przesuwu taśmy', async ({ page }) => {
	await page.emulateMedia({ reducedMotion: 'reduce' });
	await otworz(page);
	const odRazu = await page.evaluate(() => {
		document.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowRight' }));
		return { animacje: document.querySelector('#sesja .tasma')!.getAnimations().length, grupa: document.querySelector('#sesja .grupa')!.textContent };
	});
	expect(odRazu).toEqual({ animacje: 0, grupa: 'Przedramiona' });
});
