import onnxruntime as ort
import os

models_dir = r"e:\SPAMFINDER\sms_spam_detector\assets\models"
models = ["bilstm_quant.onnx", "cnn_quant.onnx", "cnn_lstm_quant.onnx", "lr_quant.onnx"]

def info(msg):
    print(f"[INFO] {msg}")

for m in models:
    p = os.path.join(models_dir, m)
    info(f"Model: {m}")
    if not os.path.exists(p):
        info(f"MISSING: {p}")
        continue
    
    try:
        s = ort.InferenceSession(p)
        for i in s.get_inputs():
            info(f"  Input: {i.name} | Shape: {i.shape} | Type: {i.type}")
        for o in s.get_outputs():
            info(f"  Output: {o.name} | Shape: {o.shape} | Type: {o.type}")
    except Exception as e:
        info(f"  ERROR: {e}")
