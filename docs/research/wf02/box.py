"""Run in an empty scratch directory. No Earth Online assets or data are needed."""
import ast
import hashlib
import sys
from pathlib import Path

source = Path(sys.argv[sys.argv.index("--") + 1]) / "scripts/assets/build-street-props-v2.py"
code = source.read_text(encoding="utf-8").encode()
if hashlib.sha256(code).hexdigest() != "2ce9ad0f1d30d0bfd37e57807b1b7ab0f00a088e990e730909919ae8679aa63c":
    raise ValueError("unexpected Earth Online source")

# Its entry point writes to the checkout. Run only the pinned, reviewed helpers.
tree = ast.parse(code, filename=str(source))
helpers = {"Mesh", "box", "to_object", "select_only", "export", "read_glb"}
constants = {"P", "PAINTS", "JPEG_QUALITY", "SHARP_ANGLE"}
tree.body = [s for s in tree.body if isinstance(s, (ast.Import, ast.ImportFrom))
             or isinstance(s, (ast.ClassDef, ast.FunctionDef)) and s.name in helpers
             or isinstance(s, ast.Assign) and getattr(s.targets[0], "id", "") in constants]
api = {}
exec(compile(tree, str(source), "exec"), api)

target = Path("earth.glb").resolve()
if target.exists():
    raise FileExistsError(target)
m = api["Mesh"]()
api["box"](m, (126, 0, 7), (128, 1.25, 7.5), "galv")
obj, _ = api["to_object"](m, "Fixture")
api["export"](obj, str(target))
print("EO export", api["read_glb"](str(target)))
