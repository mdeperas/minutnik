import surowe from 'virtual:zestawy';
import { dekodujKatalog } from './katalog';
import { otworzSesje } from './ekranSesji';
import { Aktualizacja } from './aktualizacja';
import { Historia } from './historia';
import { srodowiskoPrzegladarki } from './srodowisko';
import { minutyZestawu } from './tekstSesji';
import tekstOCwiczeniu from '../o-cwiczeniu-publiczne.json';
import { dekodujTekst } from './oCwiczeniu';
import { polaczCzytanie, wypelnijCzytanie } from './ekranCzytania';
import { nazwySciezek, odczytajSciezke, sciezki } from './muzyka';
import { nazwyPalet, odczytajPalete, palety, type Paleta } from './wyglad';

const srodowisko = srodowiskoPrzegladarki(window.__minutnikPodrobki);
const listaEkran = document.querySelector<HTMLElement>('#lista-ekran')!;
const lista = document.querySelector<HTMLUListElement>('#zestawy')!;
const sesja = document.querySelector<HTMLElement>('#sesja')!;
const historia = new Historia(srodowisko.magazynHistorii);
const czytanie = document.querySelector<HTMLElement>('#o-cwiczeniu')!;
const otworzCzytanie = listaEkran.querySelector<HTMLButtonElement>('.o-cwiczeniu-otworz')!;

listaEkran.querySelector<HTMLElement>('.wersja')!.textContent = `Wersja ${__WERSJA__} · ${__DATA_WYDANIA__}`;
listaEkran.querySelector<HTMLElement>('.instalacja')!.hidden = srodowisko.zainstalowana();
const aktualizacja = new Aktualizacja(() => location.reload());
srodowisko.poNowejWersji(() => aktualizacja.nowaWersja());
try {
	wypelnijCzytanie(czytanie, dekodujTekst(tekstOCwiczeniu));
	polaczCzytanie(czytanie, listaEkran, otworzCzytanie);
} catch {
	otworzCzytanie.hidden = true;
}

function wybor<T extends string>(grupa: HTMLElement, opcje: readonly T[], nazwy: Record<T, string>, poczatkowa: T, poWyborze: (wartosc: T) => void) {
	let wybrana = poczatkowa;
	const przyciski = opcje.map((opcja) => {
		const przycisk = document.createElement('button');
		przycisk.type = 'button';
		przycisk.textContent = nazwy[opcja];
		przycisk.addEventListener('click', () => {
			wybrana = opcja;
			poWyborze(opcja);
			pokaz();
		});
		grupa.append(przycisk);
		return przycisk;
	});
	const pokaz = () => przyciski.forEach((p, i) => p.setAttribute('aria-pressed', String(opcje[i] === wybrana)));
	pokaz();
}

let sciezka = odczytajSciezke(srodowisko.magazynMuzyki.wczytaj());
wybor(listaEkran.querySelector<HTMLElement>('.muzyka-wybor')!, sciezki, nazwySciezek, sciezka, (s) => {
	sciezka = s;
	srodowisko.magazynMuzyki.zapisz(s);
});

const kolorPaska = document.querySelector<HTMLMetaElement>('meta[name="theme-color"]')!;
const pokazPalete = (paleta: Paleta) => {
	document.documentElement.dataset.paleta = paleta;
	kolorPaska.content = getComputedStyle(document.documentElement).getPropertyValue('--tlo').trim();
};
const paleta = odczytajPalete(srodowisko.magazynWygladu.wczytaj());
pokazPalete(paleta);
wybor(listaEkran.querySelector<HTMLElement>('.wyglad-wybor')!, palety, nazwyPalet, paleta, (p) => {
	srodowisko.magazynWygladu.zapisz(p);
	pokazPalete(p);
});

const usypiajNiebo = () => document.documentElement.toggleAttribute('data-uspione', !srodowisko.widoczna());
srodowisko.poZmianieWidocznosci(usypiajNiebo);
usypiajNiebo();

try {
	dekodujKatalog(surowe).forEach((zestaw, indeks) => {
		const wiersz = document.createElement('li');
		const przycisk = document.createElement('button');
		przycisk.type = 'button';
		przycisk.className = indeks % 2 === 0 ? 'karta napinanie' : 'karta rozluznienie';
		const nazwa = document.createElement('span');
		nazwa.className = 'karta-nazwa';
		nazwa.textContent = zestaw.nazwa;
		const fakty = document.createElement('span');
		fakty.className = 'karta-fakty';
		for (const tekst of [minutyZestawu(zestaw)]) {
			const pigulka = document.createElement('span');
			pigulka.className = 'pigulka';
			pigulka.textContent = tekst;
			fakty.append(pigulka);
		}
		const start = document.createElement('span');
		start.className = 'karta-start';
		start.setAttribute('aria-hidden', 'true');
		start.textContent = 'Start ›';
		przycisk.setAttribute('aria-label', `${zestaw.nazwa}, ${minutyZestawu(zestaw)}`);
		przycisk.append(nazwa, fakty, start);
		przycisk.addEventListener('click', () => {
			listaEkran.hidden = true;
			aktualizacja.poczatekSesji();
			otworzSesje(zestaw, sciezka, sesja, srodowisko, historia, () => {
				aktualizacja.koniecSesji();
				listaEkran.hidden = false;
				przycisk.focus();
			});
		});
		wiersz.append(przycisk);
		lista.append(wiersz);
	});
} catch (blad) {
	const komunikat = document.createElement('p');
	komunikat.setAttribute('role', 'alert');
	komunikat.textContent = blad instanceof Error ? blad.message : String(blad);
	lista.replaceWith(komunikat);
}

const ladowanie = document.querySelector<HTMLElement>('.ladowanie')!;
ladowanie.classList.add('znika');
setTimeout(() => ladowanie.remove(), 700);
