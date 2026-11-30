import { describe, expect, it } from 'vitest';
import { grupyKaruzeli, kierunekKlawisza, kierunekPrzesuniecia, przesuniecieKarty, sasiedniaGrupa } from './karuzela';
import { krokiZestawu } from './odtwarzacz';
import type { Zestaw } from './katalog';

const faza = (nazwa: string) => ({ nazwa, czasS: 10 });
const zestaw: Zestaw = {
	nazwa: 'Próba',
	grupy: [
		{ nazwa: 'Wstęp', fazy: [faza('Wstęp')] },
		{ nazwa: 'Pusta', fazy: [] },
		{ nazwa: 'Ręce', fazy: [faza('Napinanie'), faza('Rozluźnienie')] },
		{ nazwa: 'Nogi', fazy: [faza('Napinanie'), faza('Rozluźnienie')] }
	]
};
const kroki = krokiZestawu(zestaw);

describe('karuzela grup', () => {
	it('grupy w kolejności, bez pustych', () => {
		expect(grupyKaruzeli(kroki)).toEqual([0, 2, 3]);
	});

	it('sąsiad w obie strony przeskakuje pustą grupę, na brzegach nic', () => {
		expect([sasiedniaGrupa(kroki, 0, 1), sasiedniaGrupa(kroki, 2, -1), sasiedniaGrupa(kroki, 2, 1)]).toEqual([2, 0, 3]);
		expect([sasiedniaGrupa(kroki, 0, -1), sasiedniaGrupa(kroki, 3, 1), sasiedniaGrupa(kroki, 1, 1)]).toEqual([undefined, undefined, undefined]);
	});

	it('w lewo = następna, w prawo = poprzednia, od ćwierci szerokości', () => {
		expect([kierunekPrzesuniecia(-100, 0, 400), kierunekPrzesuniecia(100, 0, 400)]).toEqual([1, -1]);
		expect([kierunekPrzesuniecia(-99, 0, 400), kierunekPrzesuniecia(0, 0, 400)]).toEqual([undefined, undefined]);
	});

	it('szybkie machnięcie wystarcza, ale nie drobne ani wstecz', () => {
		expect([kierunekPrzesuniecia(-30, -0.5, 400), kierunekPrzesuniecia(30, 0.5, 400)]).toEqual([1, -1]);
		expect([kierunekPrzesuniecia(-20, -2, 400), kierunekPrzesuniecia(-60, 0.8, 400), kierunekPrzesuniecia(-60, -0.3, 400)]).toEqual([
			undefined,
			undefined,
			undefined
		]);
	});

	it('na krawędzi karta stawia opór, a strzałki prowadzą jak gest', () => {
		expect([przesuniecieKarty(-80, true), przesuniecieKarty(-80, false)]).toEqual([-80, -20]);
		expect([kierunekKlawisza('ArrowRight'), kierunekKlawisza('ArrowLeft'), kierunekKlawisza('ArrowUp')]).toEqual([1, -1, undefined]);
	});
});
