#!/usr/bin/env node
// T-128: confere a página de apresentação no Chromium (Playwright): textos em PT e EN, troca e
// memória do idioma, mídia, sem rolagem lateral no celular, app instalado indo ao jogo e JOGAR
// abrindo o jogo (/jogar/, motor da Godot carregado).
// Uso: node scripts/check_pagina.js build/web [--capturas <pasta>]  (grava t128_*.png)
'use strict';
const http = require('http');
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');

const root = path.resolve(process.argv[2] || 'build/web');
const ci = process.argv.indexOf('--capturas');
const shots = ci > 0 ? path.resolve(process.argv[ci + 1]) : null;
const textos = JSON.parse(fs.readFileSync(path.join(__dirname, '../docs/divulgacao/textos_pagina.json'), 'utf8'));
const TIPOS = { '.html': 'text/html; charset=utf-8', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json',
	'.png': 'image/png', '.gif': 'image/gif', '.mp4': 'video/mp4', '.wasm': 'application/wasm', '.pck': 'application/octet-stream' };

const server = http.createServer((req, res) => {
	let p = decodeURIComponent(new URL(req.url, 'http://x').pathname);
	if (p.endsWith('/')) { p += 'index.html'; }
	const f = path.join(root, p);
	if (!f.startsWith(root) || !fs.existsSync(f) || fs.statSync(f).isDirectory()) { res.writeHead(404); res.end(); return; }
	res.writeHead(200, { 'Content-Type': TIPOS[path.extname(f)] || 'application/octet-stream',
		'Cross-Origin-Opener-Policy': 'same-origin', 'Cross-Origin-Embedder-Policy': 'require-corp',
		'Cross-Origin-Resource-Policy': 'same-origin' });
	fs.createReadStream(f).pipe(res);
});

let falhas = 0;
function ok(cond, msg) {
	console.log((cond ? 'ok   ' : 'FALHA') + ' ' + msg);
	if (!cond) { falhas++; }
}

async function pagina(browser, base, opts) {
	const ctx = await browser.newContext(opts);
	const page = await ctx.newPage();
	const erros = [];
	page.on('pageerror', (e) => erros.push(String(e)));
	page.on('console', (m) => { if (m.type() === 'error') { erros.push(m.text()); } });
	page.on('requestfailed', (r) => erros.push('falhou: ' + r.url()));
	page.on('response', (r) => { if (r.status() >= 400) { erros.push(r.status() + ' ' + r.url()); } });
	return { ctx, page, erros };
}

async function conferirTextos(page, lang, rotulo) {
	const t = textos[lang];
	const r = await page.evaluate(() => ({
		lang: document.documentElement.lang,
		titulo: document.querySelector('h1').textContent.trim(),
		jogar: document.querySelector('#jogar').textContent.trim(),
		aviso: document.querySelector('[data-t="aviso_conteudo"]').textContent,
		idioma: document.querySelector('#idioma').textContent.trim(),
		destaques: document.querySelectorAll('.destaques li').length,
		capturas: Array.from(document.querySelectorAll('#capturas img')).map((i) => i.getAttribute('src')),
		svgs: document.querySelectorAll('h1 svg').length,
	}));
	ok(r.lang === (lang === 'pt_BR' ? 'pt-BR' : 'en'), rotulo + ': lang ' + r.lang);
	ok(r.titulo === t.titulo && r.svgs > 0, rotulo + ': título em fonte pixel');
	ok(r.jogar === t.botao_jogar, rotulo + ': botão ' + r.jogar);
	ok(r.aviso === t.aviso_conteudo, rotulo + ': aviso de conteúdo');
	ok(r.idioma === t.idioma_alternar, rotulo + ': seletor "' + r.idioma + '"');
	ok(r.destaques === t.destaques.length, rotulo + ': destaques');
	const luta = lang === 'pt_BR' ? '08_luta_pt.png' : '08_luta_en.png';
	ok(r.capturas.length >= 8 && r.capturas.some((s) => s.endsWith(luta)), rotulo + ': capturas (' + r.capturas.length + ', ' + luta + ')');
}

async function semRolagemLateral(page, rotulo) {
	const w = await page.evaluate(() => [document.documentElement.scrollWidth, innerWidth]);
	ok(w[0] <= w[1], rotulo + ': sem rolagem lateral (' + w[0] + '/' + w[1] + ')');
}

async function mostrarTudo(page) {
	await page.evaluate(async () => {
		document.querySelectorAll('img[loading="lazy"]').forEach((i) => { i.loading = 'eager'; });
		await Promise.all(Array.from(document.images).filter((i) => i.getAttribute('src')).map((i) => i.decode().catch(() => {})));
	});
}

(async () => {
	await new Promise((r) => server.listen(0, '127.0.0.1', r));
	const base = 'http://127.0.0.1:' + server.address().port + '/';
	const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
	try {
		// PT (navegador em português), desktop
		let s = await pagina(browser, base, { locale: 'pt-BR', viewport: { width: 1280, height: 800 } });
		await s.page.goto(base);
		await conferirTextos(s.page, 'pt_BR', 'PT');
		await mostrarTudo(s.page);
		const imgs = await s.page.evaluate(() => Array.from(document.images).filter((i) => i.getAttribute('src') && !i.naturalWidth).map((i) => i.src));
		ok(imgs.length === 0, 'PT: imagens carregadas' + (imgs.length ? ' (faltam ' + imgs.join(', ') + ')' : ''));
		const tr = await s.page.evaluate(() => { const v = document.querySelector('#video'); return { vis: !document.querySelector('#trailer').hidden, src: v.getAttribute('src'), pre: v.preload, poster: v.poster }; });
		const temTrailer = fs.existsSync(path.join(root, 'midia/trailer/ashford_trailer.mp4'));
		ok(tr.vis === temTrailer && (!temTrailer || (tr.pre === 'none' && tr.poster && tr.src.endsWith('ashford_trailer.mp4'))),
			'PT: trailer ' + (temTrailer ? 'presente (preload none, capa)' : 'ausente, seção escondida'));
		if (shots) { await s.page.screenshot({ path: path.join(shots, 't128_pt_desktop.png'), fullPage: true }); }
		ok(s.erros.length === 0, 'PT: sem erros' + (s.erros.length ? ' (' + s.erros.join(' | ') + ')' : ''));
		await s.ctx.close();

		// EN (navegador em inglês), troca para PT e memória da escolha
		s = await pagina(browser, base, { locale: 'en-US', viewport: { width: 1280, height: 800 } });
		await s.page.goto(base);
		await conferirTextos(s.page, 'en', 'EN');
		if (shots) { await mostrarTudo(s.page); await s.page.screenshot({ path: path.join(shots, 't128_en_desktop.png'), fullPage: true }); }
		if (temTrailer) {
			const src = await s.page.getAttribute('#video', 'src');
			const en = fs.existsSync(path.join(root, 'midia/trailer/ashford_trailer_en.mp4'));
			ok(src.endsWith(en ? 'ashford_trailer_en.mp4' : 'ashford_trailer.mp4'), 'EN: trailer ' + src);
		}
		await s.page.click('#idioma');
		await conferirTextos(s.page, 'pt_BR', 'EN→PT');
		await s.page.reload();
		await conferirTextos(s.page, 'pt_BR', 'EN→PT recarregada (escolha guardada)');
		await s.page.click('#idioma');
		ok(s.erros.length === 0, 'EN: sem erros' + (s.erros.length ? ' (' + s.erros.join(' | ') + ')' : ''));

		// JOGAR abre o jogo e leva o idioma
		await Promise.all([s.page.waitForURL(/\/jogar\/$/), s.page.click('#jogar')]);
		ok(await s.page.evaluate(() => localStorage.getItem('ashford_idioma')) === 'en', 'JOGAR: idioma guardado para o jogo (en)');
		await s.page.waitForSelector('#canvas', { timeout: 10000 });
		const carregou = await s.page.waitForFunction(() => {
			return !document.getElementById('status'); // a Godot remove a tela de carga ao iniciar
		}, null, { timeout: 90000 }).then(() => true, () => false);
		ok(carregou, 'JOGAR: abre /jogar/ e o jogo carrega');
		ok(s.erros.length === 0, 'JOGAR: sem erros' + (s.erros.length ? ' (' + s.erros.join(' | ') + ')' : ''));
		const sw = await s.page.evaluate(async () => {
			const r = await navigator.serviceWorker.getRegistration();
			return r ? r.scope : null;
		});
		ok(sw === null || sw.endsWith('/jogar/'), 'JOGAR: service worker do jogo no escopo /jogar/ (' + sw + ')');
		if (shots && carregou) { await s.page.waitForTimeout(3000); await s.page.screenshot({ path: path.join(shots, 't128_jogo.png') }); }
		await s.ctx.close();

		// Celular retrato e paisagem
		for (const [nome, vp] of [['retrato', { width: 390, height: 844 }], ['paisagem', { width: 844, height: 390 }]]) {
			s = await pagina(browser, base, { locale: 'pt-BR', viewport: vp, isMobile: true, hasTouch: true, deviceScaleFactor: 2 });
			await s.page.goto(base);
			await conferirTextos(s.page, 'pt_BR', 'celular ' + nome);
			await semRolagemLateral(s.page, 'celular ' + nome);
			const btn = await s.page.locator('#jogar').boundingBox();
			ok(btn && btn.y + btn.height <= vp.height, 'celular ' + nome + ': JOGAR visível sem rolar');
			if (shots) { await s.page.screenshot({ path: path.join(shots, 't128_celular_' + nome + '.png') }); }
			await s.ctx.close();
		}

		// App instalado (aberto na raiz, como quem instalou antes da T-128) vai direto ao jogo
		s = await pagina(browser, base, { locale: 'pt-BR' });
		await s.page.addInitScript(() => { Object.defineProperty(navigator, 'standalone', { get: () => true }); });
		await s.page.goto(base + 'index.html');
		await s.page.waitForURL(/\/jogar\/index\.html$/).catch(() => {});
		ok(/\/jogar\/index\.html$/.test(s.page.url()), 'app instalado: raiz abre o jogo');
		await s.ctx.close();

		// Manifesto do jogo: mesmo id de antes, escopo cobrindo a raiz
		const m = JSON.parse(fs.readFileSync(path.join(root, 'jogar/index.manifest.json'), 'utf8'));
		ok(m.id === '/index.html' && m.scope === '/' && m.start_url === './index.html', 'manifesto: id /index.html, escopo /, início no jogo');
		ok(fs.readFileSync(path.join(root, 'index.service.worker.js'), 'utf8').includes('unregister()'), 'worker da raiz aposenta o antigo');
	} finally {
		await browser.close();
		server.close();
	}
	console.log(falhas ? falhas + ' falha(s) na página.' : 'Página ok.');
	process.exit(falhas ? 1 : 0);
})().catch((e) => { console.error(e); server.close(); process.exit(1); });
