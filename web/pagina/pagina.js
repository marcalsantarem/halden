/* T-128: página de apresentação. Textos e fonte pixel vêm do dados.js (gerado no build_web.sh a
   partir de docs/divulgacao/textos_pagina.json e src/ui/pixel_font.gd). Sem dependências. */
(function () {
	'use strict';
	var TEXTOS = window.ASHFORD_TEXTOS || {};
	var FONTE = window.ASHFORD_FONTE || null;
	var MIDIA = window.ASHFORD_MIDIA || {};
	var CHAVE = 'ashford_idioma'; // lida também pelo jogo (UiSettings) quando ele não tem idioma salvo
	var SVG = 'http://www.w3.org/2000/svg';
	var idioma = escolherIdioma();

	function guardado() {
		try { return localStorage.getItem(CHAVE); } catch (e) { return null; }
	}

	function guardar(l) {
		try { localStorage.setItem(CHAVE, l); } catch (e) {}
	}

	function escolherIdioma() {
		var g = guardado();
		if (g && TEXTOS[g]) { return g; }
		var langs = navigator.languages || [navigator.language || ''];
		for (var i = 0; i < langs.length; i++) {
			var l = String(langs[i]).toLowerCase();
			if (l.indexOf('pt') === 0) { return 'pt_BR'; }
			if (l.indexOf('en') === 0) { return 'en'; }
		}
		return 'en';
	}

	// --- Fonte pixel do jogo (3×5, acentos acima), uma palavra por SVG para quebrar linha ---
	function retangulos(ch) {
		var c = ch.toUpperCase();
		var base = c, marca = null;
		if (FONTE.acentos[c]) { base = FONTE.acentos[c][0]; marca = FONTE.acentos[c][1]; }
		var bits = (FONTE.glifos[base] || FONTE.glifos['?']).replace(/ /g, '');
		var out = [];
		for (var y = 0; y < 5; y++) {
			var x = 0;
			while (x < 3) {
				if (bits[y * 3 + x] === '#') {
					var x0 = x;
					while (x < 3 && bits[y * 3 + x] === '#') { x++; }
					out.push([x0, y, x - x0]);
				} else { x++; }
			}
		}
		if (marca) { FONTE.marcas[marca].forEach(function (p) { out.push([p[0], p[1], 1]); }); }
		return out;
	}

	function palavraSvg(palavra) {
		var w = palavra.length * 4; // 3 + 1 de espaço; a última coluna livre leva a sombra
		var svg = document.createElementNS(SVG, 'svg');
		svg.setAttribute('viewBox', '0 0 ' + w + ' 10');
		svg.setAttribute('aria-hidden', 'true');
		svg.setAttribute('focusable', 'false');
		svg.style.width = 'calc(var(--px) * ' + w + ')';
		var sombra = document.createElementNS(SVG, 'g');
		sombra.setAttribute('class', 'sombra');
		sombra.setAttribute('transform', 'translate(1 1)');
		var cor = document.createElementNS(SVG, 'g');
		var d = '';
		for (var i = 0; i < palavra.length; i++) {
			retangulos(palavra[i]).forEach(function (r) {
				d += 'M' + (i * 4 + r[0]) + ' ' + (r[1] + 2) + 'h' + r[2] + 'v1h-' + r[2] + 'z';
			});
		}
		[sombra, cor].forEach(function (g) {
			var p = document.createElementNS(SVG, 'path');
			p.setAttribute('d', d);
			g.appendChild(p);
			svg.appendChild(g);
		});
		return svg;
	}

	function pixelar(el, texto) {
		el.textContent = '';
		var leitor = document.createElement('span');
		leitor.className = 'leitor';
		leitor.textContent = texto;
		el.appendChild(leitor);
		var linha = document.createElement('span');
		linha.className = 'pxl';
		linha.setAttribute('aria-hidden', 'true');
		texto.split(/\s+/).forEach(function (p, i) {
			if (i > 0) { linha.appendChild(document.createTextNode(' ')); }
			linha.appendChild(palavraSvg(p));
		});
		el.appendChild(linha);
	}

	// --- Textos ---
	function aplicar() {
		var t = TEXTOS[idioma] || {};
		document.documentElement.lang = idioma === 'pt_BR' ? 'pt-BR' : 'en';
		document.title = 'Ashford — ' + (t.selo_demo || '');
		Array.prototype.forEach.call(document.querySelectorAll('[data-t]'), function (el) {
			var v = t[el.getAttribute('data-t')];
			if (typeof v !== 'string') { return; }
			if (FONTE && el.classList.contains('px')) { pixelar(el, v); } else { el.textContent = v; }
		});
		Array.prototype.forEach.call(document.querySelectorAll('[data-l]'), function (el) {
			var lista = t[el.getAttribute('data-l')] || [];
			var tag = el.tagName === 'UL' ? 'li' : 'p';
			el.textContent = '';
			lista.forEach(function (s) {
				var item = document.createElement(tag);
				item.textContent = s;
				el.appendChild(item);
			});
		});
		capturas();
		trailer();
	}

	function capturas() {
		var grade = document.getElementById('capturas');
		var lista = (MIDIA.capturas && (MIDIA.capturas[idioma] || MIDIA.capturas.pt_BR)) || [];
		grade.textContent = '';
		lista.forEach(function (src) {
			var b = document.createElement('button');
			b.type = 'button';
			b.className = 'miniatura';
			var img = document.createElement('img');
			img.src = src;
			img.loading = 'lazy';
			img.decoding = 'async';
			img.width = 1920;
			img.height = 1080;
			img.alt = '';
			b.appendChild(img);
			b.addEventListener('click', function () { ampliar(src); });
			grade.appendChild(b);
		});
	}

	function trailer() {
		var tr = MIDIA.trailer;
		var sec = document.getElementById('trailer');
		if (!tr || !tr.pt_BR) { sec.hidden = true; return; }
		var v = document.getElementById('video');
		var src = tr[idioma] || tr.pt_BR;
		if (v.getAttribute('src') !== src) {
			v.pause();
			v.setAttribute('src', src);
			v.preload = 'none';
		}
		if (tr.capa) { v.poster = tr.capa; }
		sec.hidden = false;
	}

	// --- Captura ampliada ---
	var zoom = document.getElementById('zoom');
	function ampliar(src) {
		zoom.querySelector('img').src = src;
		zoom.hidden = false;
	}
	zoom.addEventListener('click', function () { zoom.hidden = true; });
	document.addEventListener('keydown', function (e) { if (e.key === 'Escape') { zoom.hidden = true; } });

	// --- Idioma e JOGAR ---
	document.getElementById('idioma').addEventListener('click', function () {
		idioma = idioma === 'pt_BR' ? 'en' : 'pt_BR';
		guardar(idioma);
		aplicar();
	});
	Array.prototype.forEach.call(document.querySelectorAll('a.jogar'), function (a) {
		a.addEventListener('click', function () { guardar(idioma); });
	});

	aplicar();
	document.documentElement.classList.add('pronto');
})();
