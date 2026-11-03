// Teste do relatorio mensal, com banco temporario.
import { spawn } from 'node:child_process';
import { mkdtempSync, rmSync } from 'node:fs';
import { randomBytes, createHmac } from 'node:crypto';
import { join } from 'node:path';
import { tmpdir } from 'node:os';
import { fileURLToPath } from 'node:url';
import assert from 'node:assert/strict';

const SERVIDOR = fileURLToPath(new URL('../server.js', import.meta.url));
const pasta = mkdtempSync(join(tmpdir(), 'painel-'));
const senha = randomBytes(12).toString('hex');
const segredo = randomBytes(16).toString('hex');
const porta = 18103;
const srv = spawn(process.execPath, [SERVIDOR], {
  env: { ...process.env, PORTA: porta, MONITOR_SEGREDO: segredo, PAINEL_SENHA: senha, BANCO: join(pasta, 'm.db') }, stdio: 'ignore',
});
const base = `http://127.0.0.1:${porta}`;
const passou = [];
const ok = (t) => passou.push(t);

async function api(caminho, cookie, metodo = 'GET', corpo) {
  return fetch(base + caminho, {
    method: metodo, headers: { Cookie: cookie || '', 'Content-Type': 'application/json' },
    body: corpo !== undefined ? JSON.stringify(corpo) : undefined,
  });
}
const entrar = async (usuario, s) => (await api('/api/entrar', '', 'POST', { usuario, senha: s })).headers.get('set-cookie').split(';')[0];
const sinal = (pc, funcionario) => fetch(`${base}/api/sinal`, {
  method: 'POST', headers: { Authorization: `Bearer ${createHmac('sha256', segredo).update(pc.toLowerCase()).digest('hex')}` },
  body: JSON.stringify({ pc, funcionario, conectado: true, ocioso: 5 }),
});

try {
  for (let i = 0; i < 50; i++) {
    try { if ((await fetch(`${base}/saude`)).ok) break; } catch { await new Promise((r) => setTimeout(r, 100)); }
  }
  await sinal('PC-01', 'Ana');
  await sinal('PC-02', '=CMD("calc")');
  const admin = await entrar('admin', senha);
  const s1 = randomBytes(12).toString('hex');
  await api('/api/usuarios', admin, 'POST', { usuario: 'ana', nome: 'Ana', senha: s1, pc: 'PC-01' });
  const ana = await entrar('ana', s1);
  const hoje = (await (await api('/api/meu', ana)).json()).hoje;
  const mes = hoje.slice(0, 7);
  await api('/api/almoco', ana, 'POST', { iniciar: true });
  await api('/api/almoco', ana, 'POST', { iniciar: false });
  await api('/api/justificativas', ana, 'POST', { dia: hoje, minutos: 30, motivo: 'Consulta' });
  await api('/api/justificativas', ana, 'POST', { dia: hoje, minutos: 10, motivo: 'Internet' });
  const pend = (await (await api('/api/justificativas', admin)).json()).justificativas;
  await api(`/api/justificativas/${pend[0].id}/decisao`, admin, 'POST', { aprovada: true });

  assert.equal((await api('/relatorio', '')).status, 401);
  assert.equal((await api('/relatorio', ana)).status, 403);
  assert.equal((await api(`/api/relatorio.csv?mes=${mes}`, ana)).status, 403); ok('so administrador ve o relatorio');
  assert.equal((await api('/relatorio', admin)).status, 200); ok('pagina abre para o administrador');
  assert.equal((await api('/api/relatorio?mes=2026-13', admin)).status, 400); ok('mes invalido recusado');

  const dados = await (await api(`/api/relatorio?mes=${mes}`, admin)).json();
  assert.equal(dados.linhas.length, 2);
  const linha = dados.linhas.find((l) => l.pc === 'PC-01');
  assert.equal(linha.diasRemotos, 1);
  assert.equal(linha.justificado, 1800);
  assert.equal(linha.aprovadas, 1); assert.equal(linha.pendentes, 1); assert.equal(linha.recusadas, 0);
  assert.ok(linha.almoco >= 0); ok('totais do mes conferem');
  assert.equal((await (await api('/api/relatorio?mes=2001-01', admin)).json()).linhas.length, 0); ok('mes sem dados vem vazio');

  const csv = await api(`/api/relatorio.csv?mes=${mes}`, admin);
  assert.match(csv.headers.get('content-type'), /text\/csv/);
  assert.match(csv.headers.get('content-disposition'), new RegExp(`relatorio-${mes}\\.csv`));
  const bytes = Buffer.from(await csv.arrayBuffer());
  assert.deepEqual([...bytes.subarray(0, 3)], [0xef, 0xbb, 0xbf]); ok('planilha com acentos para o Excel');
  const texto = bytes.toString('utf8').slice(1);
  assert.match(texto.split('\r\n')[0], /^Funcionário;PC;Dias com acesso remoto/);
  assert.match(texto, /^Ana;PC-01;1;/m);
  assert.match(texto, /0,50;/); ok('linha e horas no formato brasileiro');
  assert.ok(!/^=CMD/m.test(texto) && /'=CMD/.test(texto)); ok('nome com formula nao vira formula');

  console.log(`relatorio: ${passou.length} ok`);
} finally {
  srv.kill();
  await new Promise((r) => setTimeout(r, 300));
  rmSync(pasta, { recursive: true, force: true });
}
