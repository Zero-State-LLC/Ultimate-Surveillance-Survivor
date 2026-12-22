"""Summarize native frame rows. Keep resets and saves in the primary distribution."""
from array import array
from pathlib import Path
from collections import defaultdict
import argparse
import csv
import json
import math
import statistics


def percentiles(values):
    sorted_values=sorted(values)
    return {label:round(sorted_values[math.ceil(q*len(values))-1],5)
            for label,q in (("p50",.5),("p95",.95),("p99",.99),("p99.9",.999),("max",1))}


def trial_summary(samples, details):
    whole,remainder=samples["frame_ms"],samples["frame_ms"][1:-1]
    return {**details,"frames":len(whole),"first_ms":whole[0],"last_ms":whole[-1],
            "hitches_over_100ms":sum(x>100 for x in whole),
            "interior_hitches_over_100ms":sum(x>100 for x in remainder),
            "all_frames":percentiles(whole),"interior":percentiles(remainder),
            "seconds":round(sum(whole)*.001,6)}


def analyze(path):
    log=(path/"native.log").read_text(encoding="utf8").splitlines()
    root=path/"home/ultimate-encounter-test"
    trials={}
    outcome={}
    limits={"high":(16.67,22.22),"performance":(8.33,12.50)}
    mode="high"
    for line in log:
        if line.startswith("NATIVE "):
            mode="performance" if " performance " in line else "high"
        if line.startswith("TRIAL "):
            _,index,kind,end,digest=line.split()
            outcome[int(index)]=dict(preset=mode,mode=kind,end_us=int(end),state=digest)
        if line.startswith("ENDURANCE "):
            _,ntrial,duration,count=line.split()
    if not any(line.startswith("PASS SDK native soak") for line in log):
        raise ValueError("Missing completion marker")
    if len(outcome)!=int(ntrial) or int(duration)<1800000000:
        raise ValueError("Incomplete operations or duration")
    wall=0
    seen=0
    current=-1
    prev=0
    hitches=[]
    codes=defaultdict(set)
    groups=defaultdict(lambda:defaultdict(lambda:array("d")))
    with (root/"frames.csv").open(encoding="utf8",newline="") as stream:
        for r in csv.DictReader(stream):
            index=int(r["trial"])
            frame=int(r["frame"])
            dt=int(r["dt_us"])
            tick=int(r["tick"])
            seen+=1
            wall+=dt
            if dt<=0 or wall!=int(r["elapsed_us"]):
                raise ValueError("Missing wall time at frame "+str(frame))
            if current!=index:
                if index!=current+1 or (current>=0 and wall-dt!=outcome[current]["end_us"]):
                    raise ValueError("Missing trial boundary")
                if current>=0:
                    trials[current]=trial_summary(samples,detail)
                current=index
                detail=outcome[index].copy()
                codes[detail["mode"]].add(detail["state"])
                samples=defaultdict(lambda:array("d"))
                detail.update(first_frame=frame,first_tick=tick)
            elif frame!=prev+1 or tick<detail["last_tick"]:
                raise ValueError("Missing draw or tick reversal at "+str(frame))
            prev=frame
            detail.update(last_tick=tick,last_frame=frame)
            if r.get("commands"):
                detail["commands"]=int(r["commands"])
            samples["frame_ms"].append(dt*.001)
            if dt>100000:
                hitches.append(dict(index=index,frame=frame,tick=tick,ms=dt*.001,
                     phase="switch" if len(samples["frame_ms"])==1 else ("finish" if wall==detail["end_us"] else "interior")))
            row=groups[detail["preset"]]
            row["frame_ms"].append(dt*.001)
            for key in ("simulation_us","presentation_us","render_cpu_ms","render_gpu_ms",
                        "draws","objects","vram_bytes","render_objects","primitives"):
                if key in r:
                    row[key].append(float(r[key]))
    trials[current]=trial_summary(samples,detail)
    if (wall!=int(duration) or seen!=int(count) or wall!=detail["end_us"]
            or any(len(s)!=1 for s in codes.values())):
        raise ValueError("Elapsed time, draw count or digest mismatch")
    presets={}
    for label, group in groups.items():
        selected=[r for r in trials.values() if r["preset"]==label]
        if len(selected)<3:
            raise ValueError("Fewer than three trials per preset")
        p={k:percentiles(v) for k,v in group.items()}
        a,b=limits[label]
        target=p["frame_ms"]["p95"]<=a and p["frame_ms"]["p99"]<=b
        presets[label]={"frames":len(group["frame_ms"]),"operations":len(selected),
                        "p95_p99_within_targets":target,"limits_ms":[a,b],
                        "hitches_over_100ms":sum(r["hitches_over_100ms"] for r in selected),
                        "interior_hitches_over_100ms":sum(r["interior_hitches_over_100ms"] for r in selected),**p}
    with (path/"working-set.csv").open(encoding="utf8",newline="") as f:
        readings=list(csv.DictReader(f))
    rss=[int(r["rss"]) for r in readings]
    stamps=[float(r["seconds"]) for r in readings]
    if len(set(r["pid"] for r in readings))!=1:
        raise ValueError("Process changed during monitor")
    stable=[r for r,t in zip(rss,stamps) if 90.0<=t<150.0]
    late=[r for r,t in zip(rss,stamps) if stamps[-1]-65.0<=t<stamps[-1]-5.0]
    memory={"samples":len(readings),"max_sampling_gap_seconds":round(max(b-a for a,b in zip(stamps,stamps[1:])),3),
            "peak_rss_bytes":max(int(r["peak_rss"]) for r in readings),
            "peak_private_bytes":max(int(r["private"]) for r in readings),
            "early_60s_median_bytes":statistics.median(stable),"late_60s_median_bytes":statistics.median(late),
            "median_delta_bytes":statistics.median(late)-statistics.median(stable)}
    return {"duration_seconds":round(wall/1e6,6),"frames":seen,"matched_state_digests":True,
            "trial_count":len(trials),"distributions":"nearest rank, inclusive. Interior excludes only first and last draw of each operation.",
            "notes":"No hardware qualification inferred. External working set spans both preset warm-ups and retained local histories.",
            "memory":memory,"presets":presets,"trials":trials,"hitches":hitches,
            "renderer":[line for line in log if line.startswith(("NATIVE ","WARMUP ","PRESET_WARMUP_US "))],
            "inputs":json.loads((path/"inputs.json").read_bytes())}


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory",type=Path)
    out=parser.parse_args().directory
    result=analyze(out)
    (out/"report.json").write_bytes((json.dumps(result,indent=2)+"\n").encode())
    print(result["duration_seconds"],"seconds",result["trial_count"],"operations",result["frames"],"frames")
    for name,row in result["presets"].items():
        print(name,row["frame_ms"],"over 100ms",row["hitches_over_100ms"],"interior",row["interior_hitches_over_100ms"])
    print(result["memory"])
