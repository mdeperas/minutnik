import type { Zestaw } from './katalog';
import { Odtwarzacz, grupaZajawki, jestPodglad, krokiZestawu, type Zdarzenie } from './odtwarzacz';
import type { Srodowisko } from './srodowisko';
import { odliczaniePomiedzy, sygnalPoZmianie, type Chwila } from './sygnaly';
import { pierscienOddechu, type EtapOddechu, type PierscienOddechu } from './oddech';
import { wibracjaPoSygnale, wibracjaPomiedzy } from './haptyka';
import { linieInstrukcji, minutySekundy, opisPodgladu, pozycjaGrupy, zajawkaGrupy } from './tekstSesji';
import { svgRyciny } from './ryciny';
import { widokSesji, type WidokSesji } from './widokSesji';
import { glosnoscW, plikSciezki, wyciszanieSekundy, type Sciezka } from './muzyka';
import { rodzajFazy, wygladEtapu, wygladFazy, wyroznia, type RodzajFazy } from './wyglad';
import { grupyKaruzeli, kierunekKlawisza, sasiedniaGrupa, type Kierunek } from './karuzela';
import { podepnijKaruzele } from './gestKaruzeli';
import { pamiecStylu, ustawAtrybut, ustawDane, ustawTekst, ustawUkryty, zaokraglij } from './zapisDom';

const odstepRysowaniaMs = 33;

type Akcja = 'podglad' | 'rycina' | 'muzyka' | 'start' | 'pauza' | 'wznow' | 'poprzednie' | 'nastepne' | 'przerwij' | 'koniec' | 'wroc';

export function otworzSesje(zestaw: Zestaw, sciezka: Sciezka, ekran: HTMLElement, srodowisko: Srodowisko, zamknij: () => void): void {
	const odtwarzacz = new Odtwarzacz(krokiZestawu(zestaw));
	const el = <T extends Element>(selektor: string) => ekran.querySelector<T>(selektor)!;
	const przycisk = (akcja: Akcja) => el<HTMLButtonElement>(`[data-akcja="${akcja}"]`);
	type AkcjaWidoku = keyof WidokSesji['przyciski'];
	const przyciski = Object.fromEntries(
		Object.keys(widokSesji(odtwarzacz.stan).przyciski).map((akcja) => [akcja, przycisk(akcja as AkcjaWidoku)])
	) as Record<AkcjaWidoku, HTMLButtonElement>;
	const svg = el<SVGSVGElement>('.pierscien svg');
	const postep = el<SVGCircleElement>('.postep');
	const cyfry = el<HTMLElement>('.cyfry');
	const faza = el<HTMLElement>('.faza');
	const grupa = el<HTMLElement>('.grupa');
	const pozycja = el<HTMLElement>('.pozycja');
	const zostaloSesji = el<HTMLElement>('.zostalo-sesji');
	const opis = el<HTMLDListElement>('.opis');
	const rycina = el<HTMLElement>('.rycina');
	const zajawka = el<HTMLElement>('.zajawka');
	const uwagaEkranu = el<HTMLElement>('.uwaga-ekran');
	const zaslona = el<HTMLElement>('.zaslona');
	let zwinRycine: ReturnType<typeof setTimeout> | undefined;
	const blokOddechu = el<HTMLElement>('.oddech');
	const plucaOddechu = el<SVGGElement>('.pluca');
	const etapOddechu = el<HTMLElement>('.oddech-etap');
	const fazaOddechu = el<HTMLElement>('.oddech-faza');
	const zostaloOddechu = el<HTMLElement>('.oddech-zostalo');
	const postepOddechu = el<SVGCircleElement>('.postep-maly');
	let pokazanyKrok = -1;
	let otwarta = true;
	let ekranTrzymany = false;
	let ostatniaChwila: Chwila | undefined;
	let petlaChodzi = false;
	let narysowano = -Infinity;
	const przelacznikMuzyki = el<HTMLButtonElement>('.muzyka-przelacz');
	const plikMuzyki = plikSciezki(sciezka);
	let muzykaWyciszona = false;
	let glosnoscGrana = 0;
	const sasiad = (kierunek: Kierunek) => el<HTMLElement>(`.slajd-sasiad[data-strona="${kierunek === 1 ? 'nastepna' : 'poprzednia'}"]`);
	const strzalka = (kierunek: Kierunek) => przycisk(kierunek === 1 ? 'nastepne' : 'poprzednie');
	const grupyWKaruzeli = grupyKaruzeli(odtwarzacz.kroki);
	const kropki = el<HTMLElement>('.kropki');
	kropki.replaceChildren(...grupyWKaruzeli.map(() => document.createElement('span')));
	let pokazanaKaruzela = '';
	const ustawStyl = pamiecStylu();

	el<HTMLElement>('.tytul').textContent = zestaw.nazwa;

	const pokazInstrukcje = (krok: number) => {
		const k = odtwarzacz.kroki[krok];
		const f = zestaw.grupy[k.grupa].fazy[k.faza ?? 0];
		const rodzaj = rodzajFazy(f.nazwa);
		opis.replaceChildren(
			...linieInstrukcji(f.instrukcje).flatMap((linia) => {
				const dt = document.createElement('dt');
				dt.textContent = linia.etykieta;
				dt.classList.toggle('wyroznione', wyroznia(rodzaj, linia.etykieta));
				const dd = document.createElement('dd');
				dd.textContent = linia.tekst;
				return [dt, dd];
			})
		);
		grupa.textContent = zestaw.grupy[k.grupa].nazwa;
		const numerGrupy = pozycjaGrupy(zestaw, k.grupa);
		pozycja.textContent = numerGrupy ?? '';
		pozycja.hidden = numerGrupy === undefined;
		faza.textContent = k.nazwa;
		const obraz = svgRyciny(zestaw.grupy[k.grupa].nazwa, rodzaj);
		rycina.hidden = !obraz;
		if (obraz && rycina.dataset.plik !== obraz.plik) {
			schowajRycine();
			rycina.dataset.plik = obraz.plik;
			rycina.innerHTML = obraz.svg;
		}
	};

	const pilnujMuzyki = () => {
		const cel = glosnoscW(sciezka, muzykaWyciszona, odtwarzacz.stan);
		if (cel === glosnoscGrana) return;
		glosnoscGrana = cel;
		srodowisko.muzyka.glosnosc(cel, wyciszanieSekundy);
	};

	const pokazPrzelacznikMuzyki = () => {
		przelacznikMuzyki.hidden = !plikMuzyki;
		przelacznikMuzyki.setAttribute('aria-pressed', String(muzykaWyciszona));
		przelacznikMuzyki.setAttribute('aria-label', muzykaWyciszona ? 'Włącz muzykę' : 'Wycisz muzykę');
	};

	const rysuj = () => {
		const teraz = srodowisko.teraz();
		const stan = odtwarzacz.stan;
		const widok = widokSesji(stan);
		for (const [akcja, widac] of Object.entries(widok.przyciski)) ustawUkryty(przyciski[akcja as AkcjaWidoku], !widac);
		przycisk('przerwij').classList.toggle('miejsce', widok.miejsceNaPrzerwij);
		const sesjaZegar = minutySekundy(odtwarzacz.zostaloWSesji(teraz));
		ustawTekst(zostaloSesji, `Zostało ${sesjaZegar}`);
		ustawAtrybut(zostaloSesji, 'aria-label', `Cała sesja: ${sesjaZegar}`);
		const krok = widok.krok;
		ustawDane(ekran, 'stan', krok === undefined ? 'koniec' : stan.rodzaj);
		rysujKaruzele(krok === undefined ? undefined : odtwarzacz.kroki[krok].grupa);
		if (krok === undefined) {
			ustawTekst(cyfry, widok.napisKonca ?? '');
			ustawTekst(faza, '');
			ustawUkryty(zajawka, true);
			ustawUkryty(rycina, true);
			ustawUkryty(blokOddechu, true);
			ustawDane(ekran, 'oddech', 'false');
			ustawAtrybut(cyfry, 'aria-label', undefined);
			ustawStyl(postep, 'stroke-dashoffset', '1');
			ustawStyl(svg, '--skala', undefined);
			return;
		}
		if (krok !== pokazanyKrok) {
			if (pokazanyKrok >= 0 && !srodowisko.ograniczRuch()) obrocPierscien();
			pokazanyKrok = krok;
			pokazInstrukcje(krok);
		}
		const k = odtwarzacz.kroki[krok];
		const podglad = jestPodglad(k);
		const zostalo = stan.rodzaj === 'gotowy' ? k.czasMs : odtwarzacz.zostaloWFazie(teraz);
		const wyglad = wygladFazy(k.nazwa, zostalo, k.czasMs, srodowisko.ograniczRuch() || podglad);
		ustawDane(ekran, 'podglad', String(podglad));
		const grupaNastepna = stan.rodzaj === 'gotowy' ? undefined : grupaZajawki(odtwarzacz.kroki, krok);
		const napisZajawki = podglad ? opisPodgladu(zestaw, k.grupa) : grupaNastepna === undefined ? '' : zajawkaGrupy(zestaw, grupaNastepna);
		ustawUkryty(zajawka, !napisZajawki);
		ustawTekst(zajawka, napisZajawki);
		ustawDane(ekran, 'faza', wyglad.rodzaj);
		ustawStyl(postep, 'stroke-dashoffset', zaokraglij(1 - wyglad.zostaloObwodu));
		const oddech = rysujOddech(wyglad.rodzaj === 'rozluznienie' && stan.rodzaj !== 'gotowy' && !podglad, k.czasMs - zostalo, k.nazwa, zostalo, wyglad.zostaloObwodu);
		ustawTekst(cyfry, oddech ? oddech.cyfry : wyglad.cyfry);
		ustawAtrybut(cyfry, 'aria-label', oddech ? `${oddech.napis} ${oddech.cyfry}` : `Zostało ${minutySekundy(zostalo)}`);
		ustawStyl(svg, '--skala', oddech ? '1' : zaokraglij(wyglad.skala));
		pokazEtap(wyglad.rodzaj, oddech?.etap);
	};

	const pokazEtap = (rodzaj: RodzajFazy, etap: EtapOddechu | undefined) => {
		const { kolor, obrys, cwiartka } = wygladEtapu(rodzaj, etap);
		const atrybuty = { kolor, obrys: String(obrys), cwiartka: cwiartka === undefined ? '' : String(cwiartka) };
		for (const [nazwa, wartosc] of Object.entries(atrybuty)) ustawDane(ekran, nazwa, wartosc);
	};

	const grupaTeraz = () => {
		const stan = odtwarzacz.stan;
		return stan.rodzaj === 'trwa' || stan.rodzaj === 'pauza' ? odtwarzacz.kroki[stan.krok].grupa : undefined;
	};

	const celKaruzeli = (kierunek: Kierunek) => {
		const grupa = grupaTeraz();
		return grupa === undefined ? undefined : sasiedniaGrupa(odtwarzacz.kroki, grupa, kierunek);
	};

	const rysujKaruzele = (grupaWidoczna: number | undefined) => {
		const klucz = `${grupaWidoczna}|${grupaTeraz()}`;
		if (klucz === pokazanaKaruzela) return;
		pokazanaKaruzela = klucz;
		kropki.hidden = grupaWidoczna === undefined;
		kropki.setAttribute('aria-label', `Ćwiczenie ${grupyWKaruzeli.indexOf(grupaWidoczna ?? -1) + 1} z ${grupyWKaruzeli.length}`);
		[...kropki.children].forEach((kropka, i) => kropka.classList.toggle('biezaca', grupyWKaruzeli[i] === grupaWidoczna));
		for (const kierunek of [-1, 1] as const) {
			const cel = celKaruzeli(kierunek);
			strzalka(kierunek).hidden = cel === undefined;
			sasiad(kierunek).hidden = cel === undefined;
			sasiad(kierunek).firstElementChild!.textContent = cel === undefined ? '' : zestaw.grupy[cel].nazwa;
		}
	};

	const karuzela = podepnijKaruzele(el('.karuzela'), el('.tasma'), {
		przejscie: (kierunek) => {
			const cel = celKaruzeli(kierunek);
			if (cel === undefined) return undefined;
			return () => {
				if (!otwarta) return;
				dzialaj((t) => odtwarzacz.idzDo(cel, t));
				rysuj();
			};
		},
		sasiad,
		ograniczRuch: () => srodowisko.ograniczRuch()
	});

	const klawisz = (zdarzenie: KeyboardEvent) => {
		const kierunek = kierunekKlawisza(zdarzenie.key);
		if (kierunek === undefined || zdarzenie.altKey || zdarzenie.ctrlKey || zdarzenie.metaKey || zdarzenie.shiftKey) return;
		zdarzenie.preventDefault();
		karuzela.przewin(kierunek);
	};

	const obrocPierscien = () => {
		svg.animate([{ rotate: '0deg' }, { rotate: '360deg' }], { duration: 900, easing: 'cubic-bezier(0.2, 0.8, 0.2, 1)' });
	};

	const schowajRycine = () => {
		clearTimeout(zwinRycine);
		zwinRycine = undefined;
		rycina.classList.remove('powiekszona');
		rycina.style.removeProperty('transform');
		zaslona.classList.remove('widac');
	};

	const powiekszRycine = () => {
		if (zwinRycine !== undefined) return schowajRycine();
		if (rycina.hidden) return;
		const r = rycina.getBoundingClientRect();
		const skala = Math.min((innerWidth * 0.9) / r.width, (innerHeight * 0.7) / r.height);
		const dx = innerWidth / 2 - (r.left + r.width / 2);
		const dy = innerHeight / 2 - (r.top + r.height / 2);
		zaslona.hidden = false;
		void zaslona.offsetWidth;
		zaslona.classList.add('widac');
		rycina.classList.add('powiekszona');
		rycina.style.transform = `translate(${dx}px, ${dy}px) scale(${skala})`;
		zwinRycine = setTimeout(schowajRycine, 2_500);
	};

	const rysujOddech = (widac: boolean, mineloMs: number, nazwaFazy: string, zostaloMs: number, zostaloObwodu: number): PierscienOddechu | undefined => {
		ustawUkryty(blokOddechu, !widac);
		ustawDane(ekran, 'oddech', String(widac));
		if (!widac) return undefined;
		const o = pierscienOddechu(mineloMs, srodowisko.ograniczRuch());
		ustawTekst(etapOddechu, o.napis);
		ustawTekst(fazaOddechu, nazwaFazy);
		const zegar = minutySekundy(zostaloMs);
		ustawTekst(zostaloOddechu, zegar);
		ustawAtrybut(zostaloOddechu, 'aria-label', `Zostało ${zegar}`);
		ustawStyl(postepOddechu, 'stroke-dashoffset', zaokraglij(1 - zostaloObwodu));
		ustawStyl(plucaOddechu, '--oddech', zaokraglij(o.pluca, 2));
		return o;
	};

	const wSesji = () => odtwarzacz.stan.rodzaj === 'trwa' || odtwarzacz.stan.rodzaj === 'pauza';

	const trzymajEkran = () => {
		ekranTrzymany = true;
		void srodowisko.ekran.trzymaj().then((trzyma) => {
			if (otwarta) uwagaEkranu.hidden = trzyma;
		});
	};

	const pilnujEkranu = () => {
		if (wSesji() && !ekranTrzymany) trzymajEkran();
		if (!wSesji() && ekranTrzymany) {
			ekranTrzymany = false;
			srodowisko.ekran.pusc();
		}
	};

	const dzialaj = (ruch: (teraz: number) => Zdarzenie[]) => {
		const sygnal = sygnalPoZmianie(ruch(srodowisko.teraz()), odtwarzacz.kroki);
		if (sygnal) srodowisko.dzwiek.zagraj(sygnal);
		const wibracja = wibracjaPoSygnale(sygnal);
		if (wibracja) srodowisko.wibracje.wibruj(wibracja);
		pilnujEkranu();
		pilnujMuzyki();
		uruchomPetle();
	};

	const chwilaTeraz = (): Chwila | undefined => {
		const stan = odtwarzacz.stan;
		return stan.rodzaj === 'trwa' ? { krok: stan.krok, zostalo: odtwarzacz.zostaloWFazie(srodowisko.teraz()) } : undefined;
	};

	const odliczaj = () => {
		const chwila = chwilaTeraz();
		const tik = odliczaniePomiedzy(ostatniaChwila, chwila, odtwarzacz.kroki);
		if (tik) srodowisko.dzwiek.zagraj('odliczanie');
		const wibracja = wibracjaPomiedzy(ostatniaChwila, chwila, odtwarzacz.kroki);
		if (wibracja) srodowisko.wibracje.wibruj(wibracja);
		ostatniaChwila = chwila;
	};

	const petla = () => {
		if (!otwarta || !widokSesji(odtwarzacz.stan).zegarIdzie) {
			petlaChodzi = false;
			ostatniaChwila = chwilaTeraz();
			return;
		}
		if (srodowisko.widoczna()) {
			dzialaj((t) => odtwarzacz.tik(t));
			odliczaj();
			const teraz = srodowisko.teraz();
			if (teraz - narysowano >= odstepRysowaniaMs || !widokSesji(odtwarzacz.stan).zegarIdzie) {
				narysowano = teraz;
				rysuj();
			}
		}
		srodowisko.naKlatke(petla);
	};

	function uruchomPetle() {
		if (petlaChodzi || !otwarta) return;
		petlaChodzi = true;
		srodowisko.naKlatke(petla);
	}

	const poPowrocie = () => {
		if (!otwarta || !srodowisko.widoczna()) return;
		dzialaj((t) => odtwarzacz.tik(t));
		ostatniaChwila = chwilaTeraz();
		if (wSesji()) trzymajEkran();
		rysuj();
	};

	const wyjdz = () => {
		otwarta = false;
		schowajRycine();
		przestanSluchac();
		if (ekranTrzymany) srodowisko.ekran.pusc();
		srodowisko.muzyka.zatrzymaj();
		ekran.removeEventListener('click', klik);
		document.removeEventListener('keydown', klawisz);
		karuzela.odepnij();
		ekran.hidden = true;
		zamknij();
	};

	const akcje: Record<Akcja, () => void> = {
		podglad: () => {
			const stan = odtwarzacz.stan;
			if (stan.rodzaj === 'trwa' && jestPodglad(odtwarzacz.kroki[stan.krok])) dzialaj((t) => odtwarzacz.pauza(t));
		},
		rycina: powiekszRycine,
		muzyka: () => {
			muzykaWyciszona = !muzykaWyciszona;
			pokazPrzelacznikMuzyki();
			pilnujMuzyki();
		},
		start: () => {
			srodowisko.dzwiek.odblokuj();
			if (plikMuzyki) srodowisko.muzyka.graj(plikMuzyki);
			dzialaj((t) => odtwarzacz.start(t));
		},
		pauza: () => dzialaj((t) => odtwarzacz.pauza(t)),
		wznow: () => dzialaj((t) => odtwarzacz.wznow(t)),
		poprzednie: () => karuzela.przewin(-1),
		nastepne: () => karuzela.przewin(1),
		przerwij: () => dzialaj((t) => odtwarzacz.przerwij(t)),
		koniec: wyjdz,
		wroc: wyjdz
	};

	function klik(zdarzenie: Event) {
		const akcja = (zdarzenie.target as Element).closest<HTMLElement>('[data-akcja]')?.dataset.akcja as Akcja | undefined;
		if (!akcja || !(akcja in akcje)) return;
		akcje[akcja]();
		if (otwarta) rysuj();
	}

	const przestanSluchac = srodowisko.poZmianieWidocznosci(poPowrocie);
	ekran.addEventListener('click', klik);
	document.addEventListener('keydown', klawisz);
	uwagaEkranu.hidden = true;
	pokazPrzelacznikMuzyki();
	ekran.hidden = false;
	rysuj();
	przycisk('start').focus();
}
