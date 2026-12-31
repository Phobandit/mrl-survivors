"""One picture -> textured 3D model with ComfyUI's "Pixal3D & TRELLIS.2: Image to Model" template.
python -I tools/char3d/img2mesh.py <image> <name> [--trellis] [--seed N] [--check]
The model lands in ComfyUI's output/3d folder; --check only prints the graph that would be sent."""
import sys, os, json, shutil, time, urllib.request

HOST = "http://127.0.0.1:8188"
INPUT = r"E:/Comfy-Desktop/ComfyUI-Shared/input"

def get(path):
    return json.load(urllib.request.urlopen(HOST + path, timeout=60))

def graph(image_name, name, trellis, seed):
    wf = get("/templates/3d_pixal3d_trellis2_image_to_model.json")
    info = get("/object_info")
    nodes, links = {}, {}
    def flatten(ns, ls):
        for n in ns:
            nodes[n["id"]] = n
        for l in ls:
            l = [l["id"], l["origin_id"], l["origin_slot"]] if isinstance(l, dict) else l[:3]
            links[l[0]] = (l[1], l[2])
    flatten(wf["nodes"], wf["links"])
    assert not wf.get("definitions", {}).get("subgraphs"), "template now uses subgraphs"
    api = {}
    def build(nid):
        key = str(nid)
        if key in api:
            return
        n = nodes[nid]
        spec = info[n["type"]]["input"]
        linked = {i["name"]: links[i["link"]] for i in n.get("inputs", []) if i.get("link") is not None}
        values = list(n.get("widgets_values") or [])
        inputs = {}
        for section in ("required", "optional"):
            for iname, s in spec.get(section, {}).items():
                kind, opts = s[0], (s[1] if len(s) > 1 else {})
                widget = isinstance(kind, list) or kind in ("INT", "FLOAT", "STRING", "BOOLEAN", "COMBO", "COLOR", "LOAD_3D") or kind.startswith("COMFY_DYNAMICCOMBO")
                if widget and values:
                    v = values.pop(0)
                    inputs[iname] = v
                    if kind == "INT" and values and values[0] in ("fixed", "randomize", "increment", "decrement"):
                        values.pop(0)
                    if isinstance(kind, str) and kind.startswith("COMFY_DYNAMICCOMBO"):
                        chosen = next(o for o in opts["options"] if o["key"] == v)
                        for sec in ("required", "optional"):
                            for sub, ss in chosen["inputs"].get(sec, {}).items():
                                if values:
                                    inputs["%s.%s" % (iname, sub)] = values.pop(0)
        for iname, (src, slot) in linked.items():
            build(src)
            inputs[iname] = [str(src), slot]
        api[key] = {"class_type": n["type"], "inputs": inputs}
    save = next(i for i, n in nodes.items() if n["type"] == "Save3DAdvanced")
    build(save)
    for node in api.values():
        c, i = node["class_type"], node["inputs"]
        if c == "LoadImage":
            i["image"] = image_name
        if c == "Save3DAdvanced":
            i["filename_prefix"] = "3d/" + name
        if c == "PrimitiveBoolean":
            i["value"] = trellis
        if seed is not None and c == "KSampler":
            i["seed"] = seed + int(i["steps"])
    # keep only the chosen model's branch, so the other model's files need not be there
    pick = {}
    for key, node in list(api.items()):
        if node["class_type"] == "ComfySwitchNode" and isinstance(node["inputs"]["switch"], list):
            pick[key] = node["inputs"]["on_true" if trellis else "on_false"]
    for node in api.values():
        for k, v in node["inputs"].items():
            if isinstance(v, list) and v[0] in pick:
                node["inputs"][k] = pick[v[0]] if v[1] == 0 else v
    used, todo = set(), [str(save)]
    while todo:
        key = todo.pop()
        if key not in used:
            used.add(key)
            todo += [v[0] for v in api[key]["inputs"].values() if isinstance(v, list)]
    return {k: v for k, v in api.items() if k in used}

if __name__ == "__main__":
    image, name = sys.argv[1], sys.argv[2]
    seed = int(sys.argv[sys.argv.index("--seed") + 1]) if "--seed" in sys.argv else None
    image_name = "mrl_3d_%s.png" % name
    api = graph(image_name, name, "--trellis" in sys.argv, seed)
    if "--check" in sys.argv:
        for k, v in api.items():
            print(k, v["class_type"], v["inputs"])
        sys.exit()
    shutil.copy(image, os.path.join(INPUT, image_name))
    req = urllib.request.Request(HOST + "/prompt", data=json.dumps({"prompt": api}).encode(), headers={"Content-Type": "application/json"})
    try:
        pid = json.load(urllib.request.urlopen(req, timeout=60))["prompt_id"]
    except urllib.error.HTTPError as e:
        sys.exit("rejected: " + e.read().decode()[:3000])
    start = time.time()
    while True:
        h = get("/history/" + pid)
        if pid in h:
            break
        time.sleep(5)
    st = h[pid]["status"]
    print("status", st["status_str"], "after %.0f s" % (time.time() - start))
    if st["status_str"] != "success":
        for kind, data in st["messages"]:
            if kind == "execution_error":
                print(data["node_type"], data["exception_message"][:1500])
    print(json.dumps(h[pid]["outputs"])[:1500])
