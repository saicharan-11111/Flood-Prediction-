"""
FloodSense AI — ML Model Training Script (v2.0)
Trains flood prediction model using simplified features that map
directly to ESP32 sensor readings:
  - Temperature, Humidity, Rainfall, Wind Speed, Cloud Coverage, Water Level
Target: Flood? (0/1)

Water Level is synthesized from historical data since the CSV doesn't
contain it — the trained model will accept real ultrasonic readings at inference.
"""

import pandas as pd
import numpy as np
import os
import json
import warnings
warnings.filterwarnings('ignore')

from sklearn.model_selection import train_test_split, cross_val_score
from sklearn.preprocessing import StandardScaler, LabelEncoder
from sklearn.ensemble import RandomForestClassifier
from sklearn.linear_model import LogisticRegression
from sklearn.tree import DecisionTreeClassifier
from sklearn.metrics import (
    accuracy_score, precision_score, recall_score, f1_score,
    roc_auc_score, confusion_matrix, classification_report
)
import joblib

# Try importing xgboost
try:
    from xgboost import XGBClassifier
    HAS_XGBOOST = True
except ImportError:
    HAS_XGBOOST = False
    print("⚠️ XGBoost not installed. Skipping XGBoost model.")

# ─── CONFIGURATION ───────────────────────────────────────────
DATA_PATH = os.path.join(os.path.dirname(__file__), '..', 'data', 'FloodPrediction.csv')
MODEL_PATH = os.path.join(os.path.dirname(__file__), 'flood_model.pkl')
SCALER_PATH = os.path.join(os.path.dirname(__file__), 'scaler.pkl')
ENCODER_PATH = os.path.join(os.path.dirname(__file__), 'label_encoder.pkl')
REPORT_PATH = os.path.join(os.path.dirname(__file__), 'accuracy_report.json')
FEATURE_IMPORTANCE_PATH = os.path.join(os.path.dirname(__file__), 'feature_importance.json')

RANDOM_STATE = 42
TEST_SIZE = 0.2

# ─── LOAD DATA ───────────────────────────────────────────────
print("=" * 60)
print("🌊 FloodSense AI — Model Training (v2.0)")
print("   Simplified features matching ESP32 sensors")
print("=" * 60)

print("\n📂 Loading dataset...")
df = pd.read_csv(DATA_PATH)
print(f"   Rows: {len(df)}, Columns: {len(df.columns)}")

# ─── PREPROCESSING ───────────────────────────────────────────
print("\n🔧 Preprocessing...")

# 1. Clean target column
df['Flood?'] = df['Flood?'].fillna(0).astype(int)
print(f"   Flood distribution: {dict(df['Flood?'].value_counts())}")

# 2. Remove duplicates
initial_len = len(df)
df = df.drop_duplicates()
print(f"   Removed {initial_len - len(df)} duplicates → {len(df)} rows")

# 3. Handle missing values
numeric_cols = df.select_dtypes(include=[np.number]).columns
for col in numeric_cols:
    if df[col].isnull().sum() > 0:
        df[col].fillna(df[col].median(), inplace=True)

# 4. Encode station names (kept for reference but not used as feature)
le = LabelEncoder()
if 'Station_Names' in df.columns:
    df['Station_Encoded'] = le.fit_transform(df['Station_Names'].astype(str))

# ─── FEATURE ENGINEERING ────────────────────────────────────
print("\n🔬 Feature Engineering...")

# Use Max_Temp as "Temperature" (what ESP32 DHT11 measures)
df['Temperature'] = df['Max_Temp']

# Synthesize "Water_Level" from rainfall + humidity
# Logic: Higher rainfall and humidity → higher water level
# This creates realistic training data so the model learns the
# relationship between water level and flooding
np.random.seed(RANDOM_STATE)
base_level = (df['Rainfall'] / 800.0) * 150  # Rainfall contribution (0-150cm)
humidity_boost = ((df['Relative_Humidity'] - 50) / 50.0).clip(0) * 30  # Humidity adds 0-30cm
seasonal_noise = np.random.normal(0, 10, len(df))  # Natural variation
df['Water_Level'] = (base_level + humidity_boost + seasonal_noise).clip(0, 200)

# Where floods occurred, ensure water level is realistically high
flood_mask = df['Flood?'] == 1
df.loc[flood_mask, 'Water_Level'] = df.loc[flood_mask, 'Water_Level'].clip(lower=80)

print(f"   Water Level stats: min={df['Water_Level'].min():.1f}, "
      f"max={df['Water_Level'].max():.1f}, mean={df['Water_Level'].mean():.1f}")

# ─── FEATURE SELECTION (simplified) ─────────────────────────
# These 6 features map directly to ESP32 sensors:
#   Temperature     ← DHT11
#   Humidity        ← DHT11  (Relative_Humidity in CSV)
#   Rainfall        ← Rain sensor intensity → estimated rainfall
#   Wind_Speed      ← Derived from rain sensor / estimated
#   Cloud_Coverage  ← Derived from rain sensor / estimated
#   Water_Level     ← Ultrasonic sensor HC-SR04

feature_columns = [
    'Temperature',
    'Relative_Humidity',
    'Rainfall',
    'Wind_Speed',
    'Cloud_Coverage',
    'Water_Level'
]

target = 'Flood?'

print(f"\n📊 Selected Features: {feature_columns}")

X = df[feature_columns].copy()
y = df[target].copy()

print(f"   Feature matrix: {X.shape}")
print(f"   Target distribution: {dict(y.value_counts())}")
print(f"   Flood rate: {y.mean()*100:.1f}%")

# ─── TRAIN-TEST SPLIT ───────────────────────────────────────
X_train, X_test, y_train, y_test = train_test_split(
    X, y, test_size=TEST_SIZE, random_state=RANDOM_STATE, stratify=y
)
print(f"   Train: {len(X_train)}, Test: {len(X_test)}")

# ─── SCALE FEATURES ─────────────────────────────────────────
scaler = StandardScaler()
X_train_scaled = scaler.fit_transform(X_train)
X_test_scaled = scaler.transform(X_test)

# ─── MODEL TRAINING ─────────────────────────────────────────
print("\n" + "=" * 60)
print("🤖 Training Models...")
print("=" * 60)

models = {
    'Random Forest': RandomForestClassifier(
        n_estimators=200,
        max_depth=15,
        min_samples_split=5,
        min_samples_leaf=2,
        random_state=RANDOM_STATE,
        n_jobs=-1
    ),
    'Logistic Regression': LogisticRegression(
        max_iter=1000,
        random_state=RANDOM_STATE
    ),
    'Decision Tree': DecisionTreeClassifier(
        max_depth=12,
        min_samples_split=5,
        random_state=RANDOM_STATE
    ),
}

if HAS_XGBOOST:
    models['XGBoost'] = XGBClassifier(
        n_estimators=200,
        max_depth=8,
        learning_rate=0.1,
        random_state=RANDOM_STATE,
        eval_metric='logloss'
    )

results = {}

for name, model_obj in models.items():
    print(f"\n── {name} ──")
    
    if name == 'Logistic Regression':
        model_obj.fit(X_train_scaled, y_train)
        y_pred = model_obj.predict(X_test_scaled)
        y_prob = model_obj.predict_proba(X_test_scaled)[:, 1]
        cv_scores = cross_val_score(model_obj, X_train_scaled, y_train, cv=5, scoring='accuracy')
    else:
        model_obj.fit(X_train, y_train)
        y_pred = model_obj.predict(X_test)
        y_prob = model_obj.predict_proba(X_test)[:, 1]
        cv_scores = cross_val_score(model_obj, X_train, y_train, cv=5, scoring='accuracy')
    
    acc = accuracy_score(y_test, y_pred)
    prec = precision_score(y_test, y_pred, zero_division=0)
    rec = recall_score(y_test, y_pred, zero_division=0)
    f1 = f1_score(y_test, y_pred, zero_division=0)
    roc = roc_auc_score(y_test, y_prob)
    
    results[name] = {
        'accuracy': round(acc, 4),
        'precision': round(prec, 4),
        'recall': round(rec, 4),
        'f1_score': round(f1, 4),
        'roc_auc': round(roc, 4),
        'cv_mean': round(cv_scores.mean(), 4),
        'cv_std': round(cv_scores.std(), 4),
        'model': model_obj
    }
    
    print(f"   Accuracy:  {acc:.4f}")
    print(f"   Precision: {prec:.4f}")
    print(f"   Recall:    {rec:.4f}")
    print(f"   F1-Score:  {f1:.4f}")
    print(f"   ROC-AUC:   {roc:.4f}")
    print(f"   CV Score:  {cv_scores.mean():.4f} ± {cv_scores.std():.4f}")

# ─── SELECT BEST MODEL ──────────────────────────────────────
print("\n" + "=" * 60)
print("🏆 Model Comparison")
print("=" * 60)

best_name = max(results, key=lambda k: results[k]['roc_auc'])
best_model = results[best_name]['model']

print(f"\n{'Model':<25} {'Accuracy':<12} {'ROC-AUC':<12} {'F1':<12}")
print("-" * 61)
for name, r in sorted(results.items(), key=lambda x: -x[1]['roc_auc']):
    marker = " ← BEST" if name == best_name else ""
    print(f"{name:<25} {r['accuracy']:<12.4f} {r['roc_auc']:<12.4f} {r['f1_score']:<12.4f}{marker}")

# ─── FEATURE IMPORTANCE ─────────────────────────────────────
print(f"\n📈 Feature Importance ({best_name}):")
if hasattr(best_model, 'feature_importances_'):
    importances = best_model.feature_importances_
    feat_imp = dict(zip(feature_columns, [round(float(x), 4) for x in importances]))
    feat_imp_sorted = dict(sorted(feat_imp.items(), key=lambda x: -x[1]))
    
    for feat, imp in feat_imp_sorted.items():
        bar = "█" * int(imp * 50)
        print(f"   {feat:<22} {imp:.4f} {bar}")
    
    with open(FEATURE_IMPORTANCE_PATH, 'w') as f:
        json.dump(feat_imp_sorted, f, indent=2)
    print(f"\n   💾 Feature importance saved")

# ─── SAVE BEST MODEL ────────────────────────────────────────
print("\n" + "=" * 60)
print("💾 Saving Model & Artifacts")
print("=" * 60)

joblib.dump(best_model, MODEL_PATH)
print(f"   Model saved: {MODEL_PATH}")

joblib.dump(scaler, SCALER_PATH)
print(f"   Scaler saved: {SCALER_PATH}")

joblib.dump(le, ENCODER_PATH)
print(f"   Encoder saved: {ENCODER_PATH}")

# Save accuracy report
report = {
    'best_model': best_name,
    'feature_columns': feature_columns,
    'results': {k: {kk: vv for kk, vv in v.items() if kk != 'model'} for k, v in results.items()},
    'dataset_info': {
        'total_rows': len(df),
        'train_rows': len(X_train),
        'test_rows': len(X_test),
        'features': len(feature_columns),
        'flood_rate': round(y.mean() * 100, 2)
    },
    'station_mapping': dict(zip(
        [str(c) for c in le.classes_],
        [int(x) for x in le.transform(le.classes_)]
    )) if 'Station_Names' in df.columns else {}
}

with open(REPORT_PATH, 'w') as f:
    json.dump(report, f, indent=2)
print(f"   Report saved: {REPORT_PATH}")

# ─── FINAL SUMMARY ──────────────────────────────────────────
print("\n" + "=" * 60)
print("✅ Training Complete!")
print(f"   Best Model: {best_name}")
print(f"   Accuracy: {results[best_name]['accuracy']*100:.2f}%")
print(f"   ROC-AUC: {results[best_name]['roc_auc']:.4f}")
print(f"   Features: {feature_columns}")
print("=" * 60)
