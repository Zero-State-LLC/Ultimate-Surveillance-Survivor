"""Reproducible concept generation against a local ComfyUI server. Standard library only.

Reads a batch file of prompts, submits the pinned Z-Image-Turbo text-to-image graph for each
seed, and writes a manifest with the exact API graph, seed, model file names and SHA-256 of
each returned image. Local generation only. No paid service or remote endpoint is contacted.

    python -B tools/asset-production/comfy_generate.py art/comfy-workflows/enemies.json --out <fresh dir>

The graph mirrors the Comfy-Org `image_z_image_turbo` template: lumina2 text encoder,
AuraFlow shift 3, 8 steps, CFG 1, res_multistep / simple, zeroed negative conditioning.
"""
import argparse
import hashlib
import json
import time
import urllib.parse
import urllib.request
from pathlib import Path

MODELS = {
    "unet": "z_image_turbo_bf16.safetensors",
    "text_encoder": "qwen_3_4b.safetensors",
    "vae": "ae.safetensors",
}
SAMPLER = {"steps": 8, "cfg": 1.0, "sampler_name": "res_multistep", "scheduler": "simple", "denoise": 1.0}


def graph(prompt: str, seed: int, width: int, height: int, prefix: str) -> dict:
    return {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": MODELS["unet"], "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader",
              "inputs": {"clip_name": MODELS["text_encoder"], "type": "lumina2", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": MODELS["vae"]}},
        "4": {"class_type": "ModelSamplingAuraFlow", "inputs": {"model": ["1", 0], "shift": 3.0}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": prompt}},
        "6": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["5", 0]}},
        "7": {"class_type": "EmptySD3LatentImage", "inputs": {"width": width, "height": height, "batch_size": 1}},
        "8": {"class_type": "KSampler",
              "inputs": {"model": ["4", 0], "positive": ["5", 0], "negative": ["6", 0],
                         "latent_image": ["7", 0], "seed": seed, **SAMPLER}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["3", 0]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": prefix}},
    }


def call(server: str, path: str, payload=None):
    data = json.dumps(payload).encode() if payload is not None else None
    request = urllib.request.Request(server + path, data=data, headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(request, timeout=60) as response:
        return response.read()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("batch", type=Path, help="JSON: {style, width, height, items:[{id, prompt, seeds}]}")
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--server", default="http://127.0.0.1:8188")
    parser.add_argument("--only", default="", help="Comma-separated item ids")
    a = parser.parse_args()
    if not a.server.startswith(("http://127.0.0.1", "http://localhost")):
        parser.error("Local ComfyUI only")
    batch = json.loads(a.batch.read_text(encoding="utf-8"))
    a.out.mkdir(parents=True, exist_ok=True)
    wanted = set(filter(None, a.only.split(",")))
    stats = json.loads(call(a.server, "/system_stats"))
    records = []
    for item in batch["items"]:
        if wanted and item["id"] not in wanted:
            continue
        prompt = (item["prompt"] + " " + batch.get("style", "")).strip()
        for seed in item["seeds"]:
            name = f"{item['id']}-{seed}"
            width, height = item.get("width", batch["width"]), item.get("height", batch["height"])
            api = graph(prompt, seed, width, height, name)
            queued = json.loads(call(a.server, "/prompt", {"prompt": api}))
            if queued.get("node_errors"):
                raise SystemExit(f"Rejected {name}: {queued['node_errors']}")
            started = time.time()
            while True:
                history = json.loads(call(a.server, "/history/" + queued["prompt_id"]))
                entry = history.get(queued["prompt_id"])
                if entry and entry.get("status", {}).get("completed"):
                    break
                if entry and entry.get("status", {}).get("status_str") == "error":
                    raise SystemExit(f"Failed {name}: {entry['status']}")
                if time.time() - started > 1800:
                    raise SystemExit(f"Timed out {name}")
                time.sleep(1.0)
            image = entry["outputs"]["10"]["images"][0]
            query = urllib.parse.urlencode({k: image[k] for k in ("filename", "subfolder", "type")})
            data = call(a.server, "/view?" + query)
            target = a.out / (name + ".png")
            target.write_bytes(data)
            records.append({"id": item["id"], "seed": seed, "file": target.name, "width": width,
                            "height": height, "sha256": hashlib.sha256(data).hexdigest(),
                            "prompt": prompt, "seconds": round(time.time() - started, 1), "graph": api})
            print(name, records[-1]["seconds"], "s", flush=True)
    manifest = {"batch": a.batch.name, "comfyui": stats["system"]["comfyui_version"],
                "pytorch": stats["system"]["pytorch_version"], "models": MODELS, "sampler": SAMPLER,
                "shift": 3.0, "images": records}
    (a.out / "manifest.json").write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print("PASS", len(records), "images")


if __name__ == "__main__":
    main()
