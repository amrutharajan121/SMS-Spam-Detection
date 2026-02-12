import json
import os

try:
    with open('../assets/model_assets.json', 'r') as f:
        data = json.load(f)
        print("Keys:", list(data.keys()))
        if 'tfidf_config' in data:
            print("Config:", data['tfidf_config'])
        else:
            print("tfidf_config MISSING")
        
        if 'tfidf_idf' in data:
            print("IDF length:", len(data['tfidf_idf']))
        else:
             print("tfidf_idf MISSING")

except Exception as e:
    print(f"Error: {e}")
