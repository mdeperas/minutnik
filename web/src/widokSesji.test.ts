import { describe, expect, it } from 'vitest';
import { widokSesji } from './widokSesji';

const widoczne = (w: ReturnType<typeof widokSesji>) => Object.entries(w.przyciski).filter(([, v]) => v).map(([k]) => k);

describe('widokSesji', () => {
	it('przyciski, krok i napis w każdym stanie', () => {
		expect([widoczne(widokSesji({ rodzaj: 'gotowy' })), widokSesji({ rodzaj: 'gotowy' }).krok]).toEqual([['start', 'wroc'], 0]);
		const trwa = widokSesji({ rodzaj: 'trwa', krok: 3, poczatek: 0 });
		expect([widoczne(trwa), trwa.miejsceNaPrzerwij, trwa.krok]).toEqual([['pauza'], true, 3]);
		expect(widokSesji({ rodzaj: 'gotowy' }).miejsceNaPrzerwij).toBe(false);
		expect(widoczne(widokSesji({ rodzaj: 'pauza', krok: 1, minelo: 0 }))).toEqual(['wznow', 'przerwij']);
		const koniec = widokSesji({ rodzaj: 'zakonczony' });
		expect([widoczne(koniec), koniec.krok, koniec.napisKonca]).toEqual([['koniec'], undefined, 'Koniec']);
		expect(widokSesji({ rodzaj: 'przerwany' }).napisKonca).toBe('Przerwano');
	});

	it('zegar idzie tylko w trakcie, nie przed startem, w pauzie ani po końcu', () => {
		const stany = [
			{ rodzaj: 'gotowy' },
			{ rodzaj: 'trwa', krok: 0, poczatek: 0 },
			{ rodzaj: 'pauza', krok: 0, minelo: 0 },
			{ rodzaj: 'zakonczony' },
			{ rodzaj: 'przerwany' }
		] as const;
		expect(stany.map((stan) => widokSesji(stan).zegarIdzie)).toEqual([false, true, false, false, false]);
	});
});
