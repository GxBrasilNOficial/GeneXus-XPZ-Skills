---
name: xpz-skills-setup
description: Audita e mantém o registro global das skills XPZ nas ferramentas de agente instaladas na máquina (Codex, Claude Code, Cursor, OpenCode, Antigravity, Grok, Copilot), com verificação pós-git-pull e oferta de resolução de gaps
---

# xpz-skills-setup

Audita e mantém o registro global das skills XPZ nas ferramentas de agente instaladas
na máquina. Detecta quais skills existem no repositório, compara com o que está
registrado em cada ferramenta e apresenta um relatório com oferta de resolução antes
de qualquer ação.

Esta skill opera sobre o repositório de skills XPZ, não sobre uma KB GeneXus. Deve
ser executada após `git pull` no repositório e na primeira configuração do ambiente
de um novo usuário.

> **Aviso de leitura (arquivo > 46 KB):** este `SKILL.md` excede 46.080 bytes e pode truncar o final numa leitura única. Se truncar, leia `## WORKFLOW` antes de executar alterações.
> - **Invariantes críticas:** apresentar relatório e pedir aprovação antes de alterar vínculos globais; preferir symlink/junction em vez de cópia; executar somente a partir da raiz do repositório `GeneXus-XPZ-Skills`.
> - **Mapa de seções principais:** `## CAMINHOS DE SKILLS POR FERRAMENTA`, `## ESTRATÉGIA DE REGISTRO`, `## DETECÇÃO DE INSTALAÇÃO`, `## WORKFLOW`.

---

## GUIDELINE

- Inventariar as subpastas com `SKILL.md` na raiz do repositório, exceto as duas skills de setup (`xpz-skills-setup` e `xpz-mcp-integrations-setup`, ver a nota sobre o inventário mais abaixo). As demais são as skills gerenciáveis por esta skill
- Para cada ferramenta, verificar se o diretório global de skills existe antes de
  tentar registrar qualquer coisa
- Detectar quais ferramentas estão instaladas na máquina — não assumir que todas
  estão presentes (ver `## DETECÇÃO DE INSTALAÇÃO`)
- Considerar a compatibilidade cruzada antes de classificar uma skill como ausente
  em Cursor — ver `## ESTRATÉGIA DE REGISTRO`
- Antes de classificar uma skill como **ausente** no Codex, verificar ausência em
  **ambos** os diretórios USER que o Codex indexa (`~/.codex/skills/` e
  `~/.agents/skills/`); presença em qualquer um dos dois conta como disponível
  para o Codex — ver `## CAMINHOS DE SKILLS POR FERRAMENTA`
- Classificar cada skill por ferramenta: **OK**, **coberta por compatibilidade**
  (registrada em diretório que a ferramenta lê por compatibilidade, sem registro
  nativo nela), **ausente**, **órfã** (registrada mas não existe mais no repo),
  **quebrada** (symlink/junction inválido), **copia_opaca** (pasta real onde
  deveria haver vínculo — nas skills oficiais do GeneXus for Agents e em
  `~/.gemini/config/skills/` no Antigravity) ou **fonte_desatualizada**
  (vínculo válido cujo alvo não é o payload)
- Apresentar relatório consolidado por ferramenta antes de qualquer ação
- Oferecer resolver cada gap identificado — nunca agir silenciosamente
- Aguardar confirmação explícita do usuário antes de criar ou remover qualquer vínculo
  de skill, gravar `~/.gemini/config/skills.json` **e** antes de gravar ou alterar
  instrucionais globais (passo 9)
- No Windows, tentar **symlink** como mecanismo preferencial para os harnesses baseados
  em vínculo de diretório (Codex, Claude Code, Cursor, OpenCode, Grok, Copilot); se
  falhar por permissão, cair automaticamente para **junction** e informar ao usuário o
  que foi usado e por quê. **Exceção Windows para o Antigravity:** o runtime do
  Antigravity no Windows ignora `Junction` em `~/.gemini/config/skills/` e
  `~/.agents/skills/`; portanto, no Windows esta skill adota `~/.gemini/config/skills.json`
  (caminhos absolutos com `/`, sem `~/`, via `scripts/Update-AntigravitySkillsManifest.ps1`)
  como mecanismo único de entrega para o Antigravity, sem depender de elevação ou `SymbolicLink`
- Nunca copiar arquivos como alternativa a symlink/junction — cópia gera
  desatualização silenciosa após `git pull` **ou** após atualização do
  GeneXus for Agents; o instalador oficial que copia skills para os diretórios
  das ferramentas é detectado como `copia_opaca` (ver
  `## GENEXUS FOR AGENTS — CÓPIAS OPACAS`)
- Não instalar as ferramentas de agente (Codex, Claude Code, Cursor, OpenCode, Antigravity, Grok, Copilot) —
  apenas gerenciar o registro das skills dentro delas. **Exceção:** o `git` é
  pré-requisito de versionamento (não é ferramenta de agente) e **pode ser
  instalado** por esta skill quando ausente, pois sem ele a pasta baixada como
  ZIP não se liga ao repositório oficial — ver `## BOOTSTRAP DO REPOSITÓRIO`
- Não registrar skills de outros repositórios, **com exceção gerenciada: as skills
  oficiais do GeneXus for Agents no payload** (ver `## SKILLS OFICIAIS DO GENEXUS FOR
  AGENTS (PAYLOAD)`). Demais skills de outros repositórios ficam fora de escopo
- **MCP externo de terceiros fica fora desta skill.** Componentes MCP externos
  opcionais (hoje o Jev/System One em OpenCode/Codex) são da skill
  `xpz-mcp-integrations-setup`, com cofre DPAPI, vendorização e config de cliente
  próprios. Esta skill continua dona do registro de skills, dos instrucionais
  globais, das skills oficiais do GeneXus for Agents, do bootstrap git e do MCP interno do Cursor
- Não alterar configurações gerais das ferramentas fora do âmbito desta skill;
  **exceção explícita:** o manifesto de skills do Antigravity em
  `~/.gemini/config/skills.json` (somente via `scripts/XpzAntigravitySkillsManifestSupport.ps1` /
  `scripts/Update-AntigravitySkillsManifest.ps1`, com backup `skills.json.bak-<timestamp>`,
  fail-closed em JSON inválido/JSONC com comentários e preservação de `inherits`/`entries`),
  instrucionais globais cobertos pelo passo 9 do `WORKFLOW`
  (incluindo instalação do MCP Cursor via
  `scripts/Install-CursorGlobalInstructionsMcp.ps1`) e o bloco `agent.reviewer-ro` do
  `opencode.jsonc` coberto pelo passo 10 (só pelo instalador, nunca à mão), apenas
  **após confirmação explícita** do usuário e **sem edição silenciosa**
- **Agente custom `reviewer-ro` do OpenCode (instalação global = trabalho desta skill):**
  o agente `reviewer-ro` least-privilege do OpenCode (revisor «sem execução/escrita») tem
  duas instalações: a project-local versionada `.opencode/agent/reviewer-ro.md` (só vale
  com o opencode rodando dentro deste repositório) e a **global**, o bloco `agent.reviewer-ro`
  em `~/.config/opencode/opencode.jsonc`, que vale em qualquer outra pasta. Esta skill audita
  e oferece resolver **a global** (passo 10 do `WORKFLOW`); o instalador
  `scripts/Install-OpenCodeReviewerRoAgent.ps1`, o diagnóstico e o guard continuam com dono
  `xpz-llm-delegate` — esta skill só os **invoca**, sem reimplementar o contrato. Mudança no
  markdown canônico (ex.: após `git pull`) não chega sozinha à cópia global: é essa defasagem
  que o passo 10 detecta.
  - **Medir a global, não a local:** da raiz deste repositório, o opencode e o diagnóstico
    usam o project-local, que já está correto, e a defasagem global não aparece. Por isso o
    motor lê só o bloco global (`-GlobalOnly`) e a confirmação efetiva roda numa **pasta
    neutra** com `-ExpectGlobal` (ver passo 10).
  - **Gate de ativação:** o `reviewer-ro` global só conta como ativo quando o motor dá
    `REVIEWER_RO_OK` **e** o diagnóstico na pasta neutra dá `vantage.ok=true`,
    `sourceKind=global`, `agentList.ok=true`, `allowSetOk=true` e `externalDirectoryOk=true`.
    `status=needsFixtureRecapture` (versão do opencode ainda sem fixtures) é informação para a
    `xpz-llm-delegate`, não gap desta skill. O self-test `Test-OpenCodeReviewerRoSelfTest.ps1`
    usa executável simulado e **não** prova a instalação real.
  - **Não** amarrar `reviewer-ro` à calibração/edição de **revisores preferidos** (lista do
    painel ≠ agente least-privilege do OpenCode). São frentes distintas; se o usuário pedir as
    duas na mesma mensagem, cumprir em **recibos separados** (ou seções claramente
    independentes), sem um único «ok» misturado.
  - O passo 10 prova que o perfil instalado é válido; **não** prova acesso aos modelos nem que
    um parecer vai chegar.
- Verificar existência de diretórios com `Test-Path` individual por ferramenta — nunca
  agrupar em hashtable ou bloco de verificação coletiva
- Quando o usuário pedir auditoria ou setup **completo** (ex.: após `git pull`,
  primeiro uso do repo de skills), **executar na mesma sessão** o passo 9 do
  `WORKFLOW` sobre instrucionais globais — primeiro **ler e comparar**, depois
  **ofertar correção assistida** onde houver lacuna (espelha o espírito dos
  passos 6–7: nada gravado sem confirmação explícita) — não substituir esse passo
  por oferta genérica do tipo "na próxima mensagem posso auditar", que confunde
  quem espera um relatório fechado nesta execução. O mesmo vale para o passo 10
  (`reviewer-ro` global) quando o OpenCode estiver instalado
- **Opcional (não-bloqueante): calibração de revisores preferidos.** No setup de máquina, oferecer (sem cobrar) calibrar a lista de **revisores preferidos** para a revisão por pares, executando `Set-LlmDelegatePreferredReviewers.ps1` da skill `xpz-llm-delegate` (dona do arquivo) — esta skill apenas **oferece rodar** o script, não é dona do contrato. **Antes de oferecer scope:** rodar `Resolve-LlmDelegatePreferredReviewers.ps1 -Orchestrator <harness da sessão>` e mostrar `preferenceSource` / `effectivePreferredPath` / se já existe ficheiro do orquestrador. Não vender machine como «a» lista se `cascadeOrchestratorExists=true` — perguntar: (a) lista **deste harness** (`-Scope orchestrator`) ou (b) lista **machine** (fallback quando não há ficheiro do orquestrador). Oferta de 1º uso **sem** ficheiro de orquestrador ainda pode gravar machine; se o harness já tem `preferred-reviewers.<orch>.json`, a calibração desta sessão deve ir para orchestrator salvo o usuário pedir machine. **Titular de subagente nativo não cabe em machine-scope** — o script recusa (`native-machine-scope-forbidden`), porque o nativo pertence ao harness que o executa; se a calibração incluir um nativo, ele vai em `-Scope orchestrator` na sessão daquela ferramenta. Nunca grava sem confirmação. **Não** incluir checagem/instalação/`reviewer-ro` neste passo: o `reviewer-ro` é o passo 10 do `WORKFLOW`, em seção própria do recibo (ver o bullet do `reviewer-ro`).

## CAMINHOS DE SKILLS POR FERRAMENTA

Os caminhos abaixo são os esperados no Windows. Verificar a existência de cada
caminho antes de usar — não assumir que estão criados. A coluna "também lê de"
indica caminhos onde a ferramenta detecta skills por compatibilidade cruzada
oficial, mesmo sem registro nativo no caminho dela. Para OpenCode, exigir registro
nativo nesta skill para evitar depender de compatibilidade opcional com Claude Code.

| Ferramenta | Caminho nativo (USER) | Também lê de (compatibilidade) |
|---|---|---|
| Codex | `~/.codex/skills/` (`$CODEX_HOME/skills/` por padrão — destino do `$skill-installer` embutido; inclui `.system/` empacotadas com o produto) | `~/.agents/skills/` — segundo âmbito USER que o Codex também indexa (doc oficial OpenAI); não substitui `.codex/skills/` como “lar” do instalador |
| Claude Code | `~/.claude/skills/` | — |
| Cursor | `~/.cursor/skills/` (nativo exigido por esta skill) | `~/.agents/skills/`, `~/.claude/skills/`, `~/.codex/skills/` |
| OpenCode | `~/.config/opencode/skills/` ou `~/.agents/skills/` | — |
| Antigravity | `~/.gemini/config/skills.json` (manifesto global no Windows — caminhos absolutos com `/`, sem `~/`) | — |
| Grok | `~/.grok/skills/` (nativo exigido por esta skill) | — (não usar `~/.cursor/skills/` como substituto: o Grok pode deixar de ler esse diretório) |
| Copilot | `~/.copilot/skills/` (nativo exigido por esta skill) | — |

`~` no Windows resolve para `%USERPROFILE%`. Não confundir `~/.config/opencode/`
(caminho oficial de configuração do OpenCode, inclusive no Windows) com
`%APPDATA%/opencode/` (cache do Edge WebView do desktop app, não é diretório de
skills). Não confundir `~/.cursor/skills/` (diretório de skills personalizadas do
usuário) com `~/.cursor/skills-cursor/` (diretório interno do produto Cursor
para skills nativas distribuídas pelo time da Cursor).

## ESTRATÉGIA DE REGISTRO

A skill apresenta duas estratégias e adota a **compacta** como padrão. Aceita a
**expansiva** quando o usuário pedir, sem ruído nem aviso de "fora do padrão".

### Compacta (padrão)

Os diretórios nativos abaixo cobrem as ferramentas instaladas:

- `~/.claude/skills/` → Claude Code (nativo); Cursor só por compatibilidade
- `~/.codex/skills/` → Codex (nativo via `$CODEX_HOME/skills/` / instalador); Cursor só por compatibilidade
- `~/.cursor/skills/` → Cursor (**nativo obrigatório** quando o Cursor estiver instalado)
- `~/.config/opencode/skills/` → OpenCode (nativo)
- `~/.gemini/config/skills.json` → Antigravity (manifesto global no Windows; não usar `Junction` em `~/.gemini/config/skills/`)
- `~/.grok/skills/` → Grok (nativo; `~/.cursor/skills/` não substitui)
- `~/.copilot/skills/` → Copilot (nativo)

**Opcional:** `~/.agents/skills/` — segundo âmbito USER do Codex e caminho nativo
de produto para Cursor/OpenCode; **não substitui** `~/.cursor/skills/` nesta skill.
Se a skill só existir em `.agents`/`.claude`/`.codex` e o Cursor estiver instalado,
a classificação em Cursor é **coberta por compatibilidade** e isso **marca
`REGISTRATION_GAPS`** — o restore deve criar o vínculo em `~/.cursor/skills/`.

**Dois junctions para o mesmo alvo:** registrar `nome-da-skill` como junction tanto
em `~/.codex/skills/` quanto em `~/.agents/skills/` apontando para a mesma pasta do
repositório não duplica conteúdo em disco — são dois pontos de entrada redundantes.
Útil quando se quer exposição explícita nos dois âmbitos USER do Codex; caso
contrário, um único vínculo por skill na compacta basta (exceto Cursor, Grok e Copilot,
que exigem o nativo em `~/.cursor/skills/`, `~/.grok/skills/` e `~/.copilot/skills/`).

Vantagem: menos symlinks/junctions para manter (exceto os nativos de Cursor, Grok e Copilot). Desvantagem:
desinstalar uma skill de uma única ferramenta sem afetar as demais exige a
estratégia expansiva.

### Expansiva (opt-in)

Um caminho próprio por ferramenta configurada:

- `~/.codex/skills/` (Codex — caminho por padrão do instalador `$skill-installer`,
  `$CODEX_HOME/skills/`; coexistência opcional com `~/.agents/skills/` quando se
  quer dois âmbitos USER indexados pelo Codex)
- `~/.claude/skills/` (Claude Code)
- `~/.cursor/skills/` (Cursor — também obrigatório na compacta)
- `~/.config/opencode/skills/` (OpenCode)
- `~/.gemini/config/skills.json` (Antigravity no Windows)
- `~/.grok/skills/` (Grok)
- `~/.copilot/skills/` (Copilot)

Vantagem: controle independente por ferramenta. Desvantagem: multiplica os vínculos
por ferramenta (um em cada diretório nativo), aumentando os pontos de manutenção e verificação após `git pull`.

### Classificação ao auditar

Para **Cursor** com a ferramenta instalada: o nativo exigido é **somente**
`~/.cursor/skills/`. Se a skill existir só em `~/.agents/skills/`, `~/.claude/skills/`
ou `~/.codex/skills/`, classificar como **coberta por compatibilidade** — e tratar
como **gap de registro** (`REGISTRATION_GAPS` /, nas externas, `EXTERNAL_SKILLS_GAPS`):
oferecer criar symlink/junction em `~/.cursor/skills/` apontando para o mesmo alvo
(repo XPZ ou payload Gx4A). Não deixar como “opcional sem cobrar”.

Para **Grok** e **Copilot**, com a ferramenta instalada, o nativo exigido é
`~/.grok/skills/` e `~/.copilot/skills/`, respectivamente. Um vínculo só em
`~/.cursor/skills/` não conta para Grok: classificar como **ausente** e oferecer criar
o vínculo no nativo. Grok é considerado instalado com `~/.grok/`; Copilot, com o comando
`copilot` no PATH ou `~/.copilot/`.

Para **OpenCode**, exigir vínculo em `~/.config/opencode/skills/` ou
`~/.agents/skills/`. Não classificar como **coberta por compatibilidade** apenas
porque existe vínculo em `~/.claude/skills/`, pois a compatibilidade com Claude Code
pode estar desativada por configuração do ambiente.

Para **Codex**, não usar essa etiqueta entre `.codex/skills/` e `.agents/skills/`:
ambos são âmbitos USER que o Codex indexa em paralelo. Se a skill existir em um
deles e nenhum vínculo estiver quebrado, declarar **OK** para Codex; só **ausente** quando faltar nos dois (e não
houver outro vínculo válido sob `$CODEX_HOME` alterado via ambiente).
Se algum vínculo estiver quebrado, declarar **quebrada** para Codex, mesmo com vínculo válido no outro.
A mesma regra vale para OpenCode, que também tem dois destinos nativos (`.config/opencode/skills/` e
`~/.agents/skills/`).

Para **Antigravity** no Windows (evidência empírica de 2026-12-09 em Windows 11 / `agy-customizations/docs/json_configs.md`): `Junction` em `~/.gemini/config/skills/` e `~/.agents/skills/` é ignorada pelo runtime, e caminhos `~/` em `skills.json` não expandem no Windows; já `~/.gemini/config/skills.json` com caminhos absolutos usando `/` (`C:/Dev/Knowledge/GeneXus-XPZ-Skills` + `"exclude": ["xpz-skills-setup", "xpz-mcp-integrations-setup"]` e `C:/Users/.../GeneXus4Agents/payload/skills`) carrega todas as skills sem elevação. Portanto, para o Antigravity no Windows:
- Apenas cobertura válida em `~/.gemini/config/skills.json` conta como **OK** (`coverage="manifest"`, com `linkType=""`).
- `Junction` isolada em `~/.gemini/config/skills/` sem cobertura no manifesto é classificada como `ausente` com `reason="not-read-by-antigravity"` (e registrada em `antigravityManifest.staleGeminiJunctions`).
- Pasta real (`Directory`) em `~/.gemini/config/skills/` é classificada como `copia_opaca` (inclusive nas skills internas `xpz-*`, mantendo a regra «nunca copiar»).
- `~/.agents/skills/` não entra como destino do Antigravity (permanece exclusivo de Codex e OpenCode, onde `Junction` funciona).

Nas skills oficiais do GeneXus for Agents (payload), vale o pior estado entre os destinos nativos: uma
cópia opaca em um deles continua **gap**, mesmo com vínculo válido ou manifesto válido no outro.

## DETECÇÃO DE INSTALAÇÃO

Considerar uma ferramenta instalada quando ao menos uma destas evidências for
verdadeira:

- O executável de CLI está disponível no PATH (`Get-Command codex`, `claude`,
  `cursor`, `opencode`, `agy`, `antigravity` ou `copilot` retorna algo, ignorando stubs de `WindowsApps` via helper `Test-UsableCliOnPath`), **ou**
- O arquivo principal de configuração existe:
  - Codex: `~/.codex/config.toml`
  - Claude Code: `~/.claude/settings.json` ou `~/.claude/CLAUDE.md`
  - Cursor: `~/.cursor/` com qualquer config interna (ex.: `mcp.json`,
    `skills-cursor/`, `rules/`)
  - OpenCode: `~/.config/opencode/opencode.json` ou
    `~/.config/opencode/opencode.jsonc`
  - Antigravity: `~/.gemini/config/config.json`, `~/.gemini/config/AGENTS.md`,
    `~/.gemini/config/GEMINI.md`, `~/.gemini/AGENTS.md` ou `~/.gemini/GEMINI.md`
  - Grok: pasta `~/.grok/` (`~/.cursor/skills/` não serve de evidência, porque existe
    com qualquer instalação do Cursor)
  - Copilot: pasta `~/.copilot/`

Presença isolada de subdiretório de cache não conta como instalação. Em
particular, `%APPDATA%/opencode/EBWebView/` é apenas cache do Edge WebView do
desktop app — não é evidência de OpenCode CLI configurado.

> **Nota de separação conceitual**: A adição do Antigravity na `xpz-skills-setup` trata do registro de skills e instrucionais globais da ferramenta de agente Antigravity na máquina. Não confundir com os backends de execução CLI da `xpz-llm-delegate` (lista canônica em `xpz-llm-delegate/SKILL.md`, `## BACKENDS`), utilizados isoladamente como motores de delegação a LLM pela skill `xpz-llm-delegate`.

O `git` é tratado à parte — é pré-requisito de versionamento, não ferramenta de
agente. Sua presença é verificada (`Get-Command git` ou caminhos padrão de
instalação) e, se ausente, a instalação é oferecida no bootstrap — ver
`## BOOTSTRAP DO REPOSITÓRIO`.

## BOOTSTRAP DO REPOSITÓRIO

O usuário GeneXus tipicamente **baixa o repositório como ZIP** no GitHub,
descompacta no PC e abre uma sessão pedindo o setup. Nesse caso a pasta tem todo
o conteúdo, mas **não é um repositório Git** ligado ao oficial.

**Cenário A — pasta com conteúdo, sem `.git`** (coberto por esta skill): a skill
já existe na pasta, então o setup pode ligá-la ao oficial. O passo 0 do
`## WORKFLOW` executa `scripts/Initialize-XpzSkillsRepoGit.ps1` (`-AsJson` para
agentes), que de forma determinística:

1. Garante o `git`: se ausente, instala via `winget` (`Git.Git`); se o `winget`
   faltar, **bloqueia** orientando download manual (`https://git-scm.com/download/win`);
   se instalar mas o PATH desta sessão não atualizar, devolve
   `GIT_INSTALLED_REOPEN_SHELL` (reabrir a sessão e repetir)
2. `git init` + `remote add origin` (oficial) + `fetch` + `reset --mixed
   origin/main` — liga a história oficial **sem sobrescrever** os arquivos vindos
   do ZIP
3. **Gate anti-destrutivo:** se o working tree divergir do oficial
   (`GIT_LINKED_WITH_DRIFT`), reporta as divergências e **para**; o alinhamento
   destrutivo (`reset --hard`, via `-AlignToOfficial`) só roda após confirmação
   explícita do usuário. ZIP recém-baixado normalmente resulta em
   `GIT_LINKED_CLEAN`

Repositório oficial:
`https://github.com/GxBrasilNOficial/GeneXus-XPZ-Skills.git` (público, para a
comunidade GeneXus). O script aceita `-OfficialRemoteUrl` para outro remoto.

**Cenário B — pasta vazia** (NÃO coberto por esta skill): se a pasta está vazia,
esta skill nem existe nela para ser executada. O `git clone` é **pré-requisito**
— orientar o usuário a clonar antes de pedir o setup:

```
git clone https://github.com/GxBrasilNOficial/GeneXus-XPZ-Skills.git
```

## SKILLS OFICIAIS DO GENEXUS FOR AGENTS (PAYLOAD)

As skills oficiais do GeneXus for Agents são as subpastas com `SKILL.md` em
`%LOCALAPPDATA%\Programs\GeneXus\GeneXus4Agents\payload\skills\` (hoje `nexa`, `gam`,
`gx-app-kit`, `gxserver`, `kb-github-flow` e `ww-builder`). A descoberta é automática:
uma skill oficial nova no payload entra no escopo sem editar esta skill. Pasta com nome fora de
minúsculas, dígitos e hífen (`^[a-z0-9][a-z0-9-]*$`) não entra: a auditoria marca gap e o reparo
bloqueia até o nome ser válido no payload.

- **Fonte única: o payload.** O From-Zip comunitário saiu do escopo desta skill em
  2026-12-02. O motor não compara versões com outra origem nem cria bootstrap git para
  skills GX.
- **Payload presente, mas sem nenhuma skill com `SKILL.md`:** a auditoria marca
  `EXTERNAL_SKILLS_GAPS` (como no payload ausente), e o reparo para com `BLOCK`. O agente
  orienta a reinstalar o GeneXus for Agents **sem marcar harnesses**, como no caso ausente.
- **Payload ausente:** o reparo para com `BLOCK` e a auditoria marca
  `EXTERNAL_SKILLS_GAPS` com `gx4aPayloadPresent=false`. O agente orienta o usuário a
  instalar o GeneXus for Agents **sem marcar harnesses**; esta skill ajusta os vínculos
  depois, numa segunda rodada. Não criar vínculo sem o payload.
- **Destinos (mesmo conjunto para todas as skills GX):** `~/.claude/skills`,
  `~/.agents/skills`, `~/.codex/skills`, `~/.config/opencode/skills`,
  `~/.cursor/skills`, `~/.grok/skills` e `~/.copilot/skills` (via symlink/junction),
  mais `~/.gemini/config/skills.json` para o **Antigravity** no Windows.
  Codex lê `~/.agents/skills` e `~/.codex/skills`. Grok Build lê `~/.grok/skills`. O
  `~/.cursor/skills` é destino do Cursor: não conta como sinal nem como nativo do Grok.
- **Regra:** cada destino recebe junction ou symlink para o payload, nunca cópia. Cópia
  real onde deveria haver vínculo é `copia_opaca` (gap). O reparo remove a cópia e
  cria o vínculo ao payload, **mesmo quando a cópia difere**: as skills oficiais não
  são editadas por este projeto, e o payload é a referência. Os arquivos que diferem são
  calculados antes da remoção: a prévia (`-WhatIf -AsJson`) traz a lista completa em
  `differences` antes da confirmação; a confirmação mostra a contagem e até cinco nomes; o
  recibo traz a lista depois da remoção. Uma única confirmação cobre
  remoção e criação do vínculo: se for recusada, nada é removido. Remoção definitiva, sem
  Lixeira. Se a cópia tiver diferenças, o agente avisa o usuário antes de confirmar e
  resolve com ele na sessão o que fazer com as alterações (guardar fora da pasta ou
  descartar), porque o motor não as envia à Lixeira. Cópia idêntica à fonte segue sem
  essa conversa. Lacuna de conteúdo
  numa skill oficial é coberta por anotação nas skills XPZ, nunca por edição da cópia.
- **Auditoria:** `scripts/Test-XpzSkillsRegistration.ps1` classifica cada skill oficial
  em cada ferramenta instalada, com o pior estado entre os destinos nativos dela (`OK`, `ausente`, `copia_opaca`, `fonte_desatualizada`, `coberta_por_compatibilidade`, `quebrada`).
  `resolveAction=replace-with-junction-to-preferred` orienta o reparo.
- **Reparo:** `scripts/Invoke-GeneXusForAgentsSetupSafe.ps1` (ver abaixo). Por padrão
  repara todas as skills do payload; `-Skills` restringe.
- **Sessões em pastas paralelas de KB:** as skills oficiais ficam disponíveis pelas
  raízes globais acima. Esta skill **não** cria cópia nem vínculo dentro da pasta
  paralela da KB.

Escopo: as skills XPZ (`xpz-*`) seguem a matriz de `## CAMINHOS DE SKILLS POR
FERRAMENTA`, que inclui Grok e Copilot. Para as skills oficiais, Grok usa
`~/.grok/skills/`; `~/.cursor/skills/` não conta para o Grok, nem nas skills oficiais nem nas XPZ.

## GENEXUS FOR AGENTS — CÓPIAS OPACAS

O setup GeneXus for Agents (`gx4a-setup`) pode instalar as skills oficiais **copiando**
pastas reais para Claude Code, OpenCode, `.agents` (Codex), `.codex`, Antigravity,
Cursor, Copilot e Grok, removendo junctions/symlinks pré-existentes e gravando
marcadores `%LOCALAPPDATA%\Programs\GeneXus\GeneXus4Agents\.skill-managed-<skill>`
(lista de destinos). Foi o que aconteceu em 2026-12-02 com a instalação 1.1.0.113.

Isso **contradiz** a regra «nunca copiar» desta skill. O motor trata:

- pasta real (`linkType=Directory`) com fonte preferida conhecida → **`copia_opaca`**
- junction/symlink cujo alvo ≠ `preferredPath` → **`fonte_desatualizada`**
- caminhos listados nos marcadores `.skill-managed-*` → campo `gx4aManagedPaths`
  (corroboração; a classificação não depende só do marcador)

`resolveAction=replace-with-junction-to-preferred` orienta o agente a oferecer o
restore; **esta skill e o motor não aplicam** o restore sozinhos — só após
confirmação explícita (passos 6–7). Um novo `gx4a-setup` pode reincidir até a
GeneXus mudar o instalador (pedido típico: não destruir links; preferir um
diretório-fonte + vínculos; opção de não instalar skills).

### Wrapper seguro (opção C)

Para **atualizar ou reinstalar** GeneXus for Agents sem deixar cópias opacas, usar
o wrapper desta skill:

`scripts/Invoke-GeneXusForAgentsSetupSafe.ps1`

- Com `-SetupPath <instalador>`: executa o setup oficial e, em seguida, reaplica
  symlink/junction de cada skill oficial → `GeneXus4Agents\payload\skills\…`
- Com `-RepairOnly`: só o restore (útil depois de um setup feito fora do wrapper)
- `-AsJson` para agentes; tenta symlink e cai para junction se a permissão negar
- **`scripts/Update-AntigravitySkillsManifest.ps1`** (reparo/atualização do
  manifesto `~/.gemini/config/skills.json` para Antigravity no Windows, com `-WhatIf`,
  `-IncludeRepo`, `-IncludeGx4aPayload` e `-RemoveStaleGeminiJunctions`, usando
  `scripts/XpzAntigravitySkillsManifestSupport.ps1`).
- **Destinos (`Get-SkillLinkDestinationRels`):** `.claude/skills`, `.agents/skills`,
  `.codex/skills`, `.config/opencode/skills`, `.cursor/skills`
  (nativo do Cursor), `.grok/skills` e `.copilot/skills`, para todas as skills; o
  Antigravity no Windows é atualizado uma única vez via `~/.gemini/config/skills.json`
  (só limpa `copia_opaca`/vínculo em `.gemini/config/skills` após gravação confirmada
  e cobertura positiva por skill no manifesto). O
  `-Strategy` (`compacta`/`expansiva`) foi mantido por compatibilidade e hoje gera o
  mesmo conjunto
- Destino de ferramenta não instalada não recebe pasta: sai no recibo como `skipped-tool-absent`. «Instalada» é a regra única de `scripts/XpzToolDetectionSupport.ps1`, a mesma da auditoria (ver DETECÇÃO DE INSTALAÇÃO).
- `-Skills` (padrão: todas as skills com `SKILL.md` no payload) restringe quais
  skills reparar; cada nome é validado (`^[a-z0-9][a-z0-9-]*$`)
- Sem payload, o wrapper para com `BLOCK` que orienta instalar o GeneXus for Agents
  sem marcar harnesses
- `-SkipAudit` não chama `Test-XpzSkillsRegistration.ps1` ao final
- Não impede o `gx4a-setup` se ele for clicado fora do script — só cobre o caminho
  que passa pelo wrapper

Esta skill **passa a ser o dono normativo** desse wrapper de instalação/reparo do
GeneXus for Agents no ecossistema XPZ. Outras skills do repositório **podem**
invocá-lo mais tarde (sem compromisso nesta frente). Validação:
`Test-GeneXusForAgentsSetupSafeSelfTest.ps1` (`GX4A_SETUP_SAFE_SELFTEST_OK`).

## PATH RESOLUTION

- Este `SKILL.md` fica dentro de uma subpasta de skill sob a raiz do repositório.
- A raiz do repositório de skills é a pasta-pai desta skill — é de lá que o
  inventário de skills deve ser feito.
- Toda referência `../arquivo.md` deve ser resolvida a partir da pasta deste
  `SKILL.md`, não do diretório de trabalho corrente.

---

## TRIGGERS

Use esta skill para:
- Ligar ao repositório oficial uma pasta recém-baixada como ZIP do GitHub —
  inicializar o Git e, se necessário, instalar o Git (ver
  `## BOOTSTRAP DO REPOSITÓRIO`)
- Verificar se todas as skills XPZ estão registradas globalmente após `git pull`,
  em qualquer ferramenta instalada (Codex, Claude Code, Cursor, OpenCode, Antigravity, Grok, Copilot)
- Configurar o ambiente de um novo usuário que clonou o repositório de skills XPZ
- Detectar skills ausentes, órfãs, com vínculo quebrado ou cobertas apenas por
  compatibilidade cruzada nas ferramentas instaladas
- Validar se as skills oficiais do GeneXus for Agents (todas as do payload) estão
  instaladas globalmente, com vínculo ao payload e sem cópia opaca (ver
  `## SKILLS OFICIAIS DO GENEXUS FOR AGENTS (PAYLOAD)`). Se o payload não existir,
  orientar a instalar o GeneXus for Agents sem marcar harnesses
- Ajustar, depois dessa instalação, os vínculos de todos os harnesses para o payload
  (segunda rodada desta skill)
- Detectar cópias opacas deixadas pelo GeneXus for Agents e oferecer replace por
  junction/symlink à fonte preferida (ver `## GENEXUS FOR AGENTS — CÓPIAS OPACAS`)
- Instalar ou atualizar GeneXus for Agents pelo wrapper seguro
  `scripts/Invoke-GeneXusForAgentsSetupSafe.ps1` (setup + restore de links; ou
  `-RepairOnly`), dono normativo nesta skill
- Registrar uma nova skill adicionada ao repositório
- Remover o registro de uma skill removida do repositório
- Verificar se as instruções globais do usuário (AGENTS.md, CLAUDE.md ou
  equivalente por ferramenta) contêm as práticas recomendadas para uso das
  skills XPZ
- Detectar ausência ou defasagem do agente `reviewer-ro` **global** do OpenCode
  (ex.: após `git pull` que alterou o contrato) e oferecer reinstalá-lo com backup
  (passo 10 do `WORKFLOW`)

Do NOT use this skill para:
- Instalar Codex, Claude Code, Cursor, OpenCode, Antigravity, Grok ou Copilot na máquina
- Instalar, auditar ou remover MCP externo de terceiros (use `xpz-mcp-integrations-setup`; esta skill só mantém o MCP interno do Cursor)
- Registrar skills de outros repositórios **além das oficiais do GeneXus for Agents**
  (payload). Essas são exceção gerenciada — ver a seção correspondente
- Preparar ou auditar a pasta paralela de uma KB GeneXus (use `xpz-kb-parallel-setup`)
- Sincronizar XPZ de uma KB (use `xpz-sync`)
- Aplicar restore de `copia_opaca`/`fonte_desatualizada` sem confirmação explícita
  do usuário nesta sessão

---

## AGENTS.MD RECOMENDADO

As práticas abaixo afetam diretamente o comportamento das skills XPZ em qualquer
ferramenta de agente. Cada ferramenta tem um local global próprio para
instruções persistentes do usuário:

| Ferramenta | Local global de instruções |
|---|---|
| Codex | `~/.codex/AGENTS.md` |
| Claude Code | `~/.claude/CLAUDE.md` |
| OpenCode | `~/.config/opencode/AGENTS.md` (aceita também `~/.claude/CLAUDE.md` como fallback) |
| Cursor | MCP global em `~/.cursor/mcp.json` (servidor `xpz-global-instructions`) lendo a **fonte efetiva** de outra ferramenta instalada — ver `## CURSOR — INSTRUCIONAIS GLOBAIS VIA MCP`. Regras em `~/.cursor/rules/` ou `AGENTS.md` no perfil **não** substituem esse mecanismo para instruções globais do Agent |
| Antigravity | `~/.gemini/config/AGENTS.md` (precedência: `~/.gemini/config/AGENTS.md` > `~/.gemini/config/GEMINI.md` > `~/.gemini/AGENTS.md` > `~/.gemini/GEMINI.md`) |

**Fora desta checagem nesta versão:** Grok e Copilot. O Copilot lê `AGENTS.md` (o changelog
do Copilot CLI 1.0.80 cita esse arquivo entre as instruções que expande), mas o caminho
ainda não está no contrato de `Test-XpzGlobalInstructions.ps1`. O Grok não tem local de
instruções globais verificado, nem no repositório nem neste computador. A inclusão de
ambos fica registrada no `999`.

As ferramentas não precisam duplicar o mesmo texto em cada arquivo global: é válido
**centralizar** as práticas recomendadas em um único arquivo e referenciar esse arquivo
a partir de outro (por exemplo `~/.claude/CLAUDE.md` que remete ou inclui o conteúdo
efetivo de `~/.codex/AGENTS.md`). Ao auditar, verificar **onde o texto efetivo vive**
e se cada ferramenta instalada **carrega** esse caminho na prática — não exigir cópia
literal redundante só porque a tabela acima lista caminhos distintos por produto.
Quando o ambiente já adotar centralização em uma fonte global consolidada, tratar
referência curta para essa fonte como proposta preferencial antes de sugerir duplicação
literal. Neste contexto, "equivalente" significa carregar a mesma fonte efetiva, não
necessariamente repetir o mesmo texto em todos os arquivos.

**Particularidade do Antigravity:** o runtime nativo do produto não interpreta
referências textuais `@<caminho>` em tempo de execução — ele injeta o conteúdo
bruto do arquivo diretamente no prompt do agente. Por isso, a centralização do
Antigravity com `~/.codex/AGENTS.md` deve ser feita via **vínculo no sistema de arquivos**
(hardlink no mesmo volume ou symlink) ou arquivo com conteúdo integral, nunca por
linha de referência textual solta `@~/.codex/AGENTS.md`.

**Fonte efetiva por ferramenta instalada:** não apontar o Cursor (nem o MCP) para
`~/.codex/AGENTS.md` quando o Codex **não** estiver instalado na máquina; o mesmo
vale para `~/.claude/CLAUDE.md` sem Claude Code e para `~/.config/opencode/AGENTS.md`
sem OpenCode. A resolução segue `## DETECÇÃO DE INSTALAÇÃO` e referências cruzadas
(`@~/.codex/AGENTS.md` em `CLAUDE.md`, `instructions[]` no OpenCode, etc.) antes de
escolher o caminho gravado em `config.json` do MCP.

Em fluxo com agente capaz de editar arquivos, lacunas nestes instrucionais devem
conduzir a **oferta de correção assistida** após confirmação explícita (passo 9 do
`WORKFLOW`). Não tratar copiar-colar manual como **único** caminho salvo quando o
usuário recusar escrita pelo agente ou o ambiente bloquear (ex.: sandbox sem
acesso a `%USERPROFILE%`).

Ao configurar um novo ambiente, verificar se o local global de cada ferramenta
instalada contém ao menos estas regras:

```markdown
## Ferramentas de busca e shell

- Nunca usar `cd "path" && <comando>` — o harness bloqueia esse padrão
  incondicionalmente ("Compound command contains cd with path operation").
  Nenhuma entrada na allowlist contorna esse bloqueio.
- Para listar ou buscar arquivos: usar a capacidade nativa de busca/listagem da
  ferramenta quando disponível; no Claude Code, por exemplo, preferir `Glob` e
  `Grep` com path absoluto. No Codex em Windows, preferir `rg`, `Get-ChildItem`
  e `Select-String` quando for necessário usar shell.
- Quando inevitável usar o shell, passar o path direto ao comando:
  - `Get-ChildItem -Path "C:\..."` em vez de `cd "C:\..." && Get-ChildItem`
  - `git -C "C:\..." <cmd>` em vez de `cd "C:\..." && git <cmd>`

## Cherry-pick em worktrees

- Ao fazer cherry-pick com `git -C <path>`, sempre passar o hash do commit
  literal — nunca `HEAD@{0}`, `HEAD~1` ou outras refs relativas. Refs em
  `git -C` se resolvem no contexto do path target (main), não da sessão
  de origem; `HEAD@{0}` aponta para o último commit do destino, não do
  worktree onde o commit acabou de ser feito. Capturar o hash do
  `git commit` que acabou de rodar, ou via `git -C <worktree> rev-parse HEAD`.
```

---

## CURSOR — INSTRUCIONAIS GLOBAIS VIA MCP

No Cursor, instruções globais persistentes para o **Agent** não devem depender da UI
de User Rules nem de editar `state.vscdb` / chave legada `aicontext.personalContext`
(mecanismo antigo; não governa o Agent atual de forma confiável).

**Mecanismo recomendado:** servidor MCP stdio `xpz-global-instructions` registrado em
`~/.cursor/mcp.json`, instalado em `~/.cursor/xpz-global-instructions-mcp/` com leitura
dinâmica da fonte efetiva via `config.json` (`agentsPath`). O Cursor expõe o servidor
como `user-xpz-global-instructions` na sessão (pasta `mcps/` do projeto com
`INSTRUCTIONS.md` derivado do campo `instructions` do `initialize`).

**Artefatos canônicos no repositório de skills:**

- `scripts/cursor-global-instructions-mcp/server.py` — servidor MCP
- `scripts/Install-CursorGlobalInstructionsMcp.ps1` — instala/atualiza perfil do usuário,
  faz merge em `mcp.json` preservando outros servidores e grava `agentsPath` resolvido

**Resolução de `agentsPath` (ordem resumida; detalhe no script):**

1. Parâmetro `-AgentsPath` explícito na instalação
2. Referência `@<caminho>.md` em `~/.claude/CLAUDE.md` (quando existir e o arquivo apontado existir)
3. Entradas `instructions[]` em `opencode.json` / `opencode.jsonc` (quando existirem)
4. Se **Codex** instalado → `~/.codex/AGENTS.md` (deve existir; senão bloquear com orientação)
5. Se **Claude Code** instalado → `~/.claude/CLAUDE.md`
6. Se **OpenCode** instalado → `~/.config/opencode/AGENTS.md`
7. Se nenhuma ferramenta com instrucionais globais estiver instalada → não instalar o MCP
   até o usuário criar um arquivo fonte ou passar `-AgentsPath`

**Não fazer:**

- Prometer `~/.cursor/rules/*.mdc` ou `~/.cursor/AGENTS.md` como equivalente global ao
  Codex/Claude/OpenCode para o Agent
- Editar SQLite do Cursor para injetar regras
- Duplicar o corpo inteiro do `AGENTS.md` no repositório de skills — o MCP **lê** a fonte
  já mantida pelo usuário

**Validação pós-instalação (nova sessão do Cursor, após reload/restart):**

- Em `mcps/user-xpz-global-instructions/`, presença de `INSTRUCTIONS.md` coerente com a
  fonte efetiva auditada
- Agente cita o caminho correto da fonte (não um caminho de ferramenta não instalada)
- Comportamento observável de regra presente na fonte (ex.: timestamp no início da resposta,
  se estiver no `AGENTS.md` efetivo)
- Ferramenta `read_global_agents_instructions` e resource do arquivo fonte respondem sem erro

**Atualização:** após `git pull` que altere `server.py`, reexecutar o instalador (ou
copiar o `server.py` canônico) e recarregar MCPs; `config.json` só precisa mudar quando a
fonte efetiva do usuário mudar. O motor de auditoria `scripts/Test-XpzSkillsRegistration.ps1`
detecta o `server.py` defasado comparando o hash instalado com o canônico do repositório
(`cursorMcp.label = MCP_SERVER_STALE`), evitando depender de inspeção manual.

---

## WORKFLOW

0. **Garantir que a raiz é um repositório Git ligado ao `origin` oficial** (ver
   `## BOOTSTRAP DO REPOSITÓRIO`): executar `scripts/Initialize-XpzSkillsRepoGit.ps1`
   (`-AsJson` para agentes) e interpretar o `label`:
   - `GIT_ALREADY_LINKED`, `GIT_LINKED_CLEAN`, `ORIGIN_ADDED` → ligado; seguir
     para o passo 1
   - `GIT_LINKED_WITH_DRIFT` → ligado, mas o conteúdo do ZIP diverge do oficial;
     **relatar as divergências e não sobrescrever** — só alinhar com
     `-AlignToOfficial` após confirmação explícita do usuário
   - `GIT_INSTALLED_REOPEN_SHELL` → Git instalado agora; pedir para reabrir a
     sessão e repetir o passo 0
   - `REMOTE_MISMATCH`, `GIT_MISSING_NO_INSTALLER` (Git ausente e `winget`
     indisponível), `GIT_MISSING_NO_INSTALL` (Git ausente e instalação desabilitada
     via `-InstallGitIfMissing:$false`), `GIT_INSTALL_FAILED` → bloquear e orientar
     conforme as mensagens do script
   - Quando o usuário pedir explicitamente só o registro de skills, e a raiz já
     for um repositório Git, este passo é um no-op rápido (`GIT_ALREADY_LINKED`)
   - **Convenção de labels de simulação:** os labels de caminho `-WhatIf` (status
     `ACTION_REQUIRED`, sufixo `*_SKIPPED` — ex.: `GIT_INSTALL_SKIPPED`,
     `ORIGIN_ADD_SKIPPED`, `BOOTSTRAP_SKIPPED`, `ALIGN_SKIPPED`) seguem padrão
     uniforme (`ShouldProcess` recusou, nada foi feito) e **não são enumerados
     individualmente** acima; só ocorrem em modo simulação (`-WhatIf`).
1. Localizar a raiz do repositório de skills XPZ (pasta-pai deste `SKILL.md`)
2. Executar o **motor de auditoria** `scripts/Test-XpzSkillsRegistration.ps1`
   (`-AsJson` para agentes), que de forma determinística inventaria as subpastas
   com `SKILL.md`, detecta as ferramentas instaladas e classifica cada skill ×
   ferramenta como **OK**, **coberta por compatibilidade**, **ausente**, **órfã**
   ou **quebrada** — aplicando as regras de `## CAMINHOS DE SKILLS POR FERRAMENTA`
   e `### Classificação ao auditar` (Codex indexa `.codex` + `.agents`; OpenCode
   exige nativo; Cursor **OK só** com nativo em `~/.cursor/skills/` — vínculo só em
   `.agents`/`.claude`/`.codex` é compat e **marca `REGISTRATION_GAPS`**; Antigravity
   no Windows é auditado via `~/.gemini/config/skills.json` + ausência de `copia_opaca`/quebra
   em `.gemini/config/skills`; Grok e Copilot exigem o nativo, `.grok/skills` e `.copilot/skills`).
   O inventário de skills XPZ exclui `xpz-skills-setup` e `xpz-mcp-integrations-setup`:
   as duas são operadas somente a partir deste repositório (ver `AGENTS.md`), e seus
   efeitos valem globalmente. `xpz-mcp-integrations-setup` é a skill que gerencia o
   componente MCP externo Jev (fronteira com esta skill). Vínculo de qualquer uma das
   duas numa pasta de skills varrida pela auditoria (`.claude/skills`, `.codex/skills`, `.agents/skills`, `.cursor/skills`, `.grok/skills`, `.copilot/skills`, `.config/opencode/skills` e `.gemini/config/skills`) aparece como órfão, marca `REGISTRATION_GAPS` e deve ser removido,
   sem tocar na pasta do repositório.
   O motor trata diretórios compartilhados (`.agents/skills/`) de forma deduplicada
   via `(Resolve-Path).Path` canonizado. O motor é **somente leitura**: não cria nem remove vínculos.
   Este `SKILL.md` permanece a fonte das regras que o motor implementa. Além das skills internas, o motor
   classifica também as skills oficiais do GeneXus for Agents (payload) em seção separada
   (`externalSkills` / `externalOverall`) — ver `## SKILLS OFICIAIS DO GENEXUS FOR
   AGENTS (PAYLOAD)` e `## GENEXUS FOR AGENTS — CÓPIAS OPACAS`.
3. Ler o resultado do motor:
   - `overall` → `REGISTRATION_OK` (registro íntegro) ou `REGISTRATION_GAPS`
     (há ausências, quebradas, órfãs, **`coberta_por_compatibilidade` no Cursor**
     quando instalado sem nativo em `~/.cursor/skills/`, e/ou o MCP do Cursor
     defasado/inválido — `MCP_SERVER_STALE`/`MCP_CONFIG_INVALID`, e/ou o `reviewer-ro`
     global defasado ou não corrigível — `REVIEWER_RO_STALE`/`REVIEWER_RO_NOT_AUTOFIXABLE`).
     `MCP_NOT_INSTALLED` e `REVIEWER_RO_MISSING` **não** marcam `REGISTRATION_GAPS` (podem
     ser intencionais), mas são tratados nos passos 9 e 10 como gatilho de oferta de
     instalação
   - `antigravityManifest` também marca `REGISTRATION_GAPS` quando
     `validJson=false` (JSON inválido/JSONC), ou quando `exposedSetupSkills`,
     `invalidEntries` ou `staleEntries` tiverem itens (além do `validJson=false`).
     Com `validJson=false`, **não** oferecer o atualizador como primeiro passo —
     diagnosticar/corrigir o JSON (passo 5, «Manifesto Antigravity inválido»).
     Para os outros três campos, ver o passo 5 («Manifesto Antigravity — demais
     gaps»). Se `coverageNote=best-effort-without-inherits-resolution`, a cobertura
     é best-effort sem resolver `inherits` — não é gatilho de gap, só muda a leitura
   - Nas externas, o mesmo status de Cursor sem nativo marca `EXTERNAL_SKILLS_GAPS`
     (independente de `overall`)
   - `tools[].skills[]` traz o status por skill; `orphans[]` os vínculos que
     apontam para o repo sem skill correspondente; `cursorMcp.label` o estado do
     MCP global do Cursor (tratado no passo 9)
   - `externalOverall` → `EXTERNAL_SKILLS_OK` ou `EXTERNAL_SKILLS_GAPS` (independente
     de `overall`); `externalSkills[]` traz, por skill oficial do payload, o status por
     ferramenta, `preferredPath`/`preferredKind`/`preferredVersion`,
     `resolveAction` e `gx4aManagedPaths`; `gx4aPayloadPresent` diz se o payload existe —
     ver seções das skills externas
   - O `summary` (ok / coveredByCompat / missing / broken / orphans / cursorMcp /
     externalOverall) alimenta o relatório
4. Apresentar relatório consolidado por ferramenta, declarando explicitamente
   qual estratégia de registro está em uso (compacta por padrão; expansiva se o
   usuário tiver indicado) — ver `## ESTRATÉGIA DE REGISTRO`.
   **Prosa do recibo (alvo dos vínculos):** não colapsar internas e externas num
   único «todas as skills OK → repo».
   - Skills **XPZ internas** (`tools[].skills` / contagens de `summary` ligadas a
     `overall`): symlink/junction → **repo desta raiz**.
   - Skills **externas** (`externalSkills[]`: skills oficiais do payload): no resumo e
     no detalhe, usar o alvo do motor — `preferredKind` / `preferredPath` (payload
     Gx4A). **Nunca** escrever que essas skills apontam ao repo XPZ só porque o
     status é `OK`.
   - Frase agregada permitida: «internas OK → repo; externas OK → fonte preferida
     (ver detalhe)» (ou equivalente), com o detalhe das externas sempre citando
     `preferredKind`/`preferredVersion` quando `EXTERNAL_SKILLS_OK`.
5. Para cada gap identificado, oferecer ação de resolução:
   - **Ausente (demais ferramentas)** → criar symlink (ou junction se symlink falhar por permissão)
     no caminho da estratégia ativa
   - **Ausente / `not-read-by-antigravity` no Antigravity** (manifesto presente e
     `validJson=true`, ou ausente) → atualizar `~/.gemini/config/skills.json` via
     `scripts/Update-AntigravitySkillsManifest.ps1` (com `-WhatIf` prévio e
     confirmação explícita; opcionalmente `-RemoveStaleGeminiJunctions` para limpar
     apenas `Junction`s gerenciadas por nome e alvo com cobertura no manifesto (inventário do repo/payload) em
     `~/.gemini/config/skills/`, nunca em `~/.agents/skills/` nem junctions de terceiros).
     O atualizador **não** reescreve manifesto inválido: se `antigravityManifest.validJson=false`
     (JSON quebrado ou comentários JSONC), ver o item seguinte **antes** de chamá-lo
   - **Manifesto Antigravity inválido** (`antigravityManifest.present=true` e
     `validJson=false`, tipicamente JSONC com comentários ou JSON quebrado) →
     **não** chamar `Update-AntigravitySkillsManifest.ps1` nem
     `Invoke-GeneXusForAgentsSetupSafe.ps1` para «atualizar» o manifesto: ambos
     falham fechado sem gravar (`Save-AntigravitySkillsManifest` / `manifest-write-failed`).
     Diagnosticar com o recibo da auditoria (`validJson`, `hasComments`, `error` /
     caminho do manifesto); se existir backup `skills.json.bak-<timestamp>` íntegro,
     oferecer restaurá-lo após confirmação; caso contrário, orientar o usuário a
     corrigir ou substituir o JSON (UTF-8 sem BOM, sem comentários) e só então
     reauditar e, se ainda houver gap de cobertura, usar o atualizador
   - **Manifesto Antigravity — demais gaps** (`validJson=true`, mas o recibo marca
     gap via campos do manifesto) →
     - `exposedSetupSkills` → rodar `Update-AntigravitySkillsManifest.ps1` (grava
       `exclude` das skills de setup); `-WhatIf` e confirmação explícita
     - `invalidEntries` → **não** esperar que o atualizador «conserte»: corrigir à
       mão conforme o `reason` de cada item no recibo (ex.: tilde/env não expandido,
       caminho relativo, diretório ausente, regex inválida, shape inválido), depois
       reauditar
     - `staleEntries` → remover ou reapontar a entrada para o repo/payload atuais
       (motivo típico: `stale-source-outside-repo-or-payload`); o atualizador não
       reescreve entradas alheias só por estarem stale
   - **Coberta por compatibilidade (Cursor)** → **gap**: criar symlink/junction em
     `~/.cursor/skills/<skill>` para o mesmo alvo já usado em `.claude`/`.codex`/
     `.agents` (repo XPZ ou payload Gx4A). Não tratar como opcional “sem cobrar”
   - **Órfã** → remover vínculo do diretório
   - **Quebrada** → recriar vínculo (ou remover link quebrado em `.gemini/config/skills` e usar `skills.json`)
   - **`copia_opaca` / `fonte_desatualizada`** (`resolveAction=
     replace-with-junction-to-preferred` ou `update-antigravity-skills-manifest`) →
     para harnesses com vínculo de diretório, remover a pasta real opaca **ou** o
     junction desatualizado e criar symlink/junction → `preferredPath` (payload Gx4A);
     para o Antigravity no Windows com skill **externa** (payload), atualizar
     `~/.gemini/config/skills.json` primeiro e limpar a cópia opaca / vínculo residual
     em `.gemini/config/skills/` via `scripts/Invoke-GeneXusForAgentsSetupSafe.ps1`
     (ou `Update-AntigravitySkillsManifest.ps1` quando o gap for apenas de manifesto
     **e** `validJson=true`). Se o manifesto estiver inválido/JSONC, corrigir ou
     restaurar backup antes — os motores recusam gravar nesse estado.
     Para skill **XPZ interna** com `copia_opaca` em `.gemini/config/skills/`: com
     manifesto válido e cobertura confirmada, oferecer remover a pasta real **após
     confirmação** (não usar o SetupSafe de payload nem o Update só-junction como
     se removessem essa pasta).
   - **`gx4aPayloadPresent=false`** →
     **não** criar vínculo nem inventar origem. Orientar instalar o GeneXus for Agents
     **sem marcar harnesses**; depois, rodar esta skill de novo para ajustar os vínculos
     de todos os harnesses ao payload
6. Aguardar confirmação explícita do usuário
7. Executar as correções aprovadas
8. Confirmar resultado por ferramenta
9. **Auditoria dos instrucionais globais** (obrigatória quando os passos anteriores
   foram executados nesta mesma sessão como auditoria/setup completo — não adiar nem
   delegar a uma "próxima mensagem"):
    - Executar o **motor de instrucionais globais** `scripts/Test-XpzGlobalInstructions.ps1`
      (`-AsJson` para agentes). Ele resolve, para cada ferramenta instalada, **onde está
      o texto efetivo** (segue centralização e referências `@<caminho>` no Claude Code/OpenCode,
      `instructions[]` do OpenCode, `agentsPath` do MCP do Cursor, e precedência de fontes /
      vínculo de arquivo no Antigravity) e sinaliza a cobertura dos tópicos mínimos contra o
      contrato `scripts/xpz-global-instructions-topics.psd1`. O motor é **somente leitura**.
   - Interpretar o resultado de forma **conservadora**: por tópico, `presente` =
     coberto no texto efetivo; `nao_detectado` = **o agente deve revisar manualmente**
     (NÃO significa ausente — pode ser a mesma regra escrita de outra forma que as
     âncoras não capturaram). `sourceFound = false` indica que a fonte efetiva não foi
     encontrada para aquela ferramenta. `overall` = `GLOBAL_INSTRUCTIONS_OK` ou
     `GLOBAL_INSTRUCTIONS_REVIEW`.
   - Para cada `nao_detectado` ou `sourceFound = false`, **ler o texto efetivo** e
     confirmar manualmente antes de tratar como lacuna (o sinal do motor não substitui
     a leitura; ver tabela em `## AGENTS.MD RECOMENDADO` e o parágrafo sobre
     centralização). Só então comparar com o bloco recomendado (os dois tópicos —
     ferramentas de busca/shell e cherry-pick em worktrees) e declarar gap explícito
   - Incluir no relatório uma seção **Instrucionais globais**: por ferramenta,
     caminho auditado, **OK** ou lista do que falta; se o arquivo nominal não
     existir mas houver centralização válida documentada, declarar qual caminho
     foi usado como fonte efetiva
   - Se houver lacunas: apresentar o bloco sugerido desta skill e **ofertar aplicar**
     a correção nos caminhos globais corretos por ferramenta — **sem gravar nada até
     confirmação explícita** do usuário (mesmo espírito dos passos 6–7 para vínculos).
     Priorizar ferramentas onde o usuário tipicamente não tem arquivo próprio
     (**Cursor**, **OpenCode**); tratar **Codex** e **Claude Code** igualmente quando
     o texto efetivo não cumprir os tópicos mínimos.
     Orientação prática por destino:
     - **Cursor:** o motor de auditoria do passo 2 já classifica o estado do MCP em
       `cursorMcp.label`: `MCP_OK`, `MCP_SERVER_STALE` (o `server.py` instalado
       difere do canônico do repo — típico após `git pull`), `MCP_CONFIG_INVALID`
       (sem registro em `mcp.json` ou `agentsPath` inexistente) ou `MCP_NOT_INSTALLED`.
       Verificar também se o `config.json` aponta para a **fonte efetiva** correta
       (respeitando ferramentas instaladas — ver `## CURSOR — INSTRUCIONAIS GLOBAIS
       VIA MCP`) e se o conteúdo dessa fonte cobre os tópicos mínimos. Quando o
       `label` for `MCP_SERVER_STALE`, `MCP_CONFIG_INVALID`, faltar MCP ou a fonte
       estiver errada/ausente: **ofertar** executar
       `scripts/Install-CursorGlobalInstructionsMcp.ps1` do repositório de skills
       (com `-AgentsPath` só quando a resolução automática não for possível), após
       confirmação. Se faltar texto nos tópicos mínimos na fonte efetiva, alinhar o arquivo
       da ferramenta dona (Codex/Claude/OpenCode), não inventar cópia paralela só no Cursor.
       Validar em **nova sessão** após reload do Cursor.
     - **OpenCode:** criar ou atualizar `~/.config/opencode/AGENTS.md`; quando o
       ambiente já centralizar instruções em outro arquivo global (ex.:
       `~/.codex/AGENTS.md`, referenciado por `~/.claude/CLAUDE.md`), oferecer primeiro
       o mesmo padrão de referência curta. Só duplicar o bloco recomendado quando o
       OpenCode não carregar essa referência, quando a validação não for possível e o
       usuário preferir garantia por arquivo autocontido, ou quando o usuário pedir
       explicitamente duplicação literal.
     - **Codex / Claude Code:** alinhar `~/.codex/AGENTS.md` e/ou `~/.claude/CLAUDE.md`
       ao bloco recomendado ou à centralização já descrita nesta skill, sempre com
       confirmação antes de gravar
     - **Antigravity:** alinhar `~/.gemini/config/AGENTS.md` (ou `~/.gemini/GEMINI.md`)
       ao bloco recomendado ou, preferencialmente quando houver centralização em
       `~/.codex/AGENTS.md`, criar/restaurar um vínculo de arquivo (hardlink/symlink)
       apontando para a fonte efetiva, garantindo que o runtime carregue o conteúdo
       integral sem duplicar manutenção manual
   - Depois da confirmação: executar só o que foi aprovado, gravar os arquivos
     acordados e **revalidar por nova leitura**; no Codex, por exemplo, reler com
     `Get-Content` ou conferir com `rg`. Se o ambiente bloquear escrita (ex.:
     sandbox), declarar o bloqueio e repetir a oferta quando o usuário reexecutar
     com permissões adequadas — copiar-colar manual permanece **fallback**, não o
     fluxo principal quando o agente pode editar após autorização
10. **Agente `reviewer-ro` global do OpenCode** (só quando o OpenCode estiver instalado;
    seção própria do recibo, separada dos revisores preferidos):
    - Ler `opencodeReviewerRo` no resultado do motor do passo 2 (checagem só estática do
      bloco global, sem chamar o CLI; nunca imprime o arquivo). Reportar `label`, `source`,
      `divergences` e `autoFixable`; se `opencodeJsonPresent=true`, avisar que o motor não lê
      o `opencode.json` e que o diagnóstico abaixo é quem mostra a configuração que vale.
    - `REVIEWER_RO_NOT_APPLICABLE` → nada a fazer.
    - `REVIEWER_RO_OK` → confirmar o efeito real com o diagnóstico na **pasta neutra** (abaixo).
    - `REVIEWER_RO_MISSING` / `REVIEWER_RO_STALE` → **ofertar** reinstalar, explicando o
      efeito: o revisor opencode passa a valer em qualquer pasta, deixa de ler `*.env` e
      `*.env.*` (exceto `.env.example` exato) e deixa de usar `grep`; fora do bloco
      `agent.reviewer-ro`, o `opencode.jsonc` fica intacto. Antes de pedir confirmação,
      rodar o instalador com `-WhatIf` e mostrar a saída. Só com **confirmação explícita**
      rodar sem `-WhatIf` e informar ao usuário o caminho do backup (linha
      `OK: backup do arquivo anterior em …`).
    - `REVIEWER_RO_NOT_AUTOFIXABLE` → **não** oferecer o instalador (ele recusaria o arquivo,
      ver `editableDetail`) e **não** editar o `opencode.jsonc` à mão: reportar o motivo e
      deixar a correção para o usuário.
    - **Pasta neutra:** pasta vazia criada para isso (ex.: no `%TEMP%`), fora de repositório
      git e sem `.opencode/agent/reviewer-ro.md` nas pastas acima. Rodar
      `scripts/Test-OpenCodeReviewerRoInstalledCompatibility.ps1 -WorkingDirectory <pasta>
      -ExpectGlobal -AsJson`. `status=invalidVantage` (exit `21`) significa que a pasta não mede
      a global: escolher outra, não aceitar o resultado. Aplicar o **gate de ativação** do
      bullet do `reviewer-ro` em `## GUIDELINE` e reportar `static`, `agentList`, `allowSetOk`,
      `externalDirectoryOk` e a versão separadamente.
    - Depois de instalar, rodar o motor e o diagnóstico de novo: o motor deve dar
      `REVIEWER_RO_OK` e o instalador com `-WhatIf` deve responder «já canônico»
      (idempotência).

Exceção: se o usuário limitar explicitamente o pedido (ex.: "só inventário de
skills, sem AGENTS"), omitir os passos 9 e/ou 10 conforme o recorte e declarar esse
recorte no relatório.
