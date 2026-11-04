// Atualizacao do RemoteWork nos PCs. O painel le os instaladores do release no GitHub e guarda
// a versao liberada numa variavel do repositorio (o banco da Vercel some quando a funcao
// reinicia). O token do GitHub fica so no painel: os PCs recebem um link de download que vale
// poucos minutos.
import { createHash } from 'node:crypto';

const TOKEN = process.env.ATUALIZACAO_GITHUB_TOKEN;
const REPO = process.env.ATUALIZACAO_REPO || 'zztrevisan/hiperion-remotework';
const TAG = process.env.ATUALIZACAO_TAG || 'hiperion';
const API = (process.env.ATUALIZACAO_GITHUB_API || 'https://api.github.com').replace(/\/$/, '');
const VARIAVEL = 'HIPERION_LIBERADA';
const INSTALADOR = /^HiperionRemoteWork-[\w.-]+\.exe$/;

export const configurada = () => Boolean(TOKEN);

function github(caminho, opcoes = {}) {
  return fetch(API + caminho, {
    ...opcoes,
    headers: {
      Authorization: `Bearer ${TOKEN}`,
      Accept: 'application/vnd.github+json',
      'X-GitHub-Api-Version': '2022-11-28',
      'User-Agent': 'hiperion-painel',
      ...opcoes.headers,
    },
  });
}

async function lerResposta(resp, oQue) {
  if (!resp.ok) throw new Error(`GitHub (${oQue}): ${resp.status}`);
  return resp.json();
}

const doAsset = (a) => ({
  id: a.id,
  nome: a.name,
  tamanho: a.size,
  sha256: /^sha256:[0-9a-f]{64}$/.test(a.digest || '') ? a.digest.slice(7) : null,
  criadoEm: a.updated_at || a.created_at,
});

// Instaladores do RemoteWork no release, do mais novo para o mais antigo
export async function disponiveis() {
  const release = await lerResposta(await github(`/repos/${REPO}/releases/tags/${TAG}`), 'release');
  return release.assets.filter((a) => INSTALADOR.test(a.name)).map(doAsset)
    .sort((a, b) => b.criadoEm.localeCompare(a.criadoEm));
}

export async function liberada() {
  const resp = await github(`/repos/${REPO}/actions/variables/${VARIAVEL}`);
  if (resp.status === 404) return null;
  const { value } = await lerResposta(resp, 'variavel');
  try {
    const versao = JSON.parse(value);
    return versao && versao.id ? versao : null;
  } catch {
    return null;
  }
}

async function gravar(valor) {
  const corpo = JSON.stringify({ name: VARIAVEL, value: valor });
  const opcoes = { body: corpo, headers: { 'Content-Type': 'application/json' } };
  let resp = await github(`/repos/${REPO}/actions/variables/${VARIAVEL}`, { ...opcoes, method: 'PATCH' });
  if (resp.status === 404) resp = await github(`/repos/${REPO}/actions/variables`, { ...opcoes, method: 'POST' });
  if (!resp.ok) throw new Error(`GitHub (gravar variavel): ${resp.status}`);
}

// Link temporario do GitHub para baixar o instalador (o repositorio e privado)
export async function link(id) {
  const resp = await github(`/repos/${REPO}/releases/assets/${id}`, {
    headers: { Accept: 'application/octet-stream' }, redirect: 'manual',
  });
  const destino = resp.headers.get('location');
  if (resp.status >= 300 && resp.status < 400 && destino) return destino;
  throw new Error(`GitHub (link do instalador): ${resp.status}`);
}

// O GitHub informa o SHA-256 dos arquivos novos; para os antigos, calcula baixando
async function sha256De(id) {
  const resp = await fetch(await link(id));
  if (!resp.ok) throw new Error(`Download do instalador: ${resp.status}`);
  const hash = createHash('sha256');
  for await (const pedaco of resp.body) hash.update(pedaco);
  return hash.digest('hex');
}

// id null tira a liberacao. Devolve undefined se o instalador nao existe no release.
export async function liberar(id, quem) {
  if (id === null) {
    await gravar('{}');
    return null;
  }
  const instalador = (await disponiveis()).find((a) => a.id === id);
  if (!instalador) return undefined;
  const versao = {
    id,
    nome: instalador.nome,
    tamanho: instalador.tamanho,
    sha256: instalador.sha256 || await sha256De(id),
    liberadaEm: Math.floor(Date.now() / 1000),
    liberadaPor: quem,
  };
  await gravar(JSON.stringify(versao));
  return versao;
}
