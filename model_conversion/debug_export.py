import os
import json
import joblib
import pickle
import numpy as np

# Mock NpEncoder
class NpEncoder(json.JSONEncoder):
    def default(self, obj):
        if isinstance(obj, np.integer):
            return int(obj)
        if isinstance(obj, np.floating):
            return float(obj)
        if isinstance(obj, np.ndarray):
            return obj.tolist()
        return super(NpEncoder, self).default(obj)

MODEL_DIR = "."
ASSETS_DIR = "../assets" # Assuming we run from model_conversion dir
os.makedirs(ASSETS_DIR, exist_ok=True)

def export_preprocessing_assets():
    print("Exporting preprocessing assets...")
    assets = {}
    
    # TOKENIZER
    try:
        if os.path.exists('tokenizer.pkl'):
            with open('tokenizer.pkl', 'rb') as f:
                tokenizer = pickle.load(f)
                assets['word_index'] = tokenizer.word_index
                assets['oov_token'] = tokenizer.oov_token
                assets['num_words'] = tokenizer.num_words
                print("Exported Tokenizer")
        else:
            print("tokenizer.pkl NOT FOUND")
    except Exception as e:
        print(f"Error exporting Tokenizer: {e}")

    # TF-IDF
    try:
        if os.path.exists('tfidf.joblib'):
            tfidf = joblib.load('tfidf.joblib')
            print(f"Loaded TF-IDF type: {type(tfidf)}")
            print(f"TF-IDF attributes: {list(tfidf.__dict__.keys())}")
            
            assets['tfidf_vocab'] = tfidf.vocabulary_
            if hasattr(tfidf, 'idf_'):
                assets['tfidf_idf'] = tfidf.idf_.tolist()
            else:
                 # Fallback: if use_idf is False or missing, use ones?
                 # Or maybe it is named differently.
                 print("WARNING: idf_ attribute missing!")
                 assets['tfidf_idf'] = [] # empty list for now

            assets['tfidf_config'] = {
                'norm': tfidf.norm,
                'use_idf': tfidf.use_idf,
                'smooth_idf': tfidf.smooth_idf,
                'sublinear_tf': tfidf.sublinear_tf,
                'binary': tfidf.binary,
            }
            print("Exported TF-IDF")
        else:
            print("tfidf.joblib NOT FOUND")
    except Exception as e:
        print(f"Error exporting TF-IDF: {e}")
        import traceback
        traceback.print_exc()

    # SAVE
    try:
        with open(os.path.join(ASSETS_DIR, 'model_assets.json'), 'w') as f:
            json.dump(assets, f, cls=NpEncoder)
        print(f"Saved assets to {os.path.join(ASSETS_DIR, 'model_assets.json')}")
        
        # Verify
        with open(os.path.join(ASSETS_DIR, 'model_assets.json'), 'r') as f:
            loaded = json.load(f)
            print("Verification Keys:", list(loaded.keys()))
            if 'tfidf_idf' in loaded:
                print("tfidf_idf length:", len(loaded['tfidf_idf']))
            else:
                print("FAILURE: tfidf_idf missing from output")

    except Exception as e:
        print(f"Error saving JSON: {e}")

if __name__ == "__main__":
    export_preprocessing_assets()
