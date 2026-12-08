// Fills the download cards from version.json and the server note from status.json (written by
// the game server every few seconds). Both are optional: the page works without them.
"use strict";

const OS_NAMES = { windows: "Windows", linux: "Linux", macos: "macOS" };

function detectOs() {
	const text = (navigator.userAgentData && navigator.userAgentData.platform) || navigator.platform || navigator.userAgent;
	if (/win/i.test(text)) return "windows";
	if (/mac|iphone|ipad/i.test(text)) return "macos";
	if (/linux|x11|cros/i.test(text)) return "linux";
	return "";
}

function megabytes(bytes) {
	return (bytes / 1048576).toFixed(0) + " MB";
}

function setAll(selector, text) {
	document.querySelectorAll(selector).forEach((node) => { node.textContent = text; });
}

async function loadVersion() {
	let info;
	try {
		const response = await fetch("version.json", { cache: "no-store" });
		if (!response.ok) throw new Error(response.status);
		info = await response.json();
	} catch (error) {
		document.querySelectorAll(".ticket").forEach((card) => card.classList.add("missing"));
		setAll("[data-file]", "fayl hali joylanmagan");
		return;
	}
	setAll("[data-version]", info.version);
	setAll("[data-date]", info.date || "");
	if (Array.isArray(info.changes) && info.changes.length) {
		const list = document.querySelector("[data-changes]");
		list.textContent = "";
		info.changes.forEach((line) => {
			const item = document.createElement("li");
			item.textContent = line;
			list.appendChild(item);
		});
	}
	const mine = detectOs();
	for (const os of Object.keys(OS_NAMES)) {
		const card = document.querySelector(`.ticket[data-os="${os}"]`);
		const file = info.files && info.files[os];
		if (!card) continue;
		if (!file) {
			card.classList.add("missing");
			card.querySelector("[data-file]").textContent = "tez orada";
			continue;
		}
		const link = card.querySelector("[data-link]");
		link.href = file.url;
		link.setAttribute("download", "");
		card.querySelector("[data-file]").textContent = `${file.name} · ${megabytes(file.size)}`;
		card.querySelector("[data-file]").title = "SHA-256: " + file.sha256;
		const alt = card.querySelector("[data-alt]");
		const portable = info.files[os + "_zip"];
		if (alt && portable) {
			alt.href = portable.url;
			const kind = portable.name.endsWith(".tar.gz") ? "boshqa distributivlar: .tar.gz" : "portativ .zip";
			alt.textContent = `${kind} · ${megabytes(portable.size)}`;
		} else if (alt) {
			alt.remove();
		}
		if (os === mine) {
			card.classList.add("mine");
			const main = document.getElementById("main-download");
			main.href = file.url;
			main.textContent = `${OS_NAMES[os]} uchun yuklab olish`;
			document.getElementById("main-download-note").innerHTML =
				`${megabytes(file.size)} · <a href="#yuklab-olish">boshqa tizimlar</a>`;
		}
	}
}

async function loadStatus() {
	const line = document.getElementById("server-line");
	const detail = document.getElementById("server-detail");
	try {
		const response = await fetch("status.json", { cache: "no-store" });
		if (!response.ok) throw new Error(response.status);
		const status = await response.json();
		const age = Date.now() / 1000 - status.updated;
		if (age > 60) throw new Error("stale");
		const players = status.players || [];
		line.innerHTML = `<span class="dot on"></span>Onlayn · ${players.length}/${status.slots} o‘yinchi`;
		const parts = [`Rejim: ${status.mode}`];
		if (status.running) parts.push(`${status.round}-raund · ${status.wins[0]}–${status.wins[1]}`);
		else parts.push("o‘yinchi kutilmoqda");
		if (players.length) parts.push("Serverda: " + players.map((p) => p.name).join(", "));
		parts.push(`Versiya ${status.version}`);
		detail.textContent = parts.join(" · ");
	} catch (error) {
		line.innerHTML = '<span class="dot off"></span>Server hozir javob bermayapti';
		detail.textContent = "Birozdan keyin qayta urinib ko‘ring.";
	}
}

function setupLightbox() {
	const box = document.getElementById("lightbox");
	const image = box.querySelector("img");
	document.querySelectorAll(".gallery a").forEach((link) => {
		link.addEventListener("click", (event) => {
			event.preventDefault();
			image.src = link.href;
			image.alt = link.querySelector("img").alt;
			box.hidden = false;
		});
	});
	box.addEventListener("click", () => { box.hidden = true; });
	document.addEventListener("keydown", (event) => { if (event.key === "Escape") box.hidden = true; });
}

loadVersion();
loadStatus();
setInterval(loadStatus, 15000);
setupLightbox();
