#!/usr/bin/env python3
"""Synthetic tests for Source lexing and occurrence-bound New analysis."""

from __future__ import annotations

import contextlib
import hashlib
import copy
import io
import json
import shutil
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

import GeneXusWritabilityOperational as operational


SCRIPT_DIR = Path(__file__).resolve().parent
ATTRIBUTE_IDS = {
    "CustomerId": "30000000-0000-4000-8000-000000000001",
    "CustomerName": "30000000-0000-4000-8000-000000000002",
    "OrderId": "30000000-0000-4000-8000-000000000003",
}
TABLE_GUID = "40000000-0000-4000-8000-000000000001"
TRANSACTION_GUID = "10000000-0000-4000-8000-000000000001"
LEVEL_GUID = "20000000-0000-4000-8000-000000000001"
PROCEDURE_GUID = "70000000-0000-4000-8000-000000000001"
TABLE_TYPE = "857ca50e-7905-0000-0007-c5d9ff2975ec"
TRANSACTION_TYPE = "1db606f2-af09-4cf9-a3b5-b481519d28f6"
PROCEDURE_TYPE = operational.PROCEDURE_TYPE_GUID


def _write_xml(path: Path, root: ET.Element) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(ET.tostring(root, encoding="utf-8", xml_declaration=True))


def _write_attribute(root: Path, name: str) -> None:
    _write_xml(root / "Attribute" / f"{name}.xml",
               ET.Element("Attribute", {"guid": ATTRIBUTE_IDS[name], "name": name}))


def _create_corpus(root: Path) -> Path:
    for folder in ("Attribute", "Table", "Transaction", "Procedure", "SubTypeGroup"):
        (root / folder).mkdir(parents=True, exist_ok=True)
    for name in ATTRIBUTE_IDS:
        _write_attribute(root, name)

    table = ET.Element("Object", {"type": TABLE_TYPE, "guid": TABLE_GUID, "name": "Customer"})
    table_part = ET.SubElement(table, "Part", {"type": "50000000-0000-4000-8000-000000000001"})
    key = ET.SubElement(table_part, "Key")
    ET.SubElement(key, "Item", {"guid": ATTRIBUTE_IDS["CustomerId"]}).text = "CustomerId"
    _write_xml(root / "Table" / "Customer.xml", table)

    transaction = ET.Element("Object", {"type": TRANSACTION_TYPE, "guid": TRANSACTION_GUID,
                                         "name": "Customer"})
    part = ET.SubElement(transaction, "Part", {"type": "20000000-0000-4000-8000-000000000099"})
    level = ET.SubElement(part, "Level", {"Name": "Customer", "Guid": LEVEL_GUID, "Type": "Customer"})
    ET.SubElement(level, "Attribute", {"Guid": ATTRIBUTE_IDS["CustomerId"], "key": "True"}).text = "CustomerId"
    ET.SubElement(level, "Attribute", {"Guid": ATTRIBUTE_IDS["CustomerName"], "key": "False"}).text = "CustomerName"
    _write_xml(root / "Transaction" / "Customer.xml", transaction)

    source = (
        "😀 // New ignored\n"
        "New\n"
        "    CustomerId = &id\n"
        "    If &id = 0\n"
        "        CustomerName = \"EndNew // /* doubled \"\" quote\"\n"
        "    EndIf\n"
        "When Duplicate\n"
        "    CustomerName = \"not an insert assignment\"\n"
        "EndNew\n"
        "&text = \"New EndNew\" // New\n"
    )
    procedure = ET.Element("Object", {"type": PROCEDURE_TYPE, "guid": PROCEDURE_GUID})
    properties = ET.SubElement(procedure, "Properties")
    prop = ET.SubElement(properties, "Property")
    ET.SubElement(prop, "Name").text = "Name"
    ET.SubElement(prop, "Value").text = "InsertCustomer"
    source_part = ET.SubElement(procedure, "Part", {"type": operational.SOURCE_PART_TYPE_GUID})
    source_node = ET.SubElement(source_part, "Source")
    source_node.text = source
    path = root / "Procedure" / "InsertCustomer.xml"
    _write_xml(path, procedure)
    return path


def _add_competing_customer_table(root: Path) -> None:
    table = ET.Element("Object", {"type": TABLE_TYPE,
                                    "guid": "40000000-0000-4000-8000-000000000002",
                                    "name": "CustomerCopy"})
    part = ET.SubElement(table, "Part", {"type": "50000000-0000-4000-8000-000000000002"})
    key = ET.SubElement(part, "Key")
    ET.SubElement(key, "Item", {"guid": ATTRIBUTE_IDS["CustomerId"]}).text = "CustomerId"
    _write_xml(root / "Table" / "CustomerCopy.xml", table)

    transaction = ET.Element("Object", {"type": TRANSACTION_TYPE,
                                          "guid": "10000000-0000-4000-8000-000000000002",
                                          "name": "CustomerCopy"})
    tx_part = ET.SubElement(transaction, "Part", {"type": "20000000-0000-4000-8000-000000000098"})
    level = ET.SubElement(tx_part, "Level", {"Name": "CustomerCopy",
                                               "Guid": "20000000-0000-4000-8000-000000000002",
                                               "Type": "CustomerCopy"})
    ET.SubElement(level, "Attribute", {"Guid": ATTRIBUTE_IDS["CustomerId"], "key": "True"}).text = "CustomerId"
    ET.SubElement(level, "Attribute", {"Guid": ATTRIBUTE_IDS["CustomerName"], "key": "False"}).text = "CustomerName"
    _write_xml(root / "Transaction" / "CustomerCopy.xml", transaction)


def _add_order_relation(root: Path) -> Path:
    table = ET.Element("Object", {"type": TABLE_TYPE,
                                    "guid": "40000000-0000-4000-8000-000000000003",
                                    "name": "Order"})
    part = ET.SubElement(table, "Part", {"type": "50000000-0000-4000-8000-000000000003"})
    key = ET.SubElement(part, "Key")
    ET.SubElement(key, "Item", {"guid": ATTRIBUTE_IDS["OrderId"]}).text = "OrderId"
    index = ET.SubElement(part, "Index", {"guid": "60000000-0000-4000-8000-000000000001",
                                           "type": "Duplicate", "role": ""})
    ET.SubElement(index, "Member", {"guid": ATTRIBUTE_IDS["CustomerId"]}).text = "CustomerId"
    _write_xml(root / "Table" / "Order.xml", table)

    transaction = ET.Element("Object", {"type": TRANSACTION_TYPE,
                                          "guid": "10000000-0000-4000-8000-000000000003",
                                          "name": "Order"})
    tx_part = ET.SubElement(transaction, "Part", {"type": "20000000-0000-4000-8000-000000000097"})
    level = ET.SubElement(tx_part, "Level", {"Name": "Order", "Guid": "20000000-0000-4000-8000-000000000003",
                                              "Type": "Order"})
    ET.SubElement(level, "Attribute", {"Guid": ATTRIBUTE_IDS["OrderId"], "key": "True"}).text = "OrderId"
    ET.SubElement(level, "Attribute", {"Guid": ATTRIBUTE_IDS["CustomerName"], "key": "False"}).text = "CustomerName"
    transaction_path = root / "Transaction" / "Order.xml"
    _write_xml(transaction_path, transaction)
    return transaction_path


def _write_named_procedure(root: Path, *, guid: str, object_name: str, variable_name: str,
                           source: str, file_stem: str) -> Path:
    # Variables (Part com Variable/Properties/Property Name) antes das propriedades do objeto,
    # na mesma ordem de documento observada nas Procedures reais.
    procedure = ET.Element("Object", {"type": PROCEDURE_TYPE, "guid": guid, "name": object_name})
    variables_part = ET.SubElement(procedure, "Part", {"type": "80000000-0000-4000-8000-000000000001"})
    variable = ET.SubElement(variables_part, "Variable", {"Name": variable_name})
    variable_props = ET.SubElement(ET.SubElement(variable, "Properties"), "Property")
    ET.SubElement(variable_props, "Name").text = "Name"
    ET.SubElement(variable_props, "Value").text = variable_name
    object_prop = ET.SubElement(ET.SubElement(procedure, "Properties"), "Property")
    ET.SubElement(object_prop, "Name").text = "Name"
    ET.SubElement(object_prop, "Value").text = object_name
    source_part = ET.SubElement(procedure, "Part", {"type": operational.SOURCE_PART_TYPE_GUID})
    ET.SubElement(source_part, "Source").text = source
    path = root / "Procedure" / f"{file_stem}.xml"
    _write_xml(path, procedure)
    return path


def _test_procedure_name_is_object_identity() -> None:
    with tempfile.TemporaryDirectory(prefix="gx-writability-procedure-name-selftest-") as temp:
        root = Path(temp)
        base_path = _create_corpus(root)  # Object sem @name; nome vem so de Properties/Property
        source = operational._procedure_source(base_path)[2]
        alpha_path = _write_named_procedure(root, guid="70000000-0000-4000-8000-000000000002",
                                            object_name="ProcAlpha", variable_name="AbrangenciaDaSelecaoDeCorte",
                                            source=source, file_stem="ProcAlpha")
        beta_path = _write_named_procedure(root, guid="70000000-0000-4000-8000-000000000003",
                                           object_name="ProcBeta", variable_name="ArquivoPdfNome",
                                           source=source, file_stem="ProcBeta")
        cases = [
            (base_path, "InsertCustomer", PROCEDURE_GUID),
            (alpha_path, "ProcAlpha", "70000000-0000-4000-8000-000000000002"),
            (beta_path, "ProcBeta", "70000000-0000-4000-8000-000000000003"),
        ]
        results = {}
        for path, expected_name, expected_guid in cases:
            element, _, _ = operational._procedure_source(path)
            _assert(operational._procedure_name(element) == expected_name,
                    f"_procedure_name must return the Object identity for {path.name}, not a Variable name")
            result = operational.analyze_procedure(path, root)
            _assert(result["procedure"]["name"] == expected_name,
                    f"procedure.name must equal Object/@name for {path.name}")
            _assert(result["procedure"]["guid"] == expected_guid,
                    f"procedure.guid must stay the Object GUID for {path.name}")
            _assert(result["procedure"]["path"] == path.relative_to(root).as_posix(),
                    f"procedure.path must stay the corpus-relative path for {path.name}")
            results[expected_name] = result
        # Mesmo Source em todas as Procedures: so o nome pode diferir; decisoes e identidades nao.
        reference = results["InsertCustomer"]
        for name in ("ProcAlpha", "ProcBeta"):
            other = results[name]
            _assert(other["sourceSha256"] == reference["sourceSha256"] and other["status"] == reference["status"]
                    and other["operationalStatus"] == reference["operationalStatus"]
                    and other["newBlocksScanned"] == reference["newBlocksScanned"],
                    f"{name} must keep the same source digest, status and block count as the reference")
            _assert([(b["candidateState"], len(b["candidates"]), [a["name"] for a in b["assignments"]])
                     for b in other["newBlocks"]]
                    == [(b["candidateState"], len(b["candidates"]), [a["name"] for a in b["assignments"]])
                        for b in reference["newBlocks"]],
                    f"{name} must keep the same block classification and assignments as the reference")
            _assert([a["assignment"]["sourceSha256"] for b in other["newBlocks"] for a in b["assignments"]]
                    == [a["assignment"]["sourceSha256"] for b in reference["newBlocks"] for a in b["assignments"]],
                    f"{name} assignment identities must keep the same source digests")


def _assert(condition: bool, message: str) -> None:
    if not condition:
        raise AssertionError(message)


def _test_unique_fk_key_confirmation() -> None:
    with tempfile.TemporaryDirectory(prefix="gx-writability-unique-fk-key-selftest-") as temp:
        root = Path(temp)
        _create_corpus(root)
        transaction_path = _add_order_relation(root)
        transaction_xml = ET.fromstring(transaction_path.read_bytes())
        level = next(node for node in transaction_xml.iter()
                     if node.tag.rsplit("}", 1)[-1].casefold() == "level")
        ET.SubElement(level, "Attribute", {"Guid": ATTRIBUTE_IDS["CustomerId"], "key": "False"}).text = "CustomerId"
        _write_xml(transaction_path, transaction_xml)

        request = operational.analyze_transaction(transaction_path, root,
                                                  front_id="unique-fk-key-front", include_request=True)
        automatic_row = next(item for item in request["levelAttributes"]
                             if item["attributeName"] == "CustomerId")
        _assert(automatic_row["classification"] == "unclassified-relation-pending"
                and automatic_row["writable"] is None
                and automatic_row["reasonCodes"] == ["inferred-fk-key"],
                "a unique inferred FK key must remain pending before human confirmation")
        decision = next(item for item in request["decisionRequest"]["manifestTemplate"]["decisions"]
                        if item["type"] == "resolve-inferred-relation"
                        and item["scope"]["targets"][0]["attribute"]["name"] == "CustomerId")
        manifest = copy.deepcopy(request["decisionRequest"]["manifestTemplate"])
        manifest["decisions"] = [copy.deepcopy(decision)]
        manifest["decisions"][0].update({
            "actor": "synthetic-reviewer", "approvedAt": "2026-10-02T17:00:00Z",
            "approvalReceipt": {"reference": "unique-fk-key-approval", "text": "Approved for synthetic test"},
            "justification": "The exact FK key relation is confirmed in this synthetic fixture.",
        })
        applied = operational.analyze_transaction(
            transaction_path, root, front_id="unique-fk-key-front",
            decision_raw=operational.canonical_bytes(manifest), include_request=True)
        result_row = next(item for item in applied["levelAttributes"]
                          if item["attributeName"] == "CustomerId")
        _assert(applied["decisionResults"][0]["status"] == "applied"
                and result_row["writable"] is None
                and result_row["contextualAnalysis"]["classification"] == "extended-fk-key"
                and result_row["contextualAnalysis"]["writable"] is True
                and result_row["effectiveWritable"] is True
                and result_row["decisionState"] == "applied",
                "a proof-backed unique FK confirmation should produce contextual extended-fk-key without mutating automatic analysis")


def _test_materialized_writability_parity() -> None:
    with tempfile.TemporaryDirectory(prefix="gx-writability-index-parity-selftest-") as temp:
        root = Path(temp)
        corpus = root / "corpus"
        corpus.mkdir()
        _create_corpus(corpus)
        index_path = root / "index.sqlite"
        build = subprocess.run(
            [sys.executable, "-B", str(SCRIPT_DIR / "Build-KbIntelligenceIndex.py"),
             "--source-root", str(corpus), "--output-path", str(index_path)],
            capture_output=True, text=True, check=False,
        )
        _assert(build.returncode == 0,
                f"synthetic index build failed: {build.stderr or build.stdout}")
        parity = subprocess.run(
            ["pwsh", "-NoProfile", "-File",
             str(SCRIPT_DIR / "Test-GeneXusKbIntelligenceWritabilityParity.ps1"),
             "-CorpusFolder", str(corpus), "-IndexPath", str(index_path), "-AsJson"],
            capture_output=True, text=True, check=False,
        )
        _assert(parity.returncode == 0,
                f"synthetic materialized parity failed: {parity.stderr or parity.stdout}")
        report = json.loads(parity.stdout)
        _assert(report.get("status") == "pass" and report.get("transactions") == 1
                and report.get("attributePairs", 0) > 0,
                "parity facade did not report the expected synthetic occurrence comparison")


def _test_new_selection_eligibility() -> None:
    views = [{"associationStatus": "resolved-level-type-and-table-key"}]
    automatic_positive = {
        "key-attribute": "key-attribute",
        "own-physical": "own-physical",
        "own-physical-indexed": "own-physical-indexed",
        "extended-fk-key": "extended-fk-key",
        "extended-subtype-key": "subtype-key",
    }
    for classification, reason_code in automatic_positive.items():
        targets = [{"occurrences": [{
            "classification": classification, "writable": True,
            "reasonCodes": [reason_code], "coverage": "complete-in-model",
        }]}]
        eligible, issues = operational._selection_eligibility(views, targets)
        _assert(eligible, f"automatic positive {classification} should permit target selection: {issues}")

    technical_target = [{"occurrences": [{
        "classification": "formula", "writable": False,
        "reasonCodes": ["formula"], "coverage": "complete-in-model",
    }]}]
    eligible, issues = operational._selection_eligibility(views, technical_target)
    _assert(not eligible and "new-target-contains-nonselectable-occurrence" in issues,
            "direct formula cause must remain a non-selectable target")


def _test_new_applies_transaction_binding_context() -> None:
    with tempfile.TemporaryDirectory(prefix="gx-writability-new-binding-selftest-") as temp:
        root = Path(temp)
        procedure_path = _create_corpus(root)
        _add_competing_customer_table(root)
        transaction_path = root / "Transaction" / "Customer.xml"
        transaction_xml = ET.fromstring(transaction_path.read_bytes())
        level = next(node for node in transaction_xml.iter()
                     if node.tag.rsplit("}", 1)[-1].casefold() == "level")
        level.attrib["Type"] = "UnresolvedType"
        _write_xml(transaction_path, transaction_xml)

        transaction = operational.analyze_transaction(
            transaction_path, root, front_id="synthetic-front", include_request=True,
        )
        binding_choices = [choice for choice in transaction["decisionRequest"]["decisionChoices"]
                           if choice.get("type") == "bind-table-group"]
        _assert(len(binding_choices) == 1,
                "unresolved Transaction association should expose one finite binding choice bundle")
        binding = next(template for template in binding_choices[0]["decisionTemplates"]
                       if template["scope"]["tableBindings"][0]["table"]["guid"] == TABLE_GUID)
        binding["actor"] = "test-user"
        binding["approvedAt"] = "2026-10-02T12:00:00Z"
        binding["approvalReceipt"] = {"reference": "fixture-bind", "text": "Table confirmada"}
        binding["justification"] = "Confirmação sintética da associação física"
        manifest = transaction["decisionRequest"]["manifestTemplate"]
        manifest["decisions"] = [binding]

        procedure = operational.analyze_procedure(procedure_path, root)
        customer_group = next(group for group in procedure["newBlocks"][0]["candidates"]
                              if group["table"]["guid"] == TABLE_GUID)
        _assert(not customer_group["selectable"],
                "an unresolved view must not be selectable before a binding decision")
        applied = operational._apply_decisions(
            operational.canonical_bytes(manifest), [procedure], root, None, None,
        )
        status = next(item for item in applied["decisionResults"]
                      if item["decisionId"] == binding["decisionId"])
        _assert(status["status"] == "applied",
                f"valid Transaction binding should apply through the New facade: {status}")
        customer_group = next(group for group in procedure["newBlocks"][0]["candidates"]
                              if group["table"]["guid"] == TABLE_GUID)
        _assert(customer_group["selectable"]
                and all(view["associationStatus"] == "resolved-level-type-and-table-key"
                        for view in customer_group["views"]),
                "New analysis must re-evaluate its view after the exact Table binding")

        stale_procedure = operational.analyze_procedure(procedure_path, root)
        stale_group_before = next(group for group in stale_procedure["newBlocks"][0]["candidates"]
                                  if group["table"]["guid"] == TABLE_GUID)
        automatic_association = stale_group_before["views"][0]["associationStatus"]
        original_apply_context = operational._apply_transaction_context_to_new_results
        mutated = False

        def mutate_proof_after_context(*args: Any, **kwargs: Any) -> Any:
            nonlocal mutated
            context_result = original_apply_context(*args, **kwargs)
            if not mutated:
                transaction_path.write_bytes(transaction_path.read_bytes() + b"\n")
                mutated = True
            return context_result

        operational._apply_transaction_context_to_new_results = mutate_proof_after_context
        stale_results = [stale_procedure]
        try:
            stale_applied = operational._apply_decisions(
                operational.canonical_bytes(manifest), stale_results, root, None, None,
            )
        finally:
            operational._apply_transaction_context_to_new_results = original_apply_context
        stale_status = next(item for item in stale_applied["decisionResults"]
                            if item["decisionId"] == binding["decisionId"])
        restored_group = next(group for group in stale_results[0]["newBlocks"][0]["candidates"]
                              if group["table"]["guid"] == TABLE_GUID)
        restored_occurrence = next(
            occurrence
            for assignment_target in restored_group["assignmentTargets"]
            for occurrence in assignment_target["occurrences"]
            if occurrence["occurrence"]["attribute"]["guid"] == ATTRIBUTE_IDS["CustomerName"]
        )
        _assert(stale_status["status"] == "stale"
                and "proof-changed-during-validation" in stale_status["reasonCodes"],
                "a Table-binding proof changed during combined New analysis must invalidate the decision")
        _assert(restored_group["views"][0]["associationStatus"] == automatic_association
                and restored_occurrence["contextualAnalysis"] is None
                and restored_occurrence["effectiveWritable"] == restored_occurrence["writable"]
                and restored_occurrence["decisionState"] == "stale",
                "invalidated Transaction context must be removed from New results before emitting effectives")


def _test_flat_front_model_overlays() -> None:
    with tempfile.TemporaryDirectory(prefix="gx-writability-flat-front-selftest-") as temp:
        root = Path(temp)
        corpus = root / "corpus"
        delta = root / "front"
        corpus_procedure = _create_corpus(corpus)
        delta.mkdir()

        transaction = ET.fromstring((corpus / "Transaction" / "Customer.xml").read_bytes())
        level = next(node for node in transaction.iter()
                     if node.tag.rsplit("}", 1)[-1].casefold() == "level")
        redundant = next(node for node in level
                         if node.tag.rsplit("}", 1)[-1].casefold() == "attribute"
                         and (node.text or "").strip() == "CustomerName")
        redundant.set("isRedundant", "True")
        flat_transaction = delta / "CustomerDelta.xml"
        _write_xml(flat_transaction, transaction)

        transaction_overlay = operational._compose_model_overlay(corpus, delta)
        transaction_origins = transaction_overlay.origins
        transaction_overlay_path = "Transaction/CustomerDelta.xml"
        _assert(transaction_origins.get(transaction_overlay_path) == "delta"
                and transaction_origins.source_paths_by_overlay_path.get(transaction_overlay_path)
                == "CustomerDelta.xml",
                "a flat Transaction delta must be indexed by type while retaining its physical front path")
        transaction_result = operational.analyze_transaction(
            transaction_overlay.physical(transaction_overlay_path), corpus, front_id="flat-transaction-front",
            delta_root=delta, overlay=transaction_overlay,
            source_roots={"corpus": corpus, "delta": delta}, display_path=flat_transaction)
        redundant_row = next(item for item in transaction_result["levelAttributes"]
                             if item["attributeName"] == "CustomerName")
        _assert(redundant_row["isRedundant"] is True and redundant_row["effectiveWritable"] is False
                and redundant_row["identity"]["transaction"]["path"] == "CustomerDelta.xml"
                and transaction_result["transactionPath"] == str(flat_transaction.resolve()),
                "9-TXW must analyze the flat front Transaction and report its real path and redundant blocker")

        proof_model = operational.automatic._load_writability_model(corpus, object_files=transaction_overlay.files)
        operational._apply_overlay_source_paths(proof_model, transaction_origins)
        proof_model.source_roots = {"corpus": corpus, "delta": delta}
        proof_level = next(item for item in proof_model.levels
                           if item.transaction.get("path") == "CustomerDelta.xml")
        proof_files = operational._transaction_proof_files(proof_model, proof_level)
        _assert(any(item["rootKind"] == "delta" and item["path"] == "CustomerDelta.xml"
                    and (delta / item["path"]).is_file() for item in proof_files),
                "9-TXW proof paths for a flat delta must resolve to the original front file")

        formula_attribute = ET.fromstring((corpus / "Attribute" / "CustomerName.xml").read_bytes())
        properties = ET.SubElement(formula_attribute, "Properties")
        formula = ET.SubElement(properties, "Property")
        ET.SubElement(formula, "Name").text = "Formula"
        ET.SubElement(formula, "Value").text = "&ComputedValue"
        _write_xml(delta / "CustomerName.xml", formula_attribute)
        flat_procedure = delta / corpus_procedure.name
        flat_procedure.write_bytes(corpus_procedure.read_bytes())

        procedure_overlay = operational._compose_model_overlay(corpus, delta)
        procedure_result = operational.analyze_procedure(
            flat_procedure, corpus, delta, overlay=procedure_overlay)
        formula_occurrences = [
            occurrence
            for block in procedure_result["newBlocks"]
            for candidate in block["candidates"]
            for target in candidate["assignmentTargets"]
            if target["assignment"].get("attribute", {}).get("guid") == ATTRIBUTE_IDS["CustomerName"]
            for occurrence in target["occurrences"]
        ]
        _assert(formula_occurrences and all(
            item["classification"] == "formula" and item["writable"] is False
            and item["effectiveCanAssignInNew"] is False
            and item["occurrence"]["attribute"]["rootKind"] == "delta"
            and item["occurrence"]["attribute"]["path"] == "CustomerName.xml"
            for item in formula_occurrences),
            "9-PNW must honor a flat formula Attribute delta and preserve its physical source identity")


def _run_cli(arguments: list[str]) -> tuple[int, dict, str]:
    """Run the operational entry point in this process, so writes can be trapped."""
    out, err = io.StringIO(), io.StringIO()
    original = sys.argv
    sys.argv = ["operational", *arguments]
    try:
        with contextlib.redirect_stdout(out), contextlib.redirect_stderr(err):
            code = operational.main()
    finally:
        sys.argv = original
    return code, json.loads(out.getvalue()) if out.getvalue() else {}, err.getvalue()


@contextlib.contextmanager
def _writes_forbidden():
    """Fail on any file copy, temporary folder or write while the analysis runs."""
    def forbidden(*_args, **_kwargs):
        raise AssertionError("the analysis must not copy or write any file; the corpus is read in place")

    targets = [(shutil, "copyfile"), (shutil, "copy"), (shutil, "copy2"), (shutil, "copytree"),
               (tempfile, "mkdtemp"), (tempfile, "TemporaryDirectory"),
               (Path, "write_bytes"), (Path, "write_text"), (Path, "mkdir")]
    originals = [(owner, name, getattr(owner, name)) for owner, name in targets]
    try:
        for owner, name, _ in originals:
            setattr(owner, name, forbidden)
        yield
    finally:
        for owner, name, value in originals:
            setattr(owner, name, value)


def _front_args(corpus: Path, delta: Path, *extra: str) -> list[str]:
    return ["--front-folder", str(delta), "--corpus-root", str(corpus), "--front-id", "f", *extra]


def _make_unresolved(path: Path) -> None:
    node = ET.fromstring(path.read_bytes())
    level = next(item for item in node.iter() if item.tag.rsplit("}", 1)[-1].casefold() == "level")
    level.attrib["Type"] = "UnresolvedType"
    _write_xml(path, node)


def _copy_to(source: Path, target: Path) -> Path:
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_bytes(source.read_bytes())
    return target


def _transaction_args(corpus: Path, delta: Path, transaction: Path, *extra: str) -> list[str]:
    return ["--transaction-path", str(transaction), "--corpus-root", str(corpus),
            "--delta-root", str(delta), "--front-id", "f", *extra]


def _approve(folder: Path, request_arguments: list[str], table_guid: str | None = TABLE_GUID,
             name: str = "decision.json") -> Path:
    """Generate a request and approve one of its templates (the binding to table_guid)."""
    request_path = folder / "request.json"
    code, _, error = _run_cli([*request_arguments, "--request-path", str(request_path)])
    _assert(code == 0, f"request generation failed: {error}")
    request = operational.loads_strict(request_path.read_bytes())
    templates = [item for choice in request["decisionChoices"] for item in choice.get("decisionTemplates", [])
                 if choice.get("type") == "bind-table-group"
                 and item["scope"]["tableBindings"][0]["table"]["guid"] == table_guid]
    manifest = request["manifestTemplate"]
    decision = (templates or manifest["decisions"])[0]
    decision.update({"actor": "synthetic-reviewer", "approvedAt": "2026-10-02T12:00:00Z",
                     "approvalReceipt": {"reference": "r", "text": "Approved for synthetic test"},
                     "justification": "Synthetic confirmation."})
    manifest["decisions"] = [decision]
    decision_path = folder / name
    decision_path.write_bytes(operational.canonical_bytes(manifest))
    return decision_path


def _attribute_roots(result: dict) -> set[str]:
    return {occurrence["occurrence"]["attribute"]["rootKind"]
            for block in result["newBlocks"] for group in block["candidates"]
            for target in group["assignmentTargets"] for occurrence in target["occurrences"]
            if occurrence["occurrence"]["attribute"]["name"] == "CustomerName"}


def _test_shared_model_without_copy() -> None:
    with tempfile.TemporaryDirectory(prefix="gx-writability-in-place-selftest-") as temp:
        root = Path(temp)
        corpus, delta = root / "corpus", root / "front"
        procedure_path = _create_corpus(corpus)
        _add_order_relation(corpus)
        _write_attribute(delta, "CustomerName")
        flat_attribute = _copy_to(delta / "Attribute" / "CustomerName.xml", delta / "CustomerName.xml")
        flat_attribute.with_name("Attribute").joinpath("CustomerName.xml").unlink()
        first = _copy_to(procedure_path, delta / "InsertCustomer.xml")
        second = _write_named_procedure(delta, guid="70000000-0000-4000-8000-000000000009",
                                        object_name="InsertOrder", variable_name="id",
                                        source="New\n    OrderId = 1\n    CustomerName = \"a\"\nEndNew\n",
                                        file_stem="InsertOrder")
        with _writes_forbidden():
            code, together, error = _run_cli(_front_args(corpus, delta))
            _assert(code == 0, f"front analysis failed without writes: {error}")
            alone = [_run_cli(["--procedure-path", str(path), "--delta-root", str(delta),
                               "--corpus-root", str(corpus), "--front-id", "f"])[1]["procedures"][0]
                     for path in (first, second)]
        by_name = {item["procedure"]["name"]: item for item in together["procedures"]}
        _assert(by_name["InsertCustomer"] == alone[0] and by_name["InsertOrder"] == alone[1],
                "a model shared by several procedures must give each one the result it gets alone")
        _assert(_attribute_roots(by_name["InsertCustomer"]) == {"delta"}
                and _attribute_roots(by_name["InsertOrder"]) == {"delta"},
                "every procedure must keep the delta origin of a flat front object")
        overlay = operational._compose_model_overlay(corpus, delta)
        _assert(all(path.is_relative_to(corpus if overlay.origins[logical] == "corpus" else delta)
                    for entries in overlay.files.values() for logical, path in entries),
                "the composed model must read each object from its own file")


def _test_front_without_new() -> None:
    with tempfile.TemporaryDirectory(prefix="gx-writability-no-new-selftest-") as temp:
        root = Path(temp)
        corpus, delta = root / "corpus", root / "front"
        _create_corpus(corpus)
        _add_competing_customer_table(corpus)
        transaction = _copy_to(corpus / "Transaction" / "Customer.xml", delta / "Transaction" / "Customer.xml")
        _make_unresolved(transaction)
        _write_named_procedure(delta, guid="70000000-0000-4000-8000-000000000008", object_name="NoNew",
                               variable_name="id", source="&id = 1\n", file_stem="NoNew")
        decision = _approve(root, _transaction_args(corpus, delta, transaction))
        (corpus / "Attribute" / "Bad.xml").write_text("<Attribute", encoding="utf-8")
        code, result, error = _run_cli(_front_args(corpus, delta))
        _assert(code == 0 and result["status"] == "pass",
                f"a front without New and without decisions must not read the corpus: {error}")
        code, _, error = _run_cli(_front_args(corpus, delta, "--decision-path", str(decision)))
        _assert(code == 2 and "invalid XML" in error,
                "with a decision manifest an invalid corpus XML must still abort")
        (delta / "Attribute").mkdir()
        (delta / "Attribute" / "Bad.xml").write_text("<Attribute", encoding="utf-8")
        code, _, error = _run_cli(_front_args(corpus, delta))
        _assert(code == 2, "the front is validated even without any New block")


def _test_front_transaction_decisions() -> None:
    with tempfile.TemporaryDirectory(prefix="gx-writability-front-decision-selftest-") as temp:
        root = Path(temp)
        corpus, delta = root / "corpus", root / "front"
        procedure_path = _create_corpus(corpus)
        _add_competing_customer_table(corpus)
        _make_unresolved(corpus / "Transaction" / "Customer.xml")
        _copy_to(procedure_path, delta / "Procedure" / "InsertCustomer.xml")
        decision = _approve(root, _transaction_args(corpus, delta, corpus / "Transaction" / "Customer.xml"))
        _copy_to(corpus / "Transaction" / "Customer.xml", delta / "Transaction" / "Customer.xml")
        code, result, error = _run_cli(_front_args(corpus, delta, "--decision-path", str(decision)))
        _assert(code == 0 and result["decisionResults"][0]["status"] == "out-of-scope",
                f"a decision approved before the Transaction entered the front stays out of scope: {error}")

    # One file name sorts after the corpus proofs and the other before them; both must apply.
    for stem in ("trnCustomer", "Customer Delta"):
        with tempfile.TemporaryDirectory(prefix="gx-writability-flat-decision-selftest-") as temp:
            root = Path(temp)
            corpus, delta = root / "corpus", root / "front"
            procedure_path = _create_corpus(corpus)
            _add_competing_customer_table(corpus)
            transaction = _copy_to(corpus / "Transaction" / "Customer.xml", delta / f"{stem}.xml")
            _make_unresolved(transaction)
            _copy_to(procedure_path, delta / "Procedure" / "InsertCustomer.xml")
            decision = _approve(root, _transaction_args(corpus, delta, transaction))
            with _writes_forbidden():
                code, result, error = _run_cli(_front_args(corpus, delta, "--decision-path", str(decision)))
            _assert(code == 0 and result["decisionManifestError"] is None
                    and result["decisionResults"][0]["status"] == "applied",
                    f"a flat front Transaction decision must apply: {error} {result.get('decisionManifestError')}")


def _test_invalidated_front_decision_replay() -> None:
    with tempfile.TemporaryDirectory(prefix="gx-writability-front-replay-selftest-") as temp:
        root = Path(temp)
        corpus, delta = root / "corpus", root / "front"
        procedure_path = _create_corpus(corpus)
        _add_competing_customer_table(corpus)
        transactions = []
        for name in ("Customer", "CustomerCopy"):
            target = _copy_to(corpus / "Transaction" / f"{name}.xml", delta / "Transaction" / f"{name}.xml")
            _make_unresolved(target)
            transactions.append(target)
        _copy_to(procedure_path, delta / "Procedure" / "InsertCustomer.xml")
        first = _approve(root, _transaction_args(corpus, delta, transactions[0]), name="first.json")
        second = _approve(root, _transaction_args(corpus, delta, transactions[1]),
                          "40000000-0000-4000-8000-000000000002", name="second.json")
        manifest = operational.loads_strict(first.read_bytes())
        other = operational.loads_strict(second.read_bytes())["decisions"][0]
        other["decisionId"] += "-copy"
        manifest["decisions"].append(other)
        combined = root / "combined.json"
        combined.write_bytes(operational.canonical_bytes(manifest))

        original = operational._apply_transaction_context_to_new_results
        calls = 0

        def mutate_proof_after_context(*args, **kwargs):
            nonlocal calls
            outcome = original(*args, **kwargs)
            calls += 1
            if calls == 1:
                transactions[1].write_bytes(transactions[1].read_bytes() + b"\n")
            return outcome

        operational._apply_transaction_context_to_new_results = mutate_proof_after_context
        try:
            code, result, error = _run_cli(_front_args(corpus, delta, "--decision-path", str(combined)))
        finally:
            operational._apply_transaction_context_to_new_results = original
        statuses = sorted(item["status"] for item in result.get("decisionResults", []))
        _assert(code == 0 and calls == 2 and statuses == ["applied", "stale"]
                and result["decisionManifestError"] is None,
                f"the surviving decision must be replayed with the same front model: {calls} {statuses} {error} {result.get('decisionManifestError')}")


def _test_stable_decision_digest_with_model_error() -> None:
    with tempfile.TemporaryDirectory(prefix="gx-writability-stable-digest-selftest-") as temp:
        root = Path(temp)
        corpus, delta = root / "corpus", root / "front"
        _create_corpus(corpus)
        (corpus / "Attribute" / "Wrong.xml").write_text("<Other/>", encoding="utf-8")
        transaction = _copy_to(corpus / "Transaction" / "Customer.xml", delta / "Transaction" / "Customer.xml")
        _make_unresolved(transaction)
        decision = _approve(root, _transaction_args(corpus, delta, transaction))
        code, result, error = _run_cli(
            _transaction_args(corpus, delta, transaction, "--decision-path", str(decision)))
        _assert(code == 0 and result["decisionResults"][0]["status"] == "applied",
                f"an inventory error must not make the decision digest change between runs: {error} "
                f"{result.get('decisionResults')}")


def _attribute(path: Path, name: str, guid: str) -> Path:
    _write_xml(path, ET.Element("Attribute", {"guid": guid, "name": name}))
    return path


def _attribute_entries(overlay) -> dict[str, str]:
    return {logical: overlay.origins[logical] for logical, _path in overlay.files["Attribute"]}


def _test_front_replacements_use_the_original_corpus() -> None:
    new_guid = "30000000-0000-4000-8000-0000000000aa"
    for renamed in ("Arenamed.xml", "Zrenamed.xml"):
        with tempfile.TemporaryDirectory(prefix="gx-writability-rename-selftest-") as temp:
            root = Path(temp)
            corpus, delta = root / "corpus", root / "front"
            _create_corpus(corpus)
            _attribute(delta / "Attribute" / "CustomerName.xml", "CustomerExtra", new_guid)
            _copy_to(corpus / "Attribute" / "CustomerName.xml", delta / "Attribute" / renamed)
            entries = _attribute_entries(operational._compose_model_overlay(corpus, delta))
            _assert(entries.get("Attribute/CustomerName.xml") == "delta" and entries.get(f"Attribute/{renamed}") == "delta",
                    f"a new object must survive the rename of the one that held its path ({renamed}): {entries}")

    with tempfile.TemporaryDirectory(prefix="gx-writability-swap-selftest-") as temp:
        root = Path(temp)
        corpus, delta = root / "corpus", root / "front"
        _create_corpus(corpus)
        _copy_to(corpus / "Attribute" / "CustomerName.xml", delta / "Attribute" / "CustomerId.xml")
        _copy_to(corpus / "Attribute" / "CustomerId.xml", delta / "Attribute" / "CustomerName.xml")
        entries = _attribute_entries(operational._compose_model_overlay(corpus, delta))
        _assert(len(entries) == 3 and entries["Attribute/CustomerId.xml"] == "delta"
                and entries["Attribute/CustomerName.xml"] == "delta",
                f"two objects may swap file names: {entries}")

    for build, expected in (
            (lambda corpus, delta: _copy_to(corpus / "Attribute" / "CustomerName.xml",
                                            delta / "Attribute" / "CustomerId.xml"), "collides"),
            (lambda corpus, delta: (_copy_to(corpus / "Attribute" / "CustomerName.xml",
                                             corpus / "Attribute" / "Copy.xml"),
                                    _copy_to(corpus / "Attribute" / "CustomerName.xml",
                                             delta / "Attribute" / "CustomerName.xml")), "duplicate base GUID")):
        with tempfile.TemporaryDirectory(prefix="gx-writability-conflict-selftest-") as temp:
            root = Path(temp)
            corpus, delta = root / "corpus", root / "front"
            _create_corpus(corpus)
            build(corpus, delta)
            try:
                operational._compose_model_overlay(corpus, delta)
            except operational.OperationalError as exc:
                _assert(expected in str(exc), f"unexpected overlay error: {exc}")
            else:
                raise AssertionError(f"the overlay must still reject: {expected}")

    with tempfile.TemporaryDirectory(prefix="gx-writability-same-path-selftest-") as temp:
        root = Path(temp)
        corpus, delta = root / "corpus", root / "front"
        _create_corpus(corpus)
        _attribute(delta / "Extra.xml", "Extra", new_guid)
        _attribute(delta / "Attribute" / "extra.xml", "Other", "30000000-0000-4000-8000-0000000000ab")
        _write_named_procedure(delta, guid="70000000-0000-4000-8000-000000000008", object_name="NoNew",
                               variable_name="id", source="&id = 1\n", file_stem="NoNew")
        code, _, error = _run_cli(_front_args(corpus, delta))
        _assert(code == 2 and "two files for the same object path" in error,
                f"two front files at one path must block even without New: {code} {error}")


def _test_transaction_proof_order_with_front_model() -> None:
    with tempfile.TemporaryDirectory(prefix="gx-writability-proof-order-selftest-") as temp:
        root = Path(temp)
        corpus, delta = root / "corpus", root / "front"
        _create_corpus(corpus)
        _make_unresolved(corpus / "Transaction" / "Customer.xml")
        _copy_to(corpus / "Attribute" / "CustomerName.xml", delta / "Attribute" / "CustomerName.xml")
        arguments = _transaction_args(corpus, delta, corpus / "Transaction" / "Customer.xml")
        decision = _approve(root, arguments)
        code, result, error = _run_cli([*arguments, "--decision-path", str(decision)])
        _assert(code == 0 and result["decisionResults"][0]["status"] == "applied",
                f"a generated decision must be accepted when the front holds a model file: {error} {result}")


def _upper_guid_attribute(path: Path) -> None:
    node = ET.fromstring(path.read_bytes())
    node.set("GUID", node.attrib.pop("guid"))
    _write_xml(path, node)


def _test_input_transaction_resolution() -> None:
    def transaction(path: Path, name: str, guid: str | None) -> Path:
        node = ET.fromstring(template)
        node.set("name", name)
        if guid is None:
            node.attrib.pop("guid")
        else:
            node.set("guid", guid)
        _write_xml(path, node)
        return path

    other_guid = "10000000-0000-4000-8000-0000000000cc"
    with tempfile.TemporaryDirectory(prefix="gx-writability-input-selftest-") as temp:
        root = Path(temp).resolve()
        corpus, delta = root / "corpus", root / "front"
        _create_corpus(corpus)
        original = corpus / "Transaction" / "Customer.xml"
        template = original.read_bytes()

        def resolve(entry: Path) -> tuple[str, Path]:
            overlay = operational._compose_model_overlay(corpus, delta)
            logical = operational._overlay_transaction(overlay, entry.resolve(), delta, corpus)
            return logical, overlay.physical(logical)

        delta.mkdir()
        _assert(resolve(original)[1] == original, "an untouched corpus Transaction is itself")

        # A new object takes the path and the original one is renamed.
        new_at_old = transaction(delta / "Transaction" / "Customer.xml", "New", other_guid)
        renamed = transaction(delta / "Transaction" / "Renamed.xml", "Customer", TRANSACTION_GUID)
        _assert(resolve(original)[1] == renamed, "the input object must be followed by GUID, not by path")
        _assert(resolve(new_at_old)[1] == new_at_old, "a front file is itself")
        _upper_guid_attribute(renamed)
        _assert(resolve(original)[1] == renamed, "the lookup reads the GUID as the composition does")

        # Replacement by path with another GUID.
        renamed.unlink()
        _assert(resolve(original)[1] == new_at_old, "a replacement by path is found when the GUID is gone")

        # Outside both roots: by GUID, and never by an absent GUID.
        new_at_old.unlink()
        outside = transaction(root / "outside" / "Elsewhere.xml", "Customer", TRANSACTION_GUID)
        _assert(resolve(outside)[1] == original, "an external copy is found by GUID")
        _upper_guid_attribute(outside)
        _assert(resolve(outside)[1] == original, "the input GUID is read in any letter case")
        transaction(corpus / "Transaction" / "NoGuid.xml", "NoGuid", None)
        without_guid = transaction(root / "outside" / "Anonymous.xml", "Anonymous", None)
        for entry, label in ((without_guid, "an external file without GUID"),
                             (outside, "a GUID shared by two composed Transactions")):
            if entry == outside:
                transaction(corpus / "Transaction" / "Twin.xml", "Twin", TRANSACTION_GUID)
            try:
                resolve(entry)
            except operational.OperationalError as exc:
                _assert("resolved uniquely" in str(exc), f"unexpected resolution error: {exc}")
            else:
                raise AssertionError(f"{label} must not be resolved")


def _test_missing_type_folder_and_front_duplicate_guid() -> None:
    # Kept as it was before the corpus stopped being copied; the difference is recorded in 999.
    with tempfile.TemporaryDirectory(prefix="gx-writability-missing-folder-selftest-") as temp:
        root = Path(temp)
        corpus, delta = root / "corpus", root / "front"
        procedure_path = _create_corpus(corpus)
        (corpus / "SubTypeGroup").rmdir()
        flag = "inventory-folder-missing:SubTypeGroup"
        code, result, error = _run_cli(["--procedure-path", str(procedure_path),
                                        "--corpus-root", str(corpus), "--front-id", "f"])
        _assert(code == 0 and result["status"] == "fail" and flag in json.dumps(result),
                f"without a front a missing type folder is reported: {error} {result.get('status')}")
        _copy_to(procedure_path, delta / "Procedure" / "InsertCustomer.xml")
        code, result, error = _run_cli(_front_args(corpus, delta))
        _assert(code == 0 and result["status"] == "pass" and flag not in json.dumps(result),
                f"with a front a missing type folder is not reported: {error} {result.get('status')}")

    with tempfile.TemporaryDirectory(prefix="gx-writability-front-guid-selftest-") as temp:
        root = Path(temp)
        corpus, delta = root / "corpus", root / "front"
        procedure_path = _create_corpus(corpus)
        _copy_to(procedure_path, delta / "Procedure" / "InsertCustomer.xml")
        for name in ("One.xml", "Two.xml"):
            _copy_to(corpus / "Attribute" / "CustomerName.xml", delta / "Attribute" / name)
        code, _, error = _run_cli(_front_args(corpus, delta))
        _assert(code == 2 and "delta model repeats object GUID" in error,
                f"two front files with one GUID must block: {code} {error}")


def _test_corpus_case_twins_block() -> None:
    with tempfile.TemporaryDirectory(prefix="gx-writability-case-twin-selftest-") as temp:
        root = Path(temp)
        corpus, delta = root / "corpus", root / "front"
        procedure_path = _create_corpus(corpus)
        _copy_to(procedure_path, delta / "Procedure" / "InsertCustomer.xml")
        attributes = corpus / "Attribute"
        twin = attributes / "customername.xml"
        if not twin.exists():  # only a case-sensitive file system needs the second file on disk
            twin.write_bytes((attributes / "CustomerName.xml").read_bytes())
        # The usual Windows folder cannot hold both names, so the listing reports them.
        listing = Path.rglob

        def with_twin(self, pattern):
            found = {str(item): item for item in listing(self, pattern)}
            if (self.parent.name, self.name) == ("corpus", "Attribute"):
                found[str(self / twin.name)] = self / twin.name
            return iter(found.values())

        Path.rglob = with_twin
        try:
            code, _, error = _run_cli(_front_args(corpus, delta))
        finally:
            Path.rglob = listing
        _assert(code == 2 and "two files for the same object path" in error
                and "CustomerName.xml" in error and "customername.xml" in error,
                f"corpus files differing only by case must block: {code} {error}")


def main() -> int:
    _test_corpus_case_twins_block()
    _test_missing_type_folder_and_front_duplicate_guid()
    _test_front_replacements_use_the_original_corpus()
    _test_transaction_proof_order_with_front_model()
    _test_input_transaction_resolution()
    _test_shared_model_without_copy()
    _test_front_without_new()
    _test_front_transaction_decisions()
    _test_invalidated_front_decision_replay()
    _test_stable_decision_digest_with_model_error()
    _test_unique_fk_key_confirmation()
    _test_materialized_writability_parity()
    _test_new_selection_eligibility()
    _test_new_applies_transaction_binding_context()
    _test_flat_front_model_overlays()
    _test_procedure_name_is_object_identity()
    cycle_fixture = [
        {"decisionId": "cycle-a", "dependsOnDecisionIds": ["cycle-b"]},
        {"decisionId": "cycle-b", "dependsOnDecisionIds": ["cycle-a"]},
        {"decisionId": "dependent", "dependsOnDecisionIds": ["cycle-a"]},
        {"decisionId": "independent", "dependsOnDecisionIds": []},
    ]
    ordered, cycle_ids = operational._topological_decisions(cycle_fixture)
    _assert(cycle_ids == {"cycle-a", "cycle-b"},
            "only decisions inside a dependency cycle should be classified as cyclic")
    ordered_ids = [item["decisionId"] for item in ordered]
    _assert(ordered_ids.index("cycle-a") < ordered_ids.index("dependent"),
            "cycle members should be processed before their dependent decisions")
    dependency_fixture = [
        {"decisionId": "root", "dependsOnDecisionIds": []},
        {"decisionId": "middle", "dependsOnDecisionIds": ["root"]},
    ]
    closure = operational._decision_dependency_closure(
        {"dependsOnDecisionIds": ["middle"]}, {"root": "digest-root", "middle": "digest-middle"},
        {item["decisionId"]: item for item in dependency_fixture})
    _assert(closure == [("middle", "digest-middle"), ("root", "digest-root")],
            "decision inventory digests should include the exact transitive predecessor closure")

    with tempfile.TemporaryDirectory(prefix="gx-writability-invalid-cli-selftest-") as temp:
        missing = Path(temp) / "missing"
        command = [sys.executable, "-B", str(Path(operational.__file__).resolve()),
                   "--corpus-root", str(missing), "--procedure-path", str(missing)]
        failure = subprocess.run(command, capture_output=True, text=True, check=False)
        _assert(failure.returncode != 0 and not failure.stdout,
                "operational execution errors must use a nonzero exit and keep diagnostics on stderr")

    source = '"New // /* doubled "" quote EndNew"\n/* New\nEndNew */\nNew\nA = 1\nEndNew\n'
    blocks = operational.extract_new_blocks(source)
    _assert(len(blocks) == 1 and len(blocks[0].assignments) == 1,
            "strings and both comment forms must not create phantom blocks")

    source_with_emoji = "😀\nNew\nA = 1\nEndNew\n"
    block = operational.extract_new_blocks(source_with_emoji)[0]
    _assert(block.start == source_with_emoji.index("New"), "offsets must count Unicode code points")
    _assert(block.assignments[0].start == source_with_emoji.index("A ="),
            "assignment offsets must use the same code-point coordinate system")

    try:
        operational.extract_new_blocks("New\nA = 1\n")
    except operational.OperationalError as exc:
        _assert("unmatched New" in str(exc), "unmatched New must be an explicit extraction error")
    else:
        raise AssertionError("unmatched New must not become new-no-blocks")

    try:
        operational.extract_new_blocks("New\n/* unfinished")
    except operational.OperationalError as exc:
        _assert("unterminated block comment" in str(exc), "bad delimiters must fail closed")
    else:
        raise AssertionError("unterminated block comment must fail closed")

    gx_source = r'''New
A = "\"
B = '\'
C = "\" + "x"
D = "\\"
EndNew
'''
    gx_blocks = operational.extract_new_blocks(gx_source)
    _assert(len(gx_blocks) == 1 and [item.name for item in gx_blocks[0].assignments] == ["A", "B", "C", "D"],
            "GeneXus code must read a backslash before a quote as an ordinary character and close the literal")

    concat_blocks = operational.extract_new_blocks(r'''New
TesteDesc = "a\" + "b"
EndNew
''')
    _assert(len(concat_blocks) == 1 and [item.name for item in concat_blocks[0].assignments] == ["TesteDesc"],
            "a backslash-quote inside New must not hide the block")

    _assert(len(operational.extract_new_blocks(r'''// A = "\"
New
B = 1
EndNew
''')) == 1, "a backslash-quote inside a double-slash comment must stay ignored")

    try:
        operational.extract_new_blocks(r'''csharp string s = "a\"b";
New
B = 1
EndNew
''')
    except operational.OperationalError as exc:
        _assert("native block line" in str(exc),
                "a native-line backslash-quote must fail closed with an explicit reason")
    else:
        raise AssertionError("a native-line backslash-quote must not be silently analyzed")

    _assert(len(operational.extract_new_blocks(r'''csharp string s = "ab";
New
B = 1
EndNew
''')) == 1, "native-line literals without a backslash-quote must keep extracting blocks")

    try:
        operational.extract_new_blocks('New\nA = "abc\n')
    except operational.OperationalError as exc:
        _assert("unterminated string" in str(exc), "unterminated literals must keep failing closed")
    else:
        raise AssertionError("an unterminated literal must fail closed")

    doubled = [token for token in operational.lex_source('A = "a""b"\n') if token.kind == "string"]
    _assert(len(doubled) == 2, "a doubled quote must not embed a quote, matching GeneXus validation")

    with tempfile.TemporaryDirectory(prefix="gx-writability-transaction-context-selftest-") as temp:
        root = Path(temp)
        _create_corpus(root)
        transaction_path = root / "Transaction" / "Customer.xml"
        transaction_xml = ET.fromstring(transaction_path.read_bytes())
        level = next(node for node in transaction_xml.iter()
                     if node.tag.rsplit("}", 1)[-1].casefold() == "level")
        level.attrib["Type"] = "UnresolvedType"
        _write_xml(transaction_path, transaction_xml)
        model, contextual_model, automatic_rows, contextual_levels = operational._transaction_snapshot(
            transaction_path, root)
        automatic_descriptive = next(row for row in automatic_rows if row.attribute_name == "CustomerName")
        context_level = next(item for item in contextual_levels if item.guid == LEVEL_GUID)
        table = next(item for item in contextual_model.tables if item.guid == TABLE_GUID)
        binding = {
            "transaction": operational._transaction_identity(context_level.transaction),
            "partType": context_level.part_type,
            "level": operational._level_identity(context_level),
            "table": operational._object_ref("corpus", table.path, "Table", table.guid, table.name),
            "views": [operational._view_identity(context_level)],
        }
        _assert(automatic_descriptive.classification == "unclassified-relation-pending"
                and automatic_descriptive.writable is None,
                "an unresolved Level/Table association should remain pending in automatic analysis")
        operational._apply_table_binding_context(contextual_model, contextual_levels, binding)
        contextual_rows = operational._classify_transaction_context(contextual_model, contextual_levels)
        contextual_descriptive = next(row for row in contextual_rows if row.attribute_name == "CustomerName")
        _assert(contextual_descriptive.classification == "own-physical"
                and contextual_descriptive.writable is True,
                "a validated contextual binding should reanalyze against the selected physical Table")
        _assert(automatic_descriptive.writable is None,
                "contextual binding must not mutate or upgrade the original automatic result")
        transaction_request = operational.analyze_transaction(
            transaction_path, root, front_id="synthetic-front", include_request=True)
        _assert(transaction_request["status"] == "pass"
                and transaction_request["operationalStatus"] == "attention"
                and len(transaction_request["decisionRequest"]["requests"]) == 1,
                "Transaction route should preserve diagnostic pass and expose an eligible binding request")
        manifest = copy.deepcopy(transaction_request["decisionRequest"]["manifestTemplate"])
        manifest["decisions"][0].update({
            "actor": "synthetic-reviewer", "approvedAt": "2026-10-02T15:40:00Z",
            "approvalReceipt": {"reference": "test-approval-1", "text": "Approved for synthetic test"},
            "justification": "The Table primary key matches the Level key.",
        })
        transaction_applied = operational.analyze_transaction(
            transaction_path, root, front_id="synthetic-front",
            decision_raw=operational.canonical_bytes(manifest), include_request=True)
        _assert(transaction_applied["decisionResults"][0]["status"] == "applied",
                "a current, proof-backed bind-table-group decision should apply")
        applied_row = next(item for item in transaction_applied["levelAttributes"]
                           if item["attributeName"] == "CustomerName")
        _assert(applied_row["writable"] is None and applied_row["effectiveWritable"] is True
                and applied_row["decisionState"] == "applied"
                and applied_row["contextualAnalysis"]["classification"] == "own-physical",
                "Transaction façade data should preserve automatic and contextual writability separately")
        _assert(transaction_applied["coverage"] == "partial"
                and operational.automatic._coverage_from_rows(automatic_rows) == "partial",
                "an applied contextual decision must not promote the automatic coverage")
        pwsh = shutil.which("pwsh")
        _assert(pwsh is not None, "PowerShell 7 is required for the Transaction façade integration check")
        facade_path = Path(operational.__file__).with_name("Test-GeneXusTransactionWritability.ps1")
        request_path = root / "transaction-request.json"
        facade_request = subprocess.run(
            [pwsh, "-NoProfile", "-File", str(facade_path), "-TransactionPath", str(transaction_path),
             "-CorpusFolder", str(root), "-FrontId", "synthetic-front", "-RequestPath", str(request_path),
             "-AsJson"], capture_output=True, text=True, check=False)
        _assert(facade_request.returncode == 0,
                f"Transaction PowerShell request route failed: {facade_request.stderr}")
        facade_request_payload = json.loads(facade_request.stdout)
        _assert(request_path.is_file() and facade_request_payload["operationalStatus"] == "attention",
                "Transaction PowerShell façade should publish the request and preserve diagnostic pass")
        decision_path = root / "transaction-decision.json"
        decision_path.write_bytes(operational.canonical_bytes(manifest))
        facade_applied = subprocess.run(
            [pwsh, "-NoProfile", "-File", str(facade_path), "-TransactionPath", str(transaction_path),
             "-CorpusFolder", str(root), "-FrontId", "synthetic-front", "-DecisionPath", str(decision_path),
             "-AsJson"], capture_output=True, text=True, check=False)
        _assert(facade_applied.returncode == 0,
                f"Transaction PowerShell decision route failed: {facade_applied.stderr}")
        facade_applied_payload = json.loads(facade_applied.stdout)
        facade_applied_row = next(item for item in facade_applied_payload["levelAttributes"]
                                  if item["attributeName"] == "CustomerName")
        _assert(facade_applied_payload["status"] == "pass"
                and facade_applied_payload["decisionResults"][0]["status"] == "applied"
                and facade_applied_row["effectiveWritable"] is True,
                "Transaction PowerShell façade should expose applied receipt-backed contextual analysis")

    with tempfile.TemporaryDirectory(prefix="gx-writability-relation-context-selftest-") as temp:
        root = Path(temp)
        _create_corpus(root)
        order_path = _add_order_relation(root)
        relation_request = operational.analyze_transaction(order_path, root, front_id="relation-front",
                                                           include_request=True)
        target_row = next(item for item in relation_request["levelAttributes"]
                          if item["attributeName"] == "CustomerName")
        _assert(target_row["classification"] == "extended-fk-descriptive"
                and target_row["writable"] is False,
                "an indexed relation to a descriptive Attribute should remain automatically non-writable")
        relation_choices = [item for item in relation_request["decisionRequest"]["requests"]
                            if item["type"] == "reject-inferred-relation"]
        _assert(len(relation_choices) == 1,
                "an exact inferred relation should expose one reject-inferred-relation request")
        relation_manifest = copy.deepcopy(relation_request["decisionRequest"]["manifestTemplate"])
        relation_manifest["decisions"][0].update({
            "actor": "synthetic-reviewer", "approvedAt": "2026-10-02T15:40:00Z",
            "approvalReceipt": {"reference": "relation-approval-1", "text": "Approved for synthetic test"},
            "justification": "The index is not a foreign-key relation in this fixture.",
        })
        relation_applied = operational.analyze_transaction(
            order_path, root, front_id="relation-front",
            decision_raw=operational.canonical_bytes(relation_manifest), include_request=True)
        relation_result = relation_applied["decisionResults"][0]
        relation_row = next(item for item in relation_applied["levelAttributes"]
                            if item["attributeName"] == "CustomerName")
        _assert(relation_result["status"] == "applied"
                and relation_row["writable"] is False
                and relation_row["effectiveWritable"] is True
                and relation_row["contextualAnalysis"]["classification"] == "own-physical",
                f"rejecting one inferred edge should reanalyze context while preserving automatic false: "
                f"decision={relation_result}, row={relation_row}")

    with tempfile.TemporaryDirectory(prefix="gx-writability-relation-resolution-selftest-") as temp:
        root = Path(temp)
        _create_corpus(root)
        _add_competing_customer_table(root)
        order_path = _add_order_relation(root)
        relation_request = operational.analyze_transaction(order_path, root, front_id="resolve-front",
                                                           include_request=True)
        target_row = next(item for item in relation_request["levelAttributes"]
                          if item["attributeName"] == "CustomerName")
        choices = [item for item in relation_request["decisionRequest"]["decisionChoices"]
                   if item["type"] == "resolve-inferred-relation"]
        _assert(target_row["coverage"] == "partial" and len(choices) == 1
                and len(choices[0]["decisionTemplates"]) == 2,
                "an ambiguous inferred relation should expose a finite choice per compatible target Table")
        chosen_template = copy.deepcopy(choices[0]["decisionTemplates"][0])
        chosen_table_guid = chosen_template["scope"]["relations"][0]["targetTable"]["guid"]
        resolve_manifest = copy.deepcopy(relation_request["decisionRequest"]["manifestTemplate"])
        resolve_manifest["decisions"] = [chosen_template]
        resolve_manifest["decisions"][0].update({
            "actor": "synthetic-reviewer", "approvedAt": "2026-10-02T15:40:00Z",
            "approvalReceipt": {"reference": "resolve-approval-1", "text": "Approved for synthetic test"},
            "justification": "The index maps to this physical target Table.",
        })
        resolved = operational.analyze_transaction(
            order_path, root, front_id="resolve-front",
            decision_raw=operational.canonical_bytes(resolve_manifest), include_request=True)
        resolved_row = next(item for item in resolved["levelAttributes"]
                            if item["attributeName"] == "CustomerName")
        _assert(resolved["decisionResults"][0]["status"] == "applied"
                and resolved_row["writable"] is False
                and resolved_row["effectiveWritable"] is False
                and resolved_row["contextualAnalysis"]["coverage"] == "complete-in-model"
                and resolved_row["decisionState"] == "applied"
                and not resolved_row["pendingDecisions"]
                and chosen_table_guid in {"40000000-0000-4000-8000-000000000001",
                                         "40000000-0000-4000-8000-000000000002"},
                f"resolving an ambiguous edge should narrow context without granting writability: "
                f"decision={resolved['decisionResults']}, row={resolved_row}")

    with tempfile.TemporaryDirectory(prefix="gx-writability-transaction-delta-selftest-") as temp:
        root = Path(temp)
        corpus = root / "corpus"
        delta = root / "delta"
        _create_corpus(corpus)
        delta_transaction = delta / "Transaction" / "CustomerDelta.xml"
        delta_transaction.parent.mkdir(parents=True)
        delta_xml = ET.fromstring((corpus / "Transaction" / "Customer.xml").read_bytes())
        level = next(node for node in delta_xml.iter()
                     if node.tag.rsplit("}", 1)[-1].casefold() == "level")
        level.attrib["Type"] = "UnresolvedType"
        _write_xml(delta_transaction, delta_xml)
        pwsh = shutil.which("pwsh")
        facade_path = Path(operational.__file__).with_name("Test-GeneXusTransactionWritability.ps1")
        request_path = root / "delta-transaction-request.json"
        facade_request = subprocess.run(
            [pwsh, "-NoProfile", "-File", str(facade_path), "-TransactionPath", str(delta_transaction),
             "-CorpusFolder", str(corpus), "-DeltaRoot", str(delta), "-FrontId", "delta-front",
             "-RequestPath", str(request_path), "-AsJson"],
            capture_output=True, text=True, check=False)
        _assert(facade_request.returncode == 0,
                f"Transaction delta request route failed: {facade_request.stderr}")
        delta_payload = json.loads(facade_request.stdout)
        template = delta_payload["decisionRequest"]["manifestTemplate"]["decisions"][0]
        _assert(template["scope"]["tableBindings"][0]["transaction"]["rootKind"] == "delta"
                and any(item["rootKind"] == "delta" for item in template["proofFiles"])
                and delta_payload["decisionRequest"]["deltaRoot"] == str(delta.resolve()),
                "Transaction overlay request should identify delta objects and prove their original files")
        manifest = copy.deepcopy(delta_payload["decisionRequest"]["manifestTemplate"])
        manifest["decisions"][0].update({
            "actor": "synthetic-reviewer", "approvedAt": "2026-10-02T15:40:00Z",
            "approvalReceipt": {"reference": "delta-approval-1", "text": "Approved for synthetic test"},
            "justification": "The front Transaction Level maps to the selected physical Table.",
        })
        decision_path = root / "delta-transaction-decision.json"
        decision_path.write_bytes(operational.canonical_bytes(manifest))
        facade_applied = subprocess.run(
            [pwsh, "-NoProfile", "-File", str(facade_path), "-TransactionPath", str(delta_transaction),
             "-CorpusFolder", str(corpus), "-DeltaRoot", str(delta), "-FrontId", "delta-front",
             "-DecisionPath", str(decision_path), "-AsJson"],
            capture_output=True, text=True, check=False)
        _assert(facade_applied.returncode == 0,
                f"Transaction delta decision route failed: {facade_applied.stderr}")
        applied_payload = json.loads(facade_applied.stdout)
        applied_customer = next(item for item in applied_payload["levelAttributes"]
                                if item["attributeName"] == "CustomerName")
        _assert(bool(applied_payload["decisionResults"])
                and applied_payload["decisionResults"][0]["status"] == "applied"
                and applied_customer["effectiveWritable"] is True,
                f"Transaction delta decision should revalidate proof against the external corpus and delta roots: "
                f"{applied_payload}")

    with tempfile.TemporaryDirectory(prefix="gx-writability-transaction-binding-choice-selftest-") as temp:
        root = Path(temp)
        _create_corpus(root)
        transaction_path = root / "Transaction" / "Customer.xml"
        _add_competing_customer_table(root)
        transaction_xml = ET.fromstring(transaction_path.read_bytes())
        level = next(node for node in transaction_xml.iter()
                     if node.tag.rsplit("}", 1)[-1].casefold() == "level")
        level.attrib["Type"] = "UnresolvedType"
        _write_xml(transaction_path, transaction_xml)
        request = operational.analyze_transaction(transaction_path, root, front_id="binding-choice-front",
                                                  include_request=True)
        choices = [item for item in request["decisionRequest"]["decisionChoices"]
                   if item["type"] == "bind-table-group"]
        _assert(len(choices) == 1 and len(choices[0]["decisionTemplates"]) == 2
                and not request["decisionRequest"]["manifestTemplate"]["decisions"],
                "ambiguous physical Table binding must be presented as a choice, not simultaneous approvals")
        binding_manifest = copy.deepcopy(request["decisionRequest"]["manifestTemplate"])
        binding_manifest["decisions"] = [copy.deepcopy(choices[0]["decisionTemplates"][1])]
        binding_manifest["decisions"][0].update({
            "actor": "synthetic-reviewer", "approvedAt": "2026-10-02T15:40:00Z",
            "approvalReceipt": {"reference": "choice-approval-1", "text": "Approved for synthetic test"},
            "justification": "The selected Table is one of the PK-compatible candidates.",
        })
        selected = operational.analyze_transaction(
            transaction_path, root, front_id="binding-choice-front",
            decision_raw=operational.canonical_bytes(binding_manifest), include_request=True)
        selected_row = next(item for item in selected["levelAttributes"]
                            if item["attributeName"] == "CustomerName")
        _assert(selected["decisionResults"][0]["status"] == "applied"
                and selected_row["writable"] is None and selected_row["effectiveWritable"] is True
                and selected_row["contextualAnalysis"]["classification"] == "own-physical",
                "selecting one ambiguous Table should reanalyze only that context and keep auto unchanged")

    with tempfile.TemporaryDirectory(prefix="gx-writability-operational-selftest-") as temp:
        root = Path(temp)
        procedure_path = _create_corpus(root)
        result = operational.analyze_procedure(procedure_path, root)
        evidence_schema_path = Path(operational.__file__).with_name("gx-writability-evidence.schema.json")
        evidence_schema = operational.loads_strict(evidence_schema_path.read_bytes())
        automatic_rows = operational.automatic.build_corpus_writability(
            root, operational.automatic._type_guid(operational.automatic._catalog_types(), "Transaction") or "")
        for row in automatic_rows:
            operational._validate_schema_value(row.evidence_envelope(), evidence_schema, evidence_schema)
        _assert(result["status"] == "pass" and result["operationalStatus"] == "clear",
                "one proven physical Table with unambiguous writable assignments should pass without a human selection")
        _assert(result["newBlocksScanned"] == 1, "one real New block should be found")
        new_block = result["newBlocks"][0]
        _assert(new_block["candidateState"] == "candidate" and len(new_block["candidates"]) == 1,
                "assignments supported by complementary occurrences in one Table should form one candidate")
        _assert([item["name"] for item in new_block["assignments"]] == ["CustomerId", "CustomerName"],
                "all insert-body assignments should be retained; When Duplicate assignments are separate")
        first_ref = new_block["assignments"][0]["assignment"]
        source_text = operational._procedure_source(procedure_path)[2]
        _assert(first_ref["sourceSha256"] == hashlib.sha256(source_text.encode("utf-8")).hexdigest(),
                "assignment identity must include the exact parser Source digest")
        pwsh = shutil.which("pwsh")
        _assert(pwsh is not None, "PowerShell 7 is required for the facade integration check")
        facade_path = Path(operational.__file__).with_name("Test-GeneXusNewWritableTargets.ps1")
        facade = subprocess.run(
            [pwsh, "-NoProfile", "-File", str(facade_path), "-ProcedurePath", str(procedure_path),
             "-CorpusFolder", str(root), "-AsJson"],
            capture_output=True, text=True, check=False)
        _assert(facade.returncode == 0, f"PowerShell façade failed: {facade.stderr}")
        facade_payload = json.loads(facade.stdout)
        _assert(facade_payload["status"] == "pass" and facade_payload["findings"][0]["assignments"][0]["identityStatus"] == "resolved",
                "PowerShell façade should preserve structured operational results")
        readable = subprocess.run(
            [pwsh, "-NoProfile", "-File", str(facade_path), "-ProcedurePath", str(procedure_path),
             "-CorpusFolder", str(root)],
            capture_output=True, text=True, check=False)
        _assert(readable.returncode == 0 and "automatic=True effective=True" in readable.stdout,
                f"human-readable façade should show automatic and effective writability: {readable.stderr}")

    with tempfile.TemporaryDirectory(prefix="gx-writability-decision-selftest-") as temp:
        root = Path(temp)
        corpus = root / "corpus"
        delta = root / "delta"
        procedure_path = _create_corpus(corpus)
        _add_competing_customer_table(corpus)
        delta_procedure = delta / "Procedure" / "InsertCustomer.xml"
        delta_procedure.parent.mkdir(parents=True)
        delta_procedure.write_bytes(procedure_path.read_bytes())
        independent = ET.fromstring(procedure_path.read_bytes())
        independent.set("guid", "70000000-0000-4000-8000-000000000002")
        for node in independent.iter():
            if node.tag.rsplit("}", 1)[-1].casefold() == "source":
                node.text = "&id = 1\n"
        independent_path = delta / "Procedure" / "Independent.xml"
        _write_xml(independent_path, independent)
        for folder in ("Table", "Transaction"):
            source = corpus / folder / f"CustomerCopy.xml"
            target = delta / folder / source.name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(source.read_bytes())
        delta_attribute = delta / "Attribute" / "CustomerName.xml"
        delta_attribute.parent.mkdir(parents=True, exist_ok=True)
        delta_attribute.write_bytes((corpus / "Attribute" / "CustomerName.xml").read_bytes())
        overlay = operational._compose_model_overlay(corpus, delta)
        _assert(overlay.origins["Table/CustomerCopy.xml"] == "delta",
                "overlay must mark a delta replacement as delta provenance")
        current = operational.analyze_procedure(delta_procedure, corpus, delta,
                                                overlay=overlay)
        sibling = operational.analyze_procedure(independent_path, corpus, delta,
                                                overlay=overlay)
        block_result = current["newBlocks"][0]
        _assert(len(block_result["candidates"]) == 2,
                "two physically distinct Tables with matching real views must remain separate candidates")
        _assert(all(candidate["selectable"] for candidate in block_result["candidates"]),
                "both complete, technically eligible Table groups should be selectable")
        customer_name_assignment = next(item for item in block_result["assignments"]
                                        if item["name"] == "CustomerName")
        _assert(customer_name_assignment["assignment"]["attribute"]["rootKind"] == "delta",
                "New assignment identity must preserve the selected Attribute's delta provenance")
        request = operational._decision_request([current, sibling], corpus, delta, "synthetic-front")
        manifest = request["manifestTemplate"]
        manifest["decisions"] = request["decisionChoices"][0]["decisionTemplates"]
        decision = manifest["decisions"][0]
        initial_digests = operational._decision_digests(
            decision, "synthetic-front", manifest["ruleVersion"], [block_result],
            corpus, delta, current, {})
        _assert(initial_digests[0] == decision["inventoryDigest"],
                "a freshly generated decision must reproduce its semantic inventory digest")
        decision["actor"] = "test-user"
        decision["approvedAt"] = "2026-10-02T12:00:00Z"
        decision["approvalReceipt"] = {"reference": "fixture-1", "text": "Table escolhida para o fixture"}
        decision["justification"] = "Confirmação sintética da origem física"
        out_of_scope = copy.deepcopy(manifest)
        out_of_scope["decisions"][0]["scope"]["newTargets"][0]["table"]["guid"] = (
            "40000000-0000-4000-8000-000000000099")
        out_of_scope_result = operational._apply_decisions(
            operational.canonical_bytes(out_of_scope), [current, sibling], corpus, delta, overlay)
        _assert(out_of_scope_result["decisionResults"][0]["status"] == "out-of-scope",
                "a Table identity outside the current candidate set should be out-of-scope")
        after_out_of_scope = operational._decision_digests(
            decision, "synthetic-front", manifest["ruleVersion"], [block_result],
            corpus, delta, current, {})
        _assert(after_out_of_scope[0] == decision["inventoryDigest"],
                "out-of-scope diagnostics must not alter the semantic inventory of a request")

        cycle_manifest = copy.deepcopy(manifest)
        cycle_decisions = []
        for identifier, dependencies in (("cycle-a", ["cycle-b"]),
                                         ("cycle-b", ["cycle-a"]),
                                         ("cycle-dependent", ["cycle-a"])):
            item = copy.deepcopy(decision)
            item["decisionId"] = identifier
            item["dependsOnDecisionIds"] = dependencies
            cycle_decisions.append(item)
        cycle_manifest["decisions"] = cycle_decisions
        cycle_result = operational._apply_decisions(
            operational.canonical_bytes(cycle_manifest), [current, sibling], corpus, delta, overlay)
        _assert([item["status"] for item in cycle_result["decisionResults"]]
                == ["conflicting", "conflicting", "stale"],
                "cycle members should conflict while transitive dependents become stale")
        after_diagnostic_digests = operational._decision_digests(
            decision, "synthetic-front", manifest["ruleVersion"], [block_result],
            corpus, delta, current, {})
        _assert(after_diagnostic_digests[0] == decision["inventoryDigest"],
                "diagnostic decisions must not alter the semantic inventory of a request")

        independent_path.write_bytes(independent_path.read_bytes() + b"\n")
        sibling = operational.analyze_procedure(independent_path, corpus, delta,
                                                overlay=overlay)
        applied = operational._apply_decisions(operational.canonical_bytes(manifest), [current, sibling], corpus, delta, overlay)
        _assert(applied["decisionResults"][0]["status"] == "applied",
                f"a current exact selection with stable proofs and receipt should apply: {applied['decisionResults'][0]}")
        _assert(block_result["selectedTableGuid"] == decision["scope"]["newTargets"][0]["table"]["guid"],
                "selection must bind the New block to the exact chosen physical Table")
        _assert(all(occurrence["effectiveWritable"] == occurrence["writable"]
                    for group in block_result["candidates"] for target in group["assignmentTargets"]
                    for occurrence in target["occurrences"]),
                "Table selection alone must not change automatic writability")
        decision_path = root / "decisions.json"
        decision_path.write_bytes(operational.canonical_bytes(manifest))
        facade_path = Path(operational.__file__).with_name("Test-GeneXusNewWritableTargets.ps1")
        facade_json = subprocess.run(
            [pwsh, "-NoProfile", "-File", str(facade_path), "-FrontFolder", str(delta),
             "-CorpusFolder", str(corpus), "-FrontId", "synthetic-front",
             "-DecisionPath", str(decision_path), "-AsJson"],
            capture_output=True, text=True, check=False)
        _assert(facade_json.returncode == 0, f"decision façade JSON call failed: {facade_json.stderr}")
        facade_decision_payload = json.loads(facade_json.stdout)
        _assert(facade_decision_payload["decisionResults"][0]["status"] == "applied",
                "PowerShell façade should return the applied decision state")
        facade_readable = subprocess.run(
            [pwsh, "-NoProfile", "-File", str(facade_path), "-FrontFolder", str(delta),
             "-CorpusFolder", str(corpus), "-FrontId", "synthetic-front",
             "-DecisionPath", str(decision_path)],
            capture_output=True, text=True, check=False)
        _assert(facade_readable.returncode == 0 and "approvedBy=test-user" in facade_readable.stdout
                and "receipt=fixture-1" in facade_readable.stdout,
                f"human-readable façade should include the approval receipt: {facade_readable.stderr}")

        stale = operational.analyze_procedure(delta_procedure, corpus, delta,
                                              overlay=overlay)
        sibling = operational.analyze_procedure(independent_path, corpus, delta,
                                                overlay=overlay)
        request = operational._decision_request([stale, sibling], corpus, delta, "synthetic-front")
        manifest = request["manifestTemplate"]
        manifest["decisions"] = request["decisionChoices"][0]["decisionTemplates"]
        decision = manifest["decisions"][0]
        decision["actor"] = "test-user"
        decision["approvedAt"] = "2026-10-02T12:00:00Z"
        decision["approvalReceipt"] = {"reference": "fixture-2", "text": "Table escolhida para o fixture"}
        decision["justification"] = "Confirmação sintética da origem física"
        table_path = delta / "Table" / "CustomerCopy.xml"
        table_path.write_bytes(table_path.read_bytes() + b"\n")
        stale_overlay = operational._compose_model_overlay(corpus, delta)
        reevaluated = operational.analyze_procedure(delta_procedure, corpus, delta,
                                                    overlay=stale_overlay)
        sibling = operational.analyze_procedure(independent_path, corpus, delta,
                                                overlay=stale_overlay)
        stale_result = operational._apply_decisions(operational.canonical_bytes(manifest),
                                                    [reevaluated, sibling], corpus, delta, stale_overlay)
        _assert(stale_result["decisionResults"][0]["status"] == "stale",
                "a changed proof file must invalidate a previously prepared selection")

    with tempfile.TemporaryDirectory(prefix="gx-writability-decision-selftest-") as temp:
        root = Path(temp)
        corpus = root / "corpus"
        delta = root / "delta"
        procedure_path = _create_corpus(corpus)
        _add_competing_customer_table(corpus)
        delta_procedure = delta / "Procedure" / "InsertCustomer.xml"
        delta_procedure.parent.mkdir(parents=True)
        delta_procedure.write_bytes(procedure_path.read_bytes())
        independent = ET.fromstring(procedure_path.read_bytes())
        independent.set("guid", "70000000-0000-4000-8000-000000000002")
        for node in independent.iter():
            if node.tag.rsplit("}", 1)[-1].casefold() == "source":
                node.text = "&id = 1\n"
        independent_path = delta / "Procedure" / "Independent.xml"
        _write_xml(independent_path, independent)
        for folder in ("Table", "Transaction"):
            source = corpus / folder / f"CustomerCopy.xml"
            target = delta / folder / source.name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(source.read_bytes())
        overlay = operational._compose_model_overlay(corpus, delta)
        _assert(overlay.origins["Table/CustomerCopy.xml"] == "delta",
                "overlay must mark a delta replacement as delta provenance")
        current = operational.analyze_procedure(delta_procedure, corpus, delta,
                                                overlay=overlay)
        sibling = operational.analyze_procedure(independent_path, corpus, delta,
                                                overlay=overlay)
        block_result = current["newBlocks"][0]
        _assert(len(block_result["candidates"]) == 2,
                "two physically distinct Tables with matching real views must remain separate candidates")
        _assert(all(candidate["selectable"] for candidate in block_result["candidates"]),
                "both complete, technically eligible Table groups should be selectable")
        request = operational._decision_request([current, sibling], corpus, delta, "synthetic-front")
        manifest = request["manifestTemplate"]
        manifest["decisions"] = request["decisionChoices"][0]["decisionTemplates"]
        decision = manifest["decisions"][0]
        decision["actor"] = "test-user"
        decision["approvedAt"] = "2026-10-02T12:00:00Z"
        decision["approvalReceipt"] = {"reference": "fixture-1", "text": "Table escolhida para o fixture"}
        decision["justification"] = "Confirmação sintética da origem física"
        independent_path.write_bytes(independent_path.read_bytes() + b"\n")
        sibling = operational.analyze_procedure(independent_path, corpus, delta,
                                                overlay=overlay)
        applied = operational._apply_decisions(operational.canonical_bytes(manifest), [current, sibling], corpus, delta, overlay)
        _assert(applied["decisionResults"][0]["status"] == "applied",
                "a current exact selection with stable proofs and receipt should apply")
        _assert(block_result["selectedTableGuid"] == decision["scope"]["newTargets"][0]["table"]["guid"],
                "selection must bind the New block to the exact chosen physical Table")
        _assert(all(occurrence["effectiveWritable"] == occurrence["writable"]
                    for group in block_result["candidates"] for target in group["assignmentTargets"]
                    for occurrence in target["occurrences"]),
                "Table selection alone must not change automatic writability")

        stale = operational.analyze_procedure(delta_procedure, corpus, delta,
                                              overlay=overlay)
        sibling = operational.analyze_procedure(independent_path, corpus, delta,
                                                overlay=overlay)
        request = operational._decision_request([stale, sibling], corpus, delta, "synthetic-front")
        manifest = request["manifestTemplate"]
        manifest["decisions"] = request["decisionChoices"][0]["decisionTemplates"]
        decision = manifest["decisions"][0]
        decision["actor"] = "test-user"
        decision["approvedAt"] = "2026-10-02T12:00:00Z"
        decision["approvalReceipt"] = {"reference": "fixture-2", "text": "Table escolhida para o fixture"}
        decision["justification"] = "Confirmação sintética da origem física"
        table_path = delta / "Table" / "CustomerCopy.xml"
        table_path.write_bytes(table_path.read_bytes() + b"\n")
        stale_overlay = operational._compose_model_overlay(corpus, delta)
        reevaluated = operational.analyze_procedure(delta_procedure, corpus, delta,
                                                    overlay=stale_overlay)
        sibling = operational.analyze_procedure(independent_path, corpus, delta,
                                                overlay=stale_overlay)
        stale_result = operational._apply_decisions(operational.canonical_bytes(manifest),
                                                    [reevaluated, sibling], corpus, delta, stale_overlay)
        _assert(stale_result["decisionResults"][0]["status"] == "stale",
                "a changed proof file must invalidate a previously prepared selection")

    print("OK: Test-GeneXusWritabilityOperationalSelfTest.py")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
