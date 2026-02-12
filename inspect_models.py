import onnxruntime as ort
import os

models_dir = r"e:\SPAMFINDER\sms_spam_detector\assets\models"
models = ["bilstm_quant.onnx", "cnn_quant.onnx", "cnn_lstm_quant.onnx", "lr_quant.onnx"]

for model_name in models:
    model_path = os.path.join(models_dir, model_name)
    print(f"\n--- Model: {model_name} ---")
    if not os.path.exists(model_path):
        print(f"Error: {model_path} does not exist.")
        continue
    
    try:
        session = ort.InferenceSession(model_path)
        print("Inputs:")
        for input in session.get_inputs():
            print(f"  Name: {input.name}, Shape: {input.shape}, Type: {input.type}")
        
        print("Outputs:")
        for output in session.get_outputs():
            print(f"  Name: {output.name}, Shape: {output.shape}, Type: {output.type}")
    except Exception as e:
        print(f"Error loading model: {e}")
