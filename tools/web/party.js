// Connects the browsers of a party. PeerJS introduces them (free public server),
// after that they talk directly to each other. The host is connected to every
// guest. The game asks for news with take() and never waits for anything.
// See scripts/web_wire.gd for the other side.
(function () {
	const NAME = "honk-hop-party-";
	let peer = null, guests = {}, news = [], round = 0;

	const tell = (...what) => news.push(what);

	function open(id, ready) {
		close();
		const mine = ++round;
		const options = {
			config: {
				iceServers: [
					{ urls: "stun:stun.cloudflare.com:3478" },
					{ urls: "stun:stun.l.google.com:19302" },
					{ urls: ["turn:eu-0.turn.peerjs.com:3478", "turn:us-0.turn.peerjs.com:3478"], username: "peerjs", credential: "peerjsp" },
				],
			},
			...(window.honkServer || {}), // Only for tests.
		};
		peer = id ? new Peer(id, options) : new Peer(options);
		const p = peer, live = () => mine === round;
		p.on("open", () => { if (live() && ready) { ready(p); ready = null; } });
		p.on("error", (e) => {
			if (!live()) return;
			const why = { "unavailable-id": "taken", "peer-unavailable": "nobody", "browser-incompatible": "browser" }[e.type] || "server";
			// Once we're playing, the meeting server doesn't matter anymore.
			if (why === "server" && Object.keys(guests).length) return;
			tell("error", why);
		});
		// Lost the meeting server: go back, so more friends can join.
		p.on("disconnected", () => setTimeout(() => { if (live() && !p.destroyed && p.disconnected) p.reconnect(); }, 2000));
		return live;
	}

	function watch(link, live) {
		const id = link.peer;
		link.on("open", () => { if (live()) { guests[id] = link; tell("join", id); } });
		link.on("data", (text) => { if (live() && typeof text === "string") tell("data", id, text); });
		const left = () => { if (live() && guests[id] === link) { delete guests[id]; tell("left", id); } };
		link.on("close", left);
		link.on("error", left);
	}

	function close() {
		round++;
		if (peer) peer.destroy();
		peer = null;
		guests = {};
		news = [];
	}

	const how = { reliable: true, serialization: "json" };
	window.honkParty = {
		host(code) {
			const live = open(NAME + code, () => tell("open"));
			peer.on("connection", (link) => watch(link, live));
		},
		join(code) {
			const live = open(null, (p) => {
				const link = p.connect(NAME + code, how);
				watch(link, live);
				setTimeout(() => { if (live() && !guests[link.peer]) tell("error", "blocked"); }, 15000);
			});
		},
		send(id, text) { const link = guests[id]; if (link && link.open) link.send(text); },
		drop(id) { const link = guests[id]; if (link) { delete guests[id]; setTimeout(() => link.close(), 300); } },
		close,
		take() { if (!news.length) return ""; const out = JSON.stringify(news); news = []; return out; },
		// The code in a link like .../honk-hop/?party=12345
		invited() { return (new URLSearchParams(location.search).get("party") || "").replace(/\D/g, "").slice(0, 5); },
		share(code) {
			const url = location.origin + location.pathname + "?party=" + code;
			if (navigator.share && matchMedia("(pointer: coarse)").matches) {
				navigator.share({ title: "Honk Hop Racers", text: "Race me! Party code: " + code, url }).catch(() => {});
				return "shared";
			}
			if (navigator.clipboard) { navigator.clipboard.writeText(url).catch(() => {}); return "copied"; }
			return "";
		},
	};
	addEventListener("pagehide", () => { if (peer) peer.destroy(); });
})();
