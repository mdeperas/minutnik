import { expect, test, type Page } from '@playwright/test';
import { podrobGranice } from './podrobki';

const faza = (page: Page) => page.locator('#sesja .faza');
const grupa = (page: Page) => page.locator('#sesja .grupa');
const przycisk = (page: Page, nazwa: string) => page.locator('#sesja').getByRole('button', { name: nazwa, exact: true });

async function otworz(page: Page, tempo: number) {
	await podrobGranice(page, tempo);
	await page.goto('');
	await page.getByRole('button', { name: /^12 grup/ }).click();
	await expect(przycisk(page, 'Start')).toBeVisible();
}

test('sesja: Start, Pauza, następne ćwiczenie zdejmuje pauzę, Wznów, Przerwij i lista', async ({ page }) => {
	await otworz(page, 1);
	await expect(faza(page)).toHaveText('Wstęp');
	await przycisk(page, 'Start').click();
	await expect(page.locator('#sesja .zajawka')).toHaveText(/^Następne: .+ · 1:00$/);
	await page.keyboard.press('ArrowRight');
	await expect(faza(page)).toHaveText('Następne');
	const pierwszaGrupa = await grupa(page).textContent();
	await przycisk(page, 'Pauza').click();
	const zamrozone = await page.locator('#sesja .cyfry').textContent();
	await page.waitForTimeout(1200);
	await expect(page.locator('#sesja .cyfry')).toHaveText(zamrozone!);
	await expect(przycisk(page, 'Wznów')).toBeVisible();
	await page.keyboard.press('ArrowRight');
	await expect(faza(page)).toHaveText('Następne');
	await expect(grupa(page)).not.toHaveText(pierwszaGrupa!);
	await expect(page.locator('#sesja .pozycja')).toHaveText('Grupa 2 z 12');
	await expect(przycisk(page, 'Pauza')).toBeVisible();
	await przycisk(page, 'Pauza').click();
	await przycisk(page, 'Wznów').click();
	await expect(przycisk(page, 'Pomiń')).toHaveCount(0);
	await przycisk(page, 'Pauza').click();
	await przycisk(page, 'Przerwij').click();
	await przycisk(page, 'Wróć do listy').click();
	await expect(page.getByRole('list', { name: 'Zestawy' })).toBeVisible();
});

test('sesja z przyspieszonym zegarem sama przechodzi do rozluźnienia', async ({ page }) => {
	await otworz(page, 40);
	await przycisk(page, 'Start').click();
	await expect(faza(page)).toHaveText('Rozluźnienie');
	await expect(page.locator('#sesja .pozycja')).toHaveText('Grupa 1 z 12');
});

test('przyspieszony zegar sam dochodzi do końca sesji', async ({ page }) => {
	await otworz(page, 3000);
	await przycisk(page, 'Start').click();
	await expect(page.locator('#sesja .cyfry')).toHaveText('Koniec');
});

test('Wróć przed startem wraca do listy bez pytania', async ({ page }) => {
	await otworz(page, 1);
	await page.getByRole('button', { name: 'Wróć', exact: true }).click();
	await expect(page.getByRole('list', { name: 'Zestawy' })).toBeVisible();
	await expect(page.getByRole('dialog')).toBeHidden();
});

test('w sesji nie ma Wróć: z pauzy Przerwij i Wróć do listy wracają do startu', async ({ page }) => {
	await otworz(page, 1);
	await przycisk(page, 'Start').click();
	await expect(page.getByRole('button', { name: 'Wróć', exact: true })).toBeHidden();
	await przycisk(page, 'Pauza').click();
	await expect(page.getByRole('button', { name: 'Wróć', exact: true })).toBeHidden();
	await przycisk(page, 'Przerwij').click();
	await przycisk(page, 'Wróć do listy').click();
	await expect(page.getByRole('list', { name: 'Zestawy' })).toBeVisible();
	await expect(page.locator('#sesja')).toBeHidden();
});

test('w trakcie nie ma Przerwij, Wznów leży tam, gdzie Pauza, a Przerwij z pauzy kończy bez pytania', async ({ page }) => {
	await otworz(page, 1);
	await przycisk(page, 'Start').click();
	await expect(przycisk(page, 'Przerwij')).toBeHidden();
	const pauza = await przycisk(page, 'Pauza').boundingBox();
	await przycisk(page, 'Pauza').click();
	expect(await przycisk(page, 'Wznów').boundingBox()).toEqual(pauza);
	await przycisk(page, 'Przerwij').click();
	await expect(page.locator('#sesja .cyfry')).toHaveText('Przerwano');
	await expect(przycisk(page, 'Wróć do listy')).toBeVisible();
});

test('zrzut sesji w napinaniu', async ({ page }) => {
	await otworz(page, 1);
	await przycisk(page, 'Start').click();
	await page.waitForTimeout(6000);
	await przycisk(page, 'Pauza').click();
	await page.screenshot({ path: '/tmp/minutnik-wyglad/pwa-sesja.png', fullPage: true });
});

test('z prefers-reduced-motion pierścień nie zmienia skali', async ({ page }) => {
	await page.emulateMedia({ reducedMotion: 'reduce' });
	await otworz(page, 20);
	await przycisk(page, 'Start').click();
	await page.waitForTimeout(150);
	await expect(page.locator('#sesja .pierscien svg')).toHaveCSS('transform', 'none');
	await expect(page.locator('#sesja .pierscien svg')).toHaveAttribute('style', /--skala: 1;/);
});

test('rycina grupy zmienia stan razem z fazą', async ({ page }) => {
	await otworz(page, 8);
	const rycina = page.locator('#sesja .rycina');
	await przycisk(page, 'Start').click();
	await page.keyboard.press('ArrowRight');
	await expect(faza(page)).toHaveText('Napinanie');
	await expect(rycina).toHaveAttribute('data-plik', /-napiecie\.svg$/);
	await expect(rycina.locator('.wyroznienie').first()).toBeVisible();
	const pierwsza = (await rycina.getAttribute('data-plik'))!;
	await expect(faza(page)).toHaveText('Rozluźnienie');
	await expect(rycina).toHaveAttribute('data-plik', pierwsza.replace('-napiecie', '-rozluznienie'));
	await page.keyboard.press('ArrowRight');
	await expect(rycina).toHaveAttribute('data-plik', /-napiecie\.svg$/);
	await expect(rycina).not.toHaveAttribute('data-plik', pierwsza);
});

test('ostatnie 3 sekundy fazy tykają: trzy tiki przed napinaniem i przed rozluźnieniem', async ({ page }) => {
	await otworz(page, 4);
	await przycisk(page, 'Start').click();
	await page.keyboard.press('ArrowRight');
	await expect(faza(page)).toHaveText('Rozluźnienie', { timeout: 10_000 });
	const { sygnaly } = await page.evaluate(() => (window as unknown as { __nagranie: { sygnaly: string[] } }).__nagranie);
	const tiki = Array<string>(3).fill('odliczanie');
	expect(sygnaly.slice(1, 10)).toEqual(['podglad', ...tiki, 'napinanie', ...tiki, 'rozluznienie']);
});

test('podgląd grupy: bez tików przed nim, własny sygnał, tiki do startu grupy', async ({ page }) => {
	await otworz(page, 20);
	await przycisk(page, 'Start').click();
	await page.keyboard.press('ArrowRight');
	await expect(page.locator('#sesja .pozycja')).toHaveText('Grupa 2 z 12', { timeout: 10_000 });
	await expect(faza(page)).toHaveText('Napinanie');
	const { sygnaly } = await page.evaluate(() => (window as unknown as { __nagranie: { sygnaly: string[] } }).__nagranie);
	const tiki = Array<string>(3).fill('odliczanie');
	expect(sygnaly.slice(5, 15)).toEqual(['napinanie', ...tiki, 'rozluznienie', 'podglad', ...tiki, 'napinanie']);
});

test('podgląd grupy: stuknięcie wstrzymuje, po wznowieniu grupa rusza sama', async ({ page }) => {
	await otworz(page, 1);
	await przycisk(page, 'Start').click();
	await page.keyboard.press('ArrowRight');
	await expect(faza(page)).toHaveText('Następne');
	await expect(page.locator('#sesja .pozycja')).toHaveText('Grupa 1 z 12');
	await expect(page.locator('#sesja .zajawka')).toHaveText(/^Ćwiczenie 1:00 · stuknij/);
	await expect(page.locator('#sesja .oddech')).toBeHidden();
	await page.locator('#sesja .opis').click();
	await expect(przycisk(page, 'Wznów')).toBeVisible();
	const zamrozone = await page.locator('#sesja .cyfry').textContent();
	await page.waitForTimeout(1200);
	await expect(page.locator('#sesja .cyfry')).toHaveText(zamrozone!);
	await przycisk(page, 'Wznów').click();
	await expect(faza(page)).toHaveText('Napinanie', { timeout: 8_000 });
	await expect(page.locator('#sesja .zajawka')).toBeHidden();
});

test('pasek fazy od pierwszej klatki pełny: bez animacji napełniania przy wejściu w fazę', async ({ page }) => {
	await otworz(page, 10);
	await przycisk(page, 'Start').click();
	const klatki = await page.evaluate(
		() =>
			new Promise<number[]>((gotowe) => {
				const postep = document.querySelector<SVGCircleElement>('#sesja .postep')!;
				const faza = document.querySelector('#sesja .faza')!;
				const wejscia: number[] = [];
				let poprzednia = faza.textContent;
				const klatka = () => {
					if (faza.textContent !== poprzednia && faza.textContent !== '') wejscia.push(parseFloat(getComputedStyle(postep).strokeDashoffset));
					poprzednia = faza.textContent;
					if (wejscia.length < 2) requestAnimationFrame(klatka);
					else gotowe(wejscia);
				};
				document.dispatchEvent(new KeyboardEvent('keydown', { key: 'ArrowRight' }));
				requestAnimationFrame(klatka);
			})
	);
	for (const ubylo of klatki) expect(ubylo).toBeLessThan(0.15);
});
