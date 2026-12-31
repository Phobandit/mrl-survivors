import sys,json,time,io; import os; sys.path.insert(0,os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..'))  # tools/enemy_art/gen.py
from gen import post,get
def graph(steps,prefix,lr=1e-4,rank=16,seed=1,folder='vixen_train',dtype='bf16',ckpt=True):
    return {
     "4":{"class_type":"CheckpointLoaderSimple","inputs":{"ckpt_name":"IVFurryF_NoobAI_V035-fp16.safetensors"}},
     "3":{"class_type":"CLIPSetLastLayer","inputs":{"clip":["4",1],"stop_at_clip_layer":-2}},
     "10":{"class_type":"LoadImageTextDataSetFromFolder","inputs":{"folder":folder}},
     "11":{"class_type":"MakeTrainingDataset","inputs":{"images":["10",0],"vae":["4",2],"clip":["3",0],"texts":["10",1]}},
     "12":{"class_type":"TrainLoraNode","inputs":{"model":["4",0],"latents":["11",0],"positive":["11",1],"batch_size":1,"grad_accumulation_steps":1,"steps":steps,"learning_rate":lr,"rank":rank,"optimizer":"AdamW","loss_function":"MSE","seed":seed,"training_dtype":dtype,"lora_dtype":"bf16","quantized_backward":False,"algorithm":"LoRA","gradient_checkpointing":ckpt,"checkpoint_depth":1,"offloading":False,"existing_lora":"[None]","bucket_mode":False,"bypass_mode":False}},
     "13":{"class_type":"SaveLoRA","inputs":{"lora":["12",0],"prefix":prefix,"steps":["12",2]}},
     "14":{"class_type":"LossGraphNode","inputs":{"loss":["12",1],"filename_prefix":prefix+"_loss"}},
    }
def run(steps,prefix,**kw):
    t=time.time(); pid=post("/prompt",{"prompt":graph(steps,prefix,**kw)})["prompt_id"]; print("queued",pid,flush=True)
    while True:
        h=json.loads(get("/history/"+pid))
        if pid in h: break
        time.sleep(3)
    st=h[pid]["status"]; print(st["status_str"],round(time.time()-t),"s",flush=True)
    if st["status_str"]!="success": print(json.dumps(st)[:2500])
if __name__=="__main__":
    a=sys.argv; run(int(a[1]),a[2],lr=float(a[3]),folder=a[4],dtype=a[5],ckpt=(a[6]=="1"))
