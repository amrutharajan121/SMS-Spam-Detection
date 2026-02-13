📌 Overview
This project is an Android application that automatically classifies SMS messages as Spam or Inbox using an ensemble-based machine learning model.
The app fetches messages from the device’s default SMS provider, stores them locally using SQLite (Sqflite), and then passes the message content to an ML model for scoring.
After prediction, the spam score is updated in the database and used for classification.
All processing is performed locally on the device.

🚀 Features
Fetch SMS from default Android SMS provider
Local storage using SQLite (Sqflite)
Ensemble ML-based spam prediction
Automatic Inbox / Spam separation
Threshold-based filtering (score ≥ 0.6 → Spam)
Manual reclassification (Swipe)
Message deletion
Sender blocking (Red highlight)
Offline functionality


🏗 How It Works
SMS is fetched from the device.
Message is stored in SQLite without score.
Message text is passed to the ML model.
Ensemble model generates spam score.
If score ≥ 0.6 → Spam
Else → Inbox
User can manually move messages between sections.


🧠 Machine Learning Model
The application uses an ensemble learning approach combining:
Logistic Regression
CNN (Convolutional Neural Network)
CNN + BiLSTM
CNN + LSTM
Predictions from multiple models are combined to improve accuracy and reduce false classification.


