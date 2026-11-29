// Chamar a atenção de quem transmite quando a aba não está em foco (ela costuma estar em outra janela,
// compartilhando a tela): um bipe curto e, se permitido, uma notificação do sistema.

/** Pede permissão de notificação uma vez. Precisa ser chamado dentro de um clique. */
export function askAttentionPermission() {
  try {
    if (typeof Notification !== 'undefined' && Notification.permission === 'default') void Notification.requestPermission();
  } catch {
    // navegador sem suporte (ex.: iOS fora do app instalado)
  }
}

export function callAttention(title: string, body: string) {
  beep();
  try {
    if (typeof Notification === 'undefined' || Notification.permission !== 'granted' || document.visibilityState === 'visible') return;
    const n = new Notification(title, { body, tag: 'telao-pedido-encerrar', requireInteraction: true });
    n.onclick = () => {
      window.focus();
      n.close();
    };
  } catch {
    // Android Chrome só permite notificação via service worker: o bipe e o aviso na página bastam
  }
}

function beep() {
  try {
    const ctx = new AudioContext();
    const t = ctx.currentTime;
    for (const [i, f] of [880, 660, 880].entries()) {
      const o = ctx.createOscillator();
      const g = ctx.createGain();
      o.frequency.value = f;
      g.gain.setValueAtTime(0.0001, t + i * 0.22);
      g.gain.exponentialRampToValueAtTime(0.25, t + i * 0.22 + 0.02);
      g.gain.exponentialRampToValueAtTime(0.0001, t + i * 0.22 + 0.18);
      o.connect(g).connect(ctx.destination);
      o.start(t + i * 0.22);
      o.stop(t + i * 0.22 + 0.2);
    }
    setTimeout(() => void ctx.close(), 1000);
  } catch {
    // sem áudio
  }
}
