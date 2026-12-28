---
name: xpz-daemon
description: Instala e gerencia um monitor persistente de XPZ que sobrevive reboots do sistema
---

# xpz-daemon

Instala um monitor de filesystem no Windows Task Scheduler que observa uma pasta 
para arquivos `.xpz` novos e dispara sincronização automaticamente. O monitor persiste 
após reboots e continua rodando enquanto o sistema estiver ligado. Cada KB pode ter 
seu próprio daemon independente.

> **Resumo rápido (invariantes e mapa):** requer permissões de administrador (Task Scheduler); validar existência da pasta antes de instalar; chamar só o wrapper oficial de sync, com `-Automatic`; nunca corromper/perder logs; nome único `XpzDaemon_<NomeDaKB>`. Seções principais: `## WORKFLOW - INSTALAR`, `## WORKFLOW - PARAR`, `## WORKFLOW - REMOVER`, `## CONSTRAINTS`, `## LIMITES`.

---

## GUIDELINE

Usuário solicita ativar ou desativar o monitoramento permanente. A skill:
- Identifica o nome da KB
- Instala a tarefa no Task Scheduler com nome único por KB
- Inicia ou para o monitoramento sob demanda
- Permite verificar status do daemon

---

## PATH RESOLUTION

- Este `SKILL.md` fica dentro de uma subpasta de skill sob a raiz do repositório.
- Toda referência `../arquivo.md` deve ser resolvida a partir da pasta deste `SKILL.md`, e não do diretório de trabalho corrente.
- Na prática, `../` aponta para a base metodológica compartilhada na pasta-pai desta skill.

---

## TRIGGERS

Use esta skill para:
- Usuário quer ativar, configurar ou gerenciar monitoramento automático de novas exportações XPZ da IDE
- Usuário quer instalar um daemon que dispara sincronização automaticamente ao detectar novos arquivos `.xpz`
- Usuário quer parar, verificar status ou remover um daemon XPZ existente

Do NOT use this skill para:
- Processar ou sincronizar um `.xpz` manualmente (use `xpz-sync`)
- Preparar ou validar a estrutura da pasta paralela da KB (use `xpz-kb-parallel-setup`)
- Gerar ou clonar objetos XPZ para importação (use `xpz-builder`)
- Analisar estrutura de XML isolado (use `xpz-reader`)

---

## RESPONSABILIDADES

- Monitorar sempre `XpzExportadosParaSincronizacao` da pasta paralela, nome fixo; sem as duas áreas de XPZ, parar e pedir a auditoria de `xpz-kb-parallel-setup`
- Identificar o nome da KB (pelo nome da pasta-pai ou perguntar ao usuário)
- Criar o script `.ps1` do watcher (ou reutilizar se já existe)
- Registrar no Task Scheduler com nome único por KB (ex: `XpzDaemon_KBExemplo`)
- Validar que não existe daemon com esse nome já instalado
- Inicia o monitoramento imediatamente após instalação
- Oferece comandos para parar/iniciar/remover o daemon
- Reporta status e logs de sincronização

---

## WORKFLOW - INSTALAR

1. Monitorar `XpzExportadosParaSincronizacao` da pasta paralela; sem as duas áreas de XPZ, parar e pedir a auditoria de `xpz-kb-parallel-setup`
2. Identificar o nome da KB (pelo nome da pasta-pai ou perguntar ao usuário)
3. Montar o nome único da tarefa: `XpzDaemon_<NomeDaKB>`
4. Validar que não existe tarefa com esse nome já instalado
   - Se existir: oferecer opção de substituir ou usar outro nome
5. Validar permissões de admin (necessário para Task Scheduler)
6. Criar/atualizar o script `.ps1` do watcher com configuração correta
7. Registrar no Task Scheduler para executar ao iniciar e manter rodando
8. Iniciar o daemon imediatamente
9. Reportar: nome da KB, local do script, tarefa agendada, status

---

## WORKFLOW - PARAR

1. Identificar qual daemon parar (por nome da KB)
2. Parar o processo do daemon (se rodando)
3. Desabilitar a tarefa no Task Scheduler
4. Reportar que está parado mas instalado (pode reativar depois)

---

## WORKFLOW - REMOVER

1. Identificar qual daemon remover (por nome da KB)
2. Parar o processo
3. Remover a tarefa do Task Scheduler completamente
4. Deletar o script `.ps1` do watcher
5. Reportar: daemon removido completamente

---

## WORKFLOW - STATUS

1. Listar todos os daemons instalados (opcional: filtrar por KB)
2. Para cada daemon:
   - Verificar se tarefa existe no Task Scheduler
   - Verificar se processo está rodando
   - Reportar: nome da KB, instalado sim/não, rodando sim/não, última sincronização

---

## CONSTRAINTS

- Requer permissões de administrador (Task Scheduler)
- NUNCA corromper ou perder logs de sincronização
- Disparar somente o wrapper local `Update-*KbFromXpz.ps1` com `-Automatic`, para `.xpz` da entrada, um por vez; o wrapper é dono de trava, identidade, arquivamento e retomada (ver `xpz-sync/SKILL.md`, **Ciclo do XPZ**)
- O término da escrita é confirmado pelo wrapper, não por espera fixa: exit `14` (`INPUT_IN_USE`) e exit `12` (`SYNC_BUSY`) permitem nova tentativa com intervalo
- Exit `10` (`AUDIT_REQUIRED`): registrar o motivo e suspender os disparos até a auditoria do setup
- Exit `13` ou `ARCHIVE_STATUS` diferente de `archived`: registrar e não repetir o mesmo conteúdo, nem após reinício; a decisão é do usuário
- Parar o monitor antes de auditar ou migrar as áreas de XPZ e religá-lo depois
- Monitor instalado para a antiga `XpzExportadosPelaIDE` precisa ser reconfigurado na migração
- Validar que a pasta existe antes de instalar
- Permitir múltiplos daemons para diferentes KBs (nomes de tarefa únicos por KB)
- Se daemon travar, Task Scheduler reinicia automaticamente
- Nomes de tarefa devem ser únicos e identificáveis: `XpzDaemon_<NomeDaKB>`

---

## LIMITES

- Roda apenas enquanto Windows estiver ligado (não liga a máquina)
- Requer permissões de admin para instalar/remover
- Logs de sincronização devem ser acessíveis para monitoramento
- Máximo recomendado: 5-10 daemons simultâneos (limite prático do sistema)
- Concorrência com a auditoria de setup: a `xpz-kb-parallel-setup` aceita, sem trava, o risco de a auditoria regravar `kb-source-metadata.md` por cima de um sync concorrente (regressão de `last_xpz_materialization_run_at`, com possível `GATE_OK` falso no gate de índice), porque sem daemon ativo o cenário exige duas sessões na mesma pasta. A trava do sync cobre sync contra sync e sync contra migração das áreas de XPZ, mas não a gravação do carimbo da auditoria; por isso o monitor fica parado durante a auditoria. Antes de pôr o daemon em uso efetivo, reabrir essa decisão.
