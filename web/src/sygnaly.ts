import { jestPodglad, odliczaPrzedKoncem, type Krok, type Zdarzenie } from './odtwarzacz';
import { rodzajFazy } from './wyglad';

export type Sygnal = 'napinanie' | 'rozluznienie' | 'podglad' | 'koniec' | 'odliczanie';

export interface Chwila {
	krok: number;
	zostalo: number;
}

const progiOdliczania = [3_000, 2_000, 1_000];

export function odliczaniePomiedzy(przed: Chwila | undefined, teraz: Chwila | undefined, kroki: readonly Krok[]): boolean {
	if (!przed || !teraz || przed.krok !== teraz.krok || !odliczaPrzedKoncem(kroki, teraz.krok)) return false;
	return progiOdliczania.some((prog) => teraz.zostalo <= prog && prog < przed.zostalo && teraz.zostalo > 0);
}

export function sygnalPoZmianie(zdarzenia: readonly Zdarzenie[], kroki: readonly Krok[]): Sygnal | undefined {
	const ostatnie = zdarzenia.filter((z) => z.rodzaj !== 'przerwana').at(-1);
	if (!ostatnie) return undefined;
	if (ostatnie.rodzaj === 'koniec') return 'koniec';
	if (ostatnie.rodzaj === 'faza') return jestPodglad(kroki[ostatnie.krok]) ? 'podglad' : rodzajFazy(kroki[ostatnie.krok].nazwa);
	return undefined;
}
