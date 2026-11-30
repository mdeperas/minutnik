import { describe, expect, it } from 'vitest';
import styl from './styl.css?raw';

type Rgb = [number, number, number];

const blok = (selektor: string) => {
	const poczatek = styl.indexOf(`${selektor} {`);
	expect(poczatek).toBeGreaterThanOrEqual(0);
	return styl.slice(poczatek, styl.indexOf('}', poczatek));
};

const zmienne = (selektor: string) =>
	Object.fromEntries([...blok(selektor).matchAll(/--([\w-]+):\s*([^;]+);/g)].map(([, nazwa, wartosc]) => [nazwa, wartosc.trim()]));

const hex = (wartosc: string): Rgb => {
	expect(wartosc).toMatch(/^#[0-9a-f]{6}$/);
	return [1, 3, 5].map((i) => parseInt(wartosc.slice(i, i + 2), 16)) as Rgb;
};

const nalozone = (wartosc: string, tlo: Rgb): Rgb => {
	const m = wartosc.match(/^rgb\((\d+) (\d+) (\d+) \/ ([\d.]+)\)$/);
	expect(m).not.toBeNull();
	const alfa = Number(m![4]);
	return tlo.map((t, i) => Math.round(Number(m![i + 1]) * alfa + t * (1 - alfa))) as Rgb;
};

const jasnosc = (kolor: Rgb) => {
	const [r, g, b] = kolor.map((v) => {
		const s = v / 255;
		return s <= 0.03928 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4;
	});
	return 0.2126 * r + 0.7152 * g + 0.0722 * b;
};

const kontrast = (a: Rgb, b: Rgb) => {
	const [jasniejszy, ciemniejszy] = [jasnosc(a), jasnosc(b)].sort((x, y) => y - x);
	return (jasniejszy + 0.05) / (ciemniejszy + 0.05);
};

const palety = { noc: ':root', swit: ":root[data-paleta='swit']" };
const napisy = ['tekst', 'tekst-drugi', 'wdech-napis', 'trzymaj-napis', 'wydech-napis', 'napinanie-napis'];
const wypelnienia = ['wdech', 'trzymaj', 'wydech', 'napinanie'];

describe.each(Object.entries(palety))('kontrast palety %s (WCAG AA)', (_, selektor) => {
	const z = { ...zmienne(':root'), ...zmienne(selektor) };
	const niebo = ['niebo-gora', 'niebo-srodek', 'niebo-dol'].map((n) => hex(z[n]));
	const tla = [...niebo, ...niebo.map((t) => nalozone(z.karta, t))];

	it.each(napisy)('%s ≥ 4,5:1 na niebie i na kartach', (napis) => {
		for (const tlo of tla) expect(kontrast(hex(z[napis]), tlo)).toBeGreaterThanOrEqual(4.5);
	});

	it.each(wypelnienia)('napis na wypełnieniu %s ≥ 4,5:1', (wypelnienie) => {
		expect(kontrast(hex(z['na-kolorze']), hex(z[wypelnienie]))).toBeGreaterThanOrEqual(4.5);
	});

	it.each(wypelnienia)('cyfry na najmocniejszym środku pola %s ≥ 4,5:1', (wypelnienie) => {
		const alfa = Number(z['pole-mocy']);
		for (const tlo of niebo) {
			const pole = hex(z[wypelnienie]).map((k, i) => Math.round(k * alfa + tlo[i] * (1 - alfa))) as Rgb;
			expect(kontrast(hex(z.tekst), pole)).toBeGreaterThanOrEqual(4.5);
		}
	});

	it('przycisk główny ≥ 4,5:1', () => {
		expect(kontrast(hex(z['przycisk-napis']), hex(z.przycisk))).toBeGreaterThanOrEqual(4.5);
	});
});
