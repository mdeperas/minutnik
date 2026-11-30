import type { Krok } from './odtwarzacz';

export type Kierunek = 1 | -1;

const progPrzesuniecia = 0.25;
const progPredkosci = 0.4;
const najmniejszeMachniecie = 24;
const oporNaKrawedzi = 0.25;

export function grupyKaruzeli(kroki: readonly Krok[]): number[] {
	return [...new Set(kroki.map((k) => k.grupa))];
}

export function sasiedniaGrupa(kroki: readonly Krok[], grupa: number, kierunek: Kierunek): number | undefined {
	const grupy = grupyKaruzeli(kroki);
	const miejsce = grupy.indexOf(grupa);
	return miejsce < 0 ? undefined : grupy[miejsce + kierunek];
}

export function kierunekPrzesuniecia(przesuniecie: number, predkosc: number, szerokosc: number): Kierunek | undefined {
	if (przesuniecie === 0) return undefined;
	const kierunek: Kierunek = przesuniecie < 0 ? 1 : -1;
	const daleko = Math.abs(przesuniecie) >= szerokosc * progPrzesuniecia;
	const machniecie =
		Math.abs(przesuniecie) >= najmniejszeMachniecie && Math.abs(predkosc) >= progPredkosci && Math.sign(predkosc) === Math.sign(przesuniecie);
	return daleko || machniecie ? kierunek : undefined;
}

export function przesuniecieKarty(przesuniecie: number, mozna: boolean): number {
	return mozna ? przesuniecie : przesuniecie * oporNaKrawedzi;
}

export function kierunekKlawisza(klawisz: string): Kierunek | undefined {
	return klawisz === 'ArrowRight' ? 1 : klawisz === 'ArrowLeft' ? -1 : undefined;
}
