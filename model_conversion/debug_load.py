import os
import tensorflow as tf
from tensorflow import keras

print(f"TF Version: {tf.__version__}")

try:
    print("Loading bilstm_model.keras...")
    model = keras.models.load_model('bilstm_model.keras')
    print("Success loading BiLSTM")
except Exception as e:
    print(f"FAILED loading BiLSTM: {e}")
