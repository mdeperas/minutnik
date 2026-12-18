import { describe, expect, it } from 'vitest';
import { pamiecStylu, ustawAtrybut, ustawDane, ustawTekst, ustawUkryty, zaokraglij } from './zapisDom';

function licznikZapisow() {
	const zapisy: string[] = [];
	let tekst: string | null = '';
	let ukryty = false;
	const atrybuty = new Map<string, string>();
	const dane: Record<string, string | undefined> = {};
	const el = {
		get textContent() {
			return tekst;
		},
		set textContent(w: string | null) {
			zapisy.push(`tekst ${w}`);
			tekst = w;
		},
		get hidden() {
			return ukryty;
		},
		set hidden(w: boolean) {
			zapisy.push(`hidden ${w}`);
			ukryty = w;
		},
		getAttribute: (n: string) => atrybuty.get(n) ?? null,
		setAttribute: (n: string, w: string) => (zapisy.push(`atrybut ${n}=${w}`), atrybuty.set(n, w)),
		removeAttribute: (n: string) => (zapisy.push(`bez ${n}`), atrybuty.delete(n)),
		dataset: new Proxy(dane, {
			set: (cel, klucz, w) => (zapisy.push(`dane ${String(klucz)}=${w}`), Reflect.set(cel, klucz, w))
		}),
		style: {
			setProperty: (n: string, w: string) => void zapisy.push(`styl ${n}=${w}`),
			removeProperty: (n: string) => (zapisy.push(`bez stylu ${n}`), '')
		}
	};
	return { el, zapisy };
}

function rysujKlatke(el: ReturnType<typeof licznikZapisow>['el'], styl: ReturnType<typeof pamiecStylu>, zostaloMs: number) {
	ustawTekst(el, String(Math.ceil(zostaloMs / 1000)));
	ustawAtrybut(el, 'aria-label', `Zostało ${Math.ceil(zostaloMs / 1000)}`);
	ustawUkryty(el, false);
	ustawDane(el, 'stan', 'pauza');
	styl(el, 'stroke-dashoffset', zaokraglij(1 - zostaloMs / 10_000));
	styl(el, '--skala', zaokraglij(0.8 + (0.2 * zostaloMs) / 10_000));
}

describe('zapis DOM', () => {
	it('klatka bez zmiany wartości nie pisze nic', () => {
		const { el, zapisy } = licznikZapisow();
		const styl = pamiecStylu();
		rysujKlatke(el, styl, 4_200);
		const poPierwszej = zapisy.length;
		expect(poPierwszej).toBeGreaterThan(0);
		for (let i = 0; i < 60; i++) rysujKlatke(el, styl, 4_200);
		expect(zapisy.length).toBe(poPierwszej);
	});

	it('pisze tylko to, co się zmieniło', () => {
		const { el, zapisy } = licznikZapisow();
		const styl = pamiecStylu();
		rysujKlatke(el, styl, 4_200);
		zapisy.length = 0;
		rysujKlatke(el, styl, 4_100);
		expect(zapisy).toEqual(['styl stroke-dashoffset=0.59', 'styl --skala=0.882']);
	});

	it('usunięcie atrybutu i stylu raz, potem nic', () => {
		const { el, zapisy } = licznikZapisow();
		const styl = pamiecStylu();
		ustawAtrybut(el, 'aria-label', 'x');
		styl(el, '--skala', '1');
		ustawAtrybut(el, 'aria-label', undefined);
		ustawAtrybut(el, 'aria-label', undefined);
		styl(el, '--skala', undefined);
		styl(el, '--skala', undefined);
		expect(zapisy).toEqual(['atrybut aria-label=x', 'styl --skala=1', 'bez aria-label', 'bez stylu --skala']);
	});

	it('zaokrągla do tysięcznych, więc drobny ruch nie zmienia zapisu', () => {
		expect(zaokraglij(0.12345)).toBe('0.123');
		expect(zaokraglij(0.1234)).toBe(zaokraglij(0.1231));
		expect(zaokraglij(1)).toBe('1');
	});
});
