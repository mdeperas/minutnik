interface Atrybuty {
	getAttribute(nazwa: string): string | null;
	setAttribute(nazwa: string, wartosc: string): void;
	removeAttribute(nazwa: string): void;
}

interface Styl {
	style: { setProperty(wlasnosc: string, wartosc: string): void; removeProperty(wlasnosc: string): string };
}

export function ustawTekst(el: { textContent: string | null }, tekst: string): void {
	if (el.textContent !== tekst) el.textContent = tekst;
}

export function ustawUkryty(el: { hidden: boolean | string }, ukryty: boolean): void {
	if (el.hidden !== ukryty) el.hidden = ukryty;
}

export function ustawAtrybut(el: Atrybuty, nazwa: string, wartosc: string | undefined): void {
	const teraz = el.getAttribute(nazwa) ?? undefined;
	if (teraz === wartosc) return;
	if (wartosc === undefined) el.removeAttribute(nazwa);
	else el.setAttribute(nazwa, wartosc);
}

export function ustawDane(el: { dataset: Record<string, string | undefined> }, klucz: string, wartosc: string): void {
	if (el.dataset[klucz] !== wartosc) el.dataset[klucz] = wartosc;
}

export function zaokraglij(liczba: number, miejsca = 3): string {
	const mnoznik = 10 ** miejsca;
	return String(Math.round(liczba * mnoznik) / mnoznik);
}

export function pamiecStylu(): (el: Styl, wlasnosc: string, wartosc: string | undefined) => void {
	const zapisane = new WeakMap<Styl, Map<string, string | undefined>>();
	return (el, wlasnosc, wartosc) => {
		const elementu = zapisane.get(el) ?? new Map<string, string | undefined>();
		zapisane.set(el, elementu);
		if (elementu.has(wlasnosc) && elementu.get(wlasnosc) === wartosc) return;
		elementu.set(wlasnosc, wartosc);
		if (wartosc === undefined) el.style.removeProperty(wlasnosc);
		else el.style.setProperty(wlasnosc, wartosc);
	};
}
