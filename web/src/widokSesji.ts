import type { Stan } from './odtwarzacz';

export interface WidokSesji {
	przyciski: { start: boolean; pauza: boolean; wznow: boolean; przerwij: boolean; koniec: boolean; wroc: boolean };
	miejsceNaPrzerwij: boolean;
	krok: number | undefined;
	napisKonca: string | undefined;
	zegarIdzie: boolean;
}

export function widokSesji(stan: Stan): WidokSesji {
	const wTrakcie = stan.rodzaj === 'trwa' || stan.rodzaj === 'pauza';
	const gotowy = stan.rodzaj === 'gotowy';
	const napisKonca = stan.rodzaj === 'zakonczony' ? 'Koniec' : stan.rodzaj === 'przerwany' ? 'Przerwano' : undefined;
	return {
		przyciski: {
			start: gotowy,
			pauza: stan.rodzaj === 'trwa',
			wznow: stan.rodzaj === 'pauza',
			przerwij: stan.rodzaj === 'pauza',
			koniec: napisKonca !== undefined,
			wroc: gotowy
		},
		miejsceNaPrzerwij: stan.rodzaj === 'trwa',
		krok: wTrakcie ? stan.krok : gotowy ? 0 : undefined,
		napisKonca,
		zegarIdzie: stan.rodzaj === 'trwa'
	};
}
