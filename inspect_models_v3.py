import onnxruntime as ort
import os

models_dir = r"e:\SPAMFINDER\sms_spam_detector\assets\models"
models = ["bilstm_quant.onnx", "cnn_quant.onnx", "cnn_lstm_quant.onnx", "lr_quant.onnx"]

with open(r"e:\SPAMFINDER\model_summary.txt", "w", encoding="utf-8") as f:
    for m in models:
        p = os.path.join(models_dir, m)
        f.write(f"\nModel: {m}\n")
        if not os.path.exists(p):
            f.write(f"MISSING: {p}\n")
            continue
        try:
            s = ort.InferenceSession(p)
            f.write("Inputs:\n")
            for i in s.get_inputs():
                f.write(f"  {i.name} | {i.shape} | {i.type}\n")
            f.write("Outputs:\n")
            for o in s.get_outputs():
                f.write(f"  {o.name} | {o.shape} | {o.type}\n")
        except Exception as e:
            f.write(f"ERROR: {e}\n")
print("Done writing to model_summary.txt")
