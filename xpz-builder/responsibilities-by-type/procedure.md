# Procedure — Responsibilities and Quality Checklist

Satellite of `xpz-builder/SKILL.md` for the `Procedure` object type (including simple report Procedures). **Load this file end-to-end before generating, editing, or packaging a `Procedure`**, in addition to the main `SKILL.md`.

## Responsibilities

### Block classification and edit scope

- Classify the current delta by functional block before editing: `Source`, `Rules/parm`, `Variables`, `Calls and dependencies`, `Identity and container`, and `Report layout` when applicable.

### Simple report Procedure — sanitized canonical template

- Prefer the documented sanitized canonical template first; use it as a materialization source only when the selected block in [05b-procedure-relatorio-familias-e-templates](../../05b-procedure-relatorio-familias-e-templates.md) is marked as `molde pronto`. Escalate to KB corpus only when the methodological base does not cover the case, when the initial attempt plus one short structural corrective attempt fail, or when KB-local dialect/localism appears.

### Minimum semantic pre-packaging gate

When changing a `Procedure`, run a minimum semantic pre-packaging gate on the `Procedure` itself:

- declare the primary edit block before touching the XML
- For `Source` inside `CDATA`, follow **Edição cirúrgica de XML e limitações da ferramenta Edit do harness** in the main `SKILL.md`: prefer raw/script patch over harness Edit; ABORT when the saved diff shows changes outside the declared `Source` block.
- use only the adjacent blocks required by explicit functional dependency
- name each justified block transition during review, for example `Rules/parm -> Variables` or `Source -> Calls and dependencies`
- if the current reasoning no longer needs a new block, stop expanding; do NOT reopen the whole object by reflex
- distinguish `well-formed XML` from `minimum Source sanity gate passed`
- Source indent (Procedure+Source allowlist v1): see `xpz-builder/SKILL.md` and `quality-checklist.md` — motor findings remain advisory for `probablyImportable`, but wrap/recontextualization requires `-BaselinePath` (immediately pre-wrap same object; stale `-AcervoPath` is not a wrap baseline) and process ABORT on `indent-context-depth-drift`; body +1 deepen is approved delta (never omit to minimize indent churn); Absolute stays opt-in for inherited under-depth without depth increase
- if the object depends on `Source`, do not package while the `Source` gate is still unresolved
- review structural pair balance touched by the delta, such as `Sub/EndSub`, `For each/EndFor`, `Do Case/EndCase`, and `If/EndIf`
- treat `elseif`, `iif(...)`, newly dense conditions, and calls inside conditions that diverge from the object's dominant local style as conservative warnings to rewrite when the form is not methodologically anchored
- if `parm(...)` changed, every new parm variable must exist in the variables section of the object
- if `parm(...)` changed, variable name, base type, and presence must remain coherent
- if the current `Source` delta inserts a new `Case` inside a `Do Case` that depends materially on `parm(...)`, compare the new branch against adjacent sibling `Case` branches in the same block before accepting the delta
- in that `Do Case` review, verify that relevant input parms expected by the local pattern are actually used in the new branch; if a comparably expected parm is not used, require an explicit justification before concluding the delta
- if the new `Case` diverges from the local pattern of sibling branches without explicit justification, block the delta instead of accepting a hardcoded or weakly analogous branch
- if `parm(...)` changed or a direct call is reviewed, distinguish the callee signature line from each caller call-site line
- do NOT treat the callee `parm(...)` line as evidence that a caller invokes that `Procedure`
- for report `Procedure`, classify every edited fragment as `Source`, `Rules`, or layout before accepting the change
- for report `Procedure`, keep `Output_file`, `Header`, `Footer`, `For each`, and `print printBlock...` in `Source`
- for report `Procedure`, keep `parm(...)` in `Rules`
- for report `Procedure`, keep `Bands`, `PrintBlock`, `ReportLabel`, and `ReportAttribute` in layout `Part c414ed00-8cc4-4f44-8820-4baf93547173`
- for report `Procedure`, never invent GXML-like layout, unsupported controls, or unproved shape to "complete" the object
- after one initial structural attempt plus at most one short corrective attempt for report `Procedure`, stop iterating by analogy and escalate to comparable real XML
- if the current `Source` delta introduces a new helper variable, that variable must exist in the variables section and its declared type must remain coherent with the way it is used
- if the current `Source` delta introduces a method call on a variable, accept it only when that method is compatible with the declared variable type and is anchored by the methodological base loaded for the case
- if the current `Source` delta introduces cleanup or reinitialization of a collection, SDT, or `Messages, GeneXus.Common`, accept only patterns anchored by the methodological base for that declared type
- if `For each` navigates by a name equal to a `Transaction` or an independent `Table`, confirm the `Base Table` explicitly before accepting the attributes of the block (see `02`, «Base Table e Extended Table»)
- if a counter (for example `Numeric(4.0)`) grows with the processed volume, declare the maximum volume premise and size the field with margin; `****` in the output is a defect, and the overflow behavior is not documented in `nexa`. Nota de escopo: regra de checagem de saída XPZ, não de linguagem; por isso não entra na `02`. Origem: relato de terceiro (`Relato não rastreado`, ver a calibração de caso único no `07`); a `nexa` (`common-data-types.md`) documenta o limite de dígitos de `Numeric(n.d)`, não o comportamento de estouro
- on `.NET` targets, if the current `Source` uses `.FromString(...)` whose receiver is based on an enumerated domain, apply the shared precaution in [../SKILL.md](../SKILL.md#fromstring-with-trim-method-on-enumerated-domains--net-precaution) (do not use `<field>.Trim()` inside `.FromString(...)`; follow the typing chain, including `Attribute` when `idBasedOn=Attribute:*`; `Trim(<field>)`, helper variables, and other chained methods are untested). Canonical rule and limits: `02`, section «Compatibilidade de `Source`».

### Procedure returning an SDT collection

- When a `Procedure` returns a list as `parm(out:&<Collection>)`, verify the `Rules/parm` and `Variables` blocks together: the output variable must exist, use `ATTCUSTOMTYPE=sdt:<ItemSdt>`, and carry `AttCollection=True`; the item/helper variable should use the same `ATTCUSTOMTYPE` without `AttCollection=True` unless a nested collection shape is explicitly intended.
- If the `Source` builds the collection with `For each <Transaction>` over a real Transaction/base table, describe the mechanism as `For each` navigation over that Transaction/base table. Do not describe it as "via BC" unless the Procedure declares and uses a variable with `ATTCUSTOMTYPE=bc:<Transaction>`.
- For every attribute copied from the `For each` navigation into the response SDT, confirm that the attribute exists in the target KB/corpus and that the SDT item shape matches the published API data contract.
- If collection construction instantiates BC variables inside `For each`, apply the shared PostgreSQL/.NET precaution in [../SKILL.md](../SKILL.md#bc-construction-inside-for-each--postgresqlnet-precaution), section "BC construction inside For each — PostgreSQL/.NET precaution".

### ExcelDocument with `.xlsx` template in File

When the Procedure uses a spreadsheet template, review the `Source`, the template, and the generated output as complementary parts. The items below are checks, not guarantees for all generators, versions, or applications. The template-side rules (worksheet namespace, custom `numFmt`/`xf`, mixed column, final body, molds) live in `responsibilities-by-type/file.md`; this section keeps the Procedure contract.

- Identify the roles and types of each column in group headers, details, subtotals, and totals; compare them with the formats in the column definition and in the already formatted cells. Verify examples of each type in the output, including dates, numbers, and monetary values. Map each `Cells(row, FirstColumn + N).Date|Number|Text` write to its column and band; the column/type contract and the effective style resolution are in `file.md`.
- Check the `AutoFit` configuration when the template widths matter, and test the presentation in the environment that serves the application. Check whether the formatted rows cover the expected operational volume, and also test the region near the limit; a boundary in the template alone does not prove an error in the output.
- Test adjacent cells with and without a value when text can visually overflow. A numeric zero with a format that hides it is one alternative, as is limiting or wrapping the text; choose according to the meaning of the report and verify the relevant formulas, filters, counts, and integrations, since zero and an empty cell can produce different results.
- When extracting an `.xlsx` from `File`, use the single `base64Binary` under the data Part (in the observed corpus there is exactly one; if more than one, stop and investigate; identify the `File` by `Object/@guid`/`@name`); verify that the result has content, is a readable ZIP, and opens as a spreadsheet before attributing the failure to the library. Distinguish invalid extraction, opening failure, and failure of a specific operation.
- After editing and exporting, reopen the file and check the formats actually persisted in the affected cells and columns. Compare structures and resources outside the scope in proportion to the template content; absence of an error from the tool does not prove persistence or full preservation. If the template `File` is in the batch/package, re-extract the final body from the front and from the package and compare bytes/hash before inspecting the ZIP/XML; if it is only a dependency (not in the batch/package), read it from the acervo and follow the dependency case in `file.md`.
- For OOXML widths (`<col min="..." max="...">` ranges) and the `[$R$-416]` currency hazard, and for the worksheet namespace and the custom `numFmt`/`xf` rules, see `responsibilities-by-type/file.md`.
- After changing the `File`, verify that the template is made available in the environment that serves the application and run the appropriate functional validation; import, build, and output testing are distinct evidence. Follow `xpz-msbuild-build` for the applicable generation and build phases, without assuming that importing alone updates the served file.

Localized evidence reported in 2026-11: in an output strongly associated with visual testing, date headers received a date style and numeric details remained in General format, although the corrected template had General format in B; the internal origin of the date style was not demonstrated. In the same output, a visually empty cell contained zero with a format that hid it. The result does not guarantee equivalent behavior in other environments. The mixed-column (date + number) case and the custom `numFmt` "General" case are documented in `file.md`.

### Collection operations, Sub control flow, and parameter hygiene

- **Collection sorting**: `.Sort()` on GeneXus collections supports both ascending and descending criteria (ref: skill `nexa`, `references/common-collections.md` and production usage in `FabricaBrasil18`):
  - `&Col.Sort()` or `&Col.Sort("")`: ascending order (default);
  - `&Numbers.Sort("()")`: descending order for collections of basic/scalar types;
  - `&Products.Sort("Member1, Member2")`: ascending order by multiple SDT members;
  - `&Products.Sort("Member1, (Member2)")`: mixed order on SDT collections, where parentheses `(MemberName)` specify descending sort for that specific member (e.g. `&lista.Sort("ItemId, (DataDeEntrada)")`).
  - Iterating backwards with `&i = &Col.Count`, `Do While &i >= 1 ... &i -= 1`, `.Item(&i)` (1-based index) remains a valid pattern for reverse traversal, but is not required as a workaround for sorting.
- **Collection count**: `.Count` is an unsigned property without parentheses (e.g. `&Col.Count`), not a method call.
- **Control flow in `Sub`**: calling `Return` inside a sub-routine (`Sub ... EndSub`) in a Procedure was avoided in practice as an operational precaution to ensure predictable control flow; structure sub-routines with explicit `If` blocks around the body rather than early returns. Do not use `Exit` as a substitute for exiting a sub-routine (`Exit` exits the innermost `For`/`Do While` loop, not the `Sub`).
- **Parameter hygiene**: reassigning a variable declared as `in` in `parm(in:...)` works technically, but masks the source of the input value; as a style and clarity convention, assign to and manipulate a dedicated local variable instead.
- **Clone() de BC**: when copying BC sub-levels, `Clone()` of a level is acceptable only with a count comparison per level against the source before declaring the copy complete; `Clone()` of the whole BC object is not documented in `nexa`, while `nexa` documents `Clone()` for collections and treats BC levels as collections (see `02`, «Clonagem de sub-níveis por `Clone()` de BC — cautela de cópia»).

### Type-specific gate triggers

- **BC dependency preflight gate (9-BC)**: when the candidate batch contains a `Procedure` that declares a variable with `ATTCUSTOMTYPE = bc:<X>`, run `& ..\scripts\Test-GeneXusBCDependency.ps1` before packaging. The script locates Transaction `X` in the batch or in `ObjetosDaKbEmXml`, verifies `idISBUSINESSCOMPONENT=True`, and supports `bc:Pai.Filho` sublevel references. Treat absence of confirmation as a hard blocker (fail). A `Procedure` that only navigates a Transaction/base table with `For each` does not trigger 9-BC unless it also declares a `bc:<X>` variable.
- **Procedure New Writability gate (9-PNW)**: when the candidate batch contains a `Procedure` whose `Source` has `New`, run `& ..\scripts\Test-GeneXusNewWritableTargets.ps1 -FrontFolder <pasta-da-frente> -CorpusFolder <ObjetosDaKbEmXml> -AsJson` before packaging. The façade also requires usable Python 3.x on `PATH` (the Microsoft Store `WindowsApps` stub does not count); without Python, execution stops with `PREREQUISITO AUSENTE` before operational analysis, even if the index already exists. See the shared prerequisite in `../SKILL.md`. The operational layer structurally extracts supported `New` blocks, preserves each direct assignment occurrence, and groups finite candidates by physical `Table` and compatible Transaction views. An ambiguous target needs a typed `select-new-target` decision for the complete assignment set; a selection does not waive inferential or technical causes. `-RequestPath` emits a separate human-readable request and `-DecisionPath` supplies a typed manifest for validation, with `-FrontId` binding the request. An assignment is authorized only when the exact occurrence's `effectiveCanAssignInNew=true`; when it depends on a human decision, that decision must be current and `applied`. `pass`, `alert`, `fail`, a chosen Table, or a receipt by itself is not authorization; pending, stale, malformed, out-of-scope, ineligible, or conflicting decisions, incomplete extraction/coverage, formula, descriptive, identity, and other technical causes remain blocked. The façade reports results and receipts without editing XML.
- **Sub-pattern Mirroring gate (9-PSM)**: when the candidate batch contains a `Procedure` whose `Source` delta introduces or materially expands a `Sub` block, run `& ..\scripts\Test-GeneXusProcedureSubPattern.ps1`. The script scans the procedure's pre-existing `Sub` delegation structure; if a dominant `iteration-sub → unit-sub` pattern exists and the new block is `mixed`, the script emits an `alert` finding. Treat as advisory, not as a hard packaging blocker — require user acknowledgment or restructuring.

## Quality Checklist

- [ ] When applicable, the `ExcelDocument` checks with an `.xlsx` template above were run and their limits recorded; the generated output was checked by type and presentation, or the pending validation was declared. The template-side checks (namespace, custom `numFmt`/`xf`, mixed column, final body, molds) follow `responsibilities-by-type/file.md`.
- [ ] For `Procedure`, the primary edit block was declared before editing and any block transition was justified explicitly
- [ ] When the object writes data owned by a `Transaction`, the rules and events that do not run on the chosen write path (BC or direct write) were checked and reported to the user (see `02`, "Revisao por blocos em `Transaction`")
- [ ] If `Procedure` `Source` contains `New`, 9-PNW completed on the current front with usable Python 3.x on `PATH` (the `WindowsApps` stub does not count); `PREREQUISITO AUSENTE` means the gate did not complete and packaging remains blocked; every generated assignment maps to its exact source occurrence and has `effectiveCanAssignInNew=true`, with any required decision `applied` and its current proof/dependency receipt retained. No pending, stale, malformed, out-of-scope, ineligible, or conflicting decision, incomplete extraction/coverage, or technical cause was overridden before packaging
- [ ] If `Procedure` returns an SDT collection, the `parm(out:...)`, collection variable, item/helper variable, and response SDT item shape were reviewed as one data contract; 9-BC was required only when a `bc:<Transaction>` variable exists

## Related rules in main SKILL.md WORKFLOW

The following Procedure-specific rules live inside WORKFLOW steps (Validate). They remain in the main `SKILL.md`:

- For report `Procedure`, WORKFLOW step 17 (Validate) covers: classify each edited fragment as `Source`/`Rules`/layout; verify coherence between layout `PrintBlock` names and `print printBlock...` references in `Source`; require matching `PrintBlock` with coherent `RPT_INTERNAL_NAME`; verify unique `RPT_INTERNAL_NAME` across siblings; treat total layout width as structural constant inherited from template; on import error pointing to invalid control/report block/layout, inspect layout first.

## Related references

- [05b-procedure-relatorio-familias-e-templates.md](../../05b-procedure-relatorio-familias-e-templates.md) — Procedure-report families F2/F3 (used when target is a simple report Procedure).
- [08-guia-para-agente-gpt.md](../../08-guia-para-agente-gpt.md) — resource ladder and materialization rules.
