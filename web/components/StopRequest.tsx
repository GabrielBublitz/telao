'use client';

import { useEffect, useRef, useState } from 'react';

/** Segundos que faltam até `deadline` (Date.now() local), atualizado a cada segundo. */
export function useSecondsLeft(deadline: number | undefined) {
  const calc = () => (deadline ? Math.max(0, Math.ceil((deadline - Date.now()) / 1000)) : 0);
  const [left, setLeft] = useState(calc);
  useEffect(() => {
    setLeft(calc());
    if (!deadline) return;
    const t = setInterval(() => setLeft(calc()), 500);
    return () => clearInterval(t);
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [deadline]);
  return left;
}

/** Aviso para quem transmite: alguém pediu para encerrar. Sem resposta no prazo, o servidor encerra. */
export function StopRequestDialog({
  byName,
  what,
  deadline,
  onKeep,
  onStop,
}: {
  byName: string;
  /** O que será encerrado: "a sua transmissão", "a sua câmera" ou as duas. */
  what: string;
  deadline: number | undefined;
  onKeep: () => void;
  onStop: () => void;
}) {
  const left = useSecondsLeft(deadline);
  const keepRef = useRef<HTMLButtonElement>(null);

  useEffect(() => {
    keepRef.current?.focus();
  }, []);

  // Título da aba piscando: aparece na barra de tarefas / lista de abas enquanto a pessoa está em outra janela.
  useEffect(() => {
    const original = document.title;
    let on = false;
    const t = setInterval(() => {
      on = !on;
      document.title = on ? '⚠ Responda: pedido para encerrar' : original;
    }, 1000);
    return () => {
      clearInterval(t);
      document.title = original;
    };
  }, []);

  return (
    <div className="dialog-backdrop">
      <div className="dialog card" role="alertdialog" aria-modal="true" aria-labelledby="stopreq-title" aria-describedby="stopreq-text" data-testid="stop-request">
        <h2 id="stopreq-title" className="section-title" style={{ margin: 0 }}>
          Você ainda está aí?
        </h2>
        <p id="stopreq-text" style={{ margin: 0 }}>
          <b>{byName}</b> pediu para desligar {what}. Sem resposta, tudo será desligado em{' '}
          <b className="warn" data-testid="stop-request-left">
            {left} s
          </b>
          .
        </p>
        <div className="row" style={{ justifyContent: 'flex-end', gap: 8, flexWrap: 'wrap' }}>
          <button className="danger" onClick={onStop} data-testid="stop-request-stop">
            Desligar agora
          </button>
          <button ref={keepRef} onClick={onKeep} data-testid="stop-request-keep">
            Estou aqui, continuar
          </button>
        </div>
      </div>
    </div>
  );
}

/** Na lista "Ao vivo": contagem do pedido em andamento para a transmissão de outra pessoa. */
export function StopRequestCountdown({ byName, deadline }: { byName: string; deadline: number | undefined }) {
  const left = useSecondsLeft(deadline);
  return (
    <span className="small warn" title={`${byName} pediu para encerrar. Sem resposta, a tela e a câmera desligam em ${left} s.`}>
      {' '}
      · ⏳ encerra em {left} s
    </span>
  );
}
