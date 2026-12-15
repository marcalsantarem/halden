/* T-128: o jogo saiu da raiz para /jogar/ (com o próprio service worker, escopo /jogar/).
   Este arquivo substitui o worker antigo da raiz, que guardava o jogo em cache em /index.html:
   não intercepta nada, apaga o cache antigo da raiz e se desregistra. Como o worker da Godot,
   só assume com o "update" que a tela de carga do jogo antigo manda (ou quando nenhuma aba usa o
   antigo); aí recarrega as abas, que caem na página nova (o app instalado segue para /jogar/). */
'use strict';

const ROOT_FILE = new URL('index.js', self.registration.scope).href;

self.addEventListener('message', (event) => {
	if (event.data === 'update' || event.data === 'claim') {
		self.skipWaiting();
	}
});

self.addEventListener('activate', (event) => {
	event.waitUntil((async () => {
		try {
			for (const key of await caches.keys()) {
				if (key.startsWith('Ashford-sw-cache-') && await (await caches.open(key)).match(ROOT_FILE)) {
					await caches.delete(key);
				}
			}
		} catch (e) {}
		await self.registration.unregister();
		const clients = await self.clients.matchAll({ type: 'window' });
		clients.forEach((c) => c.navigate(c.url).catch(() => {}));
	})());
});
