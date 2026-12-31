---
name: xpz-llm-delegate
description: Permite ao agente principal delegar tarefas menores, pedir segunda opinião ou conduzir revisão por pares/peer review de plano/design por painel multi-modelo via opencode, Codex, Claude Code (Opus 4.8), GitHub Copilot CLI, Gemini CLI, Antigravity CLI ou Grok CLI; ao receber "revisão por pares", carregar esta skill, perguntar revisores preferidos se não houver lista resolvida (cascata preferred-reviewers.<orquestrador>.json → machine), não presumir assinatura externa e nunca rotular parecer solo como revisão por pares; acionamento sempre humano
---

# xpz-llm-delegate

Permite ao agente principal (forte) **delegar tarefas menores** ou **pedir segunda
opinião** a um LLM secundário, sem ceder a ele o juízo das decisões complexas. A
delegação é uma **ferramenta dirigida pelo humano**: nunca é acionada automaticamente
pelo agente — só a pedido do usuário ou com a concordância explícita dele a uma
sugestão.

> **Aviso de leitura (arquivo > 46 KB):** este `SKILL.md` excede 46.080 bytes e pode truncar numa leitura única. Se truncar, leia as seções críticas abaixo antes de agir.
> - **Invariantes críticas:** acionamento sempre humano; nunca enviar payload sensível sem passar por `Resolve-LlmDelegateAuthorization.ps1`; nunca rotular parecer solo/família única como `revisão por pares` (piso ≥ 2 famílias distintas + recibo); usar comando atômico com `-MessagePath <arquivo>` (evita limite ~32 KB e hang de stdin).
> - **Mapa de seções críticas (após 46 KB):** `## Forma canônica de invocação dos adapters`, `## MANUSCRITO/PROMPT PARA REVISORES`, `## WORKFLOW (uma delegação)`, `## LIMITE CONHECIDO — ...` (stdin, ~32 KB, HTTP 429, ambiente isolado, worktree), `## BACKENDS`.

Os motores de delegação (backends) ativos são: o **opencode** (backend #1, agêntico), o
**Codex** (backend #2, `codex exec`, usando o default da própria ferramenta quando `-Model` é omitido), o **Claude Code**
(backend #3, `claude -p` com Opus 4.8 por padrão no adapter; o gate não herda esse default), o **GitHub Copilot CLI**
(backend #4, `copilot -p`), o **Gemini CLI** (backend #5, `gemini -p`), o **Antigravity CLI**
(backend #6, `agy -p`) e o **Grok CLI** (backend #7, `grok`, transporte file-prompt). A skill é **backend-agnóstica**:
o núcleo (classificação de localidade, política de confidencialidade por KB, validação de
saída) é o mesmo para todos; cada backend só contribui seu **adapter de invocação** e seu
**resolvedor de localidade**. O backend é distinguido pelo script que se chama
(`Invoke-Codex`, `Invoke-OpenCode`, `Invoke-ClaudeCode`, `Invoke-Copilot`, `Invoke-Gemini`, `Invoke-Antigravity` ou `Invoke-Grok`) e pelo parâmetro `-Backend`
do gate — **nunca** pela chave de modelo na política (ver `## ANATOMIA`).

> <!-- backend-parity: ignore --> **Nota de separação conceitual**: O registro do Antigravity como ferramenta de agente gerenciada pela skill `xpz-skills-setup` trata da detecção de instalação, do manifesto de skills (`~/.gemini/config/skills.json` no Windows; `~/.gemini/config/skills/`) e instrucionais globais do Antigravity. Não se confunde com os backends `gemini -p` (backend #5) e Antigravity CLI `agy -p` (backend #6) desta skill, que atuam como adapters de delegação a LLM de forma isolada.

Esta skill é transversal — opera tanto na **raiz de desenvolvimento das skills XPZ**
quanto, com regras mais estreitas, em sessão dentro de uma **pasta paralela de KB**.
Ela não manipula XPZ/XML; o prefixo `xpz-` é marcador de família, como em
`xpz-skills-setup`.

Este mecanismo sustenta a **revisão por pares** — submeter um manuscrito a um painel de
revisores de modelos distintos, que pensam por si e leem as fontes. A **metodologia genérica**
e a régua de convergência são normativas em [`15-revisao-por-pares.md`](../15-revisao-por-pares.md);
o caso **pré-push** dela é o painel de [`14-revisao-pre-push-reforcada.md`](../14-revisao-pre-push-reforcada.md).
Os documentos guardam a metodologia/política; esta skill guarda o mecanismo de delegação.

---

## CONTRATO DE ENTRADA — REVISÃO POR PARES

Quando o usuário pedir `revisão por pares`, `peer review`, `painel multi-modelo` ou
`validar plano multi-modelo`, esta skill deve ser carregada e aplicada antes de responder.
Não trate esses termos como sinônimo de parecer crítico solo.

Regra prática para o agente consumidor:

1. Ler este `SKILL.md` e, quando disponível no repositório de origem/instalação, a
   metodologia [`15-revisao-por-pares.md`](../15-revisao-por-pares.md). Mesmo sem o `15`,
   os passos 2-7 abaixo são o contrato mínimo para não rotular parecer solo como revisão
   por pares.
2. Resolver a lista de revisores preferidos rodando `Resolve-LlmDelegatePreferredReviewers.ps1` com `-Orchestrator` do harness atual (`cursor|claude-code|codex|opencode|antigravity`). A curadoria vive **fora do repositório** em `%LOCALAPPDATA%\xpz-llm-delegate\`: cascata `preferred-reviewers.<orchestrator>.json` (schema 3) → fallback `preferred-reviewers.json` (machine, schema 3). Ficheiro efetivo ilegível ou `schemaVersion` ≠ 3 → fail-closed (exit 2), **sem** cair no nível seguinte. **Não** procurar esses paths no repo (`Glob`/`find`/`ls`/`Grep`) — a busca no repositório sempre dá vazio; a **única** fonte de verdade é o envelope do resolvedor (`hasPreferences`, `preferenceSource`, `effectivePreferredPath`). O mesmo vale para o `capabilities.json` (mesmo diretório machine-level).
3. Se não houver lista (`hasPreferences=false`), perguntar ao usuário quais ferramentas/modelos ele tem disponíveis ou
   prefere, usando nomes reconhecíveis: `Claude Code`, `opencode/Ollama Cloud`, `Codex`,
   `Copilot`, `Gemini`, `Antigravity CLI`, `Grok CLI`, ou subagente nativo da ferramenta atual. A pergunta deve calibrar
   preferência humana, não enumerar tudo que está instalado como menu prescritivo. Backend
   detectado sem preferência registrada deve aparecer como "detectado; confirme se quer usar",
   nunca como recomendação implícita. Não sugerir "caminho mais simples" com serviço externo
   sem preferência confirmada. Se a conversa já registrar ferramentas preferidas do usuário,
   use esse contexto antes de citar alternativas genéricas. Não presumir assinatura de Gemini,
   Copilot, Codex cloud ou qualquer serviço externo sem confirmação ou preferência registrada.
   Depois que o usuário escolher revisores para a rodada sem lista preferida, oferecer salvar
   **essa seleção já feita** via `Set-LlmDelegatePreferredReviewers.ps1` (`-Scope machine` ou `-Scope orchestrator`); não
   confundir essa oferta com autorização por KB.
4. Incluir subagente nativo quando fizer sentido: titular `type=orchestrator-native-subagent`, `backend=orchestrator-native`; participa com o Criador do Modelo de
   `targetModelKey` (não usa a ferramenta corrente como família do piso), **não** entra no `ReviewersJson` do dispatcher CLI (leak nativo) e não substitui sozinho
   o piso se for o único criador no painel.
5. Rodar o gate de autorização por destino e o piso de diversidade antes de consultar revisores.
   Se o harness roda comandos em ambiente isolado (ou não se sabe), checar também, nesse mesmo
   ambiente, se os CLIs titulares são utilizáveis; se algum falhar, não despachar o painel dali.
   Ver `## LIMITE CONHECIDO — AMBIENTE ISOLADO DO HARNESS (CLI CADASTRADO ≠ CLI UTILIZÁVEL)`.
6. Antes do recibo final, rodar `Resolve-LlmDelegatePeerReviewCloseout.ps1` com `-PreferredReviewersSnapshotJson` (envelope completo do `Resolve-` no início da rodada) quando havia preferidos. Se a rodada
   começou sem lista resolvida e o usuário escolheu revisores manualmente, o
   closeout deve bloquear enquanto a oferta de salvar essa seleção não tiver sido feita. Se
   havia lista preferida resolvida, o closeout deve receber o estado final de cada
   revisor preferido da rodada; preferido não pode virar pool opcional silencioso. Ao **autorar**
   a versão consolidada (vN+1), passar `-VNextState pendingResubmission` — o closeout bloqueia
   até `resubmitted` ou declínio auditado (`resubmissionDeclinedByHuman` + `-ResubmissionDeclinedBy`
   + `-ResubmissionDeclineReason` + `-RoundId`). **Dois subcasos do mesmo `resubmissionDeclinedByHuman`**
   distinguem-se pelo `-ResubmissionDeclineReason`: (a) **congelamento do design** — o humano decide
   parar de iterar no papel e transferir a prova para implementação/self-test (motivo ex.: `"prova
   transferida para implementação/self-test"`; ver `15-revisao-por-pares.md`, seção `## Quando o design
   estabiliza: congelar o papel e migrar para o código`); (b) **abandono** do ciclo sem substituto de
   prova. Em ambos o estado **não** é `resubmitted` — a vN+1 não foi revisada pelo painel.
7. Só usar o rótulo `revisão por pares` se houver painel válido (≥2 famílias efetivamente
   consultadas) e recibo mínimo: arquivos lidos, manuscrito/prompt, revisores, famílias,
   resultado do piso, vereditos e o estado da vN+1 (`vNextState`). Sem isso, rotular como
   `parecer solo` ou `segunda opinião (N)`.

Resposta em menos de 30 segundos desde o pedido é evidência de que revisão por pares real não
aconteceu, salvo quando o agente estiver apenas reportando painel anterior identificável por
recibo/livro-razão.

---

## GUIDELINE

- **Acionamento só humano.** Nunca invocar um subagente por conta própria. O agente
  pode **sugerir** delegar; só executa após pedido ou concordância explícita do usuário.
- **O agente forte mantém o juízo.** Nunca delegar decisão estrutural GeneXus
  (classificação de risco de objeto, segurança de import, juízo de família/tipo,
  veredito de gate). Isso fica sempre com o agente principal — ver `## O QUE NÃO DELEGAR`.
- **Validar a saída do subagente.** Toda saída de tarefa delegada é insumo, não verdade.
  O agente forte revisa antes de usar. Modelos fracos não são confiáveis como **piloto
  solo** de conteúdo GeneXus (ver `README.md`, regra de modelos de linguagem); como **voz**
  num painel de revisão por pares são admissíveis (nunca decisivos sozinhos).
- **Confidencialidade por gate determinístico.** Antes de enviar qualquer payload a um
  modelo, classificar o payload (`kb-sensitive` ou `public`) e passar por
  `Resolve-LlmDelegateAuthorization.ps1`. Conteúdo de KB só vai a modelo externo com
  autorização; conteúdo público é livre — ver `## CONFIDENCIALIDADE`.
- **Anunciar o destino.** Mesmo com autorização durável, declarar ao usuário para qual
  modelo (e se local ou externo) o conteúdo está indo a cada uso.
- **Recusa não é o padrão; autorização é.** Para payload sensível a modelo externo sem
  política durável, o gate devolve `ask` — o agente pede autorização explícita e oferece
  **persistir** a escolha no arquivo de política da KB (liberação durável). Em **revisão por
  pares**, os `ask` que faltam para o **piso de diversidade** (≥2 famílias) são apresentados
  **juntos** para uma decisão humana única (anunciando destinos + sensibilidade), **nunca**
  descartados em silêncio — o gate continua decidindo **por destino**. Ver
  `Resolve-LlmDelegatePanelDiversity.ps1` e [`15-revisao-por-pares.md`](../15-revisao-por-pares.md).
- **Não confiar no relógio nem em fatos reportados pelo subagente.** Timestamps,
  contagens e afirmações vindas do modelo secundário podem ser alucinados; validar.

## CONTEXTOS DE USO (uma coisa não atrapalha a outra)

| Contexto | Classe de dado típica | Regra |
|---|---|---|
| Raiz de desenvolvimento das skills XPZ | público (diff do repo, molde sanitizado, README) | externo liberado; é o caso nobre da **diversidade de modelo** (segunda opinião na revisão pré-push) — externo é até desejável, pois diversidade quer um modelo diferente do principal |
| Sessão dentro de pasta paralela de KB | sensível (conteúdo real de KB, `ObjetosDaKbEmXml`, XML) | externo exige autorização (gate); preferir modelo local; o subagente agêntico **não** tem proteção nativa de leitura na pasta paralela — ver `## CONFIDENCIALIDADE` |

A revisão pré-push (`13-revisao-pre-push.md`) **não** se aplica a pastas paralelas. O caso
de diversidade de modelo vive na raiz de desenvolvimento, não na pasta paralela. (A validação
pré-push do **estado** de uma pasta paralela de KB — gates mecânicos antes do push dessa KB — é
a skill [`xpz-kb-parallel-pre-push`](../xpz-kb-parallel-pre-push/SKILL.md): rotina distinta da do
`13` e que **não** usa este mecanismo de delegação.)

## ANATOMIA (cada parte faz o quê, e qual eixo governa)

A skill separa **quatro eixos independentes** (formalizados nos 4 substantivos conceituais da taxonomia). Confundi-los gera erro (ex.: namespear a política pelo backend abre brecha de confidencialidade; usar o provedor de destino no piso de diversidade gera subcontagem). A tabela completa dos 4 substantivos (Backend/Harness, Provedor de Destino, Criador do Modelo, Família do Modelo — o que cada um define, quem governa e exemplos) mora em [`15-revisao-por-pares.md`](../15-revisao-por-pares.md) (dono da metodologia); não duplicar aqui.

> **Nota de mapeamento no código:** Nos scripts e contratos JSON legados, a propriedade `family` e a função `Get-LlmDelegateTargetFamily` representam o **Criador do Modelo** (substantivo #3). A "Família do Modelo" (#4) é categoria descritiva e não é resolvida mecanicamente. O gate de confidencialidade deriva o provedor de destino diretamente do prefixo cru da chave de modelo (`targetModelKey`), nunca da função de criador.

**Invariante de destino (a regra que evita o erro):** a chave de modelo no gate e na
política é o **`provider/modelo` de DESTINO** — para onde o tráfego vai. Adapters diferentes
que enviam para o **mesmo** provider normalizam para a **mesma** chave; o backend/adapter
**nunca** entra na chave. Por isso o Codex com `gpt-5.5` explícito ou derivado da config (que vai para a OpenAI) casa a chave
`openai/gpt-5.5` e é governado pelas **mesmas** regras `openai/*` que o opencode — não por uma
chave `codex/*`. Namespear por adapter faria uma regra `openai/*: deny-external` deixar o
Codex passar: brecha silenciosa no eixo que o gate existe para proteger. Pelo mesmo motivo,
Claude Code com Opus 4.8 casa `anthropic/claude-opus-4-8`, nunca `claude-code/*`.
GitHub Copilot CLI casa `github-copilot/<modelo>` (ex.: `github-copilot/auto`),
nunca `openai/*`, porque o destino operacional é o serviço Copilot. Gemini CLI casa
`google/<modelo>` (ex.: `google/gemini-3-flash-preview`). Antigravity CLI casa `antigravity/<modelo>` (ex.: `antigravity/gemini-3.6-flash-high`). Grok CLI casa
`grok/<modelo>` (ex.: `grok/grok-4.7`); não existe prefixo `cursor/` nem `xai/` na política, e o
`grok/` é retirado antes do `--model` no adapter (destino ≠ argv).

Mapa de responsabilidade por componente (em `scripts/`, na raiz):

| Componente | Governa | Não faz |
|---|---|---|
| `Invoke-*` / `Start-*Job` (adapter) | **como** o prompt é enviado (mecânica do motor) | não decide destino nem confidencialidade |
| `Resolve-OpenCodeModelLocality` / `Resolve-CodexModelLocality` / `Resolve-ClaudeCodeModelLocality` / `Resolve-CopilotModelLocality` / `Resolve-GeminiModelLocality` / `Resolve-AntigravityModelLocality` / `Resolve-GrokModelLocality` | traduz a invocação → **`provider/modelo` de destino** (`canonicalModel`) + local/external | não lê o payload |
| `Resolve-LlmDelegateAuthorization` (gate) | veredito allow/ask/deny por destino + sensibilidade + política | não envia nada; seleciona o resolvedor por `-Backend` |
| `llm-delegation-policy.json` (política por-KB; nome legado `opencode-delegation-policy.json` ainda aceito) | autorização durável por **chave de destino** | não conhece o adapter |

## CONFIDENCIALIDADE

A classificação **local vs externo é determinística**, lida da config do backend pelo
`baseURL`/`base_url` do provider de destino (loopback ⇒ local; caso contrário ⇒ externo).
No opencode vem da config JSON; provedores cloud conhecidos (`ollama-cloud/*`,
`opencode-go/*`) são classificados como externos mesmo quando a config local não está legível.
No Codex, a classificação vem da `config.toml` (`model`, `model_providers`/`profiles`) ou
das flags `--oss`/`--local-provider`; quando `-Model` é omitido, vale o default do próprio Codex/config.
No Claude Code, modelos Claude explícitos são tratados como destino Anthropic externo;
`opus` é normalizado conservadoramente para `anthropic/claude-opus-4-8`, e aliases não
mapeados ficam `unknown`. O default Opus 4.8 é do adapter (`Invoke-ClaudeCode.ps1` sem
`-Model` envia `claude-opus-4-8`); o gate não preenche esse default: com payload
`kb-sensitive` e `-Model` omitido, devolve `ask` e destino irresolvível. Para usar o
default no gate, passe `-Model opus` ou `claude-opus-4-8`.
No Copilot CLI, o destino é sempre externo e normalizado para `github-copilot/<modelo>`.
No Gemini CLI, o destino é sempre externo e normalizado para `google/<modelo>`.
No Antigravity CLI, o destino é sempre externo e normalizado para `antigravity/<modelo>`.
No Grok CLI, o destino é sempre externo e normalizado para `grok/<modelo>` (gateway: login cursor.com **ou** `XAI_API_KEY`). A política v1 é **tudo-ou-nada** em `grok/*`: autorizar libera de uma vez todos os criadores que o mapa do D2map reconhece; não há chaves finas `grok/<criador>` nesta versão.
Já a pergunta *"este payload é sensível?"* **não** é determinística — ancora no
**contexto/origem**, não em varrer o texto. Não há selo técnico: o que segura é gatilho
humano + gate + contrato.

Dois eixos independentes:

1. **Tipo de tarefa** (governa confiabilidade): mecânica/segunda-opinião pode ir a modelo
   secundário; juízo GeneXus, não.
2. **Sensibilidade do payload** (governa confidencialidade): conteúdo de KB → só modelo
   local, salvo autorização; texto público → externo livre.

Scripts do gate (em `scripts/`, na raiz do repositório):

- `Resolve-OpenCodeModelLocality.ps1 -Model <provider/modelo>` → JSON `{ locality: local|external|unknown, baseUrl, reason }`. Backend opencode; `ollama-cloud/*` e `opencode-go/*` são externos conhecidos mesmo sem config legível.
- `Resolve-CodexModelLocality.ps1 [-Model <m>] [-Oss] [-LocalProvider <ollama|lmstudio>] [-Profile <id>]` → JSON `{ locality, baseUrl, canonicalModel, reason }`. Backend codex; quando `-Model` é omitido, tenta derivar o modelo do `config.toml`; `canonicalModel` é a chave de destino (ex.: `openai/gpt-5.5`).
- `Resolve-ClaudeCodeModelLocality.ps1 [-Model <m>]` → JSON `{ locality, canonicalModel, reason }`. Backend Claude Code; `opus` e `claude-opus-4-8` casam `anthropic/claude-opus-4-8`.
- `Resolve-CopilotModelLocality.ps1 [-Model <m>]` → JSON `{ locality, canonicalModel, reason }`. Backend Copilot; `canonicalModel` casa `github-copilot/<modelo>`.
- `Resolve-GeminiModelLocality.ps1 [-Model <m>]` → JSON `{ locality, canonicalModel, reason }`. Backend Gemini; `canonicalModel` casa `google/<modelo>`.
- `Resolve-AntigravityModelLocality.ps1 [-Model <m>]` → JSON `{ locality, canonicalModel, reason }`. Backend Antigravity; `canonicalModel` casa `antigravity/<modelo>`.
- `Resolve-GrokModelLocality.ps1 -Model <m>` → JSON `{ locality, canonicalModel, reason }`. Backend Grok; `-Model` é obrigatório, `grok/<id>` é preservado em `canonicalModel`, `locality` é sempre `external`; `auto`, `default` e vazio são recusados fail-closed (o default implícito do CLI furaria a política).
- `Resolve-OrchestratorNativeModelLocality.ps1 [-Model <m>]` → JSON `{ locality, canonicalModel, reason }`. Backend `orchestrator-native` (subagente nativo); shape idêntico ao Antigravity; **nunca** `local`.
- `Resolve-LlmDelegateAuthorization.ps1 [-Model <m>] -PayloadSensitivity <kb-sensitive|public> [-Backend <opencode|codex|claude-code|copilot|gemini|antigravity|grok|orchestrator-native>] [-Oss] [-LocalProvider <p>] [-Profile <id>] [-ConfigPath <opencode.json|config.toml>] [-PolicyPath <json>] [-ParallelKbRoot <dir>]` → JSON `{ verdict: allow|ask|deny, targetModelKey, policyNameStatus, ... }`. Núcleo backend-agnóstico; seleciona o resolvedor por `-Backend` e casa a política pela chave de destino. `-ConfigPath` é repassado ao resolvedor de localidade (config do backend: `opencode.json` no opencode, `config.toml` no codex). Com `-ParallelKbRoot` (e sem `-PolicyPath`), descobre a política pelo nome canônico com fallback ao legado e reporta `policyNameStatus`; `-PolicyPath` explícito prevalece.

Lógica do gate:

```
payload = public                  -> allow  (qualquer modelo)
payload = kb-sensitive:
    localidade local              -> allow  (dado não sai da máquina)
    localidade external/unknown   -> política por-KB:
        allow-external            -> allow  (anunciar destino)
        deny-external             -> deny
        ask / não definido        -> ask    (autorização explícita do usuário)
```

## ARQUIVO DE POLÍTICA POR KB

Nome canônico: `llm-delegation-policy.json` na raiz da pasta paralela da KB (criado/ofertado
pelo `xpz-kb-parallel-setup`, ou ao persistir uma autorização). O nome legado
`opencode-delegation-policy.json` — herdado de quando só existia o backend opencode —
permanece aceito **indefinidamente** para retrocompatibilidade; o arquivo governa **todos** os
backends pela chave de destino, então o nome de um backend específico é apenas histórico.
`scripts/Resolve-LlmDelegationPolicyPath.ps1 -ParallelKbRoot <raiz>` resolve o caminho efetivo
(canônico com fallback ao legado) e devolve `status` `new|legacy|both|none`; o gate aceita
`-ParallelKbRoot` e usa esse resolvedor quando `-PolicyPath` é omitido. Granularidade fina por
`provider/modelo`, com curinga de provider e default. Ausente ⇒ comportamento `ask`.

```json
{
  "schemaVersion": 1,
  "defaultExternal": "ask",
  "models": {
    "openai/gpt-5.4": "allow-external",
    "ollama-cloud/*": "deny-external"
  }
}
```

Resolução do modelo na política: chave exata → curinga `provider/*` → curinga `*` →
`defaultExternal` → `ask` (quando não há arquivo). Valores válidos por entrada:
`allow-external`, `deny-external`, `ask`.

A chave é sempre o **provider de destino** (ver `## ANATOMIA`), não o backend. O Codex com
`gpt-5.5` casa `openai/gpt-5.5` / `openai/*` — as **mesmas** entradas que governam o opencode
quando manda para a OpenAI. Não existe (nem deve existir) prefixo `codex/` na política.
O Claude Code com Opus 4.8 casa `anthropic/claude-opus-4-8` / `anthropic/*`; não existe
prefixo `claude-code/` na política.
O Copilot CLI casa `github-copilot/auto` / `github-copilot/*`; não existe prefixo
`copilot/` na política. O Gemini CLI casa `google/gemini-3-flash-preview` / `google/*`;
não existe prefixo `gemini/` na política. Antigravity CLI e Grok CLI são os backends em que
a chave de política usa o prefixo do adapter: Antigravity casa `antigravity/<modelo>` /
`antigravity/*` — **não** `google/*`, mesmo quando o modelo subjacente for Gemini — e Grok casa
`grok/<modelo>` / `grok/*` — **não** `cursor/*` nem `xai/*`, mesmo quando o modelo subjacente for
de outro criador; não existem prefixos `agy/`, `cursor/` ou `xai/` na política.

## O QUE NÃO DELEGAR

Fica sempre com o agente forte (nunca no subagente):

- Classificação de risco/família/tipo de objeto GeneXus
- Decisão de segurança de import/build e veredito de qualquer gate
- Interpretação de Source/Rules/Events para decisão de empacotamento
- Qualquer decisão que vire ação de escrita na KB ou no repositório

## TAREFAS DELEGÁVEIS (sugestões iniciais, não exaustivas)

- Resumir um log longo / saída verbosa
- Reformatar ou normalizar texto
- Rascunhar mensagem de commit a partir de um diff
- Tradução das seções `Español`/`English` do `README.md` (trabalho recorrente)
- **Segunda opinião de modelo distinto** na revisão semântica pré-push (diversidade de
  modelo do `13`) — payload público (diff/`.md` do repo)
- Transformações mecânicas de texto que o agente forte valida depois

---

## TRIGGERS

Use esta skill para:
- Delegar uma tarefa menor a um LLM secundário, a pedido do usuário ou com a concordância
  dele a uma sugestão
- Pedir segunda opinião de um modelo distinto (ex.: diversidade de modelo na revisão pré-push)
- Conduzir uma **revisão por pares** de um plano/design — montar um painel multi-modelo e ofertar a composição conforme os modelos/backends disponíveis na máquina (gatilhos: "revisão por pares", "peer review", "painel de modelos", "validar plano multi-modelo"); ver [`15-revisao-por-pares.md`](../15-revisao-por-pares.md)
- Calibrar e usar a **lista de revisores preferidos** (cascata orchestrator→machine via `Resolve-LlmDelegatePreferredReviewers.ps1`) que alimenta a oferta de painel sem re-sondar; no 1º uso de revisão por pares sem lista, perguntar ao usuário quais ferramentas/modelos ele tem disponíveis ou prefere, em linguagem de ferramenta (`Claude Code`, `opencode/Ollama Cloud`, `Codex`, `Copilot`, `Gemini`, `Antigravity`, `Grok`, subagente nativo), antes de oferecer painel — ver `Set-`/`Resolve-LlmDelegatePreferredReviewers.ps1`
- Disparar uma tarefa longa sem bloquear (job assíncrono com janela de acompanhamento)
- Delegar a um sub-agente Codex (`codex exec`) — síncrono ou assíncrono
- Delegar a um sub-agente Claude Code (`claude -p`, Opus 4.8) — síncrono ou assíncrono
- Delegar consulta curta ao GitHub Copilot CLI (`copilot -p`) — síncrono
- Delegar consulta curta ao Gemini CLI (`gemini -p`) — síncrono
- Delegar consulta curta ao Antigravity CLI (`agy -p`) — síncrono
- Delegar consulta curta ao Grok CLI (`--prompt-file`) — síncrono
- Classificar se um modelo do opencode, Codex, Claude Code, Copilot, Gemini, Antigravity ou Grok é local ou externo
- Decidir, via gate, se um payload pode ser enviado a um modelo (allow/ask/deny), em qualquer backend

Do NOT use esta skill para:
- Delegar juízo estrutural GeneXus (ver `## O QUE NÃO DELEGAR`)
- Enviar conteúdo de pasta paralela de KB a modelo externo sem passar pelo gate
- Acionar um subagente automaticamente sem pedido/concordância do usuário
- Registrar a própria skill nas ferramentas (use `xpz-skills-setup`)
- Preparar a pasta paralela de uma KB (use `xpz-kb-parallel-setup`)

---

## SCRIPTS (em `scripts/`, na raiz do repositório)

Backend opencode:
- `Invoke-OpenCode.ps1 [-Message <prompt> | -MessagePath <arquivo>] [-Model <p/m>] [-Agent <n>] [-OpenCodeExe <path>] [-Raw] [-AllText] [-TimeoutSec <1-3600>] [-MaxAttempts <1-3>] [-Variant <nome>]` — síncrono (prompt → texto). Bloqueia até a resposta. `-AllText` devolve toda a narração (preâmbulos + resposta) em vez de só a resposta final. `-Variant` vira o sufixo `#variant` de `--model provider/model#variant` (a CLI corrente não aceita `--variant`) e só tem efeito para variantes que o catálogo declara para o modelo (`Get-OpenCodeModelVariantNames` em `OpenCodeCliSupport.ps1`); com `-Variant` e sem `-Model`, o identificador vem de `opencode api model.default` e resposta ausente/inválida bloqueia. Entrega o prompt por **stdin** (arquivo via `Start-Process -RedirectStandardInput`), fora do argv; `-MessagePath` lê o prompt de um arquivo (exclusivo com `-Message`); `-OpenCodeExe` força o `opencode.exe`. Sem override, a descoberta aceita `opencode` no `PATH` (WinGet/Scoop/binário direto) e a instalação npm legada. Default `-TimeoutSec` **1200** (por tentativa; com `-MaxAttempts` > 1 o tempo de parede pode ser múltiplo) — é apenas o default, não um teto de uso; o teto real é a faixa validada `1..3600`. `-MaxAttempts` (default 1) liga o **retry-once** opt-in (ver «Detecção de truncamento (Achado D)» → «Retry-once»). **Sem `-Agent`, o default é `reviewer-ro`** (least-privilege «sem execução/escrita») com **guard fail-closed** (pré-check ANTES do run + pós-check de fallback); `-Agent <x>` explícito com `x ≠ reviewer-ro` = opt-out consciente (confirma só que `<x>` resolve). `-Agent reviewer-ro` explícito recai no enforce (igual ao default). Ver «OPENCODE — REVISOR LEAST-PRIVILEGE».
- `Start-OpenCodeJob.ps1 [-Message <prompt> | -MessagePath <arquivo>] [-Model <p/m>] [-Agent <n>] [-OpenCodeExe <path>] [-NoWatcher] [-WatchTimeoutSec <s>] [-TempDir <path>] [-KeepDays <n>]` — assíncrono; retorna `{jobId, pid, stream, result, watcher}`; abre janela de acompanhamento por padrão. Entrega o prompt por **stdin** (`<GUID>.stdin.txt`) e usa um runner mínimo só para gravar `<GUID>.exitcode.txt`, evidência de exit code do opencode consumida pelo watcher. O `pid` retornado é do **runner pwsh**, não do processo opencode; o campo `result` é caminho previsto, não aceite de parecer. `-WatchTimeoutSec` (default 0) é opt-in e vai para o watcher; `> 0` é incompatível com `-NoWatcher`. **Sem `-Agent`, default `reviewer-ro` + pré-check fail-closed ANTES do spawn do runner** (o spawn é a barreira; ver «OPENCODE — REVISOR LEAST-PRIVILEGE»).
- `Watch-OpenCodeJob.ps1 -JobId <guid> -ProcessId <pid> [-TempDir <path>] [-IntervalSeconds <1-30>] [-SilenceThresholdSeconds <30-3600>] [-WatchTimeoutSec <s>] [-ExpectedStartTimeUtc <ISO-Z>]` — monitor incremental; defaults `-IntervalSeconds 2`, `-SilenceThresholdSeconds 120`, `-TempDir` = `<temp do usuário>\opencode-jobs` (comment-based help no script). `-ProcessId` delimita a vida do processo observado (no fluxo padrão, o runner pwsh) e `<GUID>.exitcode.txt` é a evidência canônica do exit do opencode. `-WatchTimeoutSec` (default 0) é opt-in (timeout do observador, independente de `-TimeoutSec` do Invoke). `-ExpectedStartTimeUtc` é o StartTime UTC do runner (ISO-Z) para kill por identidade (PID+StartTime); o `Start-OpenCodeJob` injeta o valor — na anexação depois de `-NoWatcher`, passar o mesmo. Grava `<GUID>.result.json` local `schemaVersion=2` ao fim. Aceite técnico exige shape v2 válido por `Get-OpenCodeAcceptedResult`, `resultAccepted=true`, `status=completed`, `hasStepFinish=true`, `completionVerdict=ok`, `finishReason=stop`, `watcherExitCode=0`, `opencodeExitCode=0`, `fallbackToBuild=false`, `fallbackDetail=null`, `finalTextDisposition=accepted`, `error=null`, `rejectionReason=''` e `acceptedFinalText` não vazio e igual a `finalText`. Fallback de agente opencode para `build`/default, limite de uso/taxa (`limite-uso` / `limite-taxa`), timeout do observador (`opencode-watch-timeout`), erro, truncamento, sem conclusão, sem texto ou exit opencode diferente de zero/desconhecido invalidam o aceite (`resultAccepted=false`, `watcherExitCode=20`). Além dos critérios de aceite, `Get-OpenCodeAcceptedResult` valida a coerência interna de resultados rejeitados e recusa `result.json` corrompido ou fabricado; a enumeração canônica desses casos fica no self-test `scripts/Test-OpenCodeStreamSupportSelfTest.ps1`. Campos **opcionais** do v2 (o watcher emite quando aplicável; ausência não impede aceite): `sinceTimeSource` (`request-startedAt` ou `watcher-attach-fallback`); trio `processIdentityVerified` / `cancelIdentityUnverifiable` / `cancelAttempted` (os três juntos e booleanos; os dois primeiros não podem ser ambos `true`); `watchedProcessStillAliveAtPromote` (booleano). Se presentes e inválidos, o helper recusa **antes** do ramo de aceite (`invalid-sinceTimeSource`, `rejected-identity-incoherent`, `invalid-watchedProcessStillAliveAtPromote`) — um `result.json` sintaticamente v2 ainda pode ser recusado por isso. Falha interna do watcher antes da promoção atômica sai com `99`, emite `WATCHER_INTERNAL_ERROR` e não promove `<GUID>.result.json`. `resultAccepted=true` é aceite técnico do watcher assíncrono opencode; não muda `responded`/`noResponse` nem a utilidade do parecer no painel.
- `OpenCodeCliSupport.ps1` (dot-source) — descoberta do `opencode.exe` por `-OpenCodeExe`, `PATH` e npm legado, validando `opencode --version`. Validação: `Test-OpenCodeCliSupportSelfTest.ps1` (`OPENCODE_CLI_SUPPORT_SELFTEST_OK`).
- `Test-OpenCodeReviewerRoInstalledCompatibility.ps1 [-OpenCodeExe <path>] [-WorkingDirectory <pasta>] [-ExpectGlobal] [-AsJson]` — diagnóstico local sem modelo/rede para quando o guard bloquear por versão: resolve o CLI, verifica o frontmatter do `reviewer-ro`, lê `opencode --version` e confere o allow-set efetivo de `opencode debug agents`. Status `needsFixtureRecapture` significa "estrutura local OK, versão ainda não promovida"; não autoriza sozinho o uso do `reviewer-ro`. Com bloqueio `static`, `static.divergences` lista todas as divergências do contrato canônico, e `nextAction` aponta o reparo: o instalador, quando a fonte é o `opencode.jsonc` global; a correção do markdown, quando é um project-local. `-WorkingDirectory` (default: a pasta atual) vale para a checagem estática **e** para o `debug agents`, porque o opencode descobre o project-local a partir dela; `sourceKind` informa `global` ou `project-local`. `-ExpectGlobal` serve para medir a instalação **global** (uso da `xpz-skills-setup`): recusa a pasta com `status=invalidVantage` (exit `21`, sem rodar o `debug agents`) quando ela está dentro de um repositório git ou quando a busca pelas pastas acima acha um project-local; `vantage.problems` diz qual. Rodado da raiz deste repositório sem esses parâmetros, o diagnóstico mede o project-local, não a cópia global.

No backend opencode, `-Model` deve usar o identificador aceito pelo CLI no formato
`provider/modelo`. Para Ollama Cloud, use `ollama-cloud/deepseek-v4-pro`; o nome curto
`deepseek-v4-pro` não identifica o provider e tende a falhar antes da chamada.

> **`opencode models` LISTA ≠ o endpoint ACEITA (medido 2026-08-24).** O catálogo do opencode
> continua anunciando ids que o provider já aposentou: a chamada morre com
> `AI_APICallError: Gone` (HTTP **410**), stdout/stderr do CLI em geral **vazios**, e a causa
> só no log próprio (`~/.local/share/opencode/log/`, respeita `XDG_DATA_HOME`). **Depois** desta
> frente (classificação de limite nos terminais): em `exit≠0` **sem** `-Raw`, `Invoke-OpenCode` consulta
> `Resolve-OpenCodeProviderLimitHit` (stream/stderr/log na janela T0) **antes** do
> `BLOCK: opencode saiu com codigo 1`. Um 410 **puro** (sem linha de 429/cota na janela) ainda
> cai nesse BLOCK genérico — o resolvedor **não** trata 410 como limite. Risco: linha **429 sem
> `ts`/`time`/`timestamp`** num `.log` cujo `LastWriteTime` está na janela T0 (o resolvedor
> aceita linha sem timestamp se o arquivo passou no filtro de mtime) pode promover
> `Format-OpenCodeLimitBlock` e **mascarar** um 410 da mesma execução. **Log compartilhado
> da máquina:** `Get-OpenCodeDefaultProviderLogDir` resolve `~/.local/share/opencode/log`
> (respeita `XDG_DATA_HOME`); `Get-OpenCodeProviderLimitLogLines` filtra **só** por janela
> temporal (`LastWriteTime` do arquivo + `ts`/`time`/`timestamp` da linha, quando existe) —
> **não** por sessão, job ou PID. Chamadas concorrentes (`Invoke-OpenCode` / `Watch-OpenCodeJob`,
> inclusive o painel `ForEach-Object -Parallel`) podem atribuir um 429/cota da execução A à B
> na mesma janela. Esta frente ampliou a classificação além do timeout (terminais `exit≠0`,
> erro de stream, veredito esgotado e o watcher). Não tratar `Format-OpenCodeLimitBlock` como
> prova exclusiva daquela execução se houver outros runs opencode na mesma janela. Correlacionar
> evidência de log por sessão/job/PID fica no `999` (sem mudança de motor nesta frente).
> Com `-Raw`, `exit≠0`
> **não** classifica limite. Medido em `nvidia/*`: `z-ai/glm-5.2` e `deepseek-ai/deepseek-v4-pro`
> deram 410 estando listados, enquanto `minimaxai/minimax-m3` respondia normalmente — é **por
> modelo**, não por endpoint. Consequências:
> (a) 410 é **permanente**, não adianta redisparar nem aumentar timeout — o id precisa mudar;
> (b) no painel, classificar 410 como `unavailable` (reason `model-gone`), **não** `error`,
> `timeout` nem `quota` — e **não** tratar `Format-OpenCodeLimitBlock` como prova de cota se o
> log da janela tiver 429 órfão sem timestamp;
> (c) **não** promover modelo a titular ou a `fallbackChain` só
> porque aparece no catálogo — sondar com prompt trivial antes de gravar curadoria (mesmo espírito
> da nota do Copilot sobre id aposentado acima). Cuidado ao sondar vários em rajada: o `nvidia/*`
> também devolve `ResourceExhausted: Worker local total request limit reached`, que é **saturação de
> concorrência** e não aposentadoria — espaçar as sondas para não confundir os dois.

Backend codex (`codex exec`, default da própria ferramenta/config quando `-Model` é omitido, sandbox `read-only` fixo):
- `Invoke-Codex.ps1 [-Message <prompt> | -MessagePath <arquivo>] [-Model <m>] [-Oss] [-LocalProvider <ollama|lmstudio>] [-Profile <id>] [-Cd <dir>] [-BlindReview] [-ReasoningEffort <minimal|low|medium|high|xhigh>] [-CodexExe <path>] [-TimeoutSec <1-3600>] [-TempDir <path>] [-KeepDays <n>] [-RetentionMode public|kb-sensitive]` — síncrono (prompt → texto). Prompt via stdin; resposta final pelo `output-last-message` persistido em `<TempDir>\<GUID>.lastmsg.txt` (cascata TempDir: Bound → env `XPZ_CODEX_JOBS_DIR` → `%TEMP%\codex-jobs`; `-TempDir` **sem** default no `param()`); stream `--json` em `<GUID>.stream.jsonl` (mesmo transporte do `Start-CodexJob`). `request.json` `invoke-sync` **sem** prompt; campo `captureOutcome` (`success`|`timeout`|`error`|`empty`). Timeout **sem** lastmsg lança (`excedeu` + `foi encerrado`); timeout **com** bytes no lastmsg **recupera** o parecer (`captureOutcome=success` + sentinela `XPZ_CODEX_RECOVERED_AFTER_TIMEOUT=1` em stderr — o hook de teste `XPZ_TEST_CODEX_FORCE_TIMEOUT=1` preserva o throw histórico). Exit ≠ 0 com texto não-branco no lastmsg → devolve o parecer (`success`); exit ≠ 0 com erro extrai mensagem via `Get-CodexExecErrorMessage` (JSON de API com ou sem prefixo `ERROR:`, sentinelas de 429/cota/rate-limit/auth/serviço) ou preserva stdout e stderr limpos sem afirmar "sem resposta" quando houver saída nos canais. Sentinelas `XPZ_CODEX_LASTMSG=` / `XPZ_CODEX_REQUEST=` via `[Console]::Error.WriteLine` no `finally` (sucesso e falha); stdout de sucesso = **só** o parecer. Em `kb-sensitive`, lastmsg só entra no throw em **falha** de execução (antes do delete); sucesso apaga lastmsg/invoke-*/stream sem copiar. Throw/return do parecer **só** depois do `try/finally`. `-MessagePath` exclusivo com `-Message`; stdin-based, **não** sujeito ao teto ~32KB. Default `-TimeoutSec` **1200** — é apenas o default, não um teto de uso; o teto real é a faixa validada `1..3600`. Chamadores `2>&1` humanos: risco aceite (sentinela no sucesso mistura-se ao stdout agregado).
- `-BlindReview` (adapter `Invoke-Codex.ps1`) inicia `codex exec --ephemeral` em sandbox `read-only`, sem continuidade da conversa chamadora, e passa `features.memories=false`, `memories.use_memories=false` e `memories.generate_memories=false` por `-c` nesta invocação. O `request.json` registra `blindReview`, `ephemeral`, `executionMode` e `memoryOverrides`; stderr emite `XPZ_CODEX_BLIND_REVIEW=...`. Isso não altera a configuração global nem prova qual contexto o modelo viu. No painel, o modo normal é padrão; `-BlindReview` exige pedido ou concordância explícita e o dispatcher só o encaminha para Codex com payload `public`, validando a resposta contra o recibo correlacionado ao job. A chamada direta recusa `-BlindReview` junto com `-RetentionMode kb-sensitive` antes de ler o prompt, gravar recibo ou iniciar o processo. O processo filho não dispara outro `-BlindReview`. A chamada delegada não purifica o contexto do orquestrador e não substitui composição, diversidade ou autorização humana. A medição local não estabelece uma rota equivalente para os outros harnesses; pesquisa opcional em [`999-ideias-pendentes.md`](../999-ideias-pendentes.md). Contrato normativo em [`13-revisao-pre-push.md`](../13-revisao-pre-push.md).
- `Start-CodexJob.ps1 [-Message <prompt> | -MessagePath <arquivo>] [-Model <m>] [-Oss] [-LocalProvider <p>] [-Profile <id>] [-Cd <dir>] [-CodexExe <path>] [-NoWatcher] [-TempDir <path>] [-KeepDays <n>]` — assíncrono; **sem** `-RetentionMode` (contrato de sensibilidade só no síncrono `Invoke-Codex.ps1`; jobs ficam fora do splat do painel). Retorna `{jobId, pid, stream, lastmsg, result, watcher}` (seis chaves; sem chave nova). `request.json` `start-job` persiste o prompt; `startedAt` = T0 UTC `yyyy-MM-ddTHH:mm:ss.fffZ`; `processStartTimeUtc` = `Process.StartTime` UTC no mesmo formato (fonte de `-ExpectedStartTimeUtc`). `watcher=true` só se a janela foi tentada e aceite; `-NoWatcher` ou hora ilegível → `watcher:false`. Anexação manual após `-NoWatcher`: `Resolve-CodexPidAndStartTime` + mesmo TempDir absoluto (nunca `startedAt`). KeepDays A/B/C-codex/C-shared best-effort (`KeepDaysLegacy = max(14, KeepDays)`).
- `Watch-CodexJob.ps1 -JobId <guidN> -ProcessId <pid> [-TempDir <path>] [-ExpectedStartTimeUtc <fffZ>] [-IntervalSeconds <1-30>] [-SilenceThresholdSeconds <30-3600>]` — monitor; códigos `{0,21,22,99}`; JobId GUID N **antes** de TempDir; ProcessId Mandatory. Árvore: `result.json` existe → 21; alvo vivo → identidade (hora omitida/ilegível → 22); alvo morto sem grupo → AVISO exit 0 sem `result.json`; morto+grupo+hora → promove shape 8 campos com `finishedAt` UTC `fffZ`; morto+grupo **sem** hora (argv/identity): `Resolve-CodexPidAndStartTime` com `pid` → promove com identidade não verificada; `pid` nulo → exit 0 silencioso sem `result.json` e sem AVISO. 22/99 **não** gravam `result.json`. Sem `finally` de gravação. Exit 22 simétrico ao 21 (`BLOCK: identidade do processo recusada.`).
- `CodexCliSupport.ps1` (dot-source) — descoberta **fail-closed** do `codex.exe`; `Resolve-CodexJobTempDir`; `Resolve-CodexPidAndStartTime` (merge campo-a-campo, nunca lança 22); KeepDays por classe A/B/C; `Get-CodexExecErrorMessage` (extração de erro de JSON com ou sem prefixo `ERROR:`, sentinelas de 429/cota/rate-limit/auth/serviço); `Resolve-CodexJobStatus` (preserva status `error` na ausência de resposta final quando há erro detectado no stream/stderr, evitando `sem-texto` indevido); env `XPZ_CODEX_DISABLE_KEEPDAYS=1` desliga a limpeza (`Invoke-CodexJobsKeepDaysCleanup` retorna imediato — caminho de produção, usado também por self-test/painel isolados). Self-test: `Test-CodexCliSupportSelfTest.ps1`; `Test-CodexDurableCaptureSelfTest.ps1`.

<!-- backend-parity: ignore -->
Nota de default de modelo: `Invoke-OpenCode.ps1` e `Invoke-Codex.ps1` seguem o mesmo contrato.
Se `-Model` for omitido, o adapter não força modelo e deixa o default da ferramenta/config valer.
`gpt-5.5` permanece apenas como exemplo/sugestão de revisor Codex no painel reforçado, não como
modelo fixado pelo adapter.

<!-- backend-parity: ignore -->
**Captura durável Codex (transporte):** o harness do painel já persiste parecer em `verdictPath`/`errorPath`. O ganho marginal é o lastmsg sobreviver a Kill/timeout (disco em `public`; bytes no `errorPath` em `kb-sensitive`). Job longo (`Start-CodexJob`) fica fora do harness e **não** expõe `-RetentionMode`. No dispatcher: splat `RetentionMode` + `TempDir` Bound em `%TEMP%\xpz-llm-panel-codex\<RoundId>\<NN>` — subdiretório **por revisor**, porque o pareamento de `recoveredAfterTimeout` casa o texto devolvido com o `*.lastmsg.txt` do diretório e dois titulares `codex` com o **mesmo texto** na mesma rodada tornariam a atribuição ambígua (**fora** do `-Cd`/ledger; **retenção diagnóstica e manual** — nada limpa rodadas anteriores, e o `KeepDays` do adapter só varre dentro do TempDir recebido, que muda a cada `RoundId`; residual no `999`) **só** no ramo `codex` (`Invoke-Codex.ps1`, transporte `--json`+lastmsg alinhado ao job); default de `TimeoutSec` do painel = **1200** para todos os adapters síncronos, **injetado no splat para todos** quando `invokeArgs` omite `timeoutSec`; `invokeArgs.timeoutSec` inválido → `state=error` **só naquele revisor** (não derruba o painel); `recoveredAfterTimeout=true` só é confirmado quando o texto coincide com uma única captura e o `request.json` irmão confirma a recuperação; múltiplas capturas coincidentes deixam o campo `null` — em `kb-sensitive` o adapter apaga esses dois no caminho de **sucesso** (e recuperação pós-timeout é sucesso), então não há pareamento possível e o campo fica **`null`** (desconhecido), nunca `false`: afirmar `false` seria negar uma recuperação que pode ter ocorrido. A sentinela `XPZ_CODEX_RECOVERED_AFTER_TIMEOUT` sai pelo stderr do **processo** (`[Console]::Error`), fora do fluxo de erro do PowerShell, e por isso não substitui o pareamento no ramo de sucesso; reter recibo em `kb-sensitive` contrariaria a promessa do modo; fallback: `Get-FallbackDispatcherTimeoutMs` usa **overhead 120s** e, no opencode, **×2 tentativas** (`MaxAttempts=2`); o strip do prefixo antes da primeira linha `XPZ_CODEX_` em `$msgClassificado` roda no classificador Parallel para qualquer backend ≠ `claude-code`; `$errText` completo vai ao ledger. `ContentionKeys['codex']` permanece `@()` — a allowlist + splat bastam. Família no piso continua a ser o Criador de `targetModelKey`, não o lastmsg.

Backend Claude Code (`claude -p`, Opus 4.8 por padrão no adapter; o gate não herda esse default — ver `## CONFIDENCIALIDADE`, externo Anthropic):
- `Invoke-ClaudeCode.ps1 [-Message <prompt> | -MessagePath <arquivo>] [-Model <m>] [-PermissionMode <mode>] [-Tools <list>] [-Cd <dir>] [-ClaudeExe <path>] [-TimeoutSec <1-3600>] [-Effort <low|medium|high|xhigh|max>]` — síncrono (prompt → texto). Prompt via stdin (`-MessagePath` lê de arquivo, exclusivo com `-Message`; stdin-based, sem o teto ~32KB); por padrão `PermissionMode=plan`, `Tools=Bash,Read,Glob,Grep` (Bash sob `plan`; **não** sandbox RO — allowlist de forma da máquina/projeto pode permitir mutação), sem persistência de sessão. Consulta restrita: `-Tools Read,Glob,Grep`. `-Tools ""` desabilita todas (vira `--tools ""`); `-Tools default` libera o conjunto completo da CLI. Default `-TimeoutSec` **1200** — é apenas o default, não um teto de uso; o teto real é a faixa validada `1..3600`. **Sem limite de turnos** — ver nota abaixo.
- `Invoke-ClaudeCodeAsync.ps1 [-Message <prompt> | -MessagePath <arquivo>] -SidecarPath <json> [-Model <m>] [-PermissionMode <mode>] [-Tools <list>] [-Cd <dir>] [-ClaudeExe <path>] [-Effort <low|medium|high|xhigh|max>] [-TimeoutSec <s>] [-RetentionMode public|kb-sensitive] [-CircuitStateRoot <dir>] [-TempDir <dir>]` (`-TimeoutSec` na faixa `1..3600`) — adapter assíncrono **do painel**: usa `--output-format stream-json`, grava sidecar técnico atômico validado pelo dispatcher e só escreve stdout quando existe texto final aceito (`resultAccepted=true`). É o único caminho Claude Code usado por `Invoke-LlmDelegatePanelDispatch.ps1`; `-ClaudeExe` é test-only/diagnóstico e não depende de manipular `PATH`. Default `-TimeoutSec` **300** no param (fora do pacote síncrono uniforme 1200); no painel o dispatcher **injeta 1200** via `$AdapterDefaultTimeoutSec` quando `invokeArgs` omite `timeoutSec` — chamada direta/diagnóstica sem override permanece 300.
- `Start-ClaudeCodeJob.ps1 [-Message <prompt> | -MessagePath <arquivo>] [-Model <m>] [-PermissionMode <mode>] [-Tools <list>] [-Cd <dir>] [-ClaudeExe <path>] [-NoWatcher] [-TempDir <path>] [-KeepDays <n>]` — assíncrono; retorna `{jobId, pid, stream, result, watcher}`; abre janela de acompanhamento por padrão. `-MessagePath` exclusivo com `-Message` (o texto do prompt segue persistido em `request.json`/`stdin.txt`). Mesmo contrato de `-Tools` e mesma ausência de limite de turnos.
- `Watch-ClaudeCodeJob.ps1 -JobId <guid> -ProcessId <pid> [-TempDir <path>] [-IntervalSeconds <1-30>] [-SilenceThresholdSeconds <30-3600>]` — monitor incremental do stream `--output-format stream-json`; grava `<GUID>.result.json` ao fim (`status`, `finalText`, `error`, `failureAfterText`). Reconhece como falha tanto um evento `type=error` quanto o **evento final `type=result` com `is_error=true`** (subtype `error_max_turns` e afins) — medido em 2026-07-25 (`claude 2.1.220`), o desfecho do stream vem no `result`, não num `error`. O erro do stream passa pelos **mesmos** detectores do caminho síncrono: esgotamento de turno vira `max-turns-exhausted` (`status=error`) e a **recusa** por workspace não confiável vira `workspace-not-trusted` com `status=unavailable`, preservando a evidência e a instrução de coleta segura; texto de falha que não casa detector algum segue cru. **Resposta final continua mandando** (`status=completed`), mas a falha que chega **depois** de já haver texto não é descartada: vai em `failureAfterText`, marcando que a resposta pode estar truncada. Isso **pode** acontecer no esgotamento de turno — medido em 2026-07-25 nos dois modos: um ensaio gastou o turno só em `tool_use` (sem texto, desfecho `error` normal), outro teve o assistente emitindo uma frase antes da ferramenta (texto + falha). A extração da evidência lê `subtype`, `terminal_reason`, `result` **e `errors[]`**, porque no evento real de `error_max_turns` o campo `result` não existe e a mensagem legível («Reached maximum number of turns (1)») vive em `errors[]`. Quem decide se um parecer truncado vale é o orquestrador, na reclassificação pós-hoc do [`15`](../15-revisao-por-pares.md) (`responded`→`noResponse`).
- `ClaudeCodeCliSupport.ps1` (dot-source) — descoberta **fail-closed** do `claude.exe`, validação de versão/flags mínimas, extração de erros, texto aceito e sinais de cota a partir de `stdout`/`stderr`/stream. **Descarta ruído de ambiente antes de classificar**: os avisos `Ignoring N permissions.(allow|deny) entries…` e `Permission (allow|deny) rule (…)` aparecem inclusive em execução bem-sucedida (medido em 2026-07-25 para `allow`; `deny` adicionado em 2026-09-01 após incidente onde avisos `Write vs Edit` no `stderr` dominaram o diagnóstico erroneamente) e não são evidência de falha. **Sentinelas de spend-limit / cota** (adicionadas em 2026-09-01): `Get-ClaudeCodeErrorMessage` busca `spend limit`, `monthly limit`, `session limit`, `rate limit`, `usage limit`, `quota` e a URL `claude.ai/settings/usage` no texto combinado de `stdout`+`stderr` limpo; a rota síncrona (`Invoke-ClaudeCode.ps1`) preserva essa evidência textual no `BLOCK` sem criar o estado estruturado `quota` reservado ao sidecar assíncrono (`Invoke-ClaudeCodeAsync.ps1`). Emite `max-turns-exhausted` para esgotamento de turno — por três gatilhos medidos: o texto `Reached max turns` (modo `text`), a mensagem `Reached maximum number of turns (N)` de `errors[]` e o subtype `error_max_turns` do stream — e reserva `workspace-not-trusted` para recusa genuína. `Get-ClaudeCodeStreamAcceptedTextFromEvents` aceita `content_block_delta.delta.text` e, na ausência de deltas, `assistant.message.content[].text`; `result.result` nunca vira parecer. `Get-ClaudeCodeStreamQuotaEvidence` detecta `rate_limit_event.status=rejected`, `assistant.error=rate_limit` e `result` com `api_error_status=429`/`terminal_reason=api_error`.

> **Claude Code — não inferir janela de quota no recibo humano.** Para Claude Code, o estado
> `quota` significa apenas **limite de uso atingido**. O agente pode preservar no sidecar evidência
> técnica bruta (`rateLimitType`, `reportedLimitScope`, `resetsAtUtc`, texto do CLI), mas **não** deve
> traduzir isso em "mensal", "semanal", "5 horas" ou qualquer janela/camada de cobrança no recibo
> humano. Campos técnicos ou texto bruto do CLI podem ser citados apenas como evidência bruta em
> ledger/diagnóstico técnico; no diálogo com o usuário, reportar: `Claude Code retornou limite de uso;
> tipo/período não determinado`.

> **Códigos de saída do Claude Code (fontes oficiais, não tabela exaustiva).** A documentação oficial consultada não publica uma tabela geral de exit codes para `claude`/`claude -p`; os significados abaixo vêm de menções específicas, não de um contrato completo do CLI. `0` = sucesso do processo ou do subcomando quando documentado (ex.: `claude auth status` logado); `1` = falha genérica do processo/subcomando quando `stdout`/`stderr`/stream/log não trazem causa classificável (a própria referência de erros diz que `code N` sozinho não diz o que falhou); `2` = código documentado para **hooks** do Claude Code como bloqueio, não contrato geral do processo `claude -p`; `137` = processo morto, citado na documentação de instalação como encerrado antes de concluir, com possível kill/OOM. Fontes oficiais: Claude Code CLI reference (`claude auth status` 0/1), Error reference (`process exited with code N`, `--settings` sai 1, instalação com 137) e Hooks reference (`exit 2` como bloqueio em hooks). Não inferir quota, autenticação, workspace ou modelo apenas pelo número.

> **Sem `-MaxTurns` (2026-07-25).** O parâmetro existia nos dois adapters e era **descartado em silêncio**: eles só enviavam `--max-turns` se a flag aparecesse no `claude --help`, e a CLI 2.1.215 deixou de anunciá-la. As chamadas sempre rodaram com turnos ilimitados. O parâmetro foi removido em vez de mantido mentindo; a direção de calibrar o limite está **descartada** em `998-ideias-descartadas-e-porque.md`, com a medição que mostra por que "passar a flag sempre" seria danoso.

Backend GitHub Copilot CLI (`copilot -p`, externo GitHub Copilot):
- `Invoke-Copilot.ps1 [-Message <prompt> | -MessagePath <arquivo>] [-Model <m>] [-Cd <dir>] [-CopilotExe <path>] [-TimeoutSec <1-3600>]` — síncrono (prompt → texto). Usa `--no-custom-instructions`, `--disable-builtin-mcps`, `--available-tools=` e JSONL para consulta curta sem ferramentas disponíveis; `--allow-all-tools` permanece porque o CLI exige aprovação automática em modo não interativo. `-MessagePath` lê o prompt de arquivo (exclusivo com `-Message`; elimina o `(Get-Content)` inline), mas é **argument-based** — o prompt segue no argv, então **não** levanta o teto ~32KB; um guard fail-closed (`$MaxArgvPromptChars = 30000`, heurístico em chars) recusa prompts grandes com `BLOCK`, e um segundo limite (`$MaxEscapedArgvChars = 32000`) faz o mesmo já contado o escape das aspas. Default `-TimeoutSec` **1200** — é apenas o default, não um teto de uso; o teto real é a faixa validada `1..3600`.
- `CopilotCliSupport.ps1` (dot-source) — descoberta **fail-closed** do `copilot`, validação de versão/flags mínimas e extração de resposta do JSONL.

> **Modelo do Copilot: use `auto`, não um id concreto (medido 2026-08-06).** O default do adapter e do resolvedor é **`auto`** — o próprio Copilot escolhe. O catálogo do CLI muda entre versões e um id aposentado faz o CLI **recusar a chamada**: no Copilot CLI **1.0.78**, o antigo default `gpt-5-mini` passou a responder `Model "gpt-5-mini" from --model flag is not available`, enquanto `auto` respondeu normalmente. O adapter passa `--model` **sempre**, então um default podre quebra o backend inteiro, inclusive quando o chamador **omite** `-Model`. `auto` é documentado no próprio `copilot --help`. Modelo concreto continua aceito quando o chamador o informa e sabe que existe naquela versão.

Backend Gemini CLI (`gemini -p`, externo Google):
- `Invoke-Gemini.ps1 [-Message <prompt> | -MessagePath <arquivo>] [-Model <m>] [-ApprovalMode plan] [-Cd <dir>] [-GeminiExe <path>] [-TimeoutSec <1-3600>]` — síncrono (prompt → texto). Usa `--approval-mode plan` e `--output-format json`; o adapter bloqueia modos diferentes de `plan`. `-MessagePath` lê o prompt de arquivo (exclusivo com `-Message`; elimina o `(Get-Content)` inline), mas é **argument-based** — o prompt segue no argv, então **não** levanta o teto ~32KB; um guard fail-closed (`$MaxArgvPromptChars = 30000`, heurístico em chars) recusa prompts grandes com `BLOCK`, e um segundo limite (`$MaxEscapedArgvChars = 32000`) faz o mesmo já contado o escape das aspas. Default `-TimeoutSec` **1200** — é apenas o default, não um teto de uso; o teto real é a faixa validada `1..3600`.
- `GeminiCliSupport.ps1` (dot-source) — descoberta **fail-closed** do `gemini`, validação de versão/flags mínimas e extração de erros.

Backend Antigravity CLI (`agy -p`, externo Antigravity/Google):
- `Invoke-Antigravity.ps1 [-Message <prompt> | -MessagePath <arquivo>] [-Model <m>] [-Profile public-review] [-Mode plan] [-ReceiptPath <json>] [-AntigravityExe <path>] [-TimeoutSec <1-3600>]` — síncrono no perfil fixo **`public-review`** (prompt → texto do envelope JSON `.response`). Cria scratch cwd curto, novo, vazio e descartável; recusa `.git`, reparse point, raiz/ancestral de repositório ou de KB paralela; não aceita `-Cd` no perfil. Redireciona `USERPROFILE`/`HOME`/`APPDATA`/`LOCALAPPDATA`/`TEMP`/`TMP`/`XDG_*`/`ANTIGRAVITY_HOME`/`AGY_HOME` somente no processo filho. Isso é **higiene de estado**, não sandbox: o keyring de credenciais continua global, e caminhos absolutos/MCP/navegador/rede não ficam isolados. Usa apenas `--mode plan`, `--output-format json`, `--print-timeout` e `--model`; `-MessagePath` é exclusivo com `-Message`, mas continua argument-based, com omissão fail-closed acima de 30000 chars, sem truncar. O recibo `antigravity-public-review-receipt` schema 1 registra `cliVersion`, postura, scratch e limpeza `clean|degraded|failed`; mudança de versão frente à baseline promovida exige nova sonda/smoke antes de promover evidência. `-ScratchPath` e `-SimulateCleanupFailure` são seams **somente de self-test** e ficam bloqueados pelo dispatcher. Em falha tipada, o adapter classifica `Reason=quota` / `unauthenticated` a partir do **raw** `stderr+stdout` (nunca a partir só do extrator de linhas); em timeout, mata descendentes, espera o runner flushar e pode promover cota/auth pelo residual. O adapter antepõe a todo prompt um aviso fixo de que ferramentas são negadas na sessão, somado depois do guard de 30000 chars; em seguida, prompt que com o aviso e o escape das aspas passe de 32000 também é recusado com `inputTooLarge`; prompt em branco é recusado antes do aviso (`invalidOutput`). Se a CLI negar ferramenta e devolver `response` vazio, `Reason=toolPermissionDenied`. O recibo lista em `DeniedActions` as ações negadas que o envelope informou, inclusive com exit code ≠ 0; lista vazia em falha anterior à leitura do envelope significa «não observado». Resposta com texto e `DeniedActions` preenchido é aceita: conferir no recibo e verificar se o texto traz mesmo um veredito.
- `AntigravityCliSupport.ps1` (dot-source) — descoberta **fail-closed** do `agy.exe` (no `PATH` ou `%LOCALAPPDATA%\agy\bin\agy.exe`), validação de contrato **mínimo de descoberta** (`--print`/`--prompt` e `--mode`), leitura de `agy --version` para o recibo, `Resolve-AntigravityPublicReviewFailureReason` (auth vence cota; `ErrorField` genérico não esconde auth no raw) e Detail em janela ≤400 chars centrada no match. O `$quotaFailurePattern` do support é **propositalmente diferente** do dispatcher — **não** há ordem total: mais estrito em `\bquota\b` / `\b402\b`/`\b429\b` e sem `exhausted` solto; mais permissivo em `rate\s*limit` / `too\s*many\s*requests` (casa variantes que o literal do dispatcher não casa). **Não** afirmar paridade de regex. `$DispatcherQuotaProbePattern` é cópia literal do padrão do dispatcher e serve **só** para sanitizar Detail de auth (evitar realimentar falso-cota no painel). Risco residual aceito: eco do prompt no stderr com tokens de cota pode produzir falso `Quota(Raw)`; como auth **vence** e varre o mesmo raw amplo (`authenticat*`/`authoriz*`/`sign in`/`login`), eco do prompt com esses termos também pode produzir falso `Unauthenticated(Raw)` (o painel projeta como `error` e esse estado vence a cota). Validação: `Test-AntigravityCliSupportSelfTest.ps1` e `Test-AntigravityPublicReviewSelfTest.ps1` (fake-exe, sem rede).

O perfil `public-review` é **exclusivamente público** e sempre `semantic-only`; nunca conta como
`git-capable`. O gate continua dono da classificação/autorização de confidencialidade. No dispatcher,
o gate roda primeiro: `ask`/`deny` preservam `gateAsk`/`gateDeny`; se uma política durável devolver
`allow` para `PayloadSensitivity=kb-sensitive`, a postura fixa ainda bloqueia antes do adapter como
`state=unavailable` + `reason=refusedSensitivity`. O adapter não recebe a sensibilidade nem
varre/classifica o payload.
Não existe classe `sanitized`: material sanitizado só entra depois de revisão humana e declaração
como `public`.

**Contrato JSON observado no `agy.exe` instalado** (medição direta, 2026-08-04 — não coberto por self-test, que usa fake-exe):

```json
{"conversation_id":"…","status":"SUCCESS","response":"OK\n","duration_seconds":42.6,"num_turns":1,"usage":{"input_tokens":17125,"output_tokens":43,"thinking_tokens":39,"cache_read_tokens":0,"total_tokens":17168}}
```

**Envelope JSON obrigatório no `public-review`.** O fallback histórico de texto bruto foi removido do
perfil: stdout não-JSON com exit 0 agora é `invalidOutput`, e autenticação interativa reconhecida é
`unauthenticated`. Assim, texto humano do CLI não pode virar parecer mecânico `responded`. O
`Test-AntigravityCliSupportSelfTest.ps1` trava essa regressão e o self-test do perfil cobre JSON
inválido, autenticação com exit 0/≠0, `status != SUCCESS`, cota tipada (`Individual quota reached`), timeout com residual de cota, ação negada com e sem texto e prompt em branco.

Em falha, o mesmo envelope traz `status="ERROR"`, `response=""` e `error` com o motivo — e o processo sai com **exit code ≠ 0**. O caminho de erro observado passa por `Resolve-AntigravityPublicReviewFailureReason` sobre o raw (com `Normalize-AntigravityErrorField` quando há `.error`); o extrator `Get-AntigravityErrorMessage` só entra no Detail do ramo sem classificação (`processFailure`). O guard de `status != SUCCESS` no adapter é **defesa em profundidade** para um exit 0 com status de erro, não o fluxo observado. Além de `status`/`response`/`error`, o adapter lê `denied_actions` (ausente quando nada foi negado); os demais campos não são consumidos.

Backend Grok CLI (`grok`, externo xAI via login cursor.com **ou** `XAI_API_KEY`; transporte **file-prompt**):
- `Invoke-Grok.ps1 [-Message <prompt> | -MessagePath <arquivo>] -Model <m> [-RoundId <id>] [-PromptIndex <0-99>] [-GrokExe <path>] [-TimeoutSec <1-3600>]` — síncrono (prompt → texto). **`-Model` é obrigatório e sem default** (exceção deliberada aos demais adapters CLI, que aceitam `-Model` opcional com default): o default implícito do CLI (`default`, medido no 2.0.15) furaria a política; `auto`, `default` e vazio são recusados fail-closed. Se o chamador passar `grok/<id>`, o prefixo é retirado antes de `--model` (destino ≠ argv), o mesmo padrão de strip usado pelos adapters com prefixo de destino. Transporte **file-prompt**: o prompt é gravado em UTF-8 sem BOM e passado por `--prompt-file` nativo, **nunca** rejogado no argv; `-MessagePath` muda só a origem do texto e **não** tem teto de 30000 chars (não é argument-based). O stdin do CLI é fechado no runner com `$null | & ...` (anti-hang headless). Argv fixo de contenção: `--permission-mode plan`, `--tools Read,Grep,Glob`, `--no-subagents`, `--disable-web-search`, `--verbatim` e `--output-format json`; o adapter **não** expõe `-PermissionMode`, `-Tools`, `-Cd`, `-ScratchPath`/`-ReceiptPath`/`-SimulateCleanupFailure` — `cd`, `tools`, `permissionmode`, `mode`, `yolo`, `bypass`, `message`, `messagepath` e `grokexe` são chaves de contenção no painel. Cwd = scratch próprio `%TEMP%\xpz-grok-prompt\<NN>-<guid>\work\` (só o prompt-file; pedido, runner e fluxos ficam na pasta `<NN>-<guid>`, fora de `work`), limpo em `finally` só se esta chamada criou a pasta, com `Remove-Item -Recurse -Force` (inclui somente leitura). A pasta pai `xpz-grok-prompt` não é apagada. `-RoundId` é aceito e validado, mas não compõe caminho nem entra na limpeza; `-Cd` é hard-blocked (`CdCapable=false`). Descoberta fail-closed prefere o `agent-host.exe` real ao shim do Cursor, que escreve ruído `.promote-lock` no stderr com exit 0. `--sandbox` fica **residual** na v1 (Windows sem isolamento de SO confiável); `--trust` **não** existe no help medido 2.0.15 e não é documentado como flag do adapter. Keyring/sessão global **não** são isolados (como os perfis públicos fixos). Falha tipada `quota`/`unauthenticated` no texto do `BLOCK` via support; JSON inválido, `type=error`, `is_error=true` ou exit ≠ 0 sem resposta nunca viram parecer.
- `GrokCliSupport.ps1` (dot-source) — descoberta fail-closed do `grok` (prefere `%USERPROFILE%\.grok\bin\agent-host.exe` ao shim `.ps1`/`.cmd`), validação de versão mínima (`2.0.15`) e contrato de 8 flags no `--help` (`--prompt-file`, `--permission-mode`, `--tools`, `--output-format`, `--model`, `--no-subagents`, `--disable-web-search`, `--verbatim`), além de `Get-GrokInterestingErrorLines`/`Get-GrokErrorMessage`/`Get-GrokErrorReason`/`Format-GrokTypedErrorBlock` (descarta ruído de `.promote-lock`; a classificação tipada usa todas as linhas interesting e o teto de 8 linhas fica só em `Get-GrokErrorMessage`, o detalhe exibido; auth tem precedência sobre cota; cota cobre 402/429, `Payment Required`, `resource_exhausted`, credits/balance/saldo exhausted e variantes de `quota` (inclui `insufficient_quota`/`quota_exceeded`); Detail de auth sanitizado contra o probe de cota do dispatcher). Não decide confidencialidade. Validação: `Test-GrokCliSupportSelfTest.ps1`.

**Mapa de família do Grok (D2map) e limites da v1.** `Get-LlmDelegateTargetFamily` resolve `grok/<id>` pelo prefixo do slug: `grok-*` → `xai`, `composer-*` → `anysphere`, `gpt-*` → `openai`, `claude-*` → `anthropic`, `gemini-*` → `google`, `muse-*` → `meta`; qualquer outro prefixo (`kimi-*`, `glm-*`, `deepseek-*`, desconhecido) devolve `$null` de propósito. Sem família explícita divergente, o despachante ainda chama o adaptador. O resolvedor de diversidade não conta criador desconhecido no piso. No livro-razão, resposta recebida continua com `countsForDiversity=true`. Não há default `google`. Quando `targetModelKey` e `invokeArgs.model` existem e resolvem criadores diferentes, o despachante recusa antes do gate com `reason=key-model-family-divergent`, `attempts=0` e sem despacho. `openai/*` **não** cobre `grok/gpt-*`: o destino é o gateway do `grok`, não a OpenAI. O adapter não tem `.git`/git-capable na v1, e o modo cego delegado é **indisponível** para ele.

<!-- backend-parity: ignore -->
Latência por provedor: modelos externos OAuth (`openai/*`, Codex externo; `anthropic/*`,
Opus 4.8 do Claude Code; `github-copilot/*`; `google/*`) podem passar de 180s — ajustar `-TimeoutSec`; `ollama-cloud/*` e
`opencode-go/*` costumam responder mais rápido.

**Antigravity (`antigravity/*`) é caro e lento mesmo em prompt trivial.** Medição de 2026-08-04:
`responda apenas OK` (18 chars) levou **42,6s** e consumiu **17.125 tokens de input** — o CLI injeta
contexto próprio grande antes do prompt, então o custo **não** acompanha o tamanho do manuscrito.
Com dossiê de pré-push perto do teto de 30000 chars, contar com latência bem acima disso e revisar
`-TimeoutSec` (default 1200s, repassado ao `--print-timeout` do CLI) antes de usá-lo em painel.

Em painéis com múltiplos revisores `ollama-cloud/*`, limitar o paralelismo desse provider a
**3 chamadas simultâneas** e enfileirar os demais. Em teste real, disparar 4 modelos
`ollama-cloud/*` ao mesmo tempo produziu ausência de parecer utilizável em um deles; rodado
sozinho, o mesmo modelo respondeu normalmente. Portanto, falha sem texto nesse cenário deve ser
tratada primeiro como possível saturação de concorrência do provider, não como evidência de baixa
qualidade do modelo. A regra vigente **não** faz redisparo isolado automático fora da `fallbackChain`:
falha sem texto colhida em lote concorrente é registrada de forma auditável como falha técnica, com
`concurrencySaturationWarning` quando aplicável, e o orquestrador só redispara isolado se houver
decisão humana explícita. Não transformar esse caso em laço de redisparo nem mascarar o estado no
recibo. Escopo: falha sem texto em lote concorrente — não `gateDeny`/`gateAsk`/timeout legítimo.

Núcleo backend-agnóstico:
- `Resolve-OpenCodeModelLocality.ps1`, `Resolve-CodexModelLocality.ps1`, `Resolve-ClaudeCodeModelLocality.ps1`, `Resolve-CopilotModelLocality.ps1`, `Resolve-GeminiModelLocality.ps1`, `Resolve-AntigravityModelLocality.ps1`, `Resolve-GrokModelLocality.ps1`, `Resolve-LlmDelegationPolicyPath.ps1` (resolve o caminho do arquivo de política: nome canônico `llm-delegation-policy.json` com fallback ao legado `opencode-delegation-policy.json`; `status` `new|legacy|both|none`) e `Resolve-LlmDelegateAuthorization.ps1` (ver `## ANATOMIA` e `## CONFIDENCIALIDADE`).

Sondagem de capacidade (para a oferta de revisão por pares — ver [`15-revisao-por-pares.md`](../15-revisao-por-pares.md)):
- `Build-LlmDelegateCapabilityManifest.ps1 [-OutputPath <json>] [-SnapshotPath <json>] [-OpenCodeConfigPath <opencode.json|jsonc>] [-CodexConfigPath <config.toml>] [-ClaudeSettingsPath <settings.json>] [-ClaudeStatsCachePath <stats.json>] [-AntigravityExe <path>]` — sonda os backends instalados e enumera capacidade **sem fabricar provider**: opencode lê JSON/JSONC; Codex usa `config.toml`/resolvedor e deixa provider `unknown` quando a fonte não prova o destino; Claude Code combina settings configurado (`sourceKind=configured`, `sourceConfidence=strong`) com cache histórico (`historical`, `weak`, `availableInManifest=false`, `enumeration=settings-or-historical`); Antigravity CLI sonda modelos via `agy models` (`enumeration=cli`, `sourceConfidence=strong`) — **a única sondagem que executa um CLI e espera resposta de rede**, por isso com **teto de tempo de 20s** (`Start-Process` + `WaitForExit` + `Kill`): estouro ou erro degrada esse backend para `enumeration=none-native` sem travar o manifesto nem os demais (`-AntigravityProbeTimeoutSec` é TEST-ONLY, para o self-test provar o corte sem esperar o teto real); Copilot/Gemini/Grok seguem como capacidade sem enumeração nativa forte (`enumeration=none-native`). Grava manifesto sanitizado machine-level (default `%LOCALAPPDATA%\xpz-llm-delegate\capabilities.json`) com `backend`, `targetModelKey`, `canonicalModel`, `provider`, `family`, `sourceKind`, `sourceConfidence`, `availableInManifest`, `locality`, `reasonCode`, `hardVeto` e `diagnostics` — **nunca** token, chave, baseURL, header, path de config, prompt ou política. É **dica de oferta**: o gate (`Resolve-LlmDelegateAuthorization.ps1`) **não** o consome — reavalia destino e sensibilidade sempre. Self-test `Test-LlmDelegateCapabilityManifestSelfTest.ps1`.
- `Set-LlmDelegatePreferredReviewers.ps1 -ReviewersJson <json> -Orchestrator <cursor|claude-code|codex|opencode|antigravity> -Scope <machine|orchestrator> [-PreferredRoot <dir>] [-OutputPath <json>] [-Preview] [-Overwrite]` — persiste curadoria **schema 3** em cascata (`preferred-reviewers.<orchestrator>.json` ou `preferred-reviewers.json` machine) ou desvio `-OutputPath`. Titulares `delegation-cli` (7 backends CLI) ou `orchestrator-native-subagent` (`backend=orchestrator-native`; nativo proíbe `fallbackChain[]`); `rank`, `reasoningEffort`, `invokeArgs` obrigatório; `harnessModelId` obrigatório no nativo; titular nativo exige `-Scope orchestrator` (`native-machine-scope-forbidden`, exit 3) e chave cujo harness bata com o `-Orchestrator` da gravação (`native-harness-orchestrator-mismatch`, exit 3; verificável **só** quando a chave carrega o harness — `cursor/*`, `cursor-*` — logo enforcing parcial declarado no `15`) — `harnessModelId` é um id **dentro** de um harness, então curadoria machine seria resolvida por outro orquestrador como se fosse o nativo dele, virando voz fantasma que ainda somaria família no piso; chave de harness Cursor nas duas grafias (`cursor/<modelo>` e `cursor-<modelo>`, reconhecidas pelo predicado compartilhado `Test-LlmDelegateCursorHarnessKey` em `LlmDelegateTargetFamilySupport.ps1`) só é aceita como titular **nativo** e com Criador conhecido (`cursor/grok-*` → `xai`, `cursor/composer-*` → `anysphere`) — como alvo CLI ou elo de `fallbackChain[]` é bloqueada (`native-cursor-prefix`, exit 3), porque nenhum backend CLI despacha para modelo que só existe dentro do Cursor; o `Resolve-` aplica **o mesmo** contrato na leitura, então arquivo editado à mão não contorna a regra; sanitização `invokeArgs` (`backend`/`model`/`profile`/`oss`/`localProvider`/`timeoutSec`; opencode=`model`=chave completa; demais CLI=último segmento); **nunca** token/baseURL/header/path. Backend desconhecido → throw tipado (`reason` nu), sem `skipped[]`. `-Preview` valida sem gravar; `-Overwrite` sobre destino schema 3 válido. **Escopo operacional:** editar a lista «deste harness» → `-Scope orchestrator` quando o `Resolve-` já usa / existe ficheiro do orquestrador; `-Scope machine` só com pedido explícito «lista da máquina». Recibo do `Set-` inclui `siblingOrchestrator*` / `siblingMachine*` / `harnessResolveReadsThisPath` / `resolveWouldPreferAfterWrite` e `diagnostics` `machine-write-shadowed-by-orchestrator-file` quando a gravação machine fica sombreada.
- `Resolve-LlmDelegatePreferredReviewers.ps1 -Orchestrator <cursor|claude-code|codex|opencode|antigravity> [-PreferredRoot <dir>] [-PreferredPath <json>] [-CapabilitiesPath <json>]` — cascata orchestrator→machine **schema 3 only** (exit 2 se ilegível/schema≠3); envelope com `preferenceSource`, `effectivePreferredPath`, `type`, `harnessModelId`, `reasoningEffort`, e metadados `cascadeOrchestratorPath` / `cascadeMachinePath` / `cascadeOrchestratorExists` / `cascadeMachineExists` (para escolher o `-Scope` certo antes de editar); recusa fail-closed (`native-cursor-prefix`, exit 3) chave de harness Cursor fora do titular nativo com Criador conhecido, pelo mesmo predicado compartilhado que o `Set-` usa — a curadoria não vira contrato mais frouxo por ter sido editada à mão; titular nativo lido de arquivo **machine** (gravado antes do gate `native-machine-scope-forbidden`) não bloqueia a leitura, mas recebe `diagnostics` avisando que nativo pertence ao harness que o executa — confirmar que o orquestrador atual o oferece antes de contá-lo no piso; cruza com `capabilities.json` (best-effort). Sem ficheiro efetivo → `hasPreferences=false`. **Invariante: preferência ≠ autorização**. Self-test `Test-LlmDelegatePreferredReviewersSelfTest.ps1`.
- <!-- backend-parity: ignore --> `Resolve-LlmDelegatePanelDiversity.ps1 -CandidatesJson <json> [-Floor <n>] [-AuthorFamily <fam>]` — avalia (consultivo) o **piso de diversidade** do painel (≥2 Criadores de Modelo distintos, onde a família reflete o Criador do Modelo resolvido via `Get-LlmDelegateTargetFamily`, ex.: `google` para `antigravity/gemini-*`, `anthropic` para `antigravity/claude-*`, `openai` para `openai/*`, `minimaxai` para `nvidia/minimaxai/*`, `z-ai` para `nvidia/z-ai/*` com normalização canônica, `deepseek`/`meta` para `commandcode/deepseek/*`/`commandcode/meta/*` (mesma normalização; `commandcode/stealth/*` e `commandcode/<modelo>` de 2 níveis não contam), e, para slugs nativos Cursor, `xai` em `cursor-grok-*` / `cursor/grok-*` e `anysphere` em `cursor-composer-*` / `cursor/composer-*` — Criador é quem treinou os pesos, então Composer e Grok somam duas famílias) a partir dos candidatos + vereditos do gate ou estados pós-despacho. Ignora candidatos com `countsForDiversity=false` (ex.: `skippedAfterSuccess`, `skippedByPolicy`, `notAttempted`). **Só** criadores em `Test-LlmDelegateFamilyKnown` (lista versionada em `LlmDelegateTargetFamilySupport.ps1`) contam no piso; criador fora da lista cai em `droppedUnknownFamilies` / `unknownFamiliesPresent=true` e não abre o piso até a lista ser ampliada. `hasFallbackEvidence` exige **despacho efetivo** no elo de cadeia (`dispatchAttempted=true` ou `attempts≥1`) — skip auditável **sem** despacho **não** basta para `insufficientDiversityAfterFallback` (fica `insufficientDiversity`). Com evidência de fallback despachado e famílias respondidas abaixo do piso → `insufficientDiversityAfterFallback`. **Não** decide autorização (o gate é soberano). Self-test `Test-LlmDelegatePanelDiversitySelfTest.ps1`.
- `Resolve-LlmDelegatePeerReviewCloseout.ps1 -HadPreferredReviewers <true|false> -ManualReviewerSelection <true|false> [-PreferredReviewersOfferState not_made|offered|accepted|declined|deferred|not_applicable] [-SelectedReviewersJson <json>] [-PreferredReviewerStatesJson <json>] [-PreferredReviewersSnapshotJson <json>] [-DiversityState <state>] [-RoundId <id>] [-VNextState notProduced|pendingResubmission|resubmitted|resubmissionDeclinedByHuman] [-ResubmissionDeclinedBy <quem>] [-ResubmissionDeclineReason <motivo>]` — verifica o **fechamento** da revisão por pares: se não havia lista preferida resolvida e houve escolha manual de revisores, bloqueia o recibo final enquanto a oferta de salvar essa seleção não tiver sido feita; se havia lista preferida, `-SelectedReviewersJson` é obrigatório e `-PreferredReviewersSnapshotJson` deve trazer o envelope schema 3 do `Resolve-` do início da rodada; se a seleção manual informou `SelectedReviewersJson`, essa lista também vira contrato de completude. Em ambos os casos, expande titulares + `fallbackChain[]` e bloqueia estado ausente, duplicado ou sem correspondente (identidade por `backend`/`targetModelKey`/`attemptRole`/`fallbackOf`), estado incompleto (`gateAllow`, `dispatched`, `enqueued`) e `notAttempted` como estado primário silencioso. Estados finais de fallback incluem `quota`, `skippedAfterSuccess`, `skippedByPolicy` e `notAttempted`; skips precisam ter `countsForDiversity=false`. `-DiversityState insufficientDiversityAfterFallback` bloqueia o fechamento. **Eixo de estado da vN+1 (Achado A):** `pendingResubmission` bloqueia; `resubmissionDeclinedByHuman` bloqueia sem quem/motivo/`RoundId`; `resubmitted`/`notProduced` são neutros. O recibo ecoa `preferenceSource`, `effectivePreferredPath`, `effortApplied` (o valor registrado pelo harness de painel na linha de estado prevalece; sem ele, pedido ≠ `unset` segue `unsupported`), `attemptRole`, `fallbackOf`, `countsForDiversity`, `expectedPreferredReviewerStates`, `preferredReviewerStates` e `vNextState`. Self-test `Test-LlmDelegatePeerReviewCloseoutSelfTest.ps1`.

Harness de disparo do painel (orquestração mecânica — ver `### Harness de disparo do painel`):
- `New-LlmDelegatePeerReviewArtifacts.ps1` — preparador transacional de artefatos para rodada: aceita exatamente um entre `-ManuscriptText` e `-ManuscriptPath`, valida manuscrito não vazio, `RoundId` seguro e `ReviewersJson` com raiz array não vazia e `invokeArgs` objeto, grava `manuscript.md`, `reviewers.json` e `preparation-manifest.json` em UTF-8 sem BOM sob `<TempDir>/<RoundId>` via staging `.prepare-*`, sem chamar dispatcher/adapters. Emite uma linha JSON `xpz-llm-peer-review-artifacts-result`; em falha controlada, `success=false`, `roundStarted=false`, `dispatchStarted=false`, `reviewersDispatched=0` e limpeza do staging. Self-test `Test-NewLlmDelegatePeerReviewArtifactsSelfTest.ps1`.
- `Invoke-LlmDelegatePanelDispatch.ps1 (-ManuscriptPath <arq> | -ManuscriptText <texto>) -ReviewersJson <arq|inline> -PayloadSensitivity <public|kb-sensitive> [-BlindReview] [-RoundId <id seguro>] [-Cd <dir>] [-ParallelKbRoot <dir>] [-PolicyPath <json>] [-TempDir <dir>] [-OllamaConcurrency <1-16>]` (+ TEST-ONLY `-OpenCodeConfigPath`/`-CodexConfigPath`/`-BackendExeMap`/`-ClaudeCircuitStateRoot`) — harness **MECÂNICO** de despacho+coleta: a opção `-BlindReview` aceita apenas Codex + `public`, com validação do recibo; `-RoundId` (omitido → GUID) é validado **fail-closed** antes de qualquer despacho, com a mesma higiene do `New-LlmDelegatePeerReviewArtifacts.ps1` — só letras, números, ponto, hífen e underscore; `..`, `/` ou `\` lançam `BLOCK` —, porque o valor compõe caminho no ledger e em `%TEMP%\xpz-llm-panel-codex\<RoundId>\<NN>`. Quando recebe `-ManuscriptText`, prepara artefatos antes de qualquer despacho usando `New-LlmDelegatePeerReviewArtifacts.ps1`; falha de preparação emite `xpz-llm-panel-dispatch-result` próprio com `SchemaVersion=3`, `success=false`, `roundStarted=false`, `dispatchStarted=false` e zero revisores despachados. No fluxo de despacho, valida `invokeArgs.backend` antes do dispatcher; por titular roda o gate (sem autorizar), despacha os `allow` aos adapters `Invoke-*.ps1` em paralelo e registra `attemptRole=primary`, `rank`, `fallbackChain`, `countsForDiversity=true`. Para Claude Code no painel, usa `Invoke-ClaudeCodeAsync.ps1` + sidecar técnico atômico validado; stdout do adapter só é parecer quando `resultAccepted=true`. Depois ativa `fallbackChain` em ordem apenas para estados técnicos emitidos pelo dispatcher (`quota`, `timeout`, `error`, `unavailable`); bloqueios pré-despacho suprimem fallback, com a exceção explícita de `blindReviewUnsupported`, que permite procurar substituto compatível: sucesso do titular gera fallbacks `skippedAfterSuccess`; `gateAsk`/`gateDeny` e demais bloqueios pré-despacho geram `skippedByPolicy`; fallbacks respondidos contam diversidade, skips não contam; a invocação recursiva do fallback usa o executável PowerShell atual/validado, não `pwsh` cru resolvido pelo `PATH`. `noResponse` é reclassificação pós-hoc do orquestrador para resposta sem parecer utilizável, não gatilho primário do dispatcher. Emite `panel-summary.json` (`Kind=xpz-llm-panel-dispatch-result`, `SchemaVersion=3`, 1 linha de stdout) + `manifest.json` (schema próprio v1) + ledger por estado em `<TempDir>/<RoundId>/`, com contadores v2 de dispatch, processo, sidecar e fallback suprimido. **Não** injeta subagente nativo, **não** calcula piso/closeout/triagem/convergência/autorização — isso é do orquestrador. Self-test `Test-InvokeLlmDelegatePanelDispatchSelfTest.ps1`.

`-ManuscriptText` é reservado para payload curto. Para dossiê/manuscrito grande, use `-ManuscriptPath` para evitar o limite de linha de comando do Windows; origem ausente, origem ambígua e inline grande retornam JSON estruturado (`manuscript-source-missing`, `manuscript-source-ambiguous`, `manuscript-text-too-large`).

**Três artefatos distintos** (não confundir): **política por-KB** (`llm-delegation-policy.json`, autorização durável, raiz da pasta paralela) ≠ **capacidade** (`capabilities.json`, probe do instalado, machine-level) ≠ **preferência** (cascata `preferred-reviewers.<orchestrator>.json` → `preferred-reviewers.json` machine, curadoria do usuário, machine-level). A curadoria **schema v3** traz titulares `delegation-cli` e/ou `orchestrator-native-subagent` ordenados por `rank`; CLI pode ter `fallbackChain[]` por titular (nativo proíbe cadeia); fallback é substituto auditável, não autorização, não pool opcional e não reduz o piso de diversidade. A curadoria é **ofertada, nunca gravada automaticamente**, em quatro momentos: (a) no 1º uso de revisão por pares sem lista — pergunta *just-in-time* antes de oferecer painel e, depois que o usuário escolher revisores para a rodada, oferta separada para salvar essa seleção; (b) opt-in na `xpz-skills-setup` (setup de máquina); (c) recalibração sob demanda ou por defasagem (`updatedAt`); (d) quando uma seleção manual recorrente divergir da lista existente e o usuário pedir ou confirmar recalibração. Sem lista, o agente não deve presumir assinatura de Gemini/Copilot/Codex cloud nem conta em `Antigravity`/`Grok` ou ignorar `Claude Code`/`opencode`; pergunta ao usuário quais revisores estão disponíveis/preferidos e então roda o gate por destino.

**Quatro eixos na seleção de revisores** (não confundir):

| Eixo | Pergunta | Quem responde |
|---|---|---|
| **Capacidade detectada** | O backend está instalado? Quais modelos aparecem? | `capabilities.json` e sondas locais |
| **Assinatura/login** | O usuário tem conta funcional nesse serviço? | Só o humano ou uma preferência já registrada |
| **Preferência** | O usuário quer usar esse revisor? | `preferred-reviewers.json` ou confirmação explícita |
| **Autorização por KB** | O payload pode ir para esse destino? | `llm-delegation-policy.json` + gate |

Nenhum eixo substitui outro. Um backend instalado sem assinatura/login funcional não é revisor
disponível. Um `allow-external` na política autoriza envio de dados para aquele destino, mas
não escolhe revisor nem prova preferência humana. Um `ask` indica autorização pendente, não
convite obrigatório ao painel. A preferência é humana e nunca deve ser inferida só de
capacidade detectada ou autorização por KB. **Onde cada eixo é mantido (não colapsar num campo
só):** capacidade vem do `capabilities.json`/sondas; assinatura/preferência só do humano ou do
`preferred-reviewers.json`; autorização do gate (`Resolve-LlmDelegateAuthorization.ps1`) por
destino. Nenhum componente decide pelo outro.

**Composição toda-externa em contexto kb-sensitive (Achado B).** A lista preferida é
machine-level e **contexto-agnóstica**: em sessão dentro de pasta paralela de KB (payload
`kb-sensitive`), uma composição preferida **toda-externa** manda conteúdo sensível para fora a
cada revisor. O gate (`Resolve-LlmDelegateAuthorization.ps1`) continua soberano por destino,
mas, **antes** de despachar, o orquestrador deve **avisar** que a composição é toda-externa e
**perguntar** ao humano se quer incluir um revisor **local**. Se **não houver** revisor local
disponível, **parar** e reportar — não escolher externo por inércia/falta de alternativa. Isto
**não veta** envio externo: o humano ainda pode autorizá-lo e o gate por destino continua soberano;
o ponto é **não proceder por inércia** sem o nó humano, não proibir externo autorizado. Descoberta
de local **não** por `Get-Command` como caminho principal (ver `### Protocolo de descoberta e
bootstrap de capacidade`).

**Apresentação do override e camadas permitido≠prudente (reforço do Achado B).** Quando a
composição é toda-externa e **não há revisor local**, o **default declarado** é parar/incluir
local; seguir só com externo é **override consciente**, válido **apenas por autorização textual
explícita** do humano — **ausência de veto não é autorização**. É **proibido** apresentar "seguir
só externo" como opção **neutra co-igual** à de incluir local. O gate de autorização responde
**"é permitido enviar?"**, nunca **"é prudente/recomendado?"**: `allow` autoriza, mas **nunca é,
por si, recomendação**, e a cautela do Achado B é **camada separada que `allow` não dispensa**;
`gate=deny` invalida o override (gate soberano) e `gate=allow` **não substitui** o aviso de risco
abaixo. O default é de **apresentação**, não bloqueio absoluto: o humano pode pré-autorizar
externo numa frente anterior, mas a pré-autorização cobre só o **modo** (o override do Achado B),
**não dispensa** o aviso de risco por destino abaixo (eixos ortogonais) e só vale se precedida de
aviso equivalente. **Não enquadrar** custo/latência do painel inteiro como argumento para
reduzi-lo a subconjunto, salvo pedido explícito do humano (o piso de famílias é mínimo de
validade, não alvo).

**Aviso de risco proporcional antes de envio externo `kb-sensitive`.** Quando o payload é
`kb-sensitive` (definição canônica acima — não redefinir) **e** o destino é externo, antes de
enviar, **na mesma mensagem** do pedido de autorização, o agente **enumera (não rotula)**:
(i) **o quê concretamente sai** — conteúdo enumerado (ex.: "estrutura de transações + ~430
atributos do schema da KB <nome>"), nunca só "kb-sensitive"; (ii) **número + lista nominal** de
destinos, cada destino externo sendo uma **divulgação independente**; (iii) **irreversibilidade
material**: "sem recall sob controle do agente; pode haver retenção/log/treino conforme o
destino" (sem afirmar política específica não verificada). Payload grande: resumir por
**categoria + escopo + amostra** sem perder concretude. Os três pontos cabem na mesma mensagem,
em partes claras, mas **não** comprimidos como "risco + ok?" nem com a resposta sugerida;
**depois o agente para e aguarda**. Consentimento é **por destino**: cada destino externo novo —
inclusive a mesma combinação numa nova invocação ou sessão — dispara novo aviso; **não há
carry-over**. Se parte do payload já saiu, declarar abertamente o que vazou e tratar como novo
aviso. Registro no recibo: `riskNotice{what, destinations[], irreversibility}` e, no override,
`overrideOfAchadoB` (`consciousOverride` quando o humano autoriza externo sem local;
`notApplicable` quando há revisor local em uso), `humanAuthorizer` + `authorizationTextRef`
(a fala que autorizou, não só `by=human`) e `localReviewerStatus`
(`noneAvailable`/`unavailable`/`declined`/`inadequate`). **`consciousOverride` exige
`localReviewerStatus` resolvido** — incompatível com verificação omitida.

Quando `preferred-reviewers.json` existe, ele alimenta a lista preferida de **candidatos** do
painel; não é mera lista opcional para o agente escolher o mínimo, nem autorização para envio.
O orquestrador deve rodar gate por revisor preferido e passar a lista completa de candidatos
preferidos + vereditos para `Resolve-LlmDelegatePanelDiversity.ps1`, não um subconjunto
auto-selecionado. Revisor preferido com `allow` deve ser despachado quando a rodada o alcança,
salvo decisão humana explícita de reduzir o painel; `ask` deve ser apresentado ao humano em lote
quando necessário; `deny`, indisponibilidade, timeout, erro técnico, fallback pulado ou interrupção
por primeiro gap não autorizam omitir os demais em silêncio — cada titular/fallback aplicável recebe
estado no recibo (`responded`, `noResponse`, `timeout`, `quota`, `error`, `gateAsk`, `gateDeny`,
`unavailable`, `skippedAfterSuccess`, `skippedByPolicy`, `notAttempted`,
`skippedByHumanDecision`, `stoppedOnGap`). Estados pulados devem carregar
`countsForDiversity=false`. **`responded` exige parecer utilizável**: um retorno
off-task/sem-parecer/vazio **ou on-task porém substantivamente vazio/raquítico** (terminou em `stop` mas não se posiciona sobre o manuscrito) é **`noResponse`**, não
`responded` — senão o recibo infla o aproveitamento e um off-task pode satisfazer **falsamente** o
piso de "≥2 famílias efetivamente consultadas" (ver [`15-revisao-por-pares.md`](../15-revisao-por-pares.md),
recibo). Preferência continua subordinada à política de papel e
ao gate.

Sem `preferred-reviewers.json`, o agente não deve recomendar composição padrão com Gemini,
Copilot, Codex cloud, Antigravity, Grok ou qualquer externo só porque o backend foi detectado ou o gate devolveu
`allow`/`ask`. A pergunta correta é de calibração: quais ferramentas o usuário tem e quer usar.
Quando houver contexto conversacional explícito (por exemplo, o usuário já disse que tem
`Claude Code` e `opencode/Ollama Cloud`, ou que não tem Gemini), esse contexto prevalece sobre
inventário genérico.

### Formato obrigatório sem `preferred-reviewers.json`

Quando `Resolve-LlmDelegatePreferredReviewers.ps1` devolver `hasPreferences=false`, a resposta
ao usuário deve seguir este formato enxuto antes de qualquer envio:

1. Declarar que não há lista de revisores preferidos configurada.
2. Declarar a classe do payload (`public` ou `kb-sensitive`).
3. Perguntar: "Quais ferramentas/modelos você tem e quer usar como revisores?"
4. Citar exemplos de ferramentas em linguagem humana (`Claude Code`, `opencode/Ollama Cloud`,
   `Codex`, `Copilot`, `Gemini`, `Antigravity`, `Grok`, subagente nativo), mas **filtrar** qualquer ferramenta que o
   usuário já tenha descartado na conversa corrente.
5. Declarar que inventário detectado e veredito de autorização são diagnóstico, não preferência:
   o gate será rodado por destino depois da escolha.

É proibido incluir recomendação de composição nesse ponto, em especial frases como "uma opção
objetiva seria", "o caminho mais simples seria" ou "eu sugiro X + Y", quando houver revisor externo
sem preferência registrada. Se for útil citar inventário, rotular como diagnóstico separado e sem
promover itens detectados a opção recomendada. Não usar `allow-external` ou `ask` como argumento
para escolher revisor; autorização decide envio, não preferência.

### Protocolo de descoberta e bootstrap de capacidade

Para descobrir os revisores disponíveis, a ordem é: **(1)** `capabilities.json` (manifesto
sanitizado machine-level) → **(2)** `Resolve-*ModelLocality` por backend → **(3)** `opencode models`
(catálogo opencode). `Get-Command` e sondas de presença (`--version`/`--help`) são **só
diagnóstico auxiliar de último recurso**, nunca prova de assinatura/preferência (não as use como
caminho principal). Isso vale para **descobrir** revisores. Para confirmar que um CLI já escolhido pode ser
iniciado no ambiente do despacho, usar os `Resolve-*Exe`: `installed: true` no manifesto não prova isso. Ver
`## LIMITE CONHECIDO — AMBIENTE ISOLADO DO HARNESS (CLI CADASTRADO ≠ CLI UTILIZÁVEL)`.

**Frescor do `capabilities.json`** é pelo campo **`generatedAt`** (carimbo real do manifesto —
**não** `updatedAt`, que pertence ao `preferred-reviewers.json`). Os três artefatos têm carimbos
distintos: `capabilities.json` = `generatedAt`; snapshot por-KB = `snapshotAt`/`sourceGeneratedAt`;
`preferred-reviewers.json` = `updatedAt`. Manifesto defasado **não** é verdade do gate — é dica
best-effort; ofereça regerar (`Build-LlmDelegateCapabilityManifest.ps1`, opt-in) e use sondas
vivas para desempatar.

**Bootstrap quando `capabilities.json` não existe (máquina virgem)** — não falhar duro, não criar
stub silencioso, não fabricar assinatura: (1) `Resolve-LlmDelegatePreferredReviewers.ps1` devolve
`hasPreferences=false` → perguntar ao usuário (formato acima); (2) resolver capacidade por **sondas
vivas só-para-a-rodada** (`opencode models` + `Resolve-*ModelLocality` do backend escolhido); (3)
**oferecer** gerar o manifesto opt-in — nunca gravá-lo automaticamente. **Fim da cadeia:** se
nenhuma fonte resolver capacidade, **perguntar ao humano/parar** — não inventar composição.
**Fallback de silêncio humano:** se `hasPreferences=false` e o humano **não responde** à pergunta
de calibração, **não** prosseguir para revisor **externo** por heurística; parar (ou só local) e
**registrar o bypass** no recibo/livro-razão. Sem resposta ≠ autorização implícita.

### Persistência após escolha de revisores

Quando `Resolve-LlmDelegatePreferredReviewers.ps1` devolver `hasPreferences=false` e o usuário
escolher revisores para a rodada, o agente deve tratar duas persistências como decisões
independentes:

1. **Autorização por KB/projeto**: se o payload for `kb-sensitive`, perguntar se o conteúdo pode
   ser enviado aos destinos externos em `ask`. Se o usuário quiser persistir essa autorização,
   gravar `llm-delegation-policy.json` na raiz da pasta paralela da KB/projeto.
2. **Curadoria de revisores preferidos**: oferecer salvar **a seleção que o usuário já fez** via
   `Set-LlmDelegatePreferredReviewers.ps1 -Orchestrator <harness> -Scope …`
   (obrigatórios no corpo; ausência → exit 1). **Regra de escopo (edição nesta sessão):**
   1. Rodar `Resolve-… -Orchestrator <harness>` e ler `preferenceSource` /
      `effectivePreferredPath` / `cascadeOrchestratorExists` / `cascadeMachineExists`.
   2. Se o pedido for a lista preferida **deste harness** (padrão quando o usuário não diz
      «lista da máquina» / «todos os harnesses»):
      - se `preferenceSource=orchestrator` **ou** `cascadeOrchestratorExists=true` →
        `-Scope orchestrator` (editar o ficheiro que o Resolve já lê);
      - se só existe machine (`preferenceSource=machine` ou só `cascadeMachineExists`) →
        `-Scope machine` **ou** criar orchestrator se o usuário quiser lista só deste harness;
   3. `-Scope machine` com ficheiro do orquestrador presente só com pedido **explícito** de
      lista machine; o `Set-` emite `harnessResolveReadsThisPath=false` e
      `diagnostics` contendo `machine-write-shadowed-by-orchestrator-file` — **mostrar isso
      antes/depois** e não tratar a gravação como «lista do Cursor/Claude/… atualizada».
   4. Recibo mínimo antes de gravar: path efetivo, `preferenceSource`, ranks atuais, e se
      machine e orchestrator divergirem, dizer qual muda e qual continua a mandar neste harness.
   O path efetivo é o da cascata schema 3 sob `%LOCALAPPDATA%\xpz-llm-delegate\` — **não** citar
   um path fixo como única opção; a fonte de verdade é o envelope do `Resolve-`.
   Essa oferta não bloqueia a rodada: se o usuário recusar ou não responder, seguir com a seleção
   ad-hoc já autorizada para a rodada.

Preferência ≠ autorização. Persistir `llm-delegation-policy.json` autoriza envio para destinos,
mas não escolhe revisores nem prova preferência humana. Persistir a curadoria facilita a oferta
de painel futuro, mas não substitui o gate por KB/projeto. Se já existir lista preferida resolvida
e o usuário fizer uma escolha manual diferente para uma rodada, tratar como override ad-hoc: não
sobrescrever a lista automaticamente; só oferecer recalibrar se o usuário pedir, se a divergência
parecer recorrente ou se ele confirmar explicitamente.

### Matriz de suporte do modo cego delegado

O modo normal é o padrão e aceita o contexto próprio de cada harness sem exigir prova de ausência de memória. O agente pode oferecer o modo cego quando útil; sua ativação exige pedido ou concordância explícita do usuário. Sem escolha, segue em modo normal, sem pergunta obrigatória. Esta é a matriz normativa única para filtrar titulares e fallbacks antes da composição do painel e antes de pedir autorização para envio. As colunas de papel no painel, transporte do prompt e modo cego são eixos separados.

As versões locais abaixo foram lidas com `--version` e ajuda do CLI, na data indicada em cada linha. A medição da ajuda identifica opções observadas, mas não prova isolamento geral de memória/histórico.

| Backend | Papel no painel | Transporte do prompt | Despacho normal | Modo cego delegado nesta entrega | CLI local medido |
|---|---|---|---|---|---|
| opencode | semantic-only (`reviewer-ro`) | stdin | disponível | indisponível | `2.7.0` (2026-12-30); `run --help` lista `--continue`, `--session`, `--fork`, `--worktree`, `--title`, `--archived` e `--auto`; `session --help` lista gerenciamento de sessões; nenhuma rota cega nas ajudas consultadas |
| Codex | git-capable | stdin | disponível | disponível somente para `public` | `codex-cli 0.164.0-alpha.11.1` (2026-10-24); `codex exec --help` mostra `--ephemeral` e overrides `-c` usados pelo adapter |
| Claude Code | semantic-only no painel | stdin | disponível | indisponível | `2.1.296` (2026-10-24); `--no-session-persistence` trata persistência, não comprova cegueira |
| GitHub Copilot CLI | semantic-only | argv (limite ~30000 caracteres) | disponível | indisponível | `1.0.86` (2026-10-24); `--enable-memory` não comprova isolamento por chamada |
| Gemini CLI | semantic-only | argv (limite ~30000 caracteres) | disponível | indisponível | `0.54.0` (2026-10-24); ajuda mostra retomada/arquivo de sessão, sem rota cega documentada |
| Antigravity CLI | semantic-only (`public-review`) | argv (limite ~30000 caracteres) | disponível somente para `public` | indisponível | `1.6.4` (2026-12-25); modo somente leitura/scratch não comprova isolamento de memória |
| Grok CLI | semantic-only (v1) | file-prompt (`--prompt-file`; sem teto argv) | disponível somente para `public` | indisponível | `2.0.15` (2026-12-11); `--permission-mode plan` + `--tools Read,Grep,Glob`/scratch não comprovam isolamento de memória; `--sandbox` residual |

`stdin`/`argv`/`file-prompt` descreve o transporte do adapter. `git-capable`/`semantic-only` descreve a execução que o revisor faz no painel pré-push. Uma sessão nova, modo `plan`, sandbox somente leitura, scratch ou flag de não persistência não equivalem por si sós a modo cego. Uma chamada delegada nova não recebe automaticamente o transcript do orquestrador nem pareceres anteriores; cada CLI ainda pode ter instruções ou memória próprias.

### Harness de disparo do painel (`Invoke-LlmDelegatePanelDispatch.ps1`)

É o «harness de disparo» previsto em [`15-revisao-por-pares.md`](../15-revisao-por-pares.md) (`## Futuros`): mecaniza o
despacho+coleta que antes era ad-hoc. A fronteira **orquestrador ↔ harness** é estrita:

```
ORQUESTRADOR (fora do harness)                 │  HARNESS (Invoke-LlmDelegatePanelDispatch.ps1)
───────────────────────────────────────────── │ ─────────────────────────────────────────────
injeta subagente nativo                        │  por revisor: modelo efetivo + fail-closeds
piso de diversidade (Resolve-...PanelDiversity)│  gate por revisor (Resolve-...Authorization), sem autorizar
closeout (Resolve-...PeerReviewCloseout)       │  despacho CONCORRENTE dos allow (ForEach-Object -Parallel
triagem do 1º gap / convergência / vN+1        │    -ThrottleLimit 8 + SemaphoreSlim só p/ ollama-cloud/*)
autorização dos `ask` (lote ao humano)         │  classificação ESTRUTURAL do resultado (sem ler a prosa)
matriz + filtro de suporte cego (quando pedido)│  checagem final Codex/public + validação do recibo
recibo humano + livro-razão                    │  ledger por estado + panel-summary.json + manifest.json
reclassificação responded→noResponse (off-task)│  estados emitidos ⊆ {responded,error,quota,unavailable,timeout,
decisão humana sobre redisparo isolado         │    gateAsk,gateDeny,skippedAfterSuccess,
                                                 │    skippedByPolicy,notAttempted}
```

**Modo cego delegado (opt-in).** O orquestrador consulta a matriz acima antes de compor o conjunto e antes de pedir autorização; filtra titulares e fallbacks sem suporte e roda o `Resolve-LlmDelegatePanelDiversity.ps1` existente sobre os candidatos restantes. Na pré-push, conserva também pelo menos um revisor `git-capable`. O dispatcher não calcula diversidade nem autoriza `ask`: é uma defesa final para aceitar apenas Codex + payload `public`, e valida o recibo depois que o adapter termina. O modo acordado vale para todo o ciclo autorizado, incluindo novas versões e substitutos, até o usuário alterá-lo. Nas rotas por dispatcher ou manual, o orquestrador reaplica a escolha em cada despacho; no cego, passa o switch em todas as novas rodadas. Uma troca de versão ou de revisor não autoriza voltar silenciosamente ao normal nem exige nova confirmação da mesma escolha.

`-BlindReview` é um switch opcional do dispatcher e, no painel, só chega ao adapter Codex quando `PayloadSensitivity=public`. `invokeArgs.blindReview` continua sendo argumento desconhecido em `droppedArgs` e não ativa o modo. Combinação incompatível encerra antes de gate/adapter com `state=unavailable`, `reason=blindReviewUnsupported`, `preDispatchBlocked=true` e sem recibo. O adapter `Invoke-Codex.ps1`, se chamado direto, recusa a mesma combinação antes de ler o prompt. Esse motivo exato pode ativar uma cadeia de fallback para encontrar candidato compatível; outros bloqueios pré-despacho, inclusive de confidencialidade, continuam suprimindo fallback conforme a política existente. Se a cadeia inteira não tiver modo compatível, nenhum adapter é executado.

Cada registro inclui `blindReviewRequested` (booleano) e `blindReviewReceiptVerified` (`true`, `false` ou `null`). No modo normal, os valores são `false`/`null`, sem validação adicional do recibo; falha técnica, timeout, quota, gate, item não tentado e item pulado preservam `null`. Para resposta Codex cega em payload `public`, o dispatcher exige um único par `lastmsg`/`request.json` que corresponda por texto, caminho completo e `jobId`. O JSON deve trazer `blindReview=true`, `ephemeral=true`, `executionMode=ephemeral-blind-review` e `memoryOverrides` com `features.memories`, `memories.use_memories` e `memories.generate_memories` como booleanos `false`. Recibo ausente, inválido, divergente ou ambíguo invalida a resposta: `state=unavailable`, `reason=blindReviewReceiptInvalid`, `blindReviewReceiptVerified=false` e `countsForDiversity=false`; a cadeia de fallback segue a regra existente para `unavailable`.

O fallback filho recebe o switch por um único token `-BlindReview`; registros de fallback explícito, falha sintética do dispatcher filho e fallbacks pulados preservam `blindReviewRequested`, sem converter recibo desconhecido para `false`. O resumo continua com `SchemaVersion=3`; os dois campos são aditivos.

- **Modelo efetivo:** opencode = `invokeArgs.model` ou o `targetModelKey` de **entrada** (o resolvedor opencode exige `-Model`; o gate recebe o mesmo valor); codex = `invokeArgs.model` ou, se ausente, gate **sem** `-Model` → último segmento do `targetModelKey` retornado; claude-code/copilot/gemini/antigravity/grok = `invokeArgs.model` **obrigatório** (ausente → `state=error` fail-closed). `targetModelKey` nulo onde exigido (opencode/codex) → `state=error`. Antigravity é adicionalmente fixado em `public-review`; o grok recusa `auto`/`default`/vazio **antes do gate** (`D2painel`) e retira o prefixo `grok/` antes do `--model`. Em Antigravity e grok, depois do gate, um `allow` para `kb-sensitive` termina antes do adapter em `unavailable` + `refusedSensitivity`. **Assimetria D2fam+ (só grok):** `family` explícita divergente da resolvida pelo D2map é recusada **antes do gate**, no titular e no fallback, com `state=error`, `reason=family-divergent`, `attempts=0`, `dispatchAttempted=false`, `countsForDiversity=false`; `resolved=$null` + qualquer família explícita conta como divergente, e o ledger grava a resolvida/`$null`, não a explícita rejeitada. O contrato `family` dos outros backends não muda.
- **Esforço de raciocínio:** o campo top-level `reasoningEffort` do revisor (`unset|low|medium|high|xhigh`, o mesmo do schema 3 da lista preferida) é repassado ao CLI só onde ele expõe o parâmetro: claude-code → `--effort`; codex → `-c model_reasoning_effort=<nível>` (sobrepõe o `config.toml`); opencode → `--model provider/model#variant`, **só** quando o catálogo do opencode declara essa variante para o modelo (`Get-OpenCodeModelVariantNames`); nunca `--variant`. Cada registro traz `effortRequested`, `effortApplied` (`unset`, `applied`, `unsupported` — copilot/gemini/antigravity/grok ou catálogo ilegível —, `notDeclaredByModel` ou `notDispatched` — pedido que não chegou ao adapter) e `effortDetail`. Valor fora do enum → `state=error` fail-closed, sem despacho. Subagente nativo não tem parâmetro de esforço (fora do harness). Medido em 2026-09-28: os modelos `commandcode/*` e `opencode/big-pickle` declaram `variants` vazio, logo `notDeclaredByModel`.
- **`responded` é MECÂNICO** (texto não-vazio), **não** «parecer válido»: o harness não inspeciona o conteúdo. A reclassificação `responded`→`noResponse` (revisor off-task **ou on-task raquítico**) é **post-hoc do orquestrador** antes do closeout (`15-revisao-por-pares.md`, `## Recibo e livro-razão`) — um off-task **ou parecer raquítico** não soma para o piso.
- **Contenção = trava fail-closed PER-BACKEND (Posição B, decisão de segurança):** as chaves de contenção do backend que as aceita — claude-code `{permissionMode,tools,maxTurns}` (`maxTurns` é **chave morta** desde 2026-07-25), opencode `{agent}`, gemini `{approvalMode != plan}`, antigravity `{mode,agent,approvalMode,profile,cd,scratchPath,simulateCleanupFailure,receiptPath,antigravityExe,message,messagePath}`, grok `{cd,tools,permissionmode,mode,yolo,bypass,message,messagepath,grokexe}` — são **recusadas** (`securityBlockedArgs`) e **não** repassadas ao adapter. O mesmo vale, no Claude Code de painel, para chaves internas do adapter assíncrono. O dispatcher injeta por conta própria `Profile=public-review` e `ReceiptPath`; o chamador não pode sobrescrever postura, cwd, seams de teste, executável ou prompt. No grok, o único override de executável é o `-GrokExe` do teste/`BackendExeMap` do dispatcher — **nunca** `invokeArgs.grokexe`. O despacho segue com os **defaults do adapter** (não «sandbox garantido»): no Claude Code isso é `plan` + `Bash,Read,Glob,Grep` — Bash≠sandbox RO; allowlist de forma da máquina/projeto pode permitir mutação. **No opencode**, o default continua least-privilege (`reviewer-ro`); como o painel bloqueia `{agent}`, o revisor opencode **sempre** cai no `reviewer-ro`. `approvalMode=plan` (gemini) → `droppedArgs` silencioso; codex/copilot não têm parâmetro de contenção. Governança de `$ContentionKeys`: o conjunto deriva da inspeção de `--help` da versão instalada e de aliases/equivalências de flags; qualquer evolução exige mapeamento explícito no topo do dispatcher e cobertura no self-test.
- **Claude Code no painel:** o backend não usa o adapter síncrono; usa `Invoke-ClaudeCodeAsync.ps1`, que lê `stream-json`, grava sidecar técnico atômico (`claude-code-async-sidecar`, `SchemaVersion=1`) e só envia ao stdout o texto final aceito quando `resultAccepted=true`. O aceite exige texto não vazio e evento terminal `type=result`, `subtype=success`, `is_error=false`; texto parcial seguido de timeout, encerramento sem terminal válido ou falha de limpeza sensível vira `failureAfterText`/erro, sem stdout aceito. O dispatcher valida o sidecar antes de projetar estados: `completed+true→responded`, `completed+false→error`, `timeout→timeout`, `quota→quota`, `unavailable→unavailable`, `internalError→error`; `cancelled` é inesperado e vira `error`. `panel-summary.json` é `SchemaVersion=3` em sucesso e falhas estruturadas, enquanto `manifest.json` e o preparador mantêm seus schemas próprios. Em `kb-sensitive`, texto bruto parcial não persiste; hashes de stream/stderr são omitidos e o único texto bruto aceito é o `.verdict.txt`.
- **Registro do ledger / defesa de leak nativo:** cada registro de revisor no `panel-summary` / ledger traz `ledgerIndex`, `entryIndex`, `suppressedFallbackChain` e `dispatchChannel` (canal de despacho efetivo). O harness **não** injeta subagente nativo; se `backend=orchestrator-native` vazar no `ReviewersJson` do dispatcher, o registro fecha fail-closed com `state=error`, `reason=orchestrator-native-leaked-to-dispatch` e, se houver cadeia, `fallbackSuppressedReason=primary-native-leaked` (sem despachar adapter CLI). O spawn nativo continua sendo do **orquestrador**, fora deste harness.
- **Fontes de `unavailable`:** opencode em `kb-sensitive` → `unavailable`; no Antigravity `public-review` e no grok v1, somente um `allow` do gate para `kb-sensitive` é convertido antes do adapter em `unavailable` + `refusedSensitivity` (`ask`/`deny` permanecem estados do gate). `cliMissing`, `inputTooLarge` e `unsafeWorkspace` do perfil Antigravity também projetam `unavailable`; `unauthenticated`, `invalidOutput`, `toolPermissionDenied`, `processFailure` e limpeza `failed` projetam `error`; timeout mantém `timeout`. **Precedência:** a classificação de estado por sentinela específica (cota/timeout) **vence** a `reason` genérica do recibo quando divergem. Com o adapter Antigravity `public-review` tipando cota (`Reason=quota`), state e reason alinham e o campo fica limpo (`quota`). Quando ainda divergem (ex.: residual de timeout do adapter vs `state=quota` do dispatcher pelo texto do BLOCK — o dispatcher é mais permissivo, `quota` sem `\b`), a composição `quota; adapterReason=...` preserva as duas leituras. `cleanupIncomplete` pode ficar como diagnóstico num `responded` quando a limpeza é apenas `degraded`. No Claude Code, a recusa heurística `workspace-not-trusted` projeta `unavailable`. O adapter opencode não tem `-Cd`; codex/claude-code/gemini/copilot recebem `-Cd` por precedência. Antigravity deixou de receber `-Cd`: o perfil cria scratch próprio e registra `cliVersion`, keyring não isolado e limpeza no recibo. O grok também não recebe `-Cd`: cria scratch próprio, limpa o prompt-file em `finally` e não isola keyring/sessão global.
- **Fallback de curadoria v2:** depois da rodada dos titulares, o harness ativa `fallbackChain` em ordem para falha técnica/indisponibilidade emitida pelo dispatcher (`quota`, `timeout`, `error`, `unavailable`). Sinais explícitos de falta de saldo/cota/limite (`402`, `429`, `Payment Required`, `insufficient coding plan balance`, `quota`, `rate limit`, `resource_exhausted`, `credits`/`balance`/`saldo` + `exhausted`, `too many requests`, `weekly usage limit`, `hit your usage limit`, `limite de uso`, `sem quota`, `saldo insuficiente`) viram `quota`; **`exhausted` sozinho não conta** — erro genérico de rede ou contexto (`retries exhausted`, `connection pool exhausted`, `context window exhausted`) é `error`, para não mandar o operador esperar reset de ciclo por falha que não é de cota (caso negativo travado em `Test-InvokeLlmDelegatePanelDispatchSelfTest.ps1`); a recusa canônica `workspace-not-trusted` vira `unavailable`. No Claude Code, o circuito durável de cota bloqueia antes de spawn/prompt por chave-base (não por `rateLimitType`) e varre variantes da chave; `state-json-invalid` é evidência por variante e não é apagado automaticamente. Bloqueio pré-spawn/prompt suprime fallback automático sem regra explícita (`fallbackSuppressedReason=pre-dispatch-block-not-fallback-safe`). Sucesso do titular gera `skippedAfterSuccess`; `gateAsk`, `gateDeny` e bloqueio de validação pré-despacho geram `skippedByPolicy`. Fallback respondido herda a regra de parecer utilizável do orquestrador e pode contar diversidade; skips e `notAttempted` sempre têm `countsForDiversity=false`. `noResponse` fica reservado à reclassificação pós-hoc do orquestrador quando houve texto sem parecer utilizável; não é gatilho primário do dispatcher.
- **Recibo humano de `quota`:** o estado `quota` é **categoria operacional**, não diagnóstico de
  periodicidade. No recibo final, escrever "bateu limite de uso" ou "retornou limite de uso" e
  preservar a evidência técnica em arquivo/ledger. Não converter mensagens do CLI em "mensal",
  "semanal" ou "janela de 5 horas" por inferência; quando o tipo/período não estiver comprovado,
  declarar explicitamente `tipo/período não determinado`.
- **single-flight DIFERIDO (decisão II-b):** uma falha concorrente de `ollama-cloud/*` vira `error` + ledger cru + `concurrencySaturationWarning` por stderr; a recuperação automática fora da `fallbackChain` depende do **contrato de saída tipado dos adapters** (frente 999) — o orquestrador só pode redisparar isolado com decisão humana explícita.
- **Disciplina de stdout:** o harness é processo filho; `panel-summary.json` é a **única** linha de stdout (`[Console]::Out`); todo texto humano sai por `[Console]::Error` (lição do `Sync-GeneXusXpzToXml`: `Write-Host`/`Write-Warning`/`Write-Information` **vazam** para o stdout capturado). O **chamador captura stdout e stderr separadamente**; redirecionar stderr→stdout corromperia o JSON.
- **NÃO generalizar status tipado para todos os adapters por esta frente:** o contrato tipado foi fechado apenas para Claude Code no painel. A refatoração dos demais adapters continua sendo frente própria no 999.

## Forma canônica de invocação dos adapters

A allowlist do harness (Claude Code, Codex, OpenCode, Cursor) casa comandos **atômicos**, não comandos compostos. Cada variante de forma exige uma entrada de allowlist distinta — deriva que, além de incomodar, gera prompt de autorização desnecessário quando o match literal falha.

**Princípio:** comando **atômico**, prompt sempre por **`-MessagePath <arquivo>`**, zero aspas embutidas para o prompt. A raiz do atrito é prompt inline + múltiplos segmentos entre aspas no mesmo comando quebrando o match literal da allowlist — `-MessagePath` + comando atômico elimina isso.

**Forma por ferramenta (cada uma casa a sua família de entrada na allowlist):**

- Pela ferramenta **Bash** (forma primária), com `cwd` na raiz do repo, path **relativo**:
  `pwsh -NoProfile -File scripts/<Adapter>.ps1 -MessagePath <arquivo> [demais parâmetros do adapter]`
  — casa a entrada `Bash(pwsh -NoProfile -File scripts/*)`.
- Pela ferramenta **PowerShell** (fallback), path **absoluto**:
  `& "<abs>\scripts\<Adapter>.ps1" -MessagePath <arquivo> [demais parâmetros do adapter]`
  — casa as entradas `PowerShell(& "<repo>\scripts\*" *)`.

> **Importante (cobertura por ferramenta):** o path **relativo** é a forma coberta **via Bash**; o fallback **PowerShell** é coberto na forma de path **absoluto**. **Não** existe entrada ampla cobrindo path relativo via PowerShell — então não use `& "scripts\<Adapter>.ps1"` (relativo, via PowerShell) como forma canônica. Manter cada forma na sua ferramenta evita recair em variação não coberta.

**Síncrono vs assíncrono (parâmetros próprios do adapter):**

- Síncrono `Invoke-*`: `-MessagePath <arquivo> [-Model <m>] [-TimeoutSec <s>]`; o `Invoke-Codex.ps1` também aceita `-BlindReview`. **Exceção:** no `Invoke-Grok.ps1` o `-Model` é **obrigatório** (sem default) e o prefixo `grok/` é retirado antes do `--model`; nos demais adapters `[-Model <m>]` é opcional.
- Assíncrono `Start-*Job` (os existentes: opencode, Codex, Claude Code — Gemini/Copilot/Antigravity/Grok **não** têm job): `-MessagePath <arquivo> [-Model <m>] [-NoWatcher] [-TempDir <dir>] [-KeepDays <n>]` — `-TimeoutSec` **não** se aplica aos jobs. Só o **opencode** tem timeout de observador opt-in: `-WatchTimeoutSec` (default 0) em `Start-OpenCodeJob`/`Watch-OpenCodeJob`; Codex e Claude Code **não** têm esse parâmetro. A regra `-MessagePath`/atômico vale igual para os dois.

**Arquivo de `-MessagePath`:** preferir caminho **sem espaços**, sob o `Temp` do usuário (`%LOCALAPPDATA%\Temp`, já allowlistado para escrita) — fecha o ciclo escrita+leitura sem prompt; se o caminho exigir aspas, um **único** par e nada de prompt inline.

**Modo normal e modo cego opcional:** a rotina e o painel usam o modo normal por padrão. O pedido simples `execute a rotina pre push, sem push` continua restrito ao harness atual e não autoriza chamar este adapter como revisor adicional. A chamada cega Codex pode ser oferecida quando útil; após pedido ou concordância explícita, use `-BlindReview` e payload `public`; no painel, o dispatcher propaga o switch e valida o recibo, e o processo filho não dispara outro `-BlindReview`. Pela forma Bash canônica, com `cwd` na raiz do repositório: `pwsh -NoProfile -File scripts/Invoke-Codex.ps1 -MessagePath <arquivo> -BlindReview -RetentionMode public`. O adapter recusa `-BlindReview` com `-RetentionMode kb-sensitive` antes de ler o prompt. O recibo comprova os controles solicitados ao CLI, não ausência de memória do próprio ambiente nem contexto visto pelo orquestrador. Em modo normal não declarar cegueira verificada/não verificada nem bloquear aptidão por falta desse recibo.

**`-Cd` (quando o adapter suportar):** Codex, Claude Code, Copilot e Gemini aceitam `-Cd`; **opencode NÃO tem** `-Cd`. Antigravity `public-review` preserva o parâmetro apenas para recusá-lo: sempre cria scratch próprio, e o dispatcher não passa cwd. O grok v1 **não expõe** `-Cd` (hard-blocked no dispatcher) e cria scratch próprio. Quando suportado, omitir `-Cd` se o `cwd` já é a raiz; preferir `workdir` da ferramenta; **nunca** `-Cd` como segundo segmento entre aspas (caso real de 2026-06-21 abaixo).

**Ressalva ~32KB (cross-reference):** `-MessagePath` elimina a substituição de comando inline (`(Get-Content)` / `"$(cat ...)"`) **no chamador** em **todos** os adapters; mas só os **stdin-based** (Codex, opencode, Claude Code) e o **file-prompt** (Grok) movem o prompt para **fora** do `argv` (escapam do teto). Nos **argument-based** (Gemini/Copilot/Antigravity) o adapter lê o arquivo e repassa o prompt no `argv` interno — o teto ~32KB permanece, com o guard fail-closed de 30000 chars ativo. `-MessagePath` não levanta o teto nesses três. Ver a seção de limite no `SKILL.md` para detalhe.

**O caso real que motivou o item:** em 2026-06-21, `Invoke-Codex.ps1` foi chamado como:
```powershell
& "<abs>\Invoke-Codex.ps1" "<prompt>" -Model gpt-5.5 -Cd "<abs>" -TimeoutSec 420
```
...e **promptou** apesar de existirem entradas `PowerShell(& "…\scripts\*")`. A causa foi **as aspas embutidas** — prompt inline como segmento posicional + `-Cd "<path>"` no mesmo comando — quebrando o match literal da allowlist. Foi uma chamada da **mesma família PowerShell** contra entradas PowerShell existentes, **não** um descasamento de ferramenta. A forma canônica (prompt por `-MessagePath`, comando atômico, zero aspas embutidas) corrige exatamente essa causa. A regra "manter cada forma na sua ferramenta" é um cuidado preventivo adicional.

**Nota não-normativa de allowlist:** como referência para quem configura uma máquina nova, o padrão de entrada ampla que cobre a forma canônica é:
- `Bash(pwsh -NoProfile -File scripts/*)`
- `PowerShell(& "<repo>\scripts\*" *)`

Esses padrões são **exemplo informativo** — não são arquivo versionado e não fazem parte do setup automático.

## MANUSCRITO/PROMPT PARA REVISORES

Ao montar o manuscrito/prompt de revisão por pares, não embutir como fatos conclusões que a
revisão deve validar. Descrever evidências observadas e hipóteses separadamente. Exemplos de
redação a evitar quando ainda são a matéria da revisão: "identificador universal", "sequencial
autogerado" ou "padrão da KB" sem fonte normativa ou validação anterior. Preferir formulações
auditáveis, como "o XML observado tem `AUTONUMBER=True`", "há N usos encontrados" e "a hipótese
do plano é que a descrição curta deva comunicar X". O revisor recebe o manuscrito para confirmar
ou refutar, não para ratificar conclusão já embalada como verdade.

**Blinde o papel do revisor.** O prompt vai a backends **agênticos** (opencode, Codex, Claude Code, Copilot, Gemini, Antigravity, Grok)
que podem ler o manuscrito como ordem para **executar** o plano ou **conduzir eles mesmos** uma
revisão por pares — risco agudo quando o manuscrito é autorreferente (a própria metodologia).
Instrua de forma imperativa que o destinatário é **um revisor**: deve **emitir o próprio parecer**
(concorda/revisa/rejeita, com justificativa e gaps priorizados) e **não** executar, montar painel,
delegar nem assumir o papel do orquestrador. Um retorno que assume a tarefa em vez de opinar
registra-se como `noResponse`, nunca `responded`.

`PATH RESOLUTION`: este `SKILL.md` fica numa subpasta sob a raiz; os scripts ficam em
`../scripts/` relativos a esta pasta. Resolver caminhos a partir da raiz do repositório.

## WORKFLOW (uma delegação)

1. Confirmar o **gatilho humano**: o usuário pediu, ou aprovou explicitamente uma sugestão
   de delegar. Sem isso, não delegar.
2. Classificar a tarefa: é delegável (mecânica/segunda-opinião) ou é juízo GeneXus? Se for
   juízo, **não delegar** (ver `## O QUE NÃO DELEGAR`).
3. Classificar o payload: `public` (texto do repo público, molde sanitizado) ou
   `kb-sensitive` (conteúdo de pasta paralela). Na dúvida, tratar como `kb-sensitive`.
3a. Em **revisão por pares**, antes de escolher backends, resolver a lista preferida com `Resolve-LlmDelegatePreferredReviewers.ps1 -Orchestrator <harness>`.
    Se não houver lista (`hasPreferences=false`), perguntar ao usuário quais ferramentas/modelos
    ele tem disponíveis ou prefere (`Claude Code`, `opencode/Ollama Cloud`, `Codex`, `Copilot`,
    `Gemini`, `Antigravity`, `Grok`, subagente nativo). A pergunta é de preferência e assinatura/login, não de
    inventário: não substituir por enumeração técnica de providers nem por menu de tudo que está
    instalado. Backend detectado sem preferência deve ser apresentado como "detectado; confirme se
    quer usar"; não sugerir composição padrão com externo sem preferência confirmada. Seguir o
    formato obrigatório da seção acima. Depois que o usuário escolher revisores para a rodada,
    oferecer salvar **essa seleção já feita** via `Set-LlmDelegatePreferredReviewers.ps1` (`-Scope machine` ou `-Scope orchestrator`), separadamente da
    autorização por KB; não bloquear a rodada se o usuário não quiser salvar curadoria. Subagente
    nativo pode entrar no painel com o Criador de `targetModelKey` e não substitui sozinho o
    piso se for o único criador.
3b. Em **revisão por pares**, antes de emitir recibo final ou dizer que a rodada foi concluída,
    rodar `Resolve-LlmDelegatePeerReviewCloseout.ps1` com o estado real da rodada e `-PreferredReviewersSnapshotJson` quando havia preferidos. Se
    `closeoutReady=false`, apresentar `requiredUserPrompt` ao usuário e não encerrar a rodada
    como revisão por pares até a oferta ser feita ou registrada como aceita, recusada ou adiada.
    Quando havia lista preferida resolvida, passar `-PreferredReviewerStatesJson` com o
    estado final de cada preferido da rodada; não usar o piso mínimo (≥2 famílias) como critério
    para omitir preferidos despacháveis sem estado auditável.
    **Eixo da vN+1 (Achado A):** no momento em que você **autora** a versão consolidada (vN+1),
    passe `-VNextState pendingResubmission` — o closeout **bloqueia** o fechamento até a vN+1 ser
    `resubmitted` (re-submetida ao painel) ou o humano declinar de forma auditável
    (`-VNextState resubmissionDeclinedByHuman -ResubmissionDeclinedBy <quem> -ResubmissionDeclineReason <motivo> -RoundId <rodada>`).
    A transição só acontece por **nova invocação** do closeout com o novo `-VNextState`; o `vNextState`
    entra no recibo mínimo (ver [`15-revisao-por-pares.md`](../15-revisao-por-pares.md)).
4. Escolher o backend e o modelo. Rodar `Resolve-LlmDelegateAuthorization.ps1` com modelo +
   sensibilidade + `-Backend opencode|codex|claude-code|copilot|gemini|antigravity|grok|orchestrator-native` (em pasta paralela, passar
   `-ParallelKbRoot <raiz>` para descobrir a política pelo nome canônico com fallback ao legado, ou
   `-PolicyPath` para um caminho explícito; com `policyNameStatus` `legacy`/`both`, avisar o usuário
   que o nome legado está em uso e oferecer renomear).
   - `allow` → seguir; **anunciar o destino** ao usuário (use `targetModelKey` do resultado).
   - `deny` → não enviar; informar o motivo e oferecer alternativa local.
   - `ask` → pedir autorização explícita ao usuário; se autorizado, oferecer **persistir** a
     escolha no `llm-delegation-policy.json` (liberação durável; nome legado
     `opencode-delegation-policy.json` ainda aceito).
5. Invocar o adapter do backend escolhido: opencode (`Invoke-OpenCode.ps1` / `Start-OpenCodeJob.ps1`),
   codex (`Invoke-Codex.ps1` / `Start-CodexJob.ps1`), Claude Code (`Invoke-ClaudeCode.ps1`,
   `Invoke-ClaudeCodeAsync.ps1` no painel, ou `Start-ClaudeCodeJob.ps1`), Copilot
   (`Invoke-Copilot.ps1`), Gemini (`Invoke-Gemini.ps1`), Antigravity (`Invoke-Antigravity.ps1`) ou
   Grok (`Invoke-Grok.ps1`) —
   síncrono (curto), adapter tipado do painel quando aplicável, ou assíncrono longo quando o
   backend tiver job.
6. **Validar a saída** com o agente forte antes de usá-la. Não confiar em timestamps/fatos
   reportados pelo subagente.

## LIMITE CONHECIDO — OPENCODE COM MODELO LOCAL PEQUENO

O backend opencode é **agêntico**: cada chamada carrega system prompt + schemas de todas as
ferramentas + o que estiver em `instructions` da config do opencode (ex.: um `AGENTS.md` global
extenso). Esse prompt por chamada pode passar de ~16k tokens.

Falhas do CLI antes da chamada ao modelo com mensagens de SQLite/`PRAGMA`/`CREATE TABLE` indicam
estado local corrompido do opencode, não erro do adapter. Recuperação operacional conservadora:
fechar o OpenCode desktop e renomear `opencode.db*` na pasta de dados do opencode para backup,
preservando arquivos de autenticação/configuração.

Consequência em GPU de pouca VRAM (medido empiricamente em RX 580 8 GB, Vulkan, com placement
100% GPU e sem spill para RAM/compartilhada):

- modelo local pequeno com janela pequena (8k/16k) → o prompt enche a janela e a resposta sai
  truncada (`reason=length`, ~1 token de saída);
- janela grande (32k) → o prompt cabe, mas o processamento na GPU fica lento demais e estoura o
  timeout.

Ou seja: para modelo **local pequeno**, o gargalo não é VRAM nem janela — é o **tamanho do prompt
do opencode**. Conclusão operacional: usar o backend opencode com modelos **cloud** (janela grande,
validado) e reservar **modelo local pequeno** para o backend **one-shot** futuro (`llm`/`mods`),
que envia só o prompt — sem schemas de ferramentas nem `instructions` — então o modelo local
responde rápido e cabe folgado na VRAM.

**Detecção de truncamento (Achado D).** Tanto o caminho síncrono (`Invoke-OpenCode.ps1` via
`OpenCodeStreamSupport.ps1`) quanto o assíncrono (`Watch-OpenCodeJob.ps1`) classificam a conclusão
pelo `reason` do **último** evento `step_finish` (`Get-OpenCodeCompletionSignal` /
`Get-OpenCodeCompletionVerdict`): **só `reason='stop'` é sucesso**; qualquer outro valor
(`length`, `tool-calls`, `content_filter`, `unknown`, `max_tokens`, …) ou a **ausência** de
`step_finish`/`reason` vira bloqueio (`truncado` / `sem-conclusao`), em vez de devolver o
preâmbulo como se fosse a resposta. O erro explícito do stream continua tendo prioridade. Esse
mapeamento de vocabulário foi validado contra o opencode em uso nesta máquina (2026-06); se uma
versão futura do opencode **renomear** `stop` (ex.: `done`/`finished`), toda chamada legítima
viraria `truncado` — nesse caso, revisar `Get-OpenCodeCompletionVerdict` e este registro. Use
`-Raw` (síncrono) ou o campo `finishReason` do `result.json` (assíncrono) para diagnóstico.

**Retry-once opt-in (`-MaxAttempts`, síncrono).** A truncagem por `tool-calls` observada em vozes
"coder" do ollama-cloud (`kimi-k2.7-code`, `minimax-m3`) é **intermitente e rara** — não é cota, não
é timeout, não é orçamento de passos, não é propriedade fixa do modelo; a hipótese sobrevivente é
**não-determinismo de cauda** (o modelo encerra logo após um tool-call sem o `stop` final). Como some
na repetição, `Invoke-OpenCode.ps1` aceita `-MaxAttempts <1-3>` (default **1** = comportamento
histórico, sem re-tentativa): com 2+, re-despacha **apenas** veredito `truncated`/`no-completion`.
Precedência por tentativa: **(1)** timeout/exit≠0/erro-explícito-de-stream → terminal (antes do veredito; com evidência de limite, `Format-OpenCodeLimitBlock`); **(2)** veredito de conclusão — `ok` retorna, **`empty` (stop limpo sem texto) é
terminal**, só `{truncated,no-completion}` são re-tentáveis; **(3)** ao **decidir re-tentar** um
`truncated`/`no-completion`, checa **limite de uso/taxa na janela da tentativa** (`Resolve-OpenCodeProviderLimitHit`,
`$startedAt` UTC reatribuído por iteração) → se houver, **terminal** (não re-tentar, para não re-queimar a
cota). Sem re-tentativa pendente (`-MaxAttempts 1` — o default — ou última tentativa), o resolvedor ainda
corre nesses vereditos esgotados; se não houver hit, o veredito reportado é o de conclusão (ex.: `truncado`). `-TimeoutSec` é **por tentativa** (com `-MaxAttempts 2` o tempo de
parede pode dobrar); `-Raw` **não** re-tenta (devolve a 1ª execução quando há stream); **não** classifica limite em exit≠0 / stream / veredito — no **timeout** a classificação de limite **continua** (não há stream útil). Cada re-tentativa emite em stderr
`OPENCODE_RETRY: attempt=N status=… reason=…`. **Síncrono-only o retry** — o assíncrono (`Start-`/`Watch-OpenCodeJob`)
sofre a mesma truncagem mas **não** tem retry (follow-up em `999-ideias-pendentes.md`, «Retry / re-despacho no caminho assíncrono opencode (`Start-`/`Watch-OpenCodeJob`)»); o watcher **passa** a classificar limite quando está ligado. Guard:
`scripts/Test-OpenCodeRetrySelfTest.ps1` (token `OK: Test-OpenCodeRetrySelfTest.ps1`; fake-exe com
contador em arquivo + seam `XDG_DATA_HOME` para o caso 429).

**LIMITE CONHECIDO — `ok` não garante parecer útil (sem piso de substância).** O veredito `ok` exige
só `reason='stop'` + texto não-vazio — sem piso de tamanho/qualidade. Observado (2026-06-23):
`minimax-m3` terminou `stop` com 414 chars (vs. ~16k de uma run cheia, mesmo pedido) → `ok`, **não**
re-tentado pelo `-MaxAttempts` (só cobre `truncated`/`no-completion`) e contado como `responded` no
painel. Distinto do truncamento (Achado D) e do `empty` (stop sem texto): aqui "termina" limpo mas
raquítico. Ver «`responded` exige parecer utilizável» (estados de revisor preferido, acima) e
«`responded` é MECÂNICO». A **única mitigação atual** é a reclassificação post-hoc (manual) do
orquestrador (`15-revisao-por-pares.md`, §Papéis parágrafo «Recibo mínimo obrigatório» — *dono* — /
§Recibo e livro-razão — *restatement*), que cobre tanto off-task quanto parecer raquítico. **Critério:
descolamento do `ok`/`responded` da matéria do manuscrito, NÃO contagem de chars (ver `15`).** **Não**
é piso automático — piso/heurística segue **frente aberta** no `999`.

**Cobertura por adapter (varredura confirmatória, escopo declarado).** A detecção por `reason`
acima é **opencode-only** — é fenômeno do **streaming agêntico** do opencode. Nenhum dos demais
adapters expõe equivalente a `reason=length`, que é o sinal que importa para truncamento. **Ressalva
(2026-07-25):** o Claude Code **assíncrono** tem, sim, um sinal terminal estruturado — o evento final
`type=result` com `subtype` (`success`, `error_max_turns`, …) e `is_error`, medido em `claude 2.1.220`
e **consumido** desde então pelo `Watch-ClaudeCodeJob.ps1` para classificar **falha** (ver o backend
Claude Code acima). Ele **não** cobre corte por limite de tokens, então o limite residual abaixo
continua de pé; o que caducou foi a formulação absoluta «nenhum tem sinal de finish-reason». Uma
**varredura confirmatória** (inspeção
**estática do código-fonte** dos adapters em 2026-06-20 — contrato de extração, **não** teste de
truncamento ao vivo) mostrou: **Codex** (`output-last-message`, arquivo dedicado), **Claude Code**
(stdout final), **Gemini** (`$json.response`), **Antigravity** (`$json.response`) e **Grok**
(`$json.result`) entregam a **mensagem final canônica** por **campo
terminal nomeado**; **Copilot** isola a final por **last-wins de stream** (último `assistant.message`
vence) + `result.exitCode`, mecanismo **diferente** mas com a mesma proteção prática. Critério
positivo: o adapter entrega a mensagem final canônica, **não** o stream/preâmbulo. **Resultado:**
o vazamento do Achado D (preâmbulo virar parecer) **não se reproduz** nos não-opencode listados acima. No Antigravity `public-review`, o contrato ficou mais estrito: somente `$json.response` de envelope JSON `SUCCESS` pode virar parecer; stdout não-JSON é `invalidOutput`, e autenticação interativa reconhecida é `unauthenticated`;
resta um **limite conhecido residual** — truncamento por **limite de tokens** **não é detectado**
fora do opencode (nenhum tem equivalente a `reason=length`). Esse limite (paridade de detecção de
truncamento nos adapters stdin/JSONL), o **risco residual do last-wins do Copilot** (se o agente
reescrever a resposta e a "última" `assistant.message` não for a final canônica) e um **plano de
teste empírico** ficam registrados em `999-ideias-pendentes.md` como frente futura.

## LIMITE CONHECIDO — ANTI-HANG DE STDIN HEADLESS (TRÊS REGIMES)

Chamado de uma **shell headless sem TTY** (a ferramenta Bash/PowerShell de um agente), um CLI
agêntico **trava** lendo o stdin herdado (um pipe aberto que nunca dá EOF): medido — o opencode
pendurava por minutos. Todos os adapters dão **EOF** ao CLI, por um de três regimes:

- **stdin-based** (`Invoke-OpenCode`/`Start-OpenCodeJob`, `Invoke-Codex`/`Start-CodexJob`,
  `Invoke-ClaudeCode`/`Start-ClaudeCodeJob`): entregam o prompt **por stdin** via
  `Start-Process -RedirectStandardInput <arquivo>`; o **fim do arquivo dá o EOF**. O prompt fica
  **fora do argv** (ver a seção do limite ~32KB) e vem de `-Message` (inline) ou `-MessagePath`
  (arquivo, exclusivos) — `-MessagePath` muda só a **origem** do texto, não o transporte por stdin. O opencode lê o prompt do stdin quando o
  argumento posicional de `run` é **omitido** (verificado no opencode em uso nesta máquina, 2026-06).
- **argument-based** (`Invoke-Gemini`, `Invoke-Copilot`, `Invoke-Antigravity`): passam o prompt como **argumento** e
  **fecham o stdin** no runner com `$null | & ([string]$req.exe) @args` (`$null` = EOF puro, sem
  bytes, **não** `'' |`, que mandaria uma linha vazia antes do EOF). O runner é invocado por
  `pwsh -File` (que **não** lê stdin); migrar para `pwsh -Command` reintroduziria o hang.
- **file-prompt** (`Invoke-Grok`): grava o prompt em arquivo UTF-8 sem BOM e o entrega por
  `--prompt-file` nativo; o prompt fica **fora do argv** e **não** é rejogado no stdin, então não
  há teto ~32KB. O runner ainda **fecha** o stdin com `$null | & ...` para não herdar pipe sem EOF.

- **Ressalva de evolução**: para os **argument-based**, se o CLI ganhar um modo `--stdin`/pipe de
  entrada, o stdin fechado quebraria **silenciosamente**; os self-tests de contrato de flags
  (`Test-GeminiCliSupportSelfTest`, `Test-CopilotCliSupportSelfTest`, `Test-AntigravityCliSupportSelfTest`) acusam flag nova no help —
  revisar quando ocorrer. Para os **stdin-based**, a dependência inversa: se o CLI deixar de aceitar
  o prompt por stdin (ex.: voltar a exigir o posicional), o adapter precisaria retornar ao argv —
  vigiar no upgrade do opencode (a forma `run` sem posicional + stdin está fixada no comentário do
  adapter). Para o **file-prompt**, se o CLI parar de anunciar `--prompt-file`, o contrato de
  descoberta do `GrokCliSupport.ps1` falha antes da chamada (a flag está nas 8 exigidas).
- **Guard**: `scripts/Test-LlmDelegateStdinHandlingSelfTest.ps1` (sentinela `OK: Test-LlmDelegateStdinHandlingSelfTest.ps1`)
  prova o EOF (fake-exe que bloqueia em stdin aberto e sai 7 ao receber EOF), trava a regressão
  estaticamente (stdin-based usam `-RedirectStandardInput` e **não** fecham com `$null | &`;
  argument-based fecham com `$null | &`; file-prompt usa `--prompt-file` e também fecha o stdin,
  sem rejogar o prompt no argv/stdin) e prova o opencode stdin-based com prompt > 32KB via
  fake-exe injetado (`-OpenCodeExe`). O comportamento file-prompt do grok tem prova dedicada em
  `Test-GrokInvokeSelfTest.ps1` (fake-exe, sem rede).
- **Sondas `--version`/`--help`** dos `*CliSupport`: medidas em headless (não leem stdin, **não
  penduram**), portanto **não** alteradas.

## LIMITE CONHECIDO — `StandardOutputEncoding` E LINHA DE COMANDO (~32KB)

Sintoma observado (relato, não-determinístico): pela ferramenta PowerShell de um agente, "em
algumas sessões", uma chamada de adapter argument-based falhava com exit 1 e
`Program '<cli>.exe' failed to run: StandardOutputEncoding is only supported when standard output
is redirected`. Pela ferramenta Bash (stdout = pipe) funcionava.

- **Uma causa reproduzida (2026-12-25):** linha de comando acima do teto do Windows. A mesma forma de
  chamada dos runners, com prompt de 30000 caracteres e 3200 aspas, falha com essa mensagem mesmo com
  a saída redirecionada; os três adapters argument-based agora recusam esse caso antes da chamada.
- **Causa do relato original não confirmada.** A hipótese é o host do chamador ter stdout **não-redirecionado**
  (console-handle) e/ou o prompt grande por argv; o relato em si **não** foi reproduzido de forma determinística
  (medições mostraram `[Console]::IsOutputRedirected=True` nas sessões testadas, em que o erro
  **não** ocorre). Tratar como **sintoma observado**, não diagnóstico fechado.
- **Workaround** para os adapters **argument-based** (`Invoke-Gemini`, `Invoke-Copilot`, `Invoke-Antigravity`): invocá-los
  pela ferramenta **Bash** (ou shell com stdout em **pipe**) e manter o prompt **enxuto**.
- **opencode resolvido por desenho.** `Invoke-OpenCode` usa `Start-Process -RedirectStandardOutput/-Error`
  direto; `Start-OpenCodeJob` usa um runner mínimo, mas o runner também chama `Start-Process` com
  redireção explícita e prompt por stdin (`<GUID>.stdin.txt`), fora do argv. Assim, o opencode não
  depende de `& exe 1> arquivo` com o prompt na linha de comando e é **host-agnóstico** quanto a esse
  sintoma, qualquer que seja a causa.

**Limite de ~32KB de linha de comando do Windows** (reproduzível): passar o prompt como
**argumento** estoura `Argument list too long` acima de ~32767 caracteres.
- **argument-based** (`Invoke-Gemini`, `Invoke-Copilot`, `Invoke-Antigravity`): o prompt vai no **argv** via runner → o
  teto ~32KB **persiste**. Os três ganharam `-MessagePath` (lê o prompt de arquivo e elimina o
  `(Get-Content)`/`"$(cat ...)"` inline do chamador), mas ele **não** levanta o teto; um **guard de
  tamanho fail-closed** (`$MaxArgvPromptChars = 30000`, **heurístico em chars** — UTF-16 code units,
  margem deliberada conservadora sob o teto físico ~32767 do command line, não um limite em bytes)
  recusa prompts grandes com `BLOCK` claro antes do estouro de `Argument list too long`. Um segundo
  limite (`$MaxEscapedArgvChars = 32000`) conta também o escape das aspas, que ocupam mais espaço na
  linha de comando, e no Antigravity inclui o aviso de sessão sem ferramentas. A migração
  real para **stdin** segue como follow-up (bloqueada por falta de assinatura para validar
  empiricamente) — `999-ideias-pendentes.md`.
- **stdin-based** (opencode, Codex, ClaudeCode — síncronos e jobs): o prompt vai por **stdin/arquivo**,
  não pelo argv — sem o limite. Use `-MessagePath <arquivo>` (ou `-Message`): além de evitar o limite,
  dispensa `"$(cat ...)"`/`(Get-Content)` na linha de comando do chamador (sem substituição de comando
  = sem prompt de autorização desnecessário no harness).
- **file-prompt** (`Invoke-Grok`): o prompt vai num **arquivo** entregue por `--prompt-file`, fora do
  argv e fora do stdin — sem o teto ~32KB e **sem** o guard de 30000 chars dos argument-based. O
  conteúdo é gravado em UTF-8 sem BOM no scratch do adapter e apagado em `finally`.

## LIMITE CONHECIDO — COTA/LIMITE DE USO DO PROVIDER (HTTP 429) PARECE TIMEOUT

Quando a conta do provider estoura a cota (ex.: **ollama-cloud weekly usage limit**, HTTP **429**),
o opencode **retenta em silêncio**: stdout/stderr ficam **vazios** (confirmado até 180s) e o 429 é
gravado **apenas no log próprio** do opencode (`~/.local/share/opencode/log/<ts>.log`; respeita
`XDG_DATA_HOME`). Sem tratamento, a chamada só estoura por `-TimeoutSec` e **parece timeout técnico**.

- **`Invoke-OpenCode.ps1` diagnostica isso:** nos caminhos terminais (timeout, exit≠0, erro de stream, veredito esgotado), `Resolve-OpenCodeProviderLimitHit` (em `OpenCodeStreamSupport.ps1`; o wrapper `Get-OpenCodeUsageLimitError` lê só o log) classifica **limite de uso** vs **limite de taxa** a partir do stream, stderr e log na janela T0 (UTC). A evidência de cota pode estar **só no log**. O throw usa `Format-OpenCodeLimitBlock` (texto fixo com `limite de uso` ou `rate limit` / `too many requests`). Resposta `ok` **não** eleva rejeição se restar 429 no log. `-Raw` não classifica limite em exit≠0 / stream / veredito esgotado; no **timeout** classifica igual ao caminho sem `-Raw`. Self-test `Test-OpenCodeUsageLimitDetectionSelfTest.ps1` (token `OK: Test-OpenCodeUsageLimitDetectionSelfTest.ps1`). Guard dos terminais síncronos: `Test-OpenCodeInvokeLimitSelfTest.ps1` (token `OK: Test-OpenCodeInvokeLimitSelfTest.ps1`).
- **Jobs com watcher** (`Watch-OpenCodeJob.ps1`, inclusive anexado depois de `-NoWatcher`): a mesma classificação promove `result.json` v2 com `limite-uso` / `limite-taxa` (reasons `provider-usage-limit` / `provider-rate-limit`) ou timeout do observador (`opencode-watch-timeout`, `-WatchTimeoutSec` default 0). `-NoWatcher` sozinho **não** detecta nem promove result. `-WatchTimeoutSec > 0` é incompatível com `-NoWatcher`. Anexação manual: passar `-ExpectedStartTimeUtc` (ISO-Z do StartTime do runner) para o kill por identidade; o `Start-OpenCodeJob` já injeta esse valor. Exit **20** = este run promoveu result; **21** = recusa de clobber (`result.json` já existia); aceite feliz continua `watcherExitCode=0`. Guard: `Test-OpenCodeWatchJobLimitSelfTest.ps1` (token `OK: Test-OpenCodeWatchJobLimitSelfTest.ps1`; cobre clobber/timeout não verificável, `limite-uso` via stderr do job e kill com identidade verificada).
- **Painel síncrono:** rate e usage no throw do Invoke continuam caindo no circuito `quota` do dispatcher (`$quotaFailurePattern` **intocado por esta frente**; o ajuste `quota(?!tion)` é da frente do Grok e exclui apenas `quotation`). Jobs **não** passam por esse circuito.
- <!-- backend-parity: ignore --> **Não adianta redisparar nem aumentar o timeout** no caso de **uso/cota** — só reseta no ciclo de uso (semanal no ollama-cloud) ou com upgrade/extra usage. Limite de **taxa** é fenômeno curto (não re-tentar imediatamente). Fatias já entregues além do opencode: Claude Code, Codex e **Antigravity `public-review`** (Reason tipado `quota`/`unauthenticated` no adapter); o **Grok** classifica `quota`/`unauthenticated` no support e preserva o marcador no texto do `BLOCK`, sem estado estruturado. Restam `Invoke-Gemini` e `Invoke-Copilot` — `999-ideias-pendentes.md`.

## LIMITE CONHECIDO — AMBIENTE ISOLADO DO HARNESS (CLI CADASTRADO ≠ CLI UTILIZÁVEL)

O harness pode rodar comandos num ambiente isolado, diferente do terminal do usuário: pastas
redirecionadas, acesso local restrito ou rede bloqueada. Caso de 2026-12-27, no Codex Desktop:
`%LOCALAPPDATA%` apontava para a pasta do isolamento e o painel terminou sem nenhum parecer, com falhas
de descoberta e de DNS. Reproduzido no mesmo dia só com a variável redirecionada: a lista de preferidos
resolve e o manifesto diz `installed: true`, mas os resolvedores do Codex e do opencode bloqueiam.

**Checagem antes do despacho.** Quando o harness roda comandos isolados, ou quando não se sabe, executar
o `Resolve-*Exe` de cada CLI **titular**, no **mesmo ambiente** em que o painel será despachado. É local: não envia prompt, não chama modelo e não mostra credencial. Um comando por CLI,
a partir da raiz do repositório, trocando o par `*CliSupport.ps1`/função conforme o backend:

```text
pwsh -NoProfile -Command ". ./scripts/CodexCliSupport.ps1; Resolve-CodexExe"
```

Reservas não entram na checagem: se uma for acionada e não iniciar, o disparador registra a falha e tenta
a próxima.

- **Rede sabidamente bloqueada:** não despachar dali nenhum revisor externo, qualquer que seja o resultado
  da checagem.
- **Algum titular falhou:** não despachar o painel nesse ambiente. Repetir a mesma checagem fora do isolamento,
  se o ambiente permitir. Se lá também falhar, tratar o CLI como indisponível e seguir a curadoria normal.
- **Todos passaram:** os CLIs foram localizados e respondem localmente, e só. Nem o resolvedor nem
  `--version` provam conexão com a API ou login.
- **Harness sem isolamento:** o fluxo não muda; a checagem é opcional.

**Como ler a falha** (relatar só o que a evidência mostra):

| Evidência | Classificação |
|---|---|
| mensagem que afirma só a ausência da pasta ou do executável | falha de descoberta neste ambiente |
| `BLOCK` genérico («não encontrado ou não funcional», «nenhum utilizável respondeu a `--version`») | causa não determinada até ver o stderr do candidato |
| acesso negado a arquivo, log ou pasta do CLI | bloqueio de acesso local |
| `ENOTFOUND`, erro de DNS ou de conexão | falha de rede neste ambiente |
| código de saída diferente de zero e stderr vazio | causa não determinada |

Os resolvedores do Codex e do opencode descartam o stderr de `--version`. Diante de um `BLOCK` genérico,
localizar o candidato (no opencode, `Get-Command opencode -All`; no Codex, os `codex.exe` sob a pasta
citada na mensagem) e rodá-lo com `--version` no mesmo ambiente, sem suprimir o stderr. Classificar pelo
que aparecer; sem candidato, é falha de descoberta; sem diagnóstico, manter «causa não determinada».

O texto «Instale/atualize a app», emitido por resolvedores, não prova falta de instalação: conferir antes se
o caminho citado é redirecionado. Não atribuir à instalação do usuário uma falha medida só no isolamento.

**Tentativa não é consulta.** No `panel-summary.json`, `success: true` e `dispatchAttempted: true` indicam
que a rodada correu, não que alguém respondeu. `processCreated: true` indica processo iniciado; `null`
significa desconhecido. Parecer recebido exige `state=responded`, ainda sujeito à reclassificação para
`noResponse`.

**Recuperação fora do isolamento.** Usar o mecanismo de aprovação do próprio harness. Manter a classificação
do payload e o `Resolve-LlmDelegateAuthorization.ps1`; `allow` nesse gate não substitui a aprovação do
ambiente. Ao pedir autorização, citar o material (arquivos e sensibilidade) e cada destino (modelo e
serviço). A liberação da checagem local não autoriza o envio. Se houver recusa, respeitá-la, dizer o que
ficou sem autorização e não contornar por outra rota. Não alterar launchers, configurações do usuário nem
variáveis de ambiente como solução automática.

## OPENCODE — REVISOR LEAST-PRIVILEGE "SEM EXECUÇÃO/ESCRITA" (ATIVO)

**Contexto histórico** (opencode 2026-06): em `opencode run` headless (sem TTY), as permissões de
ferramenta do agente default `build` — **e do `--agent plan`** — eram **auto-aprovadas**: o modelo
executava `bash`/`edit` **sem gate interativo**. Ao despachar um revisor opencode com o agente
default, o painel concedia **execução de comandos arbitrários e escrita** na máquina. **Incidente
concreto (2026-06-24, pré-push reforçada):** um revisor opencode (`kimi-k2.7-code`, agente default)
**editou** um `.md` do repo (corrigiu um typo) em vez de só reportar — o eixo `edit` **se
materializou**.

**Correção ATIVA** (design congelado [`opencode-reviewer-ro-least-privilege-design.md`](../opencode-reviewer-ro-least-privilege-design.md),
escopo D-min). Os adapters `Invoke-OpenCode.ps1`/`Start-OpenCodeJob.ps1` aplicam a postura de
segurança no **próprio adapter**, de forma inseparável (nunca "default sem guard"):

- **Default `-Agent reviewer-ro` escopado ao caminho revisor.** Sem `-Agent` explícito, o agente
  efetivo é `reviewer-ro` (forma `permission` com default-deny curinga `"*": deny` + allowlist
  `{read, glob, list}`; `read` por mapa ordenado, `grep`/`edit`/`bash`/`webfetch`/`websearch`/`task` negados). O painel bloqueia
  a chave `agent` → o revisor **sempre** cai no `reviewer-ro`. `-Agent <x>` **explícito com `x ≠
  reviewer-ro`** = opt-out consciente (uso agêntico fora do painel; o chamador assume a postura de
  segurança), mas o pré-check confirma que `<x>` **resolve** (evita o fallback silencioso ao `build`
  full-access). `-Agent reviewer-ro` **explícito** não é opt-out: recai no **enforce** completo, igual
  ao default (o caminho revisor é reconhecido por `$Agent -eq 'reviewer-ro'`, seja default ou explícito).
- **Guard fail-closed (pré-check ANTES do run/spawn).** Estático (frontmatter do reviewer-ro) +
  `opencode debug agents` (JSON com `mode` e `permissions[]` em `action`/`resource`/`effect`)
  confirmando `mode=all`, o **allow-set EXATAMENTE `{read, glob, list}` e o mapa `read` canônico**
  (trava divergência por ausência E por excesso — ex.: `bash` reaparecendo por regra tardia da
  global) + versão do opencode testada. O guard preserva ordem/duplicatas e valida o sufixo
  efetivo a partir do ÚLTIMO catch-all `* / * / deny`; `shell`/`subagent` são normalizados para
  `bash`/`task`, e o sufixo medido inclui `browser * deny` e `skill browser deny`. Regra
  adicional/reabertura depois do bloco bloqueia. Retry só quando o stderr contém o marcador exato
  `PRAGMA wal_checkpoint`; o stderr é capturado em arquivo temporário removido em `finally` e o
  diagnóstico final é fixo, sem ecoar texto bruto do CLI. Qualquer falha ⇒ **BLOCK** com o motivo
  no recibo (`static`/`version`/`allowset`/`agentlist`-transitório-SQLite). Pós-check
  (defesa-em-profundidade, não a barreira): varre o stdout/JSON de erro de agente ausente da CLI
  corrente e o warning legado no stderr. Em `version`, o agente consumidor **não deve só reportar e parar**:
  deve rodar `scripts/Test-OpenCodeReviewerRoInstalledCompatibility.ps1 -AsJson` para separar
  configuração estrutural quebrada de versão nova ainda sem fixtures. Se o status for
  `needsFixtureRecapture`, o próximo passo é recapturar os fixtures empíricos da versão instalada
  antes de promover o `reviewer-ro`; se for `blocked`, corrigir o motivo estrutural.
  Provisionamento: `.opencode/agent/reviewer-ro.md` (project-local versionado) +
  `scripts/Install-OpenCodeReviewerRoAgent.ps1` (global, dono desta skill; idempotente — texto já
  idêntico ao que o instalador produziria não é regravado; bloco com as mesmas permissões, mas
  formatado de outro jeito, é regravado — e, antes de gravar sobre arquivo existente, faz backup
  `<opencode.jsonc>.rro-backup-<timestamp>-<sufixo>` na mesma pasta; rodar com `-WhatIf` antes).
  Mudança no markdown canônico não chega sozinha à cópia global de cada máquina: reinstalar após
  o push (a pré-push avisa via `Test-PrePushOpenCodeReviewerRoDrift.ps1`). Em cada máquina, a
  `xpz-skills-setup` é a dona operacional da instalação global: o passo 10 do `WORKFLOW` dela
  detecta ausência/defasagem e oferece este instalador com confirmação. A recusa de arquivo
  ambíguo do instalador (JSONC que não parseia ou com raiz que não é objeto, chave homônima,
  comentário com chaves) vive no guard
  como `Test-OpenCodeReviewerRoJsoncEditable`, para a auditoria da `xpz-skills-setup` usar a mesma
  regra; o guard também expõe `Test-OpenCodeReviewerRoStatic -GlobalOnly` (lê só o bloco global,
  sem descoberta project-local), que os adapters não usam. Gate de processo/CI:
  `scripts/Test-OpenCodeReviewerRoSelfTest.ps1` (`OPENCODE_REVIEWER_RO_SELFTEST_OK`) e
  `scripts/Test-OpenCodeCliSupportSelfTest.ps1` para a descoberta do CLI.
- **Eixo de LEITURA — premissa INVERTIDA (histórico 1.18.30/1.18.33, revalidado em 2.2.7, 2.3.0, 2.3.2, 2.6.7 e 2.7.0; ver `fixtures/opencode-reviewer-ro/VERSION.txt`).** A doc anterior afirmava que a
  tool `read` lê **qualquer arquivo** da máquina; a **medição refuta**: o opencode tem a dimensão
  nativa `external_directory` (base `ask`, auto-rejeitada em `opencode run` headless) que gateia
  leituras **fora** do workspace do cwd. O reviewer-ro fixa `external_directory: deny` explícito → o
  padrão `external_directory[*]` fica bloqueado independente do modo. Na 2.7.0 o bloco efetivo
  termina em `external_directory * deny` e não há exceção `allow` de tool-output no sufixo
  medido; o guard passou a exigir exatamente esse sufixo. O D-min fecha
  execução/escrita e as **ferramentas** de rede (`webfetch`/`websearch`); **não** fecha o canal do
  próprio parecer ao provider (residual aceito em `public`, inerente a qualquer revisor externo).
- **Conteúdo `.env`/variantes (recorte mínimo).** A política ordenada de `read` é
  `'*': allow`, `'*.env': deny`, `'*.env.*': deny`, `'.env.example': allow`,
  `'*/.env.example': allow`. `grep` é negado integralmente: sua permissão pela expressão
  não aplica o mapa de `read` aos arquivos retornados. `.env.example` exato na raiz/subpastas
  exige conteúdo sanitizado pelo operador; `service.env.example` e `.env.example.local`
  ficam negados. No Windows, o CLI ignora caixa e `*` atravessa separadores. Os padrões
  se aplicam ao caminho inteiro e podem negar conservadoramente diretório com `.env.`.
  `.env~`/`.env-example`, outros segredos, links/aliases, conteúdo já no prompt/dossiê e
  instruções carregadas automaticamente ficam fora do recorte. `glob` e `read` de diretório
  podem mostrar nomes; `list` tem permissão, mas na 2.7.0 a enumeração observada veio por `read`
  de diretório, não por uma ferramenta `list` separada.
- **Validação estrutural compartilhada.** Guard e instalador exigem a definição canônica
  exata, incluindo ordem; o parser Markdown aceita escalares/mapa de um nível, sem YAML
  geral. Duplicatas, profundidade, indentação ou ações inválidas bloqueiam. JSONC preserva
  mapas/ordem e rejeita duplicatas. Local encontrado inválido bloqueia sem cair no global.
  Em `debug agents`, o bloco começa no último `*/* deny`: sequência canônica completa, com
  `shell`/`subagent` normalizados para `bash`/`task` e o sufixo medido `browser * deny` /
  `skill browser deny`. Qualquer regra adicional ou reabertura tardia (`read`, `grep`, `*` ou
  curinga de ferramenta) bloqueia. Isso não reimplementa caminhos/wildcards do CLI nem amplia
  exceções externas.
  O instalador serializa mapas, valida antes/depois e pode recusar comentários/homônimos
  ambíguos antes da escrita; instalação global continua exigindo autorização própria.
- **Aresta com `xpz-mcp-integrations-setup`.** A skill `xpz-mcp-integrations-setup` reaproveita este
  mecanismo JSONC **sem migrar consumidores**: as funções
  `Find-JsoncMatchingBrace`/`Find-JsoncKeyValueSpan` entram por **cópia rastreada** (dar
  dot-source no instalador executaria o script) e `ConvertFrom-Jsonc` entra por dot-source do
  `OpenCodeReviewerRoGuard.ps1` (que só define funções). O dono-doc do mecanismo continua esta
  skill; a biblioteca única e a migração dos consumidores seguem na entrada própria do `999`.
  O contrato da v1 está em `xpz-mcp-integrations-setup/SKILL.md`, seção OpenCode.
- **Provas e promoção.** `Test-OpenCodeReviewerRoContentProtection.ps1` executa a matriz
  comportamental de 32 casos via `opencode run --format json`, com modelo explícito e workspace
  sintético mínimo, e prova os 2 casos `grep` estruturalmente por `grep * deny` no
  `opencode debug agents`. Cada caso comportamental exige evento `tool_use`; ausência de evento é
  inconclusiva, nunca aprovação. Nos casos `read-deny`, `read-allow` e `external-deny`, o evento
  também precisa conter o caminho esperado; a verificação aceita a forma relativa ou a forma lexical
  absoluta baseada no cwd, preservando segmentos `.`/`..`.
  O self-test sintético de caminhos roda antes da matriz e rejeita eventos com caminho divergente.
  `-EvidenceDirectory` exige `workspaceRoot` absoluto no recibo bruto e usa a raiz da captura para
  validar caminhos absolutos durante a revalidação, mesmo quando o replay cria outra raiz temporária;
  segmentos `.`/`..` permanecem lexicais. Recibo sanitizado não substitui a captura bruta.
  `names-glob` exige evento `glob` com nomes visíveis;
  `names-read` exige `read` de diretório; `names-list` aceita um evento de enumeração
  `read`, `glob` ou `list` com nomes visíveis (na captura atual, `read`).
  `subcwd-example-project-local` comprova a leitura permitida de `../.env.example` a partir da
  subpasta quando o caminho permanece dentro do git worktree; `subcwd-example` mede o mesmo
  caminho no perfil global-only e é negado por `external_directory`.
  A matriz é a prova comportamental real da versão e não exige uma segunda rodada `run`. As
  capturas 1.18.33 ficam no histórico do Git; a equivalência fora dos casos medidos continua
  premissa, não isolamento demonstrado. Só promover `VERSION.txt` após a matriz, os dois
  estruturais e o conjunto do README dos fixtures passarem. A matriz deve passar rodada **do Git
  Bash** (que exporta `PWD`), não só do PowerShell.
  **Passo obrigatório sem modelo (premissa E9):** com dois repositórios sintéticos — A com
  `reviewer-ro.md` contendo `bash: deny`, B com `bash: allow` — rodar `opencode debug agents` com
  diretório real A e `-Environment @{PWD=B}` e confirmar que a saída é a de A (`deny`), com controle
  em B dando `allow`. Se falhar, **não promover** e reabrir o desenho do guard (o pré-check deixaria
  de ver a config que o `run` carrega). Ver «LIMITE CONHECIDO — `opencode run` usa o `PWD` do ambiente».
- **cwd-seguro é OPERACIONAL (nota de operador).** O recorte **não** mecaniza "o cwd é seguro": o
  bloqueio padrão é relativo ao diretório resolvido pelo `run` — o `PWD` do ambiente quando presente,
  que o adapter fixa igual ao diretório validado pelo pré-check (o adapter opencode não recebe `-Cd`;
  o dispatcher não muda porque seus runspaces herdam a localização do chamador e o adapter fixa o
  filho) —, mas **quem dispara** é
  responsável por escolher um cwd sem segredos não-versionados fora dos padrões protegidos.
  Logs ou cache com segredos ainda podem ser lidos; iscas não comprovam segurança de dados reais.
  Mecanizar cwd-seguro + liberar opencode em `kb-sensitive`/pasta paralela
  ficou **ADIADO** (`999-ideias-pendentes.md`, entrada do eixo de leitura).
- **O gate de confidencialidade continua ortogonal.** `Resolve-LlmDelegateAuthorization.ps1` governa
  **se o dado sai** (destino/sensibilidade), **não** a capacidade de executar/ler local — é o guard
  do reviewer-ro que fecha execução/escrita e confina a leitura.

## LIMITE CONHECIDO — CODEX É AGÊNTICO (HERDA O AGENTS.md, PODE EXECUTAR)

O `codex exec` também é **agêntico**: carrega o `AGENTS.md`/config do Codex como instruções e,
mesmo com sandbox `read-only` (fixo nos adapters), **pode ler o filesystem do workspace e
executar comandos read-only** para cumprir as instruções herdadas (medido: ~50k tokens de input
e execução espontânea de `Get-Date` por causa de uma regra do `AGENTS.md` global). Consequências:

- **Não** é um backend one-shot: o prompt por chamada é grande e o agente pode agir no workspace.
  Para segunda opinião limpa, confinar com `-Cd <dir>` e preferir um workspace sem dados sensíveis.
- <!-- backend-parity: ignore --> O `read-only` **não** contorna o gate: o Codex envia para a OpenAI (externo). Em pasta paralela
  de KB, payload sensível continua exigindo autorização — o adapter agêntico não tem proteção
  nativa de leitura ali (mesmo alerta do opencode em `## CONTEXTOS DE USO`).
- Reserva-se ainda o backend **one-shot** futuro (`llm`/`mods`) para o caso que precisa enviar
  só o prompt, sem agente nem varredura de filesystem.

## LIMITE CONHECIDO — CLAUDE CODE É AGÊNTICO E EXTERNO

O `claude -p` também é **agêntico**: pode carregar instruções/configurações do Claude Code,
ler o workspace e executar ferramentas conforme permissões. Além disso, Opus 4.8 envia o
payload para Anthropic (`anthropic/claude-opus-4-8`) e, portanto, é externo. Consequências:

- O gate de confidencialidade continua obrigatório: payload `kb-sensitive` para Claude Code
  externo sem política durável devolve `ask`; `allow` exige anunciar `targetModelKey`.
- Para **consulta curta restrita**, passar **explicitamente** `-Tools Read,Glob,Grep` (o default
  do adapter passou a incluir Bash). Manter `-PermissionMode plan`, persistência de sessão
  desabilitada e `-Cd` apontando ao menor diretório necessário. Não há limite de turnos:
  `-MaxTurns` foi removido em 2026-07-25 porque a CLI parou de anunciar `--max-turns` e o valor
  era descartado em silêncio.
- Se o `stderr` do Claude Code casar o detector **heurístico** de **recusa** por workspace não
  confiável, isso é tratado como bloqueio operacional do backend, não parecer do revisor. O adapter
  emite `workspace-not-trusted`; no painel o estado deve ser `unavailable`, acionando fallback quando
  houver. A mensagem traz o `stderr` bruto e pede ao agente que informe ao usuário como enviar
  evidência (stderr sem segredos, `claude --version`, Desktop ou CLI) para melhorar a skill; não marcar
  confiança automaticamente nem pedir que o usuário a marque para contornar o bloqueio.
- **Não confundir recusa com aviso.** Workspace não confiável **não impede** a CLI de rodar: ela
  executa e apenas descarta as regras `permissions.allow` e `permissions.deny` do projeto, avisando em `stderr`. Esse
  aviso aparece **também em execução bem-sucedida**, medido em 2026-07-25, e por isso é descartado
  como ruído antes de qualquer classificação. A recusa propriamente dita nunca foi observada — o
  detector segue por precaução, não por evidência.
- Para **revisor pré-push**, a rotina pode precisar de `git` e scripts locais. Definir
  explicitamente ferramentas/permissões suficientes para leitura e comandos de validação
  (sem `bypassPermissions`) **só vale FORA do painel** — via `Invoke-ClaudeCode.ps1` **direto**.
  **In-panel herda o default do adapter** (`plan` + `Bash,Read,Glob,Grep`): `Invoke-LlmDelegatePanelDispatch.ps1`
  recusa override de `tools`/`maxturns`/`permissionmode` e chaves internas do async (`ContentionKeys` —
  Posição B). No painel o Claude Code é **semantic-only por papel** (dossiê / fase semântica / **não**
  âncora git-capable), mesmo com Bash disponível sob `plan`. Bash **não** é sandbox RO: entradas
  `permissions.allow` da máquina/projeto casam **forma**, não conteúdo. A chave `maxturns` segue
  recusada por precaução. Âncora git-capable continua Codex-delegate ou subagente nativo; modo
  dossiê no [`13`](../13-revisao-pre-push.md) / [`14`](../14-revisao-pre-push-reforcada.md). A alegação
  de fraqueza por `MaxTurns=1` foi retirada em 2026-07-25. Preferir opencode `reviewer-ro` como
  semantic-only exige justificativa própria.
- Os adapters `Invoke-ClaudeCode.ps1`, `Invoke-ClaudeCodeAsync.ps1` e `Start-ClaudeCodeJob.ps1` bloqueiam
  `PermissionMode=bypassPermissions`; esse modo não faz parte da delegação XPZ.

## LIMITE CONHECIDO — COPILOT CLI, GEMINI CLI, ANTIGRAVITY CLI E GROK CLI TAMBÉM SÃO AGÊNTICOS EXTERNOS

O `copilot -p`, o `gemini -p`, o `agy -p` e o `grok` são CLIs agênticas, não backends one-shot puros. Mesmo em
consulta curta, podem carregar contexto próprio e são serviços externos: Copilot casa
`github-copilot/*`; Gemini casa `google/*`; Antigravity casa `antigravity/*`; Grok casa
`grok/*` (gateway login cursor.com ou `XAI_API_KEY`). Consequências:

- O gate de confidencialidade continua obrigatório. Copilot/Gemini seguem o veredito por destino;
  Antigravity `public-review` e Grok v1 são adicionalmente público-only e recusam `kb-sensitive` antes do adapter.
- Para Copilot, o adapter usa `--no-custom-instructions`, `--disable-builtin-mcps` e
  `--available-tools=`; o teste local comprovou resposta com `tools_updated` sem ferramentas
  executadas e `filesModified=[]`.
- Para Gemini, o adapter usa `--approval-mode plan`; os testes manuais em PowerShell 7
  comprovaram `tools.totalCalls=0` e `files.totalLinesAdded/Removed=0`.
- Para Antigravity, o único perfil da delegação XPZ é `public-review`: usa `--mode plan` em scratch
  descartável, é sempre público/semantic-only e registra recibo de versão/postura/limpeza. O ambiente
  redirecionado não isola o keyring global nem constitui sandbox; `kb-sensitive` é recusado no
  dispatcher antes do adapter. Os self-tests usam fake-exe; o smoke real promovido em `agy 1.6.4`
  (2026-12-25) respondeu em scratch limpo, que foi removido sem descendentes vivos. A limpeza também
  encerra filho órfão de descendente já observado e só alcança processo cuja hora de criação confere
  com a observada, para não atingir PID reaproveitado; processo intermediário que nasça e morra entre
  duas sondagens ainda pode deixar um filho sem registro.
- Para Grok, o adapter usa `--permission-mode plan`, `--tools Read,Grep,Glob`, `--no-subagents`,
  `--disable-web-search` e `--verbatim`; o prompt vai por `--prompt-file` (fora do argv) e o stdin
  é fechado. É sempre público/semantic-only na v1, sem `-Cd`, com scratch próprio; `kb-sensitive` é
  recusado no dispatcher antes do adapter. `--sandbox` fica residual e o keyring/sessão global não
  são isolados.
- Nenhum dos quatro substitui o backend one-shot futuro (`llm`/`mods`/equivalente) para o caso
  em que é essencial enviar só o prompt sem camada agêntica.

## LIMITE CONHECIDO — `opencode run` FALHA EM CWD DE GIT WORKTREE (WINDOWS)

**Sintoma:** `opencode run` (qualquer modelo/provider/agente, inclusive o default `reviewer-ro`)
produz **stdout vazio** e/ou crasha com `uv_spawn ENAMETOOLONG` quando o **diretório de trabalho
atual é um git worktree** — aquele onde `.git` é um **gitlink (arquivo)** apontando para
`.../.git/worktrees/<nome>`, não um diretório. O adapter [`Invoke-OpenCode.ps1`](../scripts/Invoke-OpenCode.ps1)
reporta então `no-completion` (sem `step_finish`/`reason` no stream) ou o crash. Medido em
Windows, opencode 1.4.4. `opencode models` funciona (não spawna subprocesso); só `run` falha.

**Causa provável:** o opencode (Bun/libuv) spawna `git` via `uv_spawn`; num worktree, a resolução
do gitlink monta um caminho/linha-de-comando que estoura o limite do SO → `ENAMETOOLONG`.
Descartado empiricamente como causa: cota, tamanho do prompt/dossiê, o próprio adapter (o binário
direto falha igual) e estado travado (reiniciar a máquina **não** resolve; trocar o cwd resolve).

**Impacto na revisão por pares / pré-push reforçada:** o Claude Code desktop **sempre** roda em
worktree, e o harness fixa o cwd no worktree. Logo, despachar revisores **opencode** do cwd do
worktree **falha em silêncio**. Codex/Claude Code/Copilot/Gemini têm `-Cd` próprio e não dependem
disto; Antigravity `public-review` também não depende, mas por criar scratch próprio e recusar `-Cd`;
o grok v1 também cria scratch próprio e não recebe `-Cd`;
o opencode **não** tem `-Cd` (a contenção é pelo diretório resolvido pelo `run`, que o adapter fixa
no filho — diretório real e `PWD` — igual ao diretório atual do adapter).

**Workaround (materializar dir plano):** rodar o opencode de um cwd **fora de worktree**. Para
revisar o estado de um worktree sem o gitlink, materialize-o num diretório plano curto e rode de
lá (o dossiê vai por **stdin**, então independe do cwd; o cwd só precisa conter os arquivos para o
`read`/`glob` do `reviewer-ro`):

```powershell
# 1) materializa o HEAD do worktree num dir plano (sem .git)
git -C <worktree> archive --format=tar HEAD | tar -xf - -C C:\Users\<user>\AppData\Local\Temp\xr
# 2) roda o opencode desse cwd (Set-Location dentro do pwsh; o adapter usa (Get-Location).ProviderPath)
pwsh -NoProfile -Command "Set-Location 'C:\Users\<user>\AppData\Local\Temp\xr'; & '<repo>\scripts\Invoke-OpenCode.ps1' -MessagePath '<dossie>.txt' -Model opencode-go/glm-5.2 -TimeoutSec 600"
```

O contorno de diretório plano continua necessário: o `ENAMETOOLONG` é outro problema. Chamado do
Git Bash, o `Set-Location` acima só passou a valer para o `opencode run` com a correção de
2026-11-14, porque o adapter fixa no filho o diretório real **e** o `PWD` (o Bash exporta `PWD` e o
`pwsh` não o atualiza). Ver «LIMITE CONHECIDO — `opencode run` usa o `PWD` do ambiente».

## LIMITE CONHECIDO — `opencode run` usa o `PWD` do ambiente

**Medido na 2.2.7** (Windows, 2026-11-14, conteúdo sintético) e revalidado na 2.3.2 (2026-11-19), na 2.6.7 (2026-12-26) e na 2.7.0 (2026-12-30). O `opencode run` adota como
diretório de projeto o **`PWD` do ambiente** quando ele existe — para resolver os caminhos lidos
**e** para carregar a config project-local do agente (`.opencode/agent/reviewer-ro.md`). Já o
`opencode debug agents`, usado pelo pré-check do guard, **ignora** o `PWD` e usa o diretório real
(premissa medida, revalidada a cada promoção de versão — passo E9 em «Provas e promoção»). O Git
Bash exporta `PWD`, e um `pwsh` filho não o atualiza em `Set-Location`/`Push-Location`. Com `PWD` ≠
diretório real, o `run` lia fora do workspace pretendido e podia usar um agente que o guard nunca
validou.

**Correção nos lançamentos do repositório:** `Invoke-OpenCode.ps1`, `Start-OpenCodeJob.ps1` (no
filho interno do runner) e a matriz `Test-OpenCodeReviewerRoContentProtection.ps1` passam ao
`Start-Process` do `run` `-WorkingDirectory <dir> -Environment @{ PWD = <dir> }`, com `<dir>` igual
ao diretório entregue ao pré-check (`(Get-Location).ProviderPath`). O ambiente do processo pai não
é alterado. **Quem chamar `opencode run` fora desses adapters deve fazer o mesmo.**

**Não medido:** Copilot CLI e Gemini CLI (lançam com `-WorkingDirectory`, mas o CLI pode preferir
`PWD`). O `PWD` em forma 8.3 sobre `external_directory` não tem cobertura dedicada: a matriz de
aceite rodou do Git Bash com caminho longo, e a única prova em forma 8.3 é o item 4 (prova pelo
adapter), que não testa `external_directory`. Evidência e decisão:
[`opencode-reviewer-ro-least-privilege-design.md`](../opencode-reviewer-ro-least-privilege-design.md),
nota de 2026-11-14 no D4.

## BACKENDS

Ativos: **opencode** (#1), **Codex** (#2), **Claude Code** (#3), **GitHub Copilot CLI** (#4),
**Gemini CLI** (#5), **Antigravity CLI** (#6) e **Grok CLI** (#7). Esta lista é o **inventário do produto** (adapter + chave de destino), não a disponibilidade nesta instalação: quem entra no painel segue a curadoria `preferred-reviewers*.json`, o gate e o `15` (não presumir assinatura). Fato só desta máquina (ex.: backlog operacional do Gemini CLI #5) vive no `998`; **não** é gap de pré-push a skill/`14` não ecoarem «indisponível nesta máquina» enquanto o adapter permanece no inventário. O Codex exerceu o ponto de
extensão do núcleo: o gate ganhou `-Backend` e passou a casar a política pelo `canonicalModel`
do resolvedor (chave de destino), sem renomear `LlmDelegate` nem tocar o resolvedor do
opencode. O Claude Code reaproveita o mesmo eixo: adapter próprio, resolvedor próprio e chave
de destino `anthropic/*`. Copilot, Gemini, Antigravity e Grok seguem a mesma regra, com chave de destino
`github-copilot/*`, `google/*`, `antigravity/*` e `grok/*`, respectivamente.

Futuros (ex.: CLIs one-shot tipo `llm`/`mods`, mais seguras para segunda opinião pois não varrem
o filesystem) entram do mesmo jeito: um adapter de invocação + um resolvedor de localidade
próprio, plugados no mesmo gate por `-Backend`.

---

## RELAÇÃO COM OUTRAS SKILLS

- `xpz-kb-parallel-setup`: oferta, no setup da pasta paralela, definir a política de
  delegação (`llm-delegation-policy.json`; nome legado `opencode-delegation-policy.json`
  ainda aceito), com opção de **adiar** — adiar mantém o
  comportamento `ask`, nunca abre brecha.
- `xpz-skills-setup`: registra esta skill nas ferramentas de agente instaladas.
