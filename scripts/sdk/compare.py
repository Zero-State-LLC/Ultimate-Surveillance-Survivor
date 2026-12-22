"""Compare full receipts and immutable legacy evidence across isolated runs."""
from pathlib import Path
import argparse
import hashlib
import json

LABELS = {"kernel":"mode-kernel","density":"density-qualification","tape":"archive-tape",
          "receipt":"archive-receipt","playback":"archive-playback",
          **{k:"finish-"+k for k in ("quick","standard","daily")}}


def last(path):
    lines=path.read_text(encoding="utf8").strip().splitlines()
    if not lines[-1].startswith("PASS "):
        raise ValueError("Missing completion marker "+str(path))
    return lines[-1]


def same(paths):
    hashes=[hashlib.sha256(p.read_bytes()).hexdigest() for p in paths]
    if len(set(hashes))!=1:
        raise ValueError("File disagreement "+str(paths))
    return {"copies":len(paths),"bytes":paths[0].stat().st_size,"sha256":hashes[0]}


def compare(before,reference,legacy,checks):
    if len(checks)<3:
        raise ValueError("Expect at least three independent series")
    targets=["source","pack"]
    result={"goldens":{},"markers":{}}
    for k,label in LABELS.items():
        markers=[last(before/(t+"-"+k+".log")) for t in targets]
        markers.extend(last(legacy/(t+"-"+label+".log")) for t in targets)
        if len(set(markers))!=1:
            raise ValueError("Changed evidence for "+k)
        result["markers"][label]=markers[0]
    per_app="ultimate-encounter-test"
    for version in ["001","002"]:
        name="uss-rules-"+version+".json"
        paths=[reference/"profiles"/t/per_app/name for t in targets]
        paths.extend(folder/"profiles"/(t+"-reference")/per_app/name for folder in checks for t in targets)
        result["goldens"][version]=same(paths)
    result["goldens"]["custom"]=same([folder/"profiles"/(t+"-replay")/per_app/"verified.json"
                                      for folder in checks for t in targets])
    for folder in [legacy,*checks]:
        report=json.loads((folder/"report.json").read_bytes())
        if report["failed"] or report["mismatch"] or any(not r["ok"] for r in report["records"]):
            raise ValueError("Review unresolved cases in "+str(folder))
    return result


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    for key in ["baseline","reference","legacy"]:
        parser.add_argument(key,type=Path)
    parser.add_argument("sdk",type=Path,nargs="+")
    args=parser.parse_args()
    print(json.dumps(compare(args.baseline,args.reference,args.legacy,args.sdk),indent=2))
