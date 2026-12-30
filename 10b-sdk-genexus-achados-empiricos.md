# 10b - SDK GeneXus: achados empíricos e contratos verificados

## Papel do documento

Registro enxuto de descobertas obtidas por reflexão e prova controlada na SDK do GeneXus (`Artech.*`), complementando [10-base-operacional-msbuild-headless.md](10-base-operacional-msbuild-headless.md) e [10a-gx-export-task-labels.md](10a-gx-export-task-labels.md) sem inflar esses documentos.

**Regra editorial:** separar explicitamente o que foi **provado empiricamente** daquilo que foi apenas **listado na SDK (não testado)**. Este documento não é manual genérico da linguagem GeneXus nem da SDK inteira.

## Ambiente e compilação de tasks MSBuild C#

- **GeneXus medido:** GeneXus 18 (pasta de instalação padrão de DLLs `Artech.*`).
- **Compilador:** `csc.exe` 4.x com `/target:library /platform:x86` (`.NET Framework 4.x`).
- **Referências exigidas para compilar tasks derivadas de `ArtechTask` que manipulam `KBModel`/`EntityKey`:**
  - `Artech.Architecture.Common.dll`
  - `Artech.Architecture.Interfaces.dll`
  - `Artech.Common.Properties.dll`
  - `Artech.MsBuild.Common.dll`
  - `Artech.Udm.Framework.dll`
  - `Microsoft.Build.Framework.dll`
  - `Microsoft.Build.Utilities.v4.0.dll`

Sem `Artech.Architecture.Interfaces.dll` e `Artech.Common.Properties.dll`, o `csc.exe` falha com `CS0012` em `PropertiesObject`, `IDescriptive`, `IDescriptive2`, `IPropertyBag` e `IMetadataKBObject`.

## Identidade da KB e do modelo (`KB` / `KBModel`)

**Provado empiricamente (GeneXus 18, task `ListChangedObjectsTask`):**

- `this.KB.Guid` — GUID da Knowledge Base.
- `this.KB.DesignModel.KBVersion` — versão ativa (`Name`, `Guid`).
- `this.KB.DesignModel.Environment.TargetName` — nome do `Environment` ativo.
- Propriedades antigas presumidas por memória (`KB.WorkingEnvironment`, `KB.Id`, `KBEnvironment.Name`) **não existem** nessa versão da SDK e quebram na compilação.

## Seleção temporal em `IKBModelObjects`

Assinaturas descobertas por reflexão em `Artech.Architecture.Common.Objects.IKBModelObjects` (`this.KB.DesignModel.Objects`):

```csharp
IEnumerable<KBObject>  GetAll()
IEnumerable<EntityKey> GetKeys(DateTime fromTimestamp)
IEnumerable<EntityKey> GetKeys(DateTime fromTimestamp, Int32 count)
IEnumerable<EntityKey> GetKeysDescending(DateTime fromTimestamp)
IEnumerable<EntityKey> GetKeysDescending(DateTime fromTimestamp, Int32 count)
KBObject               Get(EntityKey key)
KBObject               GetVersion(EntityKey key, DateTime timestamp, Boolean evenIfDeleted)
```

### Provado empiricamente (`GetKeys(DateTime)` vs `GetAll()`)

Medição realizada em 2026-12-30 em uma KB de teste GeneXus 18 com **1.623 objetos** (probe isolado via `MSBuild.exe /nologo /nodeReuse:false`, somente leitura):

| Método | Filtro | Objetos lidos | Retornados | Tempo do scan |
| --- | --- | ---: | ---: | ---: |
| `GetAll()` (`ListChangedObjectsTask.cs`) | `>= 2026-12-29T00:00:00Z` | `1.623` | `6` | `631 ms` (baseline frio) / `337 ms` (mesmo processo) |
| `GetKeys` + `Get` | `>= 2026-12-29T00:00:00Z` | `6` | `6` | `10 ms` (`9 ms` keys + `1 ms` get) |
| `GetKeys` + `Get` (borda exata) | `>= 2026-12-29T12:24:06Z` | `4` | `4` | `2 ms` |
| `GetKeys` + `Get` (borda `-1s`) | `>= 2026-12-29T12:24:05Z` | `4` | `4` | `3 ms` |
| `GetKeys` + `Get` (borda `+1s`) | `>= 2026-12-29T12:24:07Z` | `1` | `1` | `0 ms` |
| `GetKeys` + `Get` (janela vazia) | `>= 2026-12-30T00:00:00Z` | `0` | `0` | `0 ms` |

Comportamento confirmado:

- **Paridade:** o conjunto `(Tipo, Nome, GUID, Timestamp)` retornado por `GetKeys(fromTimestamp)` + `Get(key)` foi idêntico ao de `GetAll()` filtrado pela mesma janela.
- **Inclusividade:** `GetKeys(fromTimestamp)` é **inclusivo** (`>=`) na borda exata (comprovado em `12:24:06Z` vs `12:24:07Z`).
- **`DateTimeKind`:** `Utc`, `Unspecified` e `Local` (equivalente convertido para `-03:00`) produziram o mesmo conjunto de objetos.
- **Ganho:** `33x` no mesmo processo (`337 ms` → `10 ms`) e `63x` frente ao baseline frio (`631 ms` → `10 ms`) no scan. O custo fixo do MSBuild abrir e fechar a KB permanece à parte.

### Listado na SDK — ainda não testado

- `GetKeys(DateTime fromTimestamp, Int32 count)` — paginação por quantidade.
- `GetKeysDescending(DateTime fromTimestamp)` e sobrecarga com `count` — ordem decrescente.
- `GetVersion(EntityKey key, DateTime timestamp, Boolean evenIfDeleted)` — candidato futuro para inspecionar objetos excluídos ou histórico.
- Migração de `scripts/msbuild-tasks/ListChangedObjects/ListChangedObjectsTask.cs` de `GetAll()` para `GetKeys(fromTimestamp)` quando `TimestampInicio` estiver preenchido — **implementada e medida em KB maior** (`~17,7 mil` objetos, mantendo `GetAll()` sem filtro): na re-checagem de janela com `1` objeto alterado, o scan caiu de `4.786 ms` (`17.672` objetos lidos) para `36 ms` (`1` objeto lido, `~133x` mais rápido), e a etapa inteira caiu de `~18s` para `~12s` (`11,3s` apenas para abrir e fechar a KB no MSBuild).
