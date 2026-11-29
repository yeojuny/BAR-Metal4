#!/usr/bin/env python3
"""Generate base/candidate fixtures with exact production C++ method bodies."""
from pathlib import Path
import argparse
import hashlib
import re

HERE = Path(__file__).resolve().parent
SCRIPT = Path("engine/AI/Skirmish/BARb/src/circuit/script")
methods = {
    "ScriptManager.cpp": ("CScriptManager::GetFunc", "CScriptManager::GetOptionalFunc"),
    "ModuleScript.cpp": ("IModuleScript::InitModule", "IModuleScript::UnitAdded", "IModuleScript::UnitRemoved", "IModuleScript::Load", "IModuleScript::Save"),
    "TaskModuleScript.cpp": ("ITaskModuleScript::InitModule",),
    "BuilderScript.cpp": ("CBuilderScript::Init", "CBuilderScript::TaskAssigned"),
    "EconomyScript.cpp": ("CEconomyScript::Init", "CEconomyScript::UpdateEconomy"),
    "InitScript.cpp": ("CInitScript::Init", "CInitScript::Update", "CInitScript::LuaMessage",
                       "CInitScript::UnitFinished", "CInitScript::UnitDestroyed", "CInitScript::ReceiveMessage"),
}
changed_initializers = {"IModuleScript::InitModule", "CBuilderScript::Init", "CEconomyScript::Init", "CInitScript::Init"}

def extract(src, name):
    found = re.search(r"^(?:\w+[ *]+)+" + re.escape(name) + r"\([^\n]*?\)(?: const)?\n\{\n.*?^\}", src, re.M | re.S)
    assert found, name
    return found.group()

def make(donor, candidate, out):
    template = (HERE / "fixture.cpp.in").read_text()
    bodies = {}
    for label, root in (("baseline", donor), ("candidate", candidate)):
        texts = {}
        defs = []
        for file, functions in methods.items():
            src = root / SCRIPT / file
            if not src.exists():
                src = donor / SCRIPT / file
            texts[file] = src.read_text()
            for name in functions:
                if label == "baseline" and name == "CScriptManager::GetOptionalFunc":
                    continue
                body = extract(texts[file], name)
                defs.append(body)
                if name in bodies and name not in changed_initializers:
                    assert body == bodies[name], f"untargeted production behavior changed: {name}"
                bodies[name] = body
        sr = (root / SCRIPT / "ScriptManager.h").read_text()
        mr = (root / SCRIPT / "ModuleScript.h").read_text()
        er = (root / SCRIPT / "EconomyScript.h").read_text()
        decl = "\n\t".join(re.findall(r"asIScriptFunction\* Get(?:Optional)?Func\([^;\n]+\);", sr))
        mod = re.search(r"(?:enum class UnitEventHooks[^\n]*\n\s*)?void InitModule\([^;\n]+\);", mr).group()
        econ = re.search(r"struct SScriptInfo \{(?:.|\n)*?\} economyInfo;", er).group()
        result = template.replace("@LOOKUP_DECLS@", decl).replace("@MODULE_INIT_DECL@", mod)
        result = result.replace("@ECON_MEMBERS@", econ).replace("@METHODS@", "\n\n".join(defs))
        (out / (label + ".cpp")).write_text(result)
        print(f"{label}: {len(defs)} exact production methods extracted, SHA-256 {hashlib.sha256(result.encode()).hexdigest()}")
    src_old=(donor/SCRIPT/"InitScript.cpp").read_text()
    src_new=(candidate/SCRIPT/"InitScript.cpp").read_text()
    assert extract(src_old,"CInitScript::SendMessage")==extract(src_new,"CInitScript::SendMessage")
    assert extract(src_new,"CInitScript::SendMessage").count("mainInfo.receiveMessage != nullptr")==2
    print("Untargeted dispatcher bodies and both production SendMessage guards unchanged.")

if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("donor", type=Path)
    parser.add_argument("output_dir", type=Path)
    a = parser.parse_args()
    a.output_dir.mkdir(parents=True, exist_ok=True)
    make(a.donor.resolve(), HERE/"candidate", a.output_dir.resolve())
