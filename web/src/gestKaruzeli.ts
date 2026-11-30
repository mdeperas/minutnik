import { kierunekPrzesuniecia, przesuniecieKarty, type Kierunek } from './karuzela';

export interface Karuzela {
	przewin(kierunek: Kierunek): void;
	odepnij(): void;
}

interface Opcje {
	przejscie(kierunek: Kierunek): (() => void) | undefined;
	sasiad(kierunek: Kierunek): HTMLElement;
	ograniczRuch(): boolean;
}

interface Dotyk {
	id: number;
	x: number;
	y: number;
	ciagnie: boolean;
	probki: Probka[];
}

interface Probka {
	x: number;
	t: number;
}

const progZamiaru = 8;
const oknoPredkosciMs = 100;
const odjazdMs = 220;
const powrotMs = 180;
const tlumienieKlikuMs = 500;

export function podepnijKaruzele(obszar: HTMLElement, tasma: HTMLElement, opcje: Opcje): Karuzela {
	let dotyk: Dotyk | undefined;
	let przesuniecie = 0;
	let biezacy: { ruch: Animation; potem: () => void } | undefined;
	let tlumKlikDo = 0;

	const ustaw = (x: number) => {
		przesuniecie = x;
		tasma.style.transform = x === 0 ? '' : `translateX(${x}px)`;
	};

	const dokoncz = () => {
		const konczony = biezacy;
		if (!konczony) return;
		biezacy = undefined;
		konczony.ruch.cancel();
		ustaw(0);
		konczony.potem();
	};

	const jedz = (cel: number, czasMs: number, potem: () => void) => {
		if (opcje.ograniczRuch() || cel === przesuniecie) {
			ustaw(0);
			potem();
			return;
		}
		const od = przesuniecie;
		ustaw(cel);
		const ruch = tasma.animate([{ transform: `translateX(${od}px)` }, { transform: `translateX(${cel}px)` }], { duration: czasMs, easing: 'ease-out' });
		const jazda = { ruch, potem };
		biezacy = jazda;
		ruch.finished.then(
			() => biezacy === jazda && dokoncz(),
			() => undefined
		);
	};

	const odjedz = (kierunek: Kierunek) => {
		const przejscie = opcje.przejscie(kierunek);
		if (przejscie) jedz(-Math.abs(opcje.sasiad(kierunek).offsetLeft) * kierunek, odjazdMs, przejscie);
		else jedz(0, powrotMs, () => undefined);
	};

	const przewin = (kierunek: Kierunek) => {
		dokoncz();
		if (!dotyk?.ciagnie && opcje.przejscie(kierunek)) odjedz(kierunek);
	};

	const tlumKlik = (zdarzenie: Event) => {
		if (zdarzenie.timeStamp > tlumKlikDo) return;
		tlumKlikDo = 0;
		zdarzenie.stopPropagation();
		zdarzenie.preventDefault();
	};

	const wcisniety = (zdarzenie: PointerEvent) => {
		if (!zdarzenie.isPrimary || zdarzenie.button !== 0) return;
		dokoncz();
		dotyk = { id: zdarzenie.pointerId, x: zdarzenie.clientX, y: zdarzenie.clientY, ciagnie: false, probki: [{ x: zdarzenie.clientX, t: zdarzenie.timeStamp }] };
	};

	const ruch = (zdarzenie: PointerEvent) => {
		if (!dotyk || zdarzenie.pointerId !== dotyk.id) return;
		const dx = zdarzenie.clientX - dotyk.x;
		const dy = zdarzenie.clientY - dotyk.y;
		if (!dotyk.ciagnie) {
			if (Math.abs(dy) > progZamiaru && Math.abs(dy) > Math.abs(dx)) {
				dotyk = undefined;
				return;
			}
			if (Math.abs(dx) < progZamiaru) return;
			dotyk.ciagnie = true;
			obszar.setPointerCapture(zdarzenie.pointerId);
		}
		dotyk.probki = [...dotyk.probki.filter((p) => zdarzenie.timeStamp - p.t < oknoPredkosciMs), { x: zdarzenie.clientX, t: zdarzenie.timeStamp }];
		ustaw(przesuniecieKarty(dx, opcje.przejscie(dx < 0 ? 1 : -1) !== undefined));
	};

	const puszczony = (zdarzenie: PointerEvent) => {
		if (!dotyk || zdarzenie.pointerId !== dotyk.id) return;
		const { x, ciagnie, probki } = dotyk;
		dotyk = undefined;
		if (!ciagnie) return;
		tlumKlikDo = zdarzenie.timeStamp + tlumienieKlikuMs;
		const pierwsza = probki[0];
		const predkosc = (zdarzenie.clientX - pierwsza.x) / Math.max(1, zdarzenie.timeStamp - pierwsza.t);
		const kierunek = zdarzenie.type === 'pointerup' ? kierunekPrzesuniecia(zdarzenie.clientX - x, predkosc, obszar.clientWidth) : undefined;
		if (kierunek !== undefined) odjedz(kierunek);
		else jedz(0, powrotMs, () => undefined);
	};

	const sluchanie = new AbortController();
	const { signal } = sluchanie;
	obszar.addEventListener('pointerdown', wcisniety, { signal });
	obszar.addEventListener('pointermove', ruch, { signal });
	obszar.addEventListener('pointerup', puszczony, { signal });
	obszar.addEventListener('pointercancel', puszczony, { signal });
	window.addEventListener('click', tlumKlik, { capture: true, signal });

	return { przewin, odepnij: () => sluchanie.abort() };
}
